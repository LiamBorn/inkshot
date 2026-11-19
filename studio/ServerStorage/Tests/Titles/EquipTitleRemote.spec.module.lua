--!strict
--[[
	Titles/EquipTitleRemote (2026-11-11, FinalInventory pages build, inv2-data; reference/final_inventory_v2/build/
	CONTRACT.md §4.6): the Inventory's EQUIP on a title, RequestEquipTitle { TitleId }.
	  * the Remotes entry (TitleService, reliable, rate limited) and its RequestSchemas validator ("" or a title-length
	    string; a closed table);
	  * TitleCore:EquipRequest over Data.Support's ProfileManager (MockDataStore) with fake players, as Titles/Service:
	    owned -> ok (saved, published), not owned -> NotOwned, Developer for a normal player -> DevelopersOnly, "" -> off,
	    malformed -> Malformed, unknown -> UnknownTitle; nothing is written on a refusal;
	  * TitleService:HandleEquipRequest answers on Notify EquipTitleResult with the line to show, re-syncs on a refusal;
	  * the server keeps "Title:<Id>" Seen keys of real titles (InventoryService/Passives), the Inventory's one-time shine.
	Nothing here reaches the real DataService, the Studio profile store or ReplicatedStorage.Combatants.
	Record: reference/final_inventory_v2/build/data/CHANGES.md.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes) :: any
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas) :: any
local TitleConfig = require(ReplicatedStorage.Shared.Config.TitleConfig) :: any
local Services = ServerScriptService.Server.Services
local TitleCore = require(Services.TitleService.TitleCore) :: any
local Passives = require(Services.InventoryService.Passives) :: any
local Support = require(script.Parent.Parent.Data.Support) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local PLAYER_TITLE = Keys.PlayerAttributes.TitleId
local DEV_ID = 2353469988 -- on TitleService.Developers
local ALICE_ID = 3101
local STARTER_COSMETICS = { "TentacleHair", "RoundEyes", "InkTee" }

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

