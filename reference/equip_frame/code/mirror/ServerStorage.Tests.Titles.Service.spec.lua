--!strict
--[[
	Titles/Service (titles build, helper A, 2026-10-12; reference/titles/build/CONTRACT.md §2; PLAN.md §4.1):
	TitleService/TitleCore over Data.Support's ProfileManager (MockDataStore, fake clock) and the real
	InventoryService/Inventory (titles are granted through Inventory:GrantItem), with fake players that record their
	attributes and a detached records folder. Nothing here reaches the real DataService, the Studio profile store or
	ReplicatedStorage.Combatants.
	  * Load: the developer rules (D5): a developer owns Developer and wears it while nothing else is worn (and can
	    switch); anyone else loses it; no write when nothing changes; read-only profiles publish what the rules allow.
	  * Equip / Grant / GiveAndEquip: ownership, unknown ids, Developer only for developers, "" takes it off, saves.
	  * Publishing: the Player attribute and every record of that player (existing and new), never bots or others;
	    Changed only on a change.
	  * SetBotTitle: a bot record only, cleared with nil / "", refuses players, missing records, unknown ids, Developer.
	  * The TitleService unit: Loader fields, Developers, Changed and the CONTRACT §2 API.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Services = ServerScriptService.Server.Services
local TitleCore = require(Services.TitleService.TitleCore)
local Support = require(script.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local PLAYER_TITLE = Keys.PlayerAttributes.TitleId
local RECORD = Keys.CombatantAttributes
local DEV_ID = 2353469988 -- on TitleService.Developers
local ALICE_ID = 3001
local BOB_ID = 3002
local STARTER_COSMETICS = { "TentacleHair", "RoundEyes", "InkTee" }

type World = {
	Env: Support.InventoryEnv,
	Core: TitleCore.Core,
	Records: Folder,
	Changes: { { Player: any, Id: string } },
	Grants: { { Player: any, Id: string, Source: string } },
	Saves: { any },
}

-- A fake player that keeps its attributes (Data.Support's fake player + SetAttribute / GetAttribute).
local function fakePlayer(userId: number, name: string?): any
	local player = Support.fakePlayer(userId, name)
	player.Attrs = {}
	function player.SetAttribute(self: any, key: string, value: any)
		self.Attrs[key] = value
	end
	function player.GetAttribute(self: any, key: string): any
		return self.Attrs[key]
	end
	return player
end

local function world(data: any?): World
	local env = Support.inventory()
	local records = Instance.new("Folder")
	records.Name = "Combatants"
	local w = {
		Env = env,
		Records = records,
		Changes = {},
		Grants = {},
		Saves = {},
	} :: any
	w.Core = TitleCore.new({
		Data = data or Support.dataAdapter(env.Server.Manager, nil, w.Saves),
		Grant = function(player: any, id: string, source: string): (boolean, string?)
			table.insert(w.Grants, { Player = player, Id = id, Source = source })
			return env.Inventory:GrantItem(player, id, source)
		end,
		IsDeveloper = function(userId: number): boolean
			return userId == DEV_ID
		end,
		Records = function(): Instance?
			return records
		end,
		OnChanged = function(player: any, id: string)
			table.insert(w.Changes, { Player = player, Id = id })
		end,
	})
	return w :: World
end

-- Loads a fake player's profile (with `fields` set through the manager) and returns the player.
local function join(w: World, userId: number, fields: { [string]: any }?): any
	local player = fakePlayer(userId)
	local profile, reason = w.Env.Server.Manager:LoadAsync(player)
	assert(profile ~= nil, "load failed: " .. tostring(reason))
	if fields ~= nil then
		Support.set(w.Env.Server, player, fields)
	end
	return player
end

local function stored(w: World, player: any): any
	return w.Env.Server.Manager:GetData(player)
end

local function revision(w: World, player: any): number
	return (w.Env.Server.Manager:Get(player) :: any).Revision
end

local function cosmetics(extra: { string }): { string }
	local list = table.clone(STARTER_COSMETICS)
	for _, id in extra do
		table.insert(list, id)
	end
	return list
end

local function addRecord(w: World, id: number, kind: string, userId: number?): Folder
	local record = Instance.new("Folder")
	record.Name = tostring(id)
	record:SetAttribute(RECORD.Id, id)
	record:SetAttribute(RECORD.Kind, kind)
	if userId ~= nil then
		record:SetAttribute(RECORD.UserId, userId)
	end
	record.Parent = w.Records
	return record
end

local function changeIds(w: World): { string }
	local ids: { string } = {}
	for _, change in w.Changes do
		table.insert(ids, change.Id)
	end
	return ids
end

return function(t: TestKit.Context)
	t.describe("load (developer rules, D5)", function()
		t.it("a developer with nothing worn gets Developer granted and worn, saved, published", function()
			local w = world()
			local dev = join(w, DEV_ID)
			t.expect(w.Core:Load(dev)).toBe("Developer")
			local data = stored(w, dev)
			t.expect(table.find(data.OwnedCosmetics, "Developer")).never.toBeNil()
			t.expect(data.EquippedTitle).toBe("Developer")
			t.expect(#w.Saves).toBe(1)
			t.expect(dev:GetAttribute(PLAYER_TITLE)).toBe("Developer")
			t.expect(changeIds(w)).toEqual({ "Developer" })
			t.expect(w.Core:Get(dev)).toBe("Developer")
			t.expect(w.Core:IsDeveloper(dev)).toBe(true)
		end)

		t.it("a developer can switch: another title stays worn on the next load; none brings Developer back", function()
			local w = world()
			local dev = join(w, DEV_ID)
			w.Core:Load(dev)
			t.expect(w.Core:GiveAndEquip(dev, "GoldVolt", "test")).toBe(true)
			local before = revision(w, dev)
			t.expect(w.Core:Load(dev)).toBe("GoldVolt") -- the next session keeps the choice, no write
			t.expect(revision(w, dev)).toBe(before)
			t.expect(w.Core:Equip(dev, "")).toBe(true)
			t.expect(stored(w, dev).EquippedTitle).toBe("")
			t.expect(dev:GetAttribute(PLAYER_TITLE)).toBeNil()
			t.expect(w.Core:Load(dev)).toBe("Developer") -- nothing worn on load: the default again
			t.expect(table.find(stored(w, dev).OwnedCosmetics, "GoldVolt")).never.toBeNil()
		end)

		t.it("anyone else loses the Developer title (owned and worn); other titles stay", function()
			local w = world()
			local alice = join(w, ALICE_ID, {
				OwnedCosmetics = cosmetics({ "Developer", "GoldVolt" }),
				EquippedTitle = "Developer",
			})
			t.expect(w.Core:Load(alice)).toBe("")
			local data = stored(w, alice)
			t.expect(table.find(data.OwnedCosmetics, "Developer")).toBeNil()
			t.expect(table.find(data.OwnedCosmetics, "GoldVolt")).never.toBeNil()
			t.expect(data.EquippedTitle).toBe("")
			t.expect(alice:GetAttribute(PLAYER_TITLE)).toBeNil()
			t.expect(#w.Changes).toBe(0)
			local bob = join(w, BOB_ID, { OwnedCosmetics = cosmetics({ "Developer", "GoldVolt" }), EquippedTitle = "GoldVolt" })
			t.expect(w.Core:Load(bob)).toBe("GoldVolt")
			t.expect(table.find(stored(w, bob).OwnedCosmetics, "Developer")).toBeNil()
			t.expect(bob:GetAttribute(PLAYER_TITLE)).toBe("GoldVolt")
		end)

		t.it("writes nothing for a player without titles and publishes nothing for a profile that isn't loaded", function()
			local w = world()
			local alice = join(w, ALICE_ID)
			local before = revision(w, alice)
			t.expect(w.Core:Load(alice)).toBe("")
			t.expect(revision(w, alice)).toBe(before)
			t.expect(#w.Saves).toBe(0)
			t.expect(w.Core:IsPublished(alice)).toBe(true)
			local ghost = fakePlayer(4040)
			t.expect(w.Core:Load(ghost)).toBe("")
			t.expect(w.Core:IsPublished(ghost)).toBe(false)
			t.expect(w.Core:Get(ghost)).toBe("")
			t.expect(#w.Changes).toBe(0)
		end)

		t.it("a profile that can't be written (read-only) is published as the rules allow", function()
			local profiles: { [any]: any } = {}
			local w = world({
				GetData = function(player: any): any
					return profiles[player]
				end,
				Update = function(): (boolean, string?)
					return false, "ReadOnly"
				end,
				RequestSave = function() end,
			})
			local dev = fakePlayer(DEV_ID)
			profiles[dev] = { OwnedCosmetics = {}, EquippedTitle = "" }
			t.expect(w.Core:Load(dev)).toBe("Developer")
			local alice = fakePlayer(ALICE_ID)
			profiles[alice] = { OwnedCosmetics = { "Developer" }, EquippedTitle = "Developer" }
			t.expect(w.Core:Load(alice)).toBe("")
			t.expect(alice:GetAttribute(PLAYER_TITLE)).toBeNil()
		end)
	end)

	t.describe("equip and grant", function()
		t.it("grants through the Grant dependency (InventoryService:GrantItem) once, with its source, and saves", function()
			local w = world()
			local alice = join(w, ALICE_ID)
			t.expect(w.Core:Owns(alice, "FrostGlint")).toBe(false)
			t.expect(w.Core:Grant(alice, "FrostGlint", "admin:1001")).toBe(true)
			t.expect(w.Core:Owns(alice, "FrostGlint")).toBe(true)
			t.expect(table.find(stored(w, alice).OwnedCosmetics, "FrostGlint")).never.toBeNil()
			t.expect(#w.Grants).toBe(1)
			t.expect(w.Grants[1].Source).toBe("admin:1001")
			t.expect(#w.Saves).toBe(1)
			t.expect(w.Core:Grant(alice, "FrostGlint", "admin:1001")).toBe(true) -- idempotent
			t.expect(#w.Grants).toBe(1)
			t.expect(stored(w, alice).EquippedTitle).toBe("") -- granting never equips
		end)

		t.it("refuses unknown titles, Developer for anyone else, and players that aren't loaded", function()
			local w = world()
			local alice = join(w, ALICE_ID)
			t.expect(select(2, w.Core:Grant(alice, "Nope", "test"))).toBe("UnknownTitle")
			t.expect(select(2, w.Core:Grant(alice, "TentacleHair", "test"))).toBe("UnknownTitle") -- not a title
			t.expect(select(2, w.Core:Grant(alice, "Developer", "test"))).toBe("DevelopersOnly")
			t.expect(select(2, w.Core:Grant(fakePlayer(4040), "GoldVolt", "test"))).toBe("NotLoaded")
			t.expect(select(2, w.Core:Equip(alice, "Nope"))).toBe("UnknownTitle")
			t.expect(select(2, w.Core:Equip(alice, 5 :: any))).toBe("UnknownTitle")
			t.expect(select(2, w.Core:Equip(alice, "GoldVolt"))).toBe("NotOwned")
			t.expect(select(2, w.Core:Equip(fakePlayer(4040), "GoldVolt"))).toBe("NotLoaded")
			-- a non-developer that somehow owns Developer still can't wear it
			Support.set(w.Env.Server, alice, { OwnedCosmetics = cosmetics({ "Developer" }) })
			t.expect(select(2, w.Core:Equip(alice, "Developer"))).toBe("DevelopersOnly")
			t.expect(#w.Grants).toBe(0)
			t.expect(stored(w, alice).EquippedTitle).toBe("")
		end)

		t.it("equips an owned title (saved, published, Changed once) and takes it off with \"\"", function()
			local w = world()
			local alice = join(w, ALICE_ID, { OwnedCosmetics = cosmetics({ "FrostGlint", "GoldVolt" }) })
			w.Core:Load(alice)
			t.expect(w.Core:Equip(alice, "FrostGlint")).toBe(true)
			t.expect(stored(w, alice).EquippedTitle).toBe("FrostGlint")
			t.expect(alice:GetAttribute(PLAYER_TITLE)).toBe("FrostGlint")
			t.expect(w.Core:Equip(alice, "FrostGlint")).toBe(true) -- the same again: no write, no Changed
			t.expect(#w.Saves).toBe(1)
			t.expect(w.Core:Equip(alice, "GoldVolt")).toBe(true)
			t.expect(w.Core:Equip(alice, "")).toBe(true)
			t.expect(stored(w, alice).EquippedTitle).toBe("")
			t.expect(alice:GetAttribute(PLAYER_TITLE)).toBeNil()
			t.expect(changeIds(w)).toEqual({ "FrostGlint", "GoldVolt", "" })
			t.expect(#stored(w, alice).OwnedCosmetics).toBe(5) -- taking it off keeps it
			t.expect(w.Core:Get(alice)).toBe("")
		end)

		t.it("GiveAndEquip grants when missing (granted = true), then wears; \"\" takes it off", function()
			local w = world()
			local alice = join(w, ALICE_ID)
			w.Core:Load(alice)
			local ok, why, granted = w.Core:GiveAndEquip(alice, "Inferno", "admin:1001")
			t.expect(ok).toBe(true)
			t.expect(why).toBeNil()
			t.expect(granted).toBe(true)
			t.expect(stored(w, alice).EquippedTitle).toBe("Inferno")
			local again = table.pack(w.Core:GiveAndEquip(alice, "Inferno", "admin:1001"))
			t.expect(again[1]).toBe(true)
			t.expect(again[3]).toBe(false)
			t.expect(#w.Grants).toBe(1)
			local off = table.pack(w.Core:GiveAndEquip(alice, "", "admin:1001"))
			t.expect(off[1]).toBe(true)
			t.expect(off[3]).toBe(false)
			t.expect(stored(w, alice).EquippedTitle).toBe("")
			t.expect(table.find(stored(w, alice).OwnedCosmetics, "Inferno")).never.toBeNil()
			local refused = table.pack(w.Core:GiveAndEquip(alice, "Developer", "admin:1001"))
			t.expect(refused[1]).toBe(false)
			t.expect(refused[2]).toBe("DevelopersOnly")
			local dev = join(w, DEV_ID)
			w.Core:Load(dev)
			w.Core:Equip(dev, "")
			t.expect(w.Core:GiveAndEquip(dev, "Developer", "admin:1001")).toBe(true)
			t.expect(stored(w, dev).EquippedTitle).toBe("Developer")
		end)
	end)

	t.describe("records and attributes", function()
		t.it("copies a player's title to each of their records, old and new, never to bots or other players", function()
			local w = world()
			local mine = addRecord(w, 1, "Player", ALICE_ID)
			local bot = addRecord(w, 2, "Bot")
			local other = addRecord(w, 3, "Player", BOB_ID)
			local alice = join(w, ALICE_ID, { OwnedCosmetics = cosmetics({ "GoldVolt" }), EquippedTitle = "GoldVolt" })
			t.expect(w.Core:Load(alice)).toBe("GoldVolt")
			t.expect(mine:GetAttribute(RECORD.TitleId)).toBe("GoldVolt")
			t.expect(bot:GetAttribute(RECORD.TitleId)).toBeNil()
			t.expect(other:GetAttribute(RECORD.TitleId)).toBeNil()
			local later = addRecord(w, 4, "Player", ALICE_ID) -- a record that appears later (next round)
			w.Core:OnRecord(later)
			t.expect(later:GetAttribute(RECORD.TitleId)).toBe("GoldVolt")
			w.Core:OnRecord(bot)
			t.expect(bot:GetAttribute(RECORD.TitleId)).toBeNil()
			t.expect(w.Core:Equip(alice, "")).toBe(true)
			t.expect(mine:GetAttribute(RECORD.TitleId)).toBeNil()
			t.expect(later:GetAttribute(RECORD.TitleId)).toBeNil()
			t.expect(w.Core:Equip(alice, "GoldVolt")).toBe(true)
			t.expect(later:GetAttribute(RECORD.TitleId)).toBe("GoldVolt")
			w.Core:Forget(alice) -- left: new records of that user are left alone
			local after = addRecord(w, 5, "Player", ALICE_ID)
			w.Core:OnRecord(after)
			t.expect(after:GetAttribute(RECORD.TitleId)).toBeNil()
			t.expect(w.Core:IsPublished(alice)).toBe(false)
			w.Records:Destroy()
		end)

		t.it("SetBotTitle sets and clears a bot's record; refuses players' records, missing records, unknown ids, Developer", function()
			local w = world()
			local bot = addRecord(w, 7, "Bot")
			local player = addRecord(w, 8, "Player", ALICE_ID)
			t.expect(w.Core:SetBotTitle(7, "GoldVolt")).toBe(true)
			t.expect(bot:GetAttribute(RECORD.TitleId)).toBe("GoldVolt")
			t.expect(w.Core:SetBotTitle(7, nil)).toBe(true)
			t.expect(bot:GetAttribute(RECORD.TitleId)).toBeNil()
			t.expect(w.Core:SetBotTitle(7, "ShadowAura")).toBe(true)
			t.expect(w.Core:SetBotTitle(7, "")).toBe(true)
			t.expect(bot:GetAttribute(RECORD.TitleId)).toBeNil()
			t.expect(select(2, w.Core:SetBotTitle(8, "GoldVolt"))).toBe("NotABot")
			t.expect(player:GetAttribute(RECORD.TitleId)).toBeNil()
			t.expect(select(2, w.Core:SetBotTitle(99, "GoldVolt"))).toBe("NoRecord")
			t.expect(select(2, w.Core:SetBotTitle("7" :: any, "GoldVolt"))).toBe("NoRecord")
			t.expect(select(2, w.Core:SetBotTitle(7, "Nope"))).toBe("UnknownTitle")
			t.expect(select(2, w.Core:SetBotTitle(7, "Developer"))).toBe("DevelopersOnly")
			t.expect(bot:GetAttribute(RECORD.TitleId)).toBeNil()
			t.expect(#w.Changes).toBe(0) -- bots are not players
			w.Records:Destroy()
		end)
	end)

	t.describe("TitleService unit", function()
		t.it("is a Loader unit with the CONTRACT §2 API, the default developers and a Changed signal", function()
			local TitleService = (require :: any)(Services.TitleService)
			t.expect(TitleService.Name).toBe("TitleService")
			t.expect(table.find(TitleService.Dependencies, "DataService")).never.toBeNil()
			t.expect(table.find(TitleService.Dependencies, "InventoryService")).never.toBeNil()
			t.expect(table.find(TitleService.Developers, 2353469988)).never.toBeNil()
			t.expect(table.find(TitleService.Developers, 68666864)).never.toBeNil()
			t.expect(type(TitleService.Changed.Connect)).toBe("function")
			t.expect(type(TitleService.Changed.Fire)).toBe("function")
			for _, method in { "Init", "Start", "Stop", "GetTitle", "Equip", "Grant", "GiveAndEquip", "SetBotTitle", "IsDeveloper", "Owns", "Refresh" } do
				t.expect(type(TitleService[method])).toBe("function")
			end
			t.expect(TitleService:IsDeveloper(fakePlayer(68666864))).toBe(true)
			t.expect(TitleService:IsDeveloper(fakePlayer(ALICE_ID))).toBe(false)
			-- a player the service doesn't know (no profile): nothing worn, nothing changes
			local stranger = fakePlayer(-99)
			t.expect(TitleService:GetTitle(stranger)).toBe("")
			t.expect((TitleService:Equip(stranger, "GoldVolt"))).toBe(false)
			t.expect(stranger:GetAttribute(PLAYER_TITLE)).toBeNil()
		end)
	end)
end
