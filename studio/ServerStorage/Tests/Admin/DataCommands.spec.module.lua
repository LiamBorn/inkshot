--!strict
--[[
	Admin/DataCommands (data helper, wave 2, admin panel 2026-10-08; CONTRACT §4.2 / §4.5 / §5, PLAN §6
	Data): give, setlevel, stats (viewdata) and resetdata.

	Everything runs against FAKES: a fake ctx, a fake in-memory DataService (every mutation is checked
	with the real ProfileSchema.validate, as DataService:Update does), a recording InventoryService and
	fake effects. Nothing here reaches the real (Studio) profile store, DataService, Net or a remote.
	The "pipeline" tests run the commands through an isolated AdminService.new runtime with the same
	fakes (every effect overridden), so the arg types, When, Confirm and the admin check apply too.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ServicesFolder = ServerScriptService.Server.Services
local AdminFolder = ServicesFolder.AdminService
local Commands = AdminFolder.Commands

local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig) :: any
local ProfileSchema = require(ServicesFolder.DataService.ProfileSchema) :: any
local Rewards = require(ServicesFolder.ProgressionService.Rewards) :: any

local NOW = 1760000000
local CALLER = { Name = "Boss", DisplayName = "Boss", UserId = 1001 }
local ALICE = { Name = "Alice", DisplayName = "Alice", UserId = 2001 }
local BOB = { Name = "Bob", DisplayName = "Bob", UserId = 2002 }
local LIMITS = { MaxCoins = 1e6, MaxXp = 1e6, ResultLines = 8, AuditSize = 200 }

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

local function format(fmt: string, ...: any): string
	if select("#", ...) == 0 then
		return fmt
	end
	return string.format(fmt, ...)
end

local function sharedModule(name: string): any
	local folder = ReplicatedStorage.Shared:FindFirstChild("Admin")
	local module = if folder then folder:FindFirstChild(name) else nil
	if module == nil then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok then value else nil
end

-- A fake DataService: profiles in memory, strict validation on every Update, recorded saves.
local function newData(): any
	local profiles: { [any]: any } = {}
	local data: any = { Updates = 0, SaveRequests = {}, Saves = {}, SaveOk = true, StoreKind = "DataStore", Backups = {}, BackupOk = true }
	function data.Load(_self: any, player: any, profile: any?)
		profiles[player] = deepCopy(profile or ProfileSchema.new(NOW))
	end
	function data.Peek(_self: any, player: any): any
		return profiles[player]
	end
	function data.IsLoaded(_self: any, player: any): boolean
		return profiles[player] ~= nil
	end
	function data.GetProfileData(_self: any, player: any): any
		return deepCopy(profiles[player])
	end
	function data.GetView(_self: any, player: any): any
		local profile = profiles[player]
		return if profile ~= nil then ProfileSchema.toView(profile) else nil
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
		profiles[player] = deepCopy(working)
		self.Updates += 1
		return true, nil
	end
	function data.RequestSave(self: any, player: any)
		table.insert(self.SaveRequests, player)
	end
	function data.SaveAsync(self: any, player: any): boolean
		table.insert(self.Saves, player)
		return self.SaveOk
	end
	function data.GetStoreKind(self: any): string
		return self.StoreKind
	end
	-- (audit 2026-11-12, server_meta#2) resetdata backs the old profile up first (no backup, no reset)
	function data.BackupProfile(self: any, player: any, reason: string): (boolean, string?)
		table.insert(self.Backups, { Player = player, Reason = reason, Profile = deepCopy(profiles[player]) })
		if not self.BackupOk then
			return false, "Failed"
		end
		return true, nil
	end
	return data
end

local function ownsCopy(profile: any, itemId: string, skinId: string?): boolean
	for _, copy in profile.Inventory.Items do
		if copy.ItemId == itemId and copy.SkinId == skinId then
			return true
		end
	end
	return false
end

-- A fake InventoryService on top of the fake DataService (GrantItem adds copies like the real one).
local function newInventory(data: any): any
	local inventory: any = { Grants = {}, Syncs = {}, GrantResult = nil }
	function inventory.Owns(_self: any, player: any, id: string): boolean
		local profile = data:Peek(player)
		if profile == nil then
			return false
		end
		local skin = ItemCatalog.Skins[id]
		if skin ~= nil then
			return ownsCopy(profile, skin.ItemId, id)
		end
		local item = ItemCatalog.Items[id]
		if item ~= nil and item.Kind == "Cosmetic" then
			return table.find(profile.OwnedCosmetics, id) ~= nil
		end
		return ownsCopy(profile, id, nil)
	end
	function inventory.GrantItem(self: any, player: any, itemId: string, source: string, skinId: string?): (boolean, string?)
		table.insert(self.Grants, { Player = player, ItemId = itemId, Source = source, SkinId = skinId })
		if self.GrantResult ~= nil then
			return self.GrantResult[1], self.GrantResult[2]
		end
		local item = ItemCatalog.Items[itemId]
		if item == nil then
			return false, "UnknownItem"
		end
		if item.Kind == "Special" then
			return false, "NotGrantable"
		end
		return data:Update(player, function(profile: any)
			if item.Kind == "Cosmetic" then
				table.insert(profile.OwnedCosmetics, itemId)
				return
			end
			local items = profile.Inventory
			local function add(skin: string?)
				items.Items["i" .. tostring(items.NextId)] = { ItemId = itemId, SkinId = skin, Serial = 0, AcquiredAt = NOW }
				items.NextId += 1
			end
			if not ownsCopy(profile, itemId, nil) then
				add(nil)
			end
			if skinId ~= nil and not ownsCopy(profile, itemId, skinId) then
				add(skinId)
			end
		end)
	end
	function inventory.SyncUnlocks(self: any, player: any): { string }
		table.insert(self.Syncs, player)
		return {}
	end
	function inventory.GetNetWorth(_self: any, _player: any): number
		return 1234
	end
	return inventory
end

-- A fake ctx (CONTRACT §4.5): Ok / Fail / Lines / Describe / Log, fake Services and Effects.
local function newCtx(fields: { [string]: any }): any
	local ctx: any = {
		Caller = CALLER,
		Args = fields.Args or {},
		IsStudio = fields.IsStudio == true,
		DryRun = fields.DryRun == true,
		Services = fields.Services,
		Effects = fields.Effects or {
			Now = function(): number
				return NOW
			end,
		},
		Limits = fields.Limits or LIMITS,
		Logs = {},
	}
	function ctx.Ok(fmt: string, ...: any): any
		return { Ok = true, Text = format(fmt, ...) }
	end
	function ctx.Fail(fmt: string, ...: any): any
		return { Ok = false, Text = format(fmt, ...) }
	end
	function ctx.Lines(text: string, lines: { string }, ok: boolean?): any
		return { Ok = ok ~= false, Text = text, Lines = lines }
	end
	function ctx.Describe(targets: any): string
		local list = if targets.Kind ~= nil then { targets } else targets
		if #list == 1 then
			return if list[1].Player == CALLER then "you" else list[1].Name
		end
		return string.format("%d players", #list)
	end
	function ctx.Log(fmt: string, ...: any)
		table.insert(ctx.Logs, format(fmt, ...))
	end
	return ctx
end

local function setup(): (any, any, any)
	local data = newData()
	local inventory = newInventory(data)
	return data, inventory, { DataService = data, InventoryService = inventory }
end

local function command(name: string): any
	return require(Commands:FindFirstChild(name) :: any)
end

-- An arsenal weapon that is not a starter item (a coin-shop weapon) and a premium skin.
local function shopWeapon(): string
	for _, id in ItemCatalog.Arsenal do
		local item = ItemCatalog.Items[id]
		if item.Kind == "Weapon" and table.find(ItemCatalog.StarterItems, id) == nil then
			return id
		end
	end
	error("no non-starter arsenal weapon in ItemCatalog")
end

local function premiumSkin(): any
	local ids: { string } = {}
	for id, skin in ItemCatalog.Skins do
		if skin.Premium == true then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return if ids[1] ~= nil then ItemCatalog.Skins[ids[1]] else nil
end

local function special(): string
	for id, item in ItemCatalog.Items do
		if item.Kind == "Special" then
			return id
		end
	end
	error("no special in ItemCatalog")
end

local function noop() end

return function(t: TestKit.Context)
	local ArgTypes = sharedModule("ArgTypes")
	local ArgWalk = sharedModule("ArgWalk")
	local NAMES = { "give", "setlevel", "stats", "resetdata" }

	t.describe("definitions", function()
		t.it("are named after their modules, in the Data group, with a Run", function()
			for _, name in NAMES do
				local def = command(name)
				t.expect(def.Name).toBe(name)
				t.expect(def.Group).toBe("Data")
				t.expect(type(def.Run)).toBe("function")
			end
		end)

		t.it("pass the registry and ArgWalk checks", function()
			local okRegistry, Registry = pcall(require, AdminFolder:FindFirstChild("Registry") :: any)
			if not okRegistry or ArgTypes == nil then
				t.fail("needs AdminService.Registry and Shared.Admin.ArgTypes")
			end
			for _, name in NAMES do
				local def = command(name)
				local ok, why = (Registry :: any).validate(def, ArgTypes, 8, "Admin.")
				if not ok then
					t.fail(tostring(why))
				end
				if ArgWalk ~= nil then
					local problem = ArgWalk.validate(def.Args or {}, ArgTypes)
					if problem ~= nil then
						t.fail(name .. ": " .. problem)
					end
				end
			end
		end)

		t.it("give asks for an amount only for coins and xp", function()
			local def = command("give")
			if ArgWalk == nil then
				t.fail("needs Shared.Admin.ArgWalk")
			end
			t.expect(#ArgWalk.active(def.Args, { "all", "coins" })).toBe(3)
			t.expect(#ArgWalk.active(def.Args, { "all", "xp" })).toBe(3)
			t.expect(#ArgWalk.active(def.Args, { "all", shopWeapon() })).toBe(2)
			t.expect(def.Args[3].Options.Max).toBe(math.max(LIMITS.MaxCoins, LIMITS.MaxXp))
		end)

		t.it("target players only (no bots), stats is also viewdata, resetdata asks to confirm", function()
			for _, name in NAMES do
				local first = command(name).Args[1]
				t.expect(first.Type == "Player" or first.Type == "Players").toBe(true)
				t.expect(first.Options == nil or first.Options.Bots ~= true).toBe(true)
			end
			t.expect(command("stats").Aliases).toEqual({ "viewdata" })
			t.expect(command("resetdata").Confirm).toBe(true)
			t.expect(command("resetdata").StudioDryRun == true).toBe(false)
		end)

		t.it("never fire a remote (no RewardGranted, no Net)", function()
			for _, name in NAMES do
				local source = (Commands:FindFirstChild(name) :: any).Source
				t.expect(string.find(source, "Fire%(") == nil).toBe(true)
				t.expect(string.find(source, "Shared%.Networking") == nil).toBe(true)
				t.expect(string.find(source, "DataStoreService") == nil).toBe(true)
			end
		end)
	end)

	t.describe("give", function()
		local give = command("give")
		local coins = { Kind = "Coins", Name = "coins" }
		local xp = { Kind = "Xp", Name = "XP" }

		t.it("adds coins, floored, and asks for a save", function()
			local data, _, services = setup()
			data:Load(ALICE)
			local result = give.Run(newCtx({ Services = services }), { target(ALICE) }, coins, 250.7)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Gave Alice 250 coins")
			t.expect(data:Peek(ALICE).Currency).toBe(250)
			t.expect(data.SaveRequests).toEqual({ ALICE })
		end)

		t.it("clamps at CurrencyMax", function()
			local data, _, services = setup()
			local profile = ProfileSchema.new(NOW)
			profile.Currency = ProgressionConfig.CurrencyMax - 10
			data:Load(ALICE, profile)
			local result = give.Run(newCtx({ Services = services }), { target(ALICE) }, coins, 500)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("cap")
			t.expect(data:Peek(ALICE).Currency).toBe(ProgressionConfig.CurrencyMax)
		end)

		t.it("refuses more than Limits.MaxCoins / MaxXp and writes nothing", function()
			local data, _, services = setup()
			data:Load(ALICE)
			local limits = { MaxCoins = 1000, MaxXp = 50, ResultLines = 8, AuditSize = 200 }
			local ctx = newCtx({ Services = services, Limits = limits })
			t.expect(give.Run(ctx, { target(ALICE) }, coins, 1001).Ok).toBe(false)
			t.expect(give.Run(ctx, { target(ALICE) }, xp, 51).Ok).toBe(false)
			t.expect(give.Run(ctx, { target(ALICE) }, coins, 0).Ok).toBe(false)
			t.expect(data.Updates).toBe(0)
		end)

		t.it("gives XP with Rewards.applyXp, adds TotalXp, pays no level-up coins and syncs unlocks", function()
			local data, inventory, services = setup()
			data:Load(ALICE)
			local amount = ProgressionConfig.XpToNextLevel(1) + ProgressionConfig.XpToNextLevel(2) + 5
			local level, rest = Rewards.applyXp(1, 0, amount)
			local result = give.Run(newCtx({ Services = services }), { target(ALICE) }, xp, amount)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("now level 3")
			local profile = data:Peek(ALICE)
			t.expect(profile.Level).toBe(level)
			t.expect(level).toBe(3)
			t.expect(profile.Xp).toBe(rest)
			t.expect(profile.TotalXp).toBe(amount)
			t.expect(profile.Currency).toBe(0)
			t.expect(inventory.Syncs).toEqual({ ALICE })
		end)

		t.it("gives XP without a level-up without syncing unlocks", function()
			local data, inventory, services = setup()
			data:Load(ALICE)
			local result = give.Run(newCtx({ Services = services }), { target(ALICE) }, xp, 10)
			t.expect(result.Ok).toBe(true)
			t.expect(data:Peek(ALICE).Xp).toBe(10)
			t.expect(#inventory.Syncs).toBe(0)
		end)

		t.it("caps XP at the max level and TotalXp at TotalXpMax", function()
			local data, _, services = setup()
			local profile = ProfileSchema.new(NOW)
			profile.Level = ProgressionConfig.Level.Max
			profile.TotalXp = ProgressionConfig.TotalXpMax - 3
			data:Load(ALICE, profile)
			local result = give.Run(newCtx({ Services = services }), { target(ALICE) }, xp, LIMITS.MaxXp)
			t.expect(result.Ok).toBe(true)
			local after = data:Peek(ALICE)
			t.expect(after.Level).toBe(ProgressionConfig.Level.Max)
			t.expect(after.Xp <= ProgressionConfig.XpToNextLevel(ProgressionConfig.Level.Max)).toBe(true)
			t.expect(after.TotalXp).toBe(ProgressionConfig.TotalXpMax)
		end)

		t.it("gives an item through GrantItem with the admin source", function()
			local data, inventory, services = setup()
			data:Load(ALICE)
			local weapon = shopWeapon()
			local result = give.Run(newCtx({ Services = services }), { target(ALICE) }, { Kind = "Item", Id = weapon, Name = weapon }, nil)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Gave Alice " .. weapon)
			t.expect(inventory.Grants).toEqual({ { Player = ALICE, ItemId = weapon, Source = "admin:1001", SkinId = nil } })
			t.expect(ownsCopy(data:Peek(ALICE), weapon, nil)).toBe(true)
			t.expect(data.SaveRequests).toEqual({ ALICE })
		end)

		t.it("gives a skin with its base item id", function()
			local skin = premiumSkin()
			if skin == nil then
				t.fail("ItemCatalog has no premium skin")
			end
			local data, inventory, services = setup()
			data:Load(ALICE)
			local value = { Kind = "Item", Id = skin.ItemId, SkinId = skin.Id, Name = skin.DisplayName }
			local result = give.Run(newCtx({ Services = services }), { target(ALICE) }, value, nil)
			t.expect(result.Ok).toBe(true)
			t.expect(inventory.Grants[1].ItemId).toBe(skin.ItemId)
			t.expect(inventory.Grants[1].SkinId).toBe(skin.Id)
			t.expect(ownsCopy(data:Peek(ALICE), skin.ItemId, skin.Id)).toBe(true)
		end)

		t.it("reports an item the player already owns without granting it again", function()
			local data, inventory, services = setup()
			data:Load(ALICE)
			local starter = ItemCatalog.StarterItems[1]
			local result = give.Run(newCtx({ Services = services }), { target(ALICE) }, { Kind = "Item", Id = starter, Name = starter }, nil)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Alice already has " .. starter)
			t.expect(#inventory.Grants).toBe(0)
			t.expect(data.Updates).toBe(0)
			t.expect(#data.SaveRequests).toBe(0)
		end)

		t.it("refuses what GrantItem refuses", function()
			local data, inventory, services = setup()
			data:Load(ALICE)
			local id = special()
			local result = give.Run(newCtx({ Services = services }), { target(ALICE) }, { Kind = "Item", Id = id, Name = id }, nil)
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toContain("can't be given")
			inventory.GrantResult = { false, "UpdateFailed" }
			local other = give.Run(newCtx({ Services = services }), { target(ALICE) }, { Kind = "Item", Id = shopWeapon(), Name = "x" }, nil)
			t.expect(other.Ok).toBe(false)
			t.expect(other.Text).toContain("UpdateFailed")
			t.expect(data.Updates).toBe(0)
		end)

		t.it("gives several players and lists the ones it couldn't", function()
			local data, _, services = setup()
			data:Load(ALICE)
			local result = give.Run(newCtx({ Services = services }), { target(ALICE), target(BOB) }, coins, 100)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Gave 1 of 2 players 100 coins")
			t.expect(result.Lines).toEqual({ "Bob: profile isn't loaded yet" })
			t.expect(data:Peek(ALICE).Currency).toBe(100)
			local none = give.Run(newCtx({ Services = services }), { target(BOB) }, coins, 100)
			t.expect(none.Ok).toBe(false)
			t.expect(none.Text).toBe("Couldn't give Bob 100 coins: profile isn't loaded yet")
		end)

		t.it("says which store it wrote in Studio", function()
			local data, _, services = setup()
			data:Load(ALICE)
			local result = give.Run(newCtx({ Services = services, IsStudio = true }), { target(ALICE) }, coins, 5)
			t.expect(result.Text).toBe("Gave Alice 5 coins (Studio profile store)")
			data.StoreKind = "Mock"
			local mock = give.Run(newCtx({ Services = services, IsStudio = true }), { target(ALICE) }, coins, 5)
			t.expect(mock.Text).toBe("Gave Alice 5 coins (Studio mock store)")
		end)
	end)

	t.describe("setlevel", function()
		local setlevel = command("setlevel")

		t.it("sets the level, zeroes Xp and raises TotalXp to the level's floor", function()
			local data, inventory, services = setup()
			data:Load(ALICE)
			local result = setlevel.Run(newCtx({ Services = services }), { target(ALICE) }, 20)
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Set Alice to level 20")
			local profile = data:Peek(ALICE)
			t.expect(profile.Level).toBe(20)
			t.expect(profile.Xp).toBe(0)
			t.expect(profile.TotalXp).toBe(Rewards.totalXpToReach(20))
			t.expect(inventory.Syncs).toEqual({ ALICE })
			t.expect(data.SaveRequests).toEqual({ ALICE })
		end)

		t.it("never lowers TotalXp", function()
			local data, _, services = setup()
			local profile = ProfileSchema.new(NOW)
			profile.Level = 50
			profile.TotalXp = Rewards.totalXpToReach(50) + 77
			data:Load(ALICE, profile)
			setlevel.Run(newCtx({ Services = services }), { target(ALICE) }, 2)
			t.expect(data:Peek(ALICE).Level).toBe(2)
			t.expect(data:Peek(ALICE).TotalXp).toBe(Rewards.totalXpToReach(50) + 77)
		end)

		t.it("clamps to the level range", function()
			local data, _, services = setup()
			data:Load(ALICE)
			data:Load(BOB)
			setlevel.Run(newCtx({ Services = services }), { target(ALICE) }, 250)
			setlevel.Run(newCtx({ Services = services }), { target(BOB) }, -4)
			t.expect(data:Peek(ALICE).Level).toBe(ProgressionConfig.Level.Max)
			t.expect(data:Peek(BOB).Level).toBe(ProgressionConfig.Level.Start)
		end)

		t.it("refuses a profile that isn't loaded", function()
			local data, inventory, services = setup()
			local result = setlevel.Run(newCtx({ Services = services }), { target(BOB) }, 5)
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toContain("isn't loaded")
			t.expect(#inventory.Syncs).toBe(0)
			t.expect(data.Updates).toBe(0)
		end)
	end)

	t.describe("stats", function()
		local stats = command("stats")

		t.it("lists coins, level, XP, K/D, matches and items without writing", function()
			local data, _, services = setup()
			local profile = ProfileSchema.new(NOW)
			profile.Currency = 12345
			profile.Level = 12
			profile.Xp = 340
			profile.TotalXp = 98765
			profile.Stats.Kills = 10
			profile.Stats.Deaths = 4
			profile.Stats.Matches = 7
			profile.Stats.Wins = 3
			data:Load(ALICE, profile)
			local result = stats.Run(newCtx({ Services = services }), target(ALICE))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toBe("Stats for Alice")
			local text = table.concat(result.Lines, "\n")
			t.expect(text).toContain("Coins: 12,345")
			t.expect(text).toContain("Level 12, 340 / ")
			t.expect(text).toContain("Lifetime XP: 98,765")
			t.expect(text).toContain("Kills 10, deaths 4, K/D 2.50")
			t.expect(text).toContain("Matches 7, wins 3")
			local copies = 0
			for _ in profile.Inventory.Items do
				copies += 1
			end
			t.expect(text).toContain(string.format("Items: %d (0 skins)", copies))
			t.expect(text).toContain("worth 1,234")
			t.expect(#result.Lines <= LIMITS.ResultLines).toBe(true)
			t.expect(data.Updates).toBe(0)
			t.expect(#data.SaveRequests).toBe(0)
		end)

		t.it("refuses a profile that isn't loaded", function()
			local _, _, services = setup()
			local result = stats.Run(newCtx({ Services = services }), target(BOB))
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("Bob's profile isn't loaded yet")
		end)
	end)

	t.describe("resetdata", function()
		local resetdata = command("resetdata")

		-- A played profile: progress, a bought weapon, a premium skin, receipts, gift state, favourites.
		local function playedProfile(): (any, string, string?)
			local profile = ProfileSchema.new(NOW - 1000)
			profile.Level = 30
			profile.Xp = 100
			profile.TotalXp = Rewards.totalXpToReach(30) + 100
			profile.Currency = 5000
			profile.Stats = { Matches = 9, Wins = 4, Kills = 20, Deaths = 11, TurfInked = 3000 }
			profile.Logins = 12
			profile.RecentMatchIds = { "m1", "m2" }
			profile.Receipts = { "r1", "gift:p2" }
			profile.GiftTokens = { { BundleId = "TestBundle", PurchaseId = "p9", At = NOW - 50 } }
			profile.PendingGift = { BundleId = "TestBundle", RecipientUserId = 2002, Expires = NOW + 600 }
			profile.WeaponKills = { InkAK = 5 }
			local items = profile.Inventory
			local bought = "i" .. tostring(items.NextId)
			items.Items[bought] = { ItemId = shopWeapon(), Serial = 4, AcquiredAt = NOW - 900 }
			items.NextId += 1
			local skin = premiumSkin()
			local premiumId: string? = nil
			if skin ~= nil then
				premiumId = "i" .. tostring(items.NextId)
				items.Items[premiumId :: string] = { ItemId = skin.ItemId, SkinId = skin.Id, Serial = 1, AcquiredAt = NOW - 800 }
				items.NextId += 1
			end
			profile.Favorites = { bought, premiumId }
			profile.Loadouts[1].Primary = shopWeapon()
			profile.SelectedLoadout = 2
			local ok, why = ProfileSchema.validate(profile)
			assert(ok, "playedProfile is invalid: " .. tostring(why))
			return profile, bought, premiumId
		end

		t.it("resets progress, keeps Robux purchases, premium copies and starter copies", function()
			local data, inventory, services = setup()
			local before, bought, premiumId = playedProfile()
			data:Load(ALICE, before)
			local result = resetdata.Run(newCtx({ Services = services }), target(ALICE))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("Reset Alice's data and saved it")
			local after = data:Peek(ALICE)
			local fresh = ProfileSchema.new(NOW)
			t.expect(after.Level).toBe(1)
			t.expect(after.Xp).toBe(0)
			t.expect(after.TotalXp).toBe(0)
			t.expect(after.Currency).toBe(5000) -- (audit 2026-11-12, server_meta#2) kept: coin packs are Robux products
			t.expect(#data.Backups).toBe(1) -- (audit 2026-11-12) the old profile was backed up first
			t.expect(data.Backups[1].Profile.Level).toBe(30)
			t.expect(after.Stats).toEqual(fresh.Stats)
			t.expect(after.Medals).toEqual({})
			t.expect(after.RecentMatches).toEqual({})
			t.expect(after.WeaponKills).toEqual({})
			t.expect(after.Loadouts).toEqual(fresh.Loadouts)
			t.expect(after.SelectedLoadout).toBe(1)
			t.expect(after.OwnedCosmetics).toEqual(fresh.OwnedCosmetics)
			-- kept
			t.expect(after.Receipts).toEqual(before.Receipts)
			t.expect(after.GiftTokens).toEqual(before.GiftTokens)
			t.expect(after.PendingGift).toEqual(before.PendingGift)
			t.expect(after.RecentMatchIds).toEqual(before.RecentMatchIds)
			t.expect(after.Settings).toEqual(before.Settings)
			t.expect(after.CreatedAt).toBe(before.CreatedAt)
			t.expect(after.Logins).toBe(12)
			-- inventory: the bought weapon goes, the premium skin and the starter copies stay as they were
			t.expect(after.Inventory.Items[bought]).toBeNil()
			t.expect(after.Inventory.NextId).toBe(before.Inventory.NextId)
			if premiumId ~= nil then
				t.expect(after.Inventory.Items[premiumId]).toEqual(before.Inventory.Items[premiumId])
				t.expect(after.Favorites).toEqual({ premiumId })
				t.expect(result.Text).toContain("kept 1 paid item")
			else
				t.expect(after.Favorites).toEqual({})
			end
			for _, itemId in ItemCatalog.StarterItems do
				t.expect(ownsCopy(after, itemId, nil)).toBe(true)
			end
			local count = 0
			for _ in after.Inventory.Items do
				count += 1
			end
			t.expect(count).toBe(#ItemCatalog.StarterItems + (if premiumId ~= nil then 1 else 0))
			t.expect((ProfileSchema.validate(after))).toBe(true)
			t.expect(inventory.Syncs).toEqual({ ALICE })
			t.expect(data.Saves).toEqual({ ALICE })
			t.expect(#data.SaveRequests).toBe(0)
		end)

		t.it("keeps one base copy of a premium skin's weapon, with its serial", function()
			local skin = premiumSkin()
			if skin == nil then
				t.fail("ItemCatalog has no premium skin")
			end
			local data, _, services = setup()
			local profile = ProfileSchema.new(NOW)
			-- drop the starter copy of the skin's weapon, then own it again as a later copy
			for id, copy in profile.Inventory.Items do
				if copy.ItemId == skin.ItemId then
					profile.Inventory.Items[id] = nil
				end
			end
			local base = "i" .. tostring(profile.Inventory.NextId)
			profile.Inventory.Items[base] = { ItemId = skin.ItemId, Serial = 2, AcquiredAt = NOW }
			profile.Inventory.Items["i" .. tostring(profile.Inventory.NextId + 1)] =
				{ ItemId = skin.ItemId, SkinId = skin.Id, Serial = 3, AcquiredAt = NOW }
			profile.Inventory.NextId += 2
			data:Load(ALICE, profile)
			t.expect(resetdata.Run(newCtx({ Services = services }), target(ALICE)).Ok).toBe(true)
			t.expect(data:Peek(ALICE).Inventory.Items[base]).toEqual(profile.Inventory.Items[base])
		end)

		t.it("falls back to RequestSave when the save fails, and says so", function()
			local data, _, services = setup()
			data:Load(ALICE, (playedProfile()))
			data.SaveOk = false
			local result = resetdata.Run(newCtx({ Services = services, IsStudio = true }), target(ALICE))
			t.expect(result.Ok).toBe(true)
			t.expect(result.Text).toContain("next autosave")
			t.expect(result.Text).toContain("(Studio profile store)")
			t.expect(data.SaveRequests).toEqual({ ALICE })
		end)

		t.it("refuses a profile that isn't loaded", function()
			local data, inventory, services = setup()
			local result = resetdata.Run(newCtx({ Services = services }), target(BOB))
			t.expect(result.Ok).toBe(false)
			t.expect(result.Text).toBe("Bob's profile isn't loaded yet")
			t.expect(#inventory.Syncs).toBe(0)
			t.expect(#data.Saves).toBe(0)
		end)
	end)

	t.describe("pipeline", function()
		local okAdmin, AdminService = pcall(require, AdminFolder :: any)
		if not okAdmin or type(AdminService) ~= "table" or type((AdminService :: any).new) ~= "function" then
			t.skip("runs through an isolated AdminService.new runtime (needs AdminService.new)", noop)
			return
		end

		-- An isolated runtime: fake admins, services and EVERY effect replaced (nothing real is reached).
		local function runtime(isStudio: boolean?): (any, any, any, { any })
			local data, inventory = setup()
			local replies: { any } = {}
			local warnings: { string } = {}
			local players = { CALLER, ALICE, BOB }
			local admin = (AdminService :: any).new({
				Admins = { CALLER.UserId },
				Commands = { command("give"), command("setlevel"), command("stats"), command("resetdata") },
				Services = {
					DataService = data,
					InventoryService = inventory,
					CharacterService = {
						GetCombatantByPlayer = function()
							return nil
						end,
					},
				},
				Actions = false,
				Logger = { Info = noop, Warn = noop },
				Warn = function(message: string)
					table.insert(warnings, message)
				end,
				Effects = {
					IsStudio = function(): boolean
						return isStudio == true
					end,
					Now = function(): number
						return NOW
					end,
					Kick = function()
						error("Kick must not be reached")
					end,
					Ban = function(): (boolean, string?)
						error("Ban must not be reached")
					end,
					Unban = function(): (boolean, string?)
						error("Unban must not be reached")
					end,
					FilterBroadcast = function(text: string): (boolean, string)
						return true, text
					end,
					FilterForUser = function(text: string): (boolean, string)
						return true, text
					end,
					GetUserIdFromName = function(): number?
						return nil
					end,
					Fire = function(player: any, payload: any)
						table.insert(replies, { Player = player, Payload = payload })
					end,
					FireAll = function(payload: any)
						table.insert(replies, { Player = "all", Payload = payload })
					end,
					GetEnv = function(caller: any): any
						return {
							Caller = caller,
							Players = players,
							Teams = {},
							Bots = {},
							IsDeployed = function(): boolean
								return false
							end,
							TeamOf = function(): number?
								return nil
							end,
							ItemCatalog = ItemCatalog,
							MapInfo = {},
							ModeCatalog = {},
						}
					end,
				},
			})
			return admin, data, inventory, { Replies = replies, Warnings = warnings } :: any
		end

		t.it("gives coins from the wire args", function()
			local admin, data, _, log = runtime()
			data:Load(ALICE)
			local result = admin:Dispatch(CALLER, "give", { "u:2001", "coins", 500 })
			t.expect(result.Ok).toBe(true)
			t.expect(data:Peek(ALICE).Currency).toBe(500)
			t.expect(#log.Replies).toBe(1)
			t.expect(log.Replies[1].Payload.Kind).toBe("AdminResult")
			t.expect(#log.Warnings).toBe(0)
		end)

		t.it("gives a skin from its skin id, and refuses a special in the Item type", function()
			local skin = premiumSkin()
			local admin, data, inventory, log = runtime()
			data:Load(ALICE)
			if skin ~= nil then
				local result = admin:Dispatch(CALLER, "give", { "u:2001", skin.Id })
				t.expect(result.Ok).toBe(true)
				t.expect(inventory.Grants[1].ItemId).toBe(skin.ItemId)
				t.expect(inventory.Grants[1].SkinId).toBe(skin.Id)
			end
			local refused = admin:Dispatch(CALLER, "give", { "u:2001", special() })
			t.expect(refused.Ok).toBe(false)
			t.expect(#inventory.Grants).toBe(if skin ~= nil then 1 else 0)
			t.expect(#log.Warnings).toBe(0)
		end)

		t.it("refuses a missing amount, bots and a non-admin caller", function()
			local admin, data = runtime()
			data:Load(ALICE)
			t.expect(admin:Dispatch(CALLER, "give", { "u:2001", "coins" }).Ok).toBe(false)
			t.expect(admin:Dispatch(CALLER, "give", { "bots", "coins", 5 }).Ok).toBe(false)
			t.expect(admin:Dispatch(ALICE, "give", { "me", "coins", 5 }).Ok).toBe(false)
			t.expect(data.Updates).toBe(0)
		end)

		t.it("runs resetdata only with the confirmation", function()
			local admin, data = runtime()
			data:Load(ALICE)
			t.expect(admin:Dispatch(CALLER, "resetdata", { "u:2001" }).Ok).toBe(false)
			t.expect(data.Updates).toBe(0)
			t.expect(admin:Dispatch(CALLER, "resetdata", { "u:2001", true }).Ok).toBe(true)
			t.expect(data.Updates).toBe(1)
			t.expect(data.Saves).toEqual({ ALICE })
		end)

		t.it("answers stats and setlevel in Studio with the store named", function()
			local admin, data = runtime(true)
			data:Load(ALICE)
			local set = admin:Dispatch(CALLER, "setlevel", { "u:2001", 7 })
			t.expect(set.Ok).toBe(true)
			t.expect(set.Text).toContain("Studio profile store")
			local shown = admin:Dispatch(CALLER, "stats", { "u:2001" })
			t.expect(shown.Ok).toBe(true)
			t.expect(table.concat(shown.Lines or {}, "\n")).toContain("Level 7")
		end)
	end)
end