local function world(): any
	local env = Support.inventory()
	local records = Instance.new("Folder")
	records.Name = "Combatants"
	local w: any = { Env = env, Records = records, Saves = {}, Changes = {} }
	w.Core = TitleCore.new({
		Data = Support.dataAdapter(env.Server.Manager, nil, w.Saves),
		Grant = function(player: any, id: string, source: string): (boolean, string?)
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
	return w
end

-- A fake player's loaded profile with `titles` owned (and `worn` worn).
local function join(w: any, userId: number, titles: { string }, worn: string?): any
	local player = fakePlayer(userId)
	local profile, reason = w.Env.Server.Manager:LoadAsync(player)
	assert(profile ~= nil, "load failed: " .. tostring(reason))
	local owned = table.clone(STARTER_COSMETICS)
	for _, id in titles do
		table.insert(owned, id)
	end
	Support.set(w.Env.Server, player, { OwnedCosmetics = owned, EquippedTitle = worn or "" })
	return player
end

local function stored(w: any, player: any): any
	return w.Env.Server.Manager:GetData(player)
end

return function(t: TestKit.Context)
	t.describe("RequestEquipTitle", function()
		t.it("is a reliable, rate-limited ClientToServer message owned by TitleService", function()
			local definition = Remotes.RequestEquipTitle
			t.expect(definition).never.toBeNil()
			t.expect(definition.Direction).toBe("ClientToServer")
			t.expect(definition.Reliability).toBe("Reliable")
			t.expect(definition.Owner).toBe("TitleService")
			t.expect(definition.Payload).toBe("EquipTitleRequest")
			t.expect(definition.RateLimit.Burst).toBe(4)
			t.expect(definition.RateLimit.PerSecond).toBe(1)
			t.expect(Services:FindFirstChild("TitleService")).never.toBeNil()
		end)

		t.it("validates the shape: a title-length id or \"\" in a closed table", function()
			local validate = RequestSchemas.Validators.RequestEquipTitle
			t.expect(validate).never.toBeNil()
			local longest = 0
			for _, entry in TitleConfig.List do
				longest = math.max(longest, #entry.Id)
				t.expect((validate({ TitleId = entry.Id }))).toBe(true)
			end
			t.expect((validate({ TitleId = "" }))).toBe(true) -- take it off
			t.expect((validate({ TitleId = "QaNoSuchTitle" }))).toBe(true) -- unknown ids reach TitleService (UnknownTitle)
			for _, bad in {
				{},
				{ TitleId = 5 },
				{ TitleId = true },
				{ TitleId = string.rep("A", longest + 1) },
				{ TitleId = "\255\254" },
				{ TitleId = "GoldVolt", Extra = 1 },
				{ TitleId = "GoldVolt", [1] = "array part" },
			} :: { any } do
				if validate(bad) == true then
					t.fail("RequestEquipTitle accepted an invalid payload")
				end
			end
		end)
	end)

	t.describe("TitleCore:EquipRequest", function()
		t.it("wears an owned title: saved, published, answered Ok", function()
			local w = world()
			local alice = join(w, ALICE_ID, { "GoldVolt", "FreshInk" })
			local ok, why, data = w.Core:EquipRequest(alice, { TitleId = "GoldVolt" })
			t.expect(ok).toBe(true)
			t.expect(why).toBeNil()
			t.expect(data).toEqual({ TitleId = "GoldVolt", Ok = true })
			t.expect(stored(w, alice).EquippedTitle).toBe("GoldVolt")
			t.expect(alice:GetAttribute(PLAYER_TITLE)).toBe("GoldVolt")
			t.expect(w.Changes[#w.Changes].Id).toBe("GoldVolt")
			-- another owned one replaces it
			t.expect((w.Core:EquipRequest(alice, { TitleId = "FreshInk" }))).toBe(true)
			t.expect(stored(w, alice).EquippedTitle).toBe("FreshInk")
			w.Records:Destroy()
		end)

		t.it("refuses a title the player doesn't own (NotOwned) and writes nothing", function()
			local w = world()
			local alice = join(w, ALICE_ID, { "FreshInk" }, "FreshInk")
			local ok, why, data = w.Core:EquipRequest(alice, { TitleId = "GoldVolt" })
			t.expect(ok).toBe(false)
			t.expect(why).toBe("NotOwned")
			t.expect(data).toEqual({ TitleId = "GoldVolt", Ok = false, Reason = "NotOwned" })
			t.expect(stored(w, alice).EquippedTitle).toBe("FreshInk")
			w.Records:Destroy()
		end)

		t.it("refuses Developer to a normal player (DevelopersOnly), allows it to a developer", function()
			local w = world()
			local alice = join(w, ALICE_ID, { "FreshInk", "Developer" })
			local ok, why = w.Core:EquipRequest(alice, { TitleId = "Developer" })
			t.expect(ok).toBe(false)
			t.expect(why).toBe("DevelopersOnly")
			t.expect(stored(w, alice).EquippedTitle).toBe("")
			local dev = join(w, DEV_ID, { "Developer", "GoldVolt" }, "GoldVolt")
			t.expect((w.Core:EquipRequest(dev, { TitleId = "Developer" }))).toBe(true)
			t.expect(stored(w, dev).EquippedTitle).toBe("Developer")
			w.Records:Destroy()
		end)

		t.it("takes the worn title off with \"\"", function()
			local w = world()
			local alice = join(w, ALICE_ID, { "GoldVolt" }, "GoldVolt")
			w.Core:Load(alice)
			t.expect(alice:GetAttribute(PLAYER_TITLE)).toBe("GoldVolt")
			local ok, why, data = w.Core:EquipRequest(alice, { TitleId = "" })
			t.expect(ok).toBe(true)
			t.expect(why).toBeNil()
			t.expect(data).toEqual({ TitleId = "", Ok = true })
			t.expect(stored(w, alice).EquippedTitle).toBe("")
			t.expect(alice:GetAttribute(PLAYER_TITLE)).toBeNil()
			w.Records:Destroy()
		end)

		t.it("refuses malformed payloads (Malformed) and unknown titles (UnknownTitle)", function()
			local w = world()
			local alice = join(w, ALICE_ID, { "GoldVolt" }, "GoldVolt")
			for _, payload in { {}, { TitleId = 7 }, "GoldVolt", nil } :: { any } do
				local ok, why, data = w.Core:EquipRequest(alice, payload)
				t.expect(ok).toBe(false)
				t.expect(why).toBe("Malformed")
				t.expect(data.Ok).toBe(false)
				t.expect(data.Reason).toBe("Malformed")
			end
			local ok, why = w.Core:EquipRequest(alice, { TitleId = "QaNoSuchTitle" })
			t.expect(ok).toBe(false)
			t.expect(why).toBe("UnknownTitle")
			t.expect(stored(w, alice).EquippedTitle).toBe("GoldVolt")
			w.Records:Destroy()
		end)

		t.it("refuses a player without a loaded profile (NotLoaded)", function()
			local w = world()
			local stranger = fakePlayer(-77)
			local ok, why = w.Core:EquipRequest(stranger, { TitleId = "GoldVolt" })
			t.expect(ok).toBe(false)
			t.expect(why).toBe("NotLoaded")
			w.Records:Destroy()
		end)

		t.it("words each refusal for the Notify's Text", function()
			t.expect(TitleCore.equipText(nil)).toBeNil()
			t.expect(TitleCore.equipText("NotOwned")).toBe("You don't own that title")
			t.expect(TitleCore.equipText("DevelopersOnly")).toBe("Only developers can wear that title")
			t.expect(TitleCore.equipText("UnknownTitle")).toBe("That title can't be worn")
			t.expect(TitleCore.equipText("NotLoaded")).toBe("Your profile isn't loaded yet")
			t.expect(TitleCore.equipText("Malformed")).toBe("That can't be equipped")
			t.expect(TitleCore.equipText("Locked")).toBe("Title not saved. Try again") -- a DataService:Update reason
		end)
	end)

	t.describe("TitleService's handler", function()
		t.it("answers on Notify EquipTitleResult (Text = the line) and re-syncs the view on a refusal", function()
			-- the rules over fakes (TitleService.handleEquip): the service's own core is never touched
			local TitleService = (require :: any)(Services.TitleService)
			t.expect(type(TitleService.HandleEquipRequest)).toBe("function")
			t.expect(TitleService.EquipNotify).toBe("EquipTitleResult")
			local w = world()
			local alice = join(w, ALICE_ID, { "GoldVolt" })
			local sent: { any } = {}
			local resyncs: { any } = {}
			local function notify(player: any, payload: any)
				table.insert(sent, { Player = player, Payload = payload })
			end
			local function resync(player: any)
				table.insert(resyncs, player)
			end
			local ok, why = TitleService.handleEquip(w.Core, alice, { TitleId = "GoldVolt" }, notify, resync)
			t.expect(ok).toBe(true)
			t.expect(why).toBeNil()
			t.expect(sent[1].Player).toBe(alice)
			t.expect(sent[1].Payload.Kind).toBe("EquipTitleResult")
			t.expect(sent[1].Payload.Text).toBeNil()
			t.expect(sent[1].Payload.Data).toEqual({ TitleId = "GoldVolt", Ok = true })
			t.expect(#resyncs).toBe(0)
			t.expect(stored(w, alice).EquippedTitle).toBe("GoldVolt")
			ok, why = TitleService.handleEquip(w.Core, alice, { TitleId = "FreshInk" }, notify, resync)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("NotOwned")
			t.expect(sent[2].Payload.Text).toBe("You don't own that title")
			t.expect(sent[2].Payload.Data).toEqual({ TitleId = "FreshInk", Ok = false, Reason = "NotOwned" })
			t.expect(#resyncs).toBe(1)
			t.expect(resyncs[1]).toBe(alice)
			-- no core (before Init): NotLoaded, still answered
			ok, why = TitleService.handleEquip(nil, alice, { TitleId = "GoldVolt" }, notify, resync)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("NotLoaded")
			t.expect(sent[3].Payload.Data).toEqual({ TitleId = "GoldVolt", Ok = false, Reason = "NotLoaded" })
			t.expect(sent[3].Payload.Text).toBe("Your profile isn't loaded yet")
			w.Records:Destroy()
		end)
	end)

	t.describe("Seen keys", function()
		t.it("keeps \"Title:<Id>\" of a real title (the Inventory's one-time shine), nothing else", function()
			t.expect(Passives.isSeenKey("Title:GoldVolt")).toBe(true)
			t.expect(Passives.isSeenKey("Title:Developer")).toBe(true)
			for _, key in { "Title:", "Title:Nope", "title:GoldVolt", "Title:GoldVolt ", "Titles:GoldVolt" } do
				if Passives.isSeenKey(key) then
					t.fail("accepted the seen key " .. key)
				end
			end
			local fresh = Passives.newSeen({ Seen = { "Title:FreshInk" } }, { "Title:FreshInk", "Title:GoldVolt", "Title:Nope", "Skin:InkAK_Koi" })
			t.expect(fresh).toEqual({ "Title:GoldVolt", "Skin:InkAK_Koi" })
		end)
	end)
end
