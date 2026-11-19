--!strict
-- Audit/Server (2026-11-12) server_meta#2 + #12, the admin resetdata (AdminService/Commands/resetdata) against a fake
-- DataService (strict validation on every Update, as DataService:Update does): every paid field and every field the
-- command does not list survive a reset; every profile field is classified here (a field added later fails until it is
-- listed as progress, paid or account); crate skins stay; the old profile is backed up first (no backup, no reset); a
-- save that throws falls back to RequestSave; another admin's data can't be reset (an admin's own can).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
local Services = ServerScriptService.Server.Services
local ProfileSchema = require(Services.DataService.ProfileSchema) :: any
local Rewards = require(Services.ProgressionService.Rewards) :: any
local RankedRecord = require(Services.RankedService.RankedRecord) :: any -- (audit 2026-11-13, decision 6)
local resetdata = require(Services.AdminService.Commands.resetdata) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1760000000
local CALLER = { Name = "Boss", UserId = 1001 }
local ALICE = { Name = "Alice", UserId = 2001 }
local OTHER_ADMIN = { Name = "Ops", UserId = 3001 }

-- What a reset clears (the command's RESET list). Every other field must come out unchanged.
local PROGRESS = {
	"EquippedTitle", "Favorites", "Inventory", "KeyBinds", "Level", "Loadouts", "Medals", "Missions", "OwnedCosmetics",
	"Passives", "Quests", "RecentMatches", "Seen", "SelectedLoadout", "SkinByGun", "Stats", "TotalXp", "WeaponKills", "Xp",
}
-- Paid with Robux, with gems bought with Robux, or bought with them: never wiped.
-- (audit 2026-11-13, decision 1) + PurchaseLog, the record of the Robux purchases (support, refunds)
local PAID = { "Boosts", "CrateLog", "Crates", "Consumables", "Currency", "Gems", "GiftTokens", "PendingGift", "PurchaseLog", "Receipts" }
-- Account history, reward idempotency and the player's own settings: kept.
-- (audit 2026-11-13, decision 6) + Ranked, the ranked record (earned rank and rating, abandon lockouts)
local ACCOUNT = { "CreatedAt", "LastLoginAt", "Logins", "Ranked", "RecentMatchIds", "SchemaVersion", "Settings" }

local function target(player: any): any
	return { Kind = "Player", Player = player, UserId = player.UserId, Name = player.Name }
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- A fake DataService: profiles in memory, every Update validated, backups and saves recorded.
local function newData(): any
	local profiles: { [any]: any } = {}
	local data: any = { Updates = 0, Saves = {}, SaveRequests = {}, Backups = {}, BackupOk = true, SaveThrows = false }
	function data.Load(_self: any, player: any, profile: any)
		profiles[player] = deepCopy(profile)
	end
	function data.Peek(_self: any, player: any): any
		return profiles[player]
	end
	function data.GetProfileData(_self: any, player: any): any
		return deepCopy(profiles[player])
	end
	function data.Update(self: any, player: any, mutator: (any) -> ()): (boolean, string?)
		local profile = profiles[player]
		if profile == nil then
			return false, "NotLoaded"
		end
		local working = deepCopy(profile)
		local ok, err = pcall(mutator, working)
		if not ok then
			return false, "MutatorError: " .. tostring(err)
		end
		local valid, why = ProfileSchema.validate(working)
		if not valid then
			return false, "Invalid: " .. tostring(why)
		end
		profiles[player] = working
		self.Updates += 1
		return true, nil
	end
	function data.BackupProfile(self: any, player: any, reason: string): (boolean, string?)
		table.insert(self.Backups, { Player = player, Reason = reason, Profile = deepCopy(profiles[player]) })
		if self.BackupOk then
			return true, nil
		end
		return false, "Failed"
	end
	function data.SaveAsync(self: any, player: any): boolean
		if self.SaveThrows then
			error("DataStore exploded")
		end
		table.insert(self.Saves, player)
		return true
	end
	function data.RequestSave(self: any, player: any)
		table.insert(self.SaveRequests, player)
	end
	function data.GetStoreKind(_self: any): string
		return "DataStore"
	end
	return data
end

local function newCtx(data: any): any
	local ctx: any = {
		Caller = CALLER,
		Args = {},
		IsStudio = false,
		Services = { DataService = data },
		Effects = {
			Now = function(): number
				return NOW
			end,
		},
		Logs = {},
	}
	function ctx.Ok(fmt: string, ...: any): any
		return { Ok = true, Text = string.format(fmt, ...) }
	end
	function ctx.Fail(fmt: string, ...: any): any
		return { Ok = false, Text = string.format(fmt, ...) }
	end
	function ctx.Log(fmt: string, ...: any)
		table.insert(ctx.Logs, string.format(fmt, ...))
	end
	return ctx
end

local function crateSkin(): any
	local ids: { string } = {}
	for id, skin in ItemCatalog.Skins do
		if skin.Crate ~= nil then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return if ids[1] ~= nil then ItemCatalog.Skins[ids[1]] else nil
end

-- A played profile with a non-default value in every paid field, some progress and a crate skin copy.
local function playedProfile(): (any, string?)
	local profile = ProfileSchema.new(NOW - 1000)
	profile.Level = 30
	profile.Xp = 100
	profile.TotalXp = Rewards.totalXpToReach(30) + 100
	profile.Currency = 2500
	profile.Gems = 500
	profile.Crates = { StreetPaint = 3 }
	profile.Consumables = { XpBoost = 2 }
	profile.Boosts = { Xp = NOW + 600 }
	profile.CrateLog = { { At = NOW - 100, CrateId = "StreetPaint", SkinId = "X", Rarity = "Common", Dupe = true, Refund = 50 } }
	profile.Receipts = { "r1", "gift:p2" }
	profile.PurchaseLog = { -- (audit 2026-11-13, decision 1)
		{ At = NOW - 60, PurchaseId = "r1", ProductId = 1001, Robux = 99, Kind = "Buy", Id = "TestBundle", Grant = "TestBundle" },
	}
	profile.Ranked = RankedRecord.new(1, NOW - 30) -- (audit 2026-11-13, decision 6) a ranked record (kept)
	profile.Ranked.Career.Matches = 4
	profile.GiftTokens = { { BundleId = "TestBundle", PurchaseId = "p9", At = NOW - 50 } }
	profile.PendingGift = { BundleId = "TestBundle", RecipientUserId = 2002, Expires = NOW + 600 }
	profile.Logins = 12
	profile.RecentMatchIds = { "m1", "m2" }
	profile.Stats = { Matches = 9, Wins = 4, Kills = 20, Deaths = 11, TurfInked = 3000 }
	profile.WeaponKills = { InkAK = 5 }
	local skin = crateSkin()
	local crateCopy: string? = nil
	if skin ~= nil then
		crateCopy = "i" .. tostring(profile.Inventory.NextId)
		profile.Inventory.Items[crateCopy :: string] = { ItemId = skin.ItemId, SkinId = skin.Id, Serial = 7, AcquiredAt = NOW - 500 }
		profile.Inventory.NextId += 1
	end
	local ok, why = ProfileSchema.validate(profile)
	assert(ok, "playedProfile is invalid: " .. tostring(why))
	return profile, crateCopy
end

return function(t: TestKit.Context)
	t.describe("resetdata", function()
		t.it("classifies every profile field: progress (reset), paid or account (kept)", function()
			local listed: { [string]: boolean } = {}
			for _, group in { PROGRESS, PAID, ACCOUNT } do
				for _, field in group do
					listed[field] = true
				end
			end
			for _, field in ProfileSchema.knownFields() do
				if not listed[field] then
					t.fail(field .. " is a profile field this spec does not classify: paid (keep) or progress (reset)?")
				end
			end
		end)

		t.it("keeps every paid field and every field it does not list; resets the progress; crate skins stay", function()
			local data = newData()
			local before, crateCopy = playedProfile()
			data:Load(ALICE, before)
			local result = resetdata.Run(newCtx(data), target(ALICE))
			t.expect(result.Ok).toBe(true)
			local after = data:Peek(ALICE)
			local progress: { [string]: boolean } = {}
			for _, field in PROGRESS do
				progress[field] = true
			end
			for _, field in ProfileSchema.knownFields() do
				if not progress[field] and not deepEqual(after[field], before[field]) then
					t.fail("resetdata changed " .. field .. ", which is not progress")
				end
			end
			t.expect(after.Gems).toBe(500)
			t.expect(after.Currency).toBe(2500)
			t.expect(after.Crates).toEqual({ StreetPaint = 3 })
			t.expect(after.Level).toBe(1)
			t.expect(after.Stats).toEqual(ProfileSchema.new(NOW).Stats)
			t.expect(after.WeaponKills).toEqual({})
			if crateCopy ~= nil then
				t.expect(after.Inventory.Items[crateCopy]).toEqual(before.Inventory.Items[crateCopy])
			end
			t.expect((ProfileSchema.validate(after))).toBe(true)
			t.expect(#data.Backups).toBe(1)
			t.expect(data.Backups[1].Profile.Level).toBe(30) -- the copy was taken before the reset
			t.expect(data.Saves).toEqual({ ALICE })
		end)

		t.it("resets nothing without a backup of the old profile", function()
			local data = newData()
			data.BackupOk = false
			local before = playedProfile()
			data:Load(ALICE, before)
			local result = resetdata.Run(newCtx(data), target(ALICE))
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toContain("Couldn't back up")
			t.expect(data.Updates).toBe(0)
			t.expect(deepEqual(data:Peek(ALICE), before)).toBe(true)
			t.expect(#data.Saves).toBe(0)
			local bare = newData()
			bare.BackupProfile = nil -- a DataService without backups: refused the same way
			bare:Load(ALICE, before)
			t.expect(resetdata.Run(newCtx(bare), target(ALICE)).Ok).toBe(false)
			t.expect(bare.Updates).toBe(0)
		end)

		t.it("a save that throws falls back to the next autosave", function()
			local data = newData()
			data.SaveThrows = true
			data:Load(ALICE, (playedProfile()))
			local result = resetdata.Run(newCtx(data), target(ALICE))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("next autosave")
			t.expect(data.SaveRequests).toEqual({ ALICE })
		end)

		t.it("never resets another admin's data; an admin may reset their own", function()
			local guards = resetdata.Guards
			t.expect(type(guards)).toBe("table")
			local admins = {
				Is = function(_self: any, userId: number): boolean
					return userId == CALLER.UserId or userId == OTHER_ADMIN.UserId
				end,
				IsPlayer = function(_self: any, player: any): boolean
					return player.UserId == CALLER.UserId or player.UserId == OTHER_ADMIN.UserId
				end,
			}
			local function refusal(who: any): string?
				local ctx = { Caller = CALLER, Admins = admins, Args = { target(who) } }
				for _, guard in guards or {} do
					local text = guard(ctx)
					if text ~= nil then
						return text
					end
				end
				return nil
			end
			t.expect(refusal(OTHER_ADMIN)).toBe("Ops is an admin")
			t.expect(refusal(CALLER)).toBeNil()
			t.expect(refusal(ALICE)).toBeNil()
		end)
	end)
end
