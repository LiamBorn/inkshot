--!strict
--[[
	Crates/CrateService (skin crates build, helper B, 2026-10-12; build/CONTRACT.md §0, §3, §4): CrateService/CrateCore
	on fakes (an in-memory profile store, a GrantCopiesAsync that runs `apply` and adds copies in one update like
	Inventory's, recording FireAll / Fire, a fake server clock and placement), plus the unit's wiring.
	  * Open checks in order: unknown crate, lobby only, count 1..MaxOpen, profile loaded / crate data, owned, busy
	    (one opening per player until StartAt + duration, and none while one is saving);
	  * the save: crates spent, CrateLog rows (trimmed to LogSize), duplicates (owned or rolled twice) refunded
	    CrateConfig.refundOf and not granted again, a missing base weapon granted first, Currency clamped; a failed or
	    declined save spends nothing, broadcasts nothing and keeps the rig;
	  * the broadcast: ONE Notify CrateShow, payload exactly CONTRACT §3 (Items in CrateMath.dropOrder, Pos = the slot's
	    floor point, Best, Refund), CrateFeed for Legendary+ only, the Pedestal fallback (no Origin, no Pos);
	  * late join: replays to players entering the lobby, once per lobby stay, never after the show, Pedestal shows
	    only to their opener;
	  * Rig (own rolls, consumed, kept on a failed save), Give / Count (MaxOwned clamp), FakeShow (no data change);
	  * with the real Inventory over a mock ProfileManager once ProfileSchema has the v8 crate fields (skipped before);
	  * (Koi Crate, helper KA, 2026-10-12; build/KOI_CONTRACT.md) a KoiCrate opening: Koi skins, Place gets the crate
	    id (Koi layout), the busy lock and the late-join session last CrateMath.duration(count, best, "KoiCrate"),
	    a duplicate refunds 2500; the payload keys are unchanged.
	Nothing here touches the real DataService, InventoryService, a remote or the Studio profile store.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local ItemCatalog = require(ReplicatedStorage.Shared.Config.ItemCatalog) :: any
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local CrateFolder = Services.CrateService
local CrateCore = require(CrateFolder.CrateCore)
local CrateRoll = require(CrateFolder.CrateRoll)
local CratePlacement = require(CrateFolder.CratePlacement)

local M = CrateCore.Messages
local ORIGIN = Vector3.new(0, 260, 2600)
local YAW = 0.5
local CURRENCY_MAX = ProgressionConfig.CurrencyMax

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, child in value do
		out[key] = deepCopy(child)
	end
	return out
end

local function keysOf(t: { [string]: any }): { string }
	local list: { string } = {}
	for key in t do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

local function fakePlayer(userId: number, name: string): any
	return { UserId = userId, Name = name, DisplayName = name .. "_D", Deployed = false }
end

local function profile(fields: { [string]: any }?): any
	local data: { [string]: any } = {
		Currency = 100,
		Crates = { StreetPaint = 5, NeonArcade = 0, CosmicVault = 0 },
		CrateLog = {},
		Inventory = { NextId = 3, Items = { i1 = { ItemId = "InkAK", Serial = 1 }, i2 = { ItemId = "InkSniper", Serial = 1 } } },
	}
	for key, value in (fields or {}) :: { [string]: any } do
		data[key] = value
	end
	return data
end

local function addCopy(data: any, itemId: string, skinId: string?)
	local inventory = data.Inventory
	local id = "i" .. tostring(inventory.NextId)
	inventory.NextId += 1
	inventory.Items[id] = { ItemId = itemId, SkinId = skinId, Serial = 0 }
end

type World = {
	Now: number,
	Profiles: { [any]: any },
	All: { any },
	Sent: { { Player: any, Payload: any } },
	Saves: { any },
	GrantCalls: { { any } },
	FailSave: boolean,
	BeforeSave: ((player: any) -> ())?,
	DuringSave: (() -> ())?,
	Place: string,
	PlaceCalls: { { Count: number, CrateId: string? } },
	Rolls: { { Tier: string, SkinId: string, Rigged: boolean } }?,
	RollError: boolean,
	Players: { any },
	Ids: number,
	Core: CrateCore.CrateCore,
	A: any,
	B: any,
	C: any,
}

local function world(): World
	local w = {
		Now = 5000,
		Profiles = {},
		All = {},
		Sent = {},
		Saves = {},
		GrantCalls = {},
		FailSave = false,
		Place = "Plate",
		PlaceCalls = {},
		Players = {},
		Ids = 0,
		RollError = false,
	} :: any
	local data = {
		GetData = function(player: any): any
			return deepCopy(w.Profiles[player])
		end,
		Update = function(player: any, mutator: (any) -> ()): (boolean, string?)
			local stored = w.Profiles[player]
			if stored == nil then
				return false, "NotLoaded"
			end
			local copy = deepCopy(stored)
			local ok = pcall(mutator, copy)
			if not ok then
				return false, "MutatorError"
			end
			w.Profiles[player] = copy
			return true, nil
		end,
		RequestSave = function(player: any)
			table.insert(w.Saves, player)
		end,
	}
	w.Core = CrateCore.new({
		Data = data,
		Inventory = {
			Owns = function(player: any, id: string): boolean
				local stored = w.Profiles[player]
				local skin = CrateConfig.SkinById[id]
				return stored ~= nil and skin ~= nil and CrateCore.hasCopy(stored, skin.ItemId, id)
			end,
			GrantCopiesAsync = function(player: any, grants: { any }, apply: (any) -> boolean): (boolean, string?, any)
				table.insert(w.GrantCalls, deepCopy(grants))
				if w.BeforeSave ~= nil then
					w.BeforeSave(player)
				end
				if w.FailSave then
					return false, "UpdateFailed", nil
				end
				local result = { Applied = false, Keys = {} }
				local ok = data.Update(player, function(p: any)
					result.Applied = false
					table.clear(result.Keys)
					if w.DuringSave ~= nil then
						w.DuringSave()
					end
					if apply(p) == false then
						return
					end
					for _, grant in grants do
						if not CrateCore.hasCopy(p, grant.ItemId, grant.SkinId) then
							addCopy(p, grant.ItemId, grant.SkinId)
							table.insert(result.Keys, grant.SkinId or grant.ItemId)
						end
					end
					result.Applied = true
				end)
				if not ok then
					return false, "UpdateFailed", nil
				end
				return true, nil, result
			end,
		},
		FireAll = function(payload: any)
			table.insert(w.All, payload)
		end,
		Fire = function(player: any, payload: any)
			table.insert(w.Sent, { Player = player, Payload = payload })
		end,
		Now = function(): number
			return w.Now
		end,
		Clock = function(): number
			return 1791500000
		end,
		NewRandom = function(): Random
			return Random.new(42)
		end,
		NewId = function(): string
			w.Ids += 1
			return "S" .. tostring(w.Ids)
		end,
		Place = function(_player: any, count: number, crateId: string?): any
			table.insert(w.PlaceCalls, { Count = count, CrateId = crateId })
			if w.Place == "Pedestal" then
				return { Place = "Pedestal", Yaw = 0 }
			end
			local positions = {}
			for slot, offset in CrateMath.layout(count, crateId) do
				positions[slot] = CratePlacement.toWorld(ORIGIN, YAW, offset)
			end
			return { Place = "Plate", Origin = ORIGIN, Yaw = YAW, Positions = positions }
		end,
		IsDeployed = function(player: any): boolean
			return player.Deployed == true
		end,
		Players = function(): { any }
			return w.Players
		end,
		CurrencyMax = CURRENCY_MAX,
		Roll = function(crateId: string, rng: Random, rigTier: string?): any
			if w.RollError then
				error("scripted roll error")
			end
			local scripted = w.Rolls
			if scripted ~= nil and #scripted > 0 then
				return table.remove(scripted, 1)
			end
			return CrateRoll.roll(crateId, rng, rigTier)
		end,
	})
	w.A = fakePlayer(1001, "Opener")
	w.B = fakePlayer(1002, "Watcher")
	w.C = fakePlayer(1003, "Deployed")
	w.C.Deployed = true
	w.Players = { w.A, w.B, w.C }
	w.Profiles[w.A] = profile()
	w.Profiles[w.B] = profile()
	return w :: World
end

local function roll(skinId: string): any
	return { Tier = CrateConfig.SkinById[skinId].Rarity, SkinId = skinId, Rigged = false }
end

local function shows(w: World): { any }
	local list = {}
	for _, payload in w.All do
		if payload.Kind == "CrateShow" then
			table.insert(list, payload)
		end
	end
	return list
end

local function feeds(w: World): { any }
	local list = {}
	for _, payload in w.All do
		if payload.Kind == "CrateFeed" then
			table.insert(list, payload)
		end
	end
	return list
end

-- (Koi) the crate's own show length
local function after(w: World, data: any)
	w.Now = data.StartAt + CrateMath.duration(#data.Items, data.Best, data.CrateId) + 0.01
end

return function(t: TestKit.Context)
	t.describe("Open checks, in order", function()
		t.it("an unknown crate first, then lobby only", function()
			local w = world()
			t.expect(select(2, w.Core:Open(w.A, "Nope", 0))).toBe(M.UnknownCrate)
			t.expect(select(2, w.Core:Open(w.C, "StreetPaint", 0))).toBe(M.Lobby) -- deployed, bad count, no profile
			t.expect(#w.All).toBe(0)
		end)

		t.it("then the count: whole numbers 1..MaxOpen", function()
			local w = world()
			for _, bad in { 0, -1, CrateConfig.MaxOpen + 1, 1.5, 0 / 0, math.huge, "3" :: any } do
				local ok, why = w.Core:Open(w.A, "StreetPaint", bad)
				t.expect(ok).toBe(false)
				t.expect(why).toBe(M.Count)
			end
		end)

		t.it("then the profile: loaded, with crate data", function()
			local w = world()
			local nobody = fakePlayer(9, "Nobody")
			t.expect(select(2, w.Core:Open(nobody, "StreetPaint", 1))).toBe(M.NotLoaded)
			w.Profiles[w.A].Crates = nil
			t.expect(select(2, w.Core:Open(w.A, "StreetPaint", 1))).toBe(M.NotReady)
		end)

		t.it("then ownership: none / only N", function()
			local w = world()
			t.expect(select(2, w.Core:Open(w.A, "NeonArcade", 1))).toBe("You don't have any Neon Arcade Crates")
			t.expect(select(2, w.Core:Open(w.A, "StreetPaint", 6))).toBe("You only have 5 Street Paint Crates")
			w.Profiles[w.A].Crates.CosmicVault = 1
			t.expect(select(2, w.Core:Open(w.A, "CosmicVault", 2))).toBe("You only have 1 Cosmic Vault Crate")
			t.expect(#w.All).toBe(0)
			t.expect(#w.GrantCalls).toBe(0)
		end)

		t.it("then busy: one opening per player until StartAt + duration", function()
			local w = world()
			local ok, data = w.Core:Open(w.A, "StreetPaint", 2)
			t.expect(ok).toBe(true)
			t.expect(w.Core:IsBusy(w.A)).toBe(true)
			t.expect(select(2, w.Core:Open(w.A, "StreetPaint", 1))).toBe(M.Busy)
			t.expect((w.Core:Open(w.B, "StreetPaint", 1))).toBe(true) -- someone else isn't
			w.Now = data.StartAt + CrateMath.duration(2, data.Best) - 0.01
			t.expect(w.Core:IsBusy(w.A)).toBe(true)
			after(w, data)
			t.expect(w.Core:IsBusy(w.A)).toBe(false)
			t.expect((w.Core:Open(w.A, "StreetPaint", 1))).toBe(true)
		end)

		t.it("busy while an opening is saving (a second request during the save is refused)", function()
			local w = world()
			local nested: any = nil
			w.DuringSave = function()
				w.DuringSave = nil
				nested = table.pack(w.Core:Open(w.A, "StreetPaint", 1))
			end
			t.expect((w.Core:Open(w.A, "StreetPaint", 1))).toBe(true)
			t.expect(nested[1]).toBe(false)
			t.expect(nested[2]).toBe(M.Busy)
			t.expect(#shows(w)).toBe(1)
		end)
	end)

	t.describe("the save", function()
		t.it("spends the crates, logs every crate and saves once", function()
			local w = world()
			w.Rolls = { roll("InkAK_Chalk"), roll("InkPistol_PrimerGrey"), roll("InkAK_DripStripes") }
			local ok = w.Core:Open(w.A, "StreetPaint", 3)
			t.expect(ok).toBe(true)
			local stored = w.Profiles[w.A]
			t.expect(stored.Crates.StreetPaint).toBe(2)
			t.expect(#stored.CrateLog).toBe(3)
			t.expect(stored.CrateLog[1]).toEqual({ At = 1791500000, CrateId = "StreetPaint", SkinId = "InkAK_Chalk", Rarity = "Common", Dupe = false, Refund = 0 })
			t.expect(stored.CrateLog[3].SkinId).toBe("InkAK_DripStripes")
			t.expect(#w.Saves).toBe(1)
			t.expect(#w.GrantCalls).toBe(1)
			-- InkAK is owned; InkPistol isn't: its base weapon comes first
			t.expect(w.GrantCalls[1]).toEqual({
				{ ItemId = "InkAK", SkinId = "InkAK_Chalk" },
				{ ItemId = "InkPistol" },
				{ ItemId = "InkPistol", SkinId = "InkPistol_PrimerGrey" },
				{ ItemId = "InkAK", SkinId = "InkAK_DripStripes" },
			})
			t.expect(CrateCore.hasCopy(stored, "InkPistol", nil)).toBe(true)
			t.expect(CrateCore.hasCopy(stored, "InkPistol", "InkPistol_PrimerGrey")).toBe(true)
		end)

		t.it("duplicates (owned, or rolled twice) refund refundOf each and are not granted again", function()
			local w = world()
			addCopy(w.Profiles[w.A], "InkSniper", "InkSniper_Masterpiece")
			local copiesBefore = 0
			for _ in w.Profiles[w.A].Inventory.Items do
				copiesBefore += 1
			end
			w.Rolls = { roll("InkAK_Wildstyle"), roll("InkAK_Wildstyle"), roll("InkSniper_Masterpiece") }
			local ok, data = w.Core:Open(w.A, "StreetPaint", 3)
			t.expect(ok).toBe(true)
			local each = CrateConfig.refundOf("StreetPaint")
			t.expect(each).toBe(750)
			t.expect(w.GrantCalls[1]).toEqual({ { ItemId = "InkAK", SkinId = "InkAK_Wildstyle" } })
			t.expect(data.Items[1].Dupe).toBe(false)
			t.expect(data.Items[1].Refund).toBe(0)
			t.expect(data.Items[2].Dupe).toBe(true)
			t.expect(data.Items[2].Refund).toBe(each)
			t.expect(data.Items[3].Dupe).toBe(true)
			t.expect(data.Items[3].Refund).toBe(each)
			t.expect(data.Refund).toBe(2 * each)
			local stored = w.Profiles[w.A]
			t.expect(stored.Currency).toBe(100 + 2 * each)
			local copies = 0
			for _ in stored.Inventory.Items do
				copies += 1
			end
			t.expect(copies).toBe(copiesBefore + 1)
			t.expect(stored.CrateLog[1].Dupe).toBe(false)
			t.expect(stored.CrateLog[2].Dupe).toBe(true)
			t.expect(stored.CrateLog[3].Dupe).toBe(true)
			t.expect(stored.CrateLog[1].Refund).toBe(0)
			t.expect(stored.CrateLog[2].Refund).toBe(each)
		end)

		t.it("clamps the refund at CurrencyMax", function()
			local w = world()
			w.Profiles[w.A].Currency = CURRENCY_MAX - 100
			addCopy(w.Profiles[w.A], "InkAK", "InkAK_Chalk")
			w.Rolls = { roll("InkAK_Chalk") }
			t.expect((w.Core:Open(w.A, "StreetPaint", 1))).toBe(true)
			t.expect(w.Profiles[w.A].Currency).toBe(CURRENCY_MAX)
		end)

		t.it("keeps the last LogSize CrateLog rows", function()
			local w = world()
			local old = {}
			for i = 1, CrateConfig.LogSize - 1 do
				old[i] = { At = i, CrateId = "StreetPaint", SkinId = "InkAK_Chalk", Rarity = "Common", Dupe = true, Refund = 750 }
			end
			w.Profiles[w.A].CrateLog = old
			t.expect((w.Core:Open(w.A, "StreetPaint", 3))).toBe(true)
			local log = w.Profiles[w.A].CrateLog
			t.expect(#log).toBe(CrateConfig.LogSize)
			t.expect(log[1].At).toBe(3) -- rows 1 and 2 dropped
			t.expect(log[#log].At).toBe(1791500000)
		end)

		t.it("a failed save spends nothing, shows nothing, keeps the rig and isn't busy", function()
			local w = world()
			local before = deepCopy(w.Profiles[w.A])
			w.Core:Rig(w.A, "Epic", 2)
			w.FailSave = true
			local ok, why = w.Core:Open(w.A, "StreetPaint", 3)
			t.expect(ok).toBe(false)
			t.expect(why).toBe(M.SaveFailed)
			t.expect(w.Profiles[w.A]).toEqual(before)
			t.expect(#w.All).toBe(0)
			t.expect(#w.Saves).toBe(0)
			t.expect(w.Core:IsBusy(w.A)).toBe(false)
			t.expect(w.Core:GetRig(w.A)).toEqual({ Tier = "Epic", Left = 2 })
			t.expect(#w.Core:Sessions()).toBe(0)
		end)

		t.it("a declined save (the crates were spent meanwhile) changes nothing", function()
			local w = world()
			w.BeforeSave = function(player: any)
				w.Profiles[player].Crates.StreetPaint = 0
			end
			local before = deepCopy(w.Profiles[w.A].Inventory)
			local ok, why = w.Core:Open(w.A, "StreetPaint", 2)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("You don't have any Street Paint Crates")
			t.expect(w.Profiles[w.A].Inventory).toEqual(before)
			t.expect(w.Profiles[w.A].Currency).toBe(100)
			t.expect(#w.All).toBe(0)
		end)

		t.it("an error inside the opening answers Failed, spends nothing and frees the player", function()
			local w = world()
			local before = deepCopy(w.Profiles[w.A])
			w.RollError = true
			local ok, why = w.Core:Open(w.A, "StreetPaint", 1)
			t.expect(ok).toBe(false)
			t.expect(why).toBe(M.Failed)
			t.expect(w.Core:IsBusy(w.A)).toBe(false)
			t.expect(w.Profiles[w.A]).toEqual(before)
			t.expect(#w.All).toBe(0)
		end)
	end)

	t.describe("the broadcast", function()
		t.it("ONE CrateShow, payload exactly CONTRACT §3, Items in drop order", function()
			local w = world()
			local ok, data = w.Core:Open(w.A, "StreetPaint", 5)
			t.expect(ok).toBe(true)
			t.expect(#shows(w)).toBe(1)
			local payload = shows(w)[1]
			t.expect(payload.Text).toBe("")
			t.expect(payload.Data).toBe(data)
			t.expect(keysOf(payload)).toEqual({ "Data", "Kind", "Text" })
			t.expect(keysOf(data)).toEqual({ "Best", "CrateId", "DisplayName", "Items", "Origin", "Place", "Refund", "SessionId", "StartAt", "UserId", "Yaw" })
			t.expect(data.UserId).toBe(1001)
			t.expect(data.DisplayName).toBe("Opener_D")
			t.expect(data.CrateId).toBe("StreetPaint")
			t.expect(data.StartAt).toBeCloseTo(5000 + CrateConfig.Timing.StartDelay, 1e-9)
			t.expect(data.Place).toBe("Plate")
			t.expect(data.Origin).toBe(ORIGIN)
			t.expect(data.Yaw).toBe(YAW)
			t.expect(type(data.SessionId)).toBe("string")
			local order = CrateMath.dropOrder(5)
			local layout = CrateMath.layout(5)
			local best, refund = 0, 0
			for k, item in data.Items do
				refund += item.Refund
				t.expect(item.Refund).toBe(if item.Dupe then CrateConfig.refundOf("StreetPaint") else 0)
				t.expect(keysOf(item)).toEqual({ "Dupe", "ItemId", "Pos", "Rarity", "Refund", "Seed", "SkinId", "Slot" })
				t.expect(item.Slot).toBe(order[k])
				t.expect(item.Pos).toBe(CratePlacement.toWorld(ORIGIN, YAW, layout[item.Slot]))
				local skin = CrateConfig.SkinById[item.SkinId]
				t.expect(skin.CrateId).toBe("StreetPaint")
				t.expect(item.ItemId).toBe(skin.ItemId)
				t.expect(item.Rarity).toBe(skin.Rarity)
				t.expect(item.Seed == math.floor(item.Seed) and item.Seed >= 1 and item.Seed <= CrateCore.SeedMax).toBe(true)
				best = math.max(best, CrateConfig.tierOrder(item.Rarity))
			end
			t.expect(#data.Items).toBe(5)
			t.expect(data.Best).toBe(best)
			t.expect(data.Refund).toBe(refund)
		end)

		t.it("Legendary and up also posts one CrateFeed; lower tiers don't", function()
			local w = world()
			w.Rolls = { roll("InkAK_Chalk"), roll("InkAK_Wildstyle"), roll("InkSniper_Masterpiece") }
			t.expect((w.Core:Open(w.A, "StreetPaint", 3))).toBe(true)
			t.expect(#w.All).toBe(2)
			t.expect(w.All[1].Kind).toBe("CrateShow")
			local feed = w.All[2]
			t.expect(feed.Kind).toBe("CrateFeed")
			t.expect(feed.Text).toBe("Opener_D unboxed Ink AK | Wildstyle")
			t.expect(feed.Data).toEqual({ UserId = 1001, SkinId = "InkAK_Wildstyle", Rarity = "Legendary", CrateId = "StreetPaint" })

			local low = world()
			low.Rolls = { roll("InkAK_Chalk"), roll("InkBurstRifle_ThrowUp") }
			t.expect((low.Core:Open(low.A, "StreetPaint", 2))).toBe(true)
			t.expect(#feeds(low)).toBe(0)
			t.expect(#shows(low)).toBe(1)
		end)

		t.it("Pedestal without a walker: no Origin, no Pos", function()
			local w = world()
			w.Place = "Pedestal"
			local ok, data = w.Core:Open(w.A, "StreetPaint", 3)
			t.expect(ok).toBe(true)
			t.expect(data.Place).toBe("Pedestal")
			t.expect(data.Origin).toBeNil()
			t.expect(data.Yaw).toBe(0)
			for _, item in data.Items do
				t.expect(item.Pos).toBeNil()
			end
		end)
	end)

	t.describe("late join", function()
		t.it("replays a running show to players entering the lobby, once per lobby stay", function()
			local w = world()
			local ok, data = w.Core:Open(w.A, "StreetPaint", 2) -- B watches in the lobby, C is deployed
			t.expect(ok).toBe(true)
			t.expect(w.Core:OnReady(w.B)).toBe(0) -- B already had it
			t.expect(w.Core:OnReady(w.C)).toBe(0) -- deployed: nothing
			w.C.Deployed = false
			t.expect(w.Core:OnDeployed(w.C)).toBe(1)
			t.expect(w.Sent[1].Player).toBe(w.C)
			t.expect(w.Sent[1].Payload.Kind).toBe("CrateShow")
			t.expect(w.Sent[1].Payload.Data).toBe(data)
			t.expect(w.Core:OnDeployed(w.C)).toBe(0) -- no second copy
			w.C.Deployed = true
			w.Core:OnDeployed(w.C)
			w.C.Deployed = false
			t.expect(w.Core:OnDeployed(w.C)).toBe(1) -- back again while it still runs
			after(w, data)
			w.C.Deployed = true
			w.Core:OnDeployed(w.C)
			w.C.Deployed = false
			t.expect(w.Core:OnDeployed(w.C)).toBe(0) -- over
			t.expect(#w.Core:Sessions()).toBe(0)
		end)

		t.it("a joiner gets it when their client is ready, not before", function()
			local w = world()
			t.expect((w.Core:Open(w.A, "StreetPaint", 1))).toBe(true)
			local d = fakePlayer(1004, "Joiner")
			t.expect(w.Core:OnDeployed(d)).toBe(0) -- Deployed set false on join: client not ready yet
			t.expect(w.Core:OnReady(d)).toBe(1)
			t.expect(w.Core:OnReady(d)).toBe(0)
		end)

		t.it("a Pedestal show replays only to its opener", function()
			local w = world()
			w.Place = "Pedestal"
			t.expect((w.Core:Open(w.A, "StreetPaint", 1))).toBe(true)
			local d = fakePlayer(1004, "Joiner")
			t.expect(w.Core:OnReady(d)).toBe(0)
			w.A.Deployed = true
			w.Core:OnDeployed(w.A)
			w.A.Deployed = false
			w.Core:OnReady(w.A)
			t.expect(#w.Sent).toBe(1)
			t.expect(w.Sent[1].Player).toBe(w.A)
		end)

		t.it("Forget drops a leaver's marks and rig", function()
			local w = world()
			w.Core:Rig(w.A, "Rare", 3)
			w.Core:OnReady(w.A)
			w.Core:Forget(w.A)
			t.expect(w.Core:GetRig(w.A)).toBeNil()
			t.expect(w.Core._ready[w.A]).toBeNil()
		end)
	end)

	t.describe("rig", function()
		t.it("forces the opener's next N tiers (drop order), then runs out", function()
			local w = world()
			t.expect((w.Core:Rig(w.A, "Legendary", 2))).toBe(true)
			local _, data = w.Core:Open(w.A, "StreetPaint", 3)
			t.expect(data.Items[1].Rarity).toBe("Legendary")
			t.expect(data.Items[2].Rarity).toBe("Legendary")
			t.expect(w.Core:GetRig(w.A)).toBeNil()
			after(w, data)
			w.Core:Rig(w.A, "Epic", 5)
			local _, more = w.Core:Open(w.A, "StreetPaint", 2)
			t.expect(more.Items[1].Rarity).toBe("Epic")
			t.expect(more.Items[2].Rarity).toBe("Epic")
			t.expect(w.Core:GetRig(w.A)).toEqual({ Tier = "Epic", Left = 3 })
		end)

		t.it("only the rigging player's rolls", function()
			local w = world()
			w.Core:Rig(w.A, "Legendary", 3)
			t.expect((w.Core:Open(w.B, "StreetPaint", 3))).toBe(true)
			t.expect(w.Core:GetRig(w.A)).toEqual({ Tier = "Legendary", Left = 3 })
			t.expect(w.Core:GetRig(w.B)).toBeNil()
		end)

		t.it("refuses an unknown tier or count; 0 clears", function()
			local w = world()
			t.expect(select(2, w.Core:Rig(w.A, "Shiny", 1))).toBe(M.UnknownTier)
			t.expect(select(2, w.Core:Rig(w.A, "Rare", CrateConfig.MaxOpen + 1))).toBe(M.RigCount)
			t.expect(select(2, w.Core:Rig(w.A, "Rare", -1))).toBe(M.RigCount)
			t.expect((w.Core:Rig(w.A, "Mythic", 1))).toBe(true) -- a later tier: rolls the best tier the crate has
			t.expect((w.Core:Rig(w.A, "Rare", 0))).toBe(true)
			t.expect(w.Core:GetRig(w.A)).toBeNil()
		end)
	end)

	t.describe("give and count", function()
		t.it("adds, saves and counts", function()
			local w = world()
			local ok, count, added = w.Core:Give(w.A, "CosmicVault", 7)
			t.expect(ok).toBe(true)
			t.expect(count).toBe(7)
			t.expect(added).toBe(7)
			t.expect(w.Core:Count(w.A, "CosmicVault")).toBe(7)
			t.expect(w.Saves[1]).toBe(w.A)
		end)

		t.it("clamps to MaxOwned (no save when nothing was added)", function()
			local w = world()
			w.Profiles[w.A].Crates.StreetPaint = CrateConfig.MaxOwned - 4
			local ok, count, added = w.Core:Give(w.A, "StreetPaint", 10)
			t.expect(ok).toBe(true)
			t.expect(count).toBe(CrateConfig.MaxOwned)
			t.expect(added).toBe(4)
			local saves = #w.Saves
			local again = table.pack(w.Core:Give(w.A, "StreetPaint", 1))
			t.expect(again[1]).toBe(true)
			t.expect(again[3]).toBe(0)
			t.expect(#w.Saves).toBe(saves)
		end)

		t.it("refuses an unknown crate, a bad count, no profile, no crate data", function()
			local w = world()
			t.expect(select(2, w.Core:Give(w.A, "Nope", 1))).toBe(M.UnknownCrate)
			t.expect(select(2, w.Core:Give(w.A, "StreetPaint", 0))).toBe(M.GiveCount)
			t.expect(select(2, w.Core:Give(w.A, "StreetPaint", 1.5))).toBe(M.GiveCount)
			t.expect(select(2, w.Core:Give(fakePlayer(9, "Nobody"), "StreetPaint", 1))).toBe(M.NotLoaded)
			w.Profiles[w.A].Crates = nil
			t.expect(select(2, w.Core:Give(w.A, "StreetPaint", 1))).toBe(M.NotReady)
			t.expect(w.Core:Count(w.A, "StreetPaint")).toBe(0)
		end)
	end)

	t.describe("FakeShow", function()
		t.it("broadcasts with no data change, honours Rarities, isn't a busy lock", function()
			local w = world()
			local before = deepCopy(w.Profiles[w.A])
			local ok, data = w.Core:FakeShow(nil, "NeonArcade", 3, { "Legendary", "Epic" })
			t.expect(ok).toBe(true)
			t.expect(data.Place).toBe("Pedestal")
			t.expect(data.UserId).toBe(0)
			t.expect(data.Items[1].Rarity).toBe("Legendary")
			t.expect(data.Items[2].Rarity).toBe("Epic")
			t.expect(#shows(w)).toBe(1)
			t.expect(#feeds(w)).toBe(1)
			t.expect(w.Profiles[w.A]).toEqual(before)
			local _, mine = w.Core:FakeShow(w.A, "StreetPaint", 2, nil, { NoFeed = true })
			t.expect(mine.Place).toBe("Plate")
			t.expect(w.Core:IsBusy(w.A)).toBe(false)
			t.expect(#w.Core:Sessions()).toBe(2)
			t.expect(w.Core:State().Sessions[1].Fake).toBe(true)
		end)
	end)

	t.describe("Koi Crate (KOI_CONTRACT)", function()
		local KOI = "KoiCrate"

		local function koiWorld(): World
			local w = world()
			w.Profiles[w.A].Crates.KoiCrate = 4
			w.Profiles[w.B].Crates.KoiCrate = 1
			return w
		end

		t.it("opens a KoiCrate: Koi skins in the Koi layout (Place gets the crate id), payload keys unchanged", function()
			local w = koiWorld()
			local ok, data = w.Core:Open(w.A, KOI, 3)
			t.expect(ok).toBe(true)
			t.expect(w.Profiles[w.A].Crates.KoiCrate).toBe(1)
			t.expect(w.PlaceCalls).toEqual({ { Count = 3, CrateId = KOI } })
			t.expect(data.CrateId).toBe(KOI)
			t.expect(keysOf(data)).toEqual({ "Best", "CrateId", "DisplayName", "Items", "Origin", "Place", "Refund", "SessionId", "StartAt", "UserId", "Yaw" })
			local order = CrateMath.dropOrder(3, KOI)
			local layout = CrateMath.layout(3, KOI)
			t.expect(layout[1] ~= CrateMath.layout(3)[1]).toBe(true) -- the Koi arc is wider
			for k, item in data.Items do
				t.expect(CrateConfig.SkinById[item.SkinId].CrateId).toBe(KOI)
				t.expect(item.Slot).toBe(order[k])
				t.expect(item.Pos).toBe(CratePlacement.toWorld(ORIGIN, YAW, layout[item.Slot]))
			end
			t.expect(#w.Profiles[w.A].CrateLog).toBe(3)
			t.expect(w.Profiles[w.A].CrateLog[1].CrateId).toBe(KOI)
			t.expect(select(2, w.Core:Open(w.B, KOI, 2))).toBe("You only have 1 Koi Crate")
		end)

		t.it("the busy lock and the late-join session last the Koi show (CrateMath.duration with the crate id)", function()
			local w = koiWorld()
			local ok, data = w.Core:Open(w.A, KOI, 2)
			t.expect(ok).toBe(true)
			local koiLength = CrateMath.duration(2, data.Best, KOI)
			local defaultLength = CrateMath.duration(2, data.Best)
			t.expect(koiLength > defaultLength + 1).toBe(true) -- the Koi show is about 1.3 s longer
			t.expect(w.Core:State().Sessions[1].EndsIn).toBeCloseTo(data.StartAt + koiLength - w.Now, 1e-6)
			-- a Default-length lock would be over here: the Koi one isn't, and a returning player still gets the show
			w.Now = data.StartAt + defaultLength + 0.2
			t.expect(w.Core:IsBusy(w.A)).toBe(true)
			t.expect(select(2, w.Core:Open(w.A, KOI, 1))).toBe(M.Busy)
			w.C.Deployed = false
			t.expect(w.Core:OnReady(w.C)).toBe(1)
			t.expect(w.Sent[1].Payload.Data).toBe(data)
			w.Now = data.StartAt + koiLength - 0.01
			t.expect(w.Core:IsBusy(w.A)).toBe(true)
			after(w, data)
			t.expect(w.Core:IsBusy(w.A)).toBe(false)
			t.expect(#w.Core:Sessions()).toBe(0)
			t.expect((w.Core:Open(w.A, KOI, 1))).toBe(true)
		end)

		t.it("a Default crate's lock is unchanged (CrateMath.duration without the Koi timings)", function()
			local w = koiWorld()
			local ok, data = w.Core:Open(w.A, "StreetPaint", 2)
			t.expect(ok).toBe(true)
			t.expect(w.PlaceCalls).toEqual({ { Count = 2, CrateId = "StreetPaint" } })
			t.expect(CrateMath.duration(2, data.Best, "StreetPaint")).toBe(CrateMath.duration(2, data.Best))
			w.Now = data.StartAt + CrateMath.duration(2, data.Best) + 0.01
			t.expect(w.Core:IsBusy(w.A)).toBe(false)
		end)

		t.it("a duplicate Koi skin refunds 2500 coins (half the Koi Crate's 5000)", function()
			local w = koiWorld()
			addCopy(w.Profiles[w.A], "InkAK", "InkAK_KoiPond")
			w.Rolls = { roll("InkAK_KoiPond"), roll("InkPistol_RiverStone"), roll("InkPistol_RiverStone") }
			local ok, data = w.Core:Open(w.A, KOI, 3)
			t.expect(ok).toBe(true)
			t.expect(CrateConfig.refundOf(KOI)).toBe(2500)
			t.expect(data.Items[1].Dupe).toBe(true)
			t.expect(data.Items[1].Refund).toBe(2500)
			t.expect(data.Items[2].Dupe).toBe(false)
			t.expect(data.Items[3].Dupe).toBe(true)
			t.expect(data.Refund).toBe(5000)
			t.expect(w.Profiles[w.A].Currency).toBe(100 + 5000)
			t.expect(w.Profiles[w.A].CrateLog[1].Refund).toBe(2500)
			-- InkPistol isn't owned: its base weapon first, the Koi skin once
			t.expect(w.GrantCalls[1]).toEqual({ { ItemId = "InkPistol" }, { ItemId = "InkPistol", SkinId = "InkPistol_RiverStone" } })
			-- a Koi Legendary posts the feed like any other crate
			t.expect(#feeds(w)).toBe(1)
			t.expect(feeds(w)[1].Data.CrateId).toBe(KOI)
		end)
	end)

	t.describe("the unit", function()
		-- (InkShot Inventory build, helper S, 2026-10-13) its one request is the Inventory's RequestOpenCrate, registered
		-- only while Networking/Remotes declares it (Inventory/RequestOpenCrate.spec covers the handler)
		t.it("is a loader unit with the CONTRACT §4 API and one request of its own: RequestOpenCrate", function()
			local unit = require(CrateFolder) :: any
			t.expect(unit.Name).toBe("CrateService")
			for _, name in { "DataService", "InventoryService", "CharacterService", "SecurityService" } do
				t.expect(table.find(unit.Dependencies, name)).never.toBeNil()
			end
			for _, fn in { "Init", "Start", "Stop", "Give", "Count", "Open", "Rig", "IsBusy" } do
				t.expect(type(unit[fn])).toBe("function")
			end
			local source = (CrateFolder :: any).Source
			local _, handlers = string.gsub(source, "Net%.Server%.On%(", "")
			t.expect(handlers).toBe(1)
			t.expect(string.find(source, "Net.Server.On(OPEN_REQUEST,", 1, true)).never.toBeNil()
			t.expect(string.find(source, 'local OPEN_REQUEST = "RequestOpenCrate"', 1, true)).never.toBeNil()
			t.expect(string.find(source, "(Remotes :: any)[OPEN_REQUEST] ~= nil", 1, true)).never.toBeNil()
			t.expect(string.find(source, "RemoteEvent", 1, true)).toBeNil()
			t.expect(string.find(source, 'Net.Server.FireAll("Notify"', 1, true)).never.toBeNil()
		end)
	end)

	t.describe("with the real Inventory (schema v8)", function()
		local okSchema, ProfileSchema = pcall(require, Services.DataService.ProfileSchema)
		local fresh = if okSchema then (ProfileSchema :: any).new(0) else nil
		if type(fresh) ~= "table" or type(fresh.Crates) ~= "table" or type(fresh.CrateLog) ~= "table" then
			t.skip("opens through Inventory:GrantCopiesAsync on a mock store (needs ProfileSchema v8 Crates / CrateLog)", function() end)
			return
		end
		local Support = require(script.Parent.Parent.Data.Support) :: any

		t.it("spends, refunds, grants serial-numbered copies and logs in one update", function()
			local env = Support.inventory(nil, ItemCatalog.Skins)
			local player = Support.join(env, 4001, "Real")
			player.DisplayName = "Real"
			Support.set(env.Server, player, { Crates = { StreetPaint = 4 }, Currency = 10 })
			local sent = {}
			local core = CrateCore.new({
				Data = Support.dataAdapter(env.Server.Manager, nil, env.Saves),
				Inventory = {
					Owns = function(p: any, id: string): boolean
						return env.Inventory:Owns(p, id)
					end,
					GrantCopiesAsync = function(p: any, grants: { any }, apply: any): (boolean, string?, any)
						return env.Inventory:GrantCopiesAsync(p, grants, apply)
					end,
				},
				FireAll = function(payload: any)
					table.insert(sent, payload)
				end,
				Fire = function() end,
				Now = function(): number
					return 100
				end,
				NewId = function(): string
					return "real"
				end,
				Place = function(): any
					return { Place = "Pedestal", Yaw = 0 }
				end,
				IsDeployed = function(): boolean
					return false
				end,
				CurrencyMax = CURRENCY_MAX,
				Roll = (function()
					local scripted = { roll("InkPistol_Stencil"), roll("InkPistol_Stencil"), roll("InkAK_Chalk") }
					return function(): any
						return table.remove(scripted, 1)
					end
				end)(),
			})
			local ok, data = core:Open(player, "StreetPaint", 3)
			t.expect(ok).toBe(true)
			local stored = env.Server.Manager:GetData(player)
			t.expect(stored.Crates.StreetPaint).toBe(1)
			t.expect(#stored.CrateLog).toBe(3)
			t.expect(stored.Currency).toBe(10 + CrateConfig.refundOf("StreetPaint"))
			t.expect(data.Items[2].Dupe).toBe(true)
			t.expect(env.Inventory:Owns(player, "InkPistol_Stencil")).toBe(true)
			t.expect(env.Inventory:Owns(player, "InkAK_Chalk")).toBe(true)
			t.expect(#sent).toBe(1)
		end)
	end)
end
