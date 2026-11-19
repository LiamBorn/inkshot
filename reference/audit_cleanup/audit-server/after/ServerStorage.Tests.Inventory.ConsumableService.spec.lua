--!strict
--[[
	Inventory/ConsumableService (InkShot Inventory build, helper S, 2026-10-13; reference/inventory/build/CONTRACT.md
	"Consumables", PLAN.md §3): the consumables on fakes (an in-memory profile store without schema checks, so the v10
	fields work before the schema hunk lands; a fake unix clock; recording Fire / Report):
	  * ConsumableConfig: the three items, their numbers, QuestRewards and the boost maths (extend, cap, multiplier);
	  * ConsumableCore: Give / Count (MaxOwned clamp, no data yet), Use of a boost (one write: until = max(now, until) +
	    30 min, capped at now + 600 min, Capped refuses when nothing is left to add), BoostActive / Multiplier, Use of a
	    Quest Reroll through the REAL QuestTracker (a different quest of the tier, progress 0, the reroll taken in the same
	    write; NoSlot / QuestDone / NoQuests / NotEnough), HandleUseRequest's Notify UseItemResult and the report of an
	    unknown id;
	  * QuestTracker: a completion gives the slot's consumable in its own write (Completion.Item, OnCompleted's 5th
	    argument, the Notify's Data.Item), nothing before the profile has Consumables;
	  * Progression: 2× XP / coins while a boost runs (the extra XP as an "XP Boost" line), x1 without;
	  * the unit's wiring, the admin `item` command (fake ctx), and (once the shared hunks land) the remote entry, its
	    validator and ProfileSchema v10.
	Nothing here touches the real DataService, QuestService, a remote or the Studio profile store.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ConsumableConfig = require(ReplicatedStorage.Shared.Config.ConsumableConfig)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local ConsumableFolder = Services.ConsumableService
local ConsumableCore = require(ConsumableFolder.ConsumableCore)
local QuestTracker = require(Services.QuestService.QuestTracker)
local Progression = require(Services.ProgressionService.Progression)
local ProfileSchema = require(Services.DataService.ProfileSchema)

local R = ConsumableCore.Reasons
local M = ConsumableCore.Messages
local MONDAY = 1791158400 -- 2026-10-05 00:00 UTC: quest week 2961 starts
local WEEK = 2961
local NOW = MONDAY + 3600
local ALL_MODES = { TeamDeathmatch = true, CaptureTheFlag = true }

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

local function quest(template: string, tier: string, target: number, progress: number, amount: number, weapon: string?): { [string]: any }
	local text = QuestDraw.render(template, tier, { Weapon = weapon })
	return {
		Template = template,
		Tier = tier,
		Variant = { Weapon = weapon },
		Text = text or template,
		Target = target,
		Progress = progress,
		Reward = { Kind = "Coins", Amount = amount },
		DoneAt = 0,
		Paid = false,
	}
end

-- This week's quests (Easy Splats 15, Medium Ink Pistol splats 25, Hard turf 6,000).
local function standard(): { [string]: any }
	return {
		Week = WEEK,
		Slots = {
			quest("Splats", "Easy", 15, 0, 250),
			quest("SplatsWith", "Medium", 25, 0, 500, "InkPistol"),
			quest("Turf", "Hard", 6000, 0, 1000),
		},
		LastWeek = {},
	}
end

type World = {
	Now: number,
	Profiles: { [any]: any },
	Writes: number,
	Saves: { any },
	Sent: { { Player: any, Payload: any } },
	Reports: { any },
	Completed: { any },
	Notes: { any },
	QuestConfig: { [string]: any },
	NoQuests: boolean,
	Tracker: QuestTracker.Tracker,
	Core: ConsumableCore.ConsumableCore,
	A: any,
}

local function world(): World
	local w = {
		Now = NOW,
		Profiles = {},
		Writes = 0,
		Saves = {},
		Sent = {},
		Reports = {},
		Completed = {},
		Notes = {},
		QuestConfig = table.clone(QuestConfig) :: any,
		NoQuests = false,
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
			if not pcall(mutator, copy) then
				return false, "MutatorError"
			end
			w.Profiles[player] = copy
			w.Writes += 1
			return true, nil
		end,
		RequestSave = function(player: any)
			table.insert(w.Saves, player)
		end,
	}
	w.Tracker = QuestTracker.new({
		Data = data,
		Now = function(): number
			return w.Now
		end,
		Rotation = function(): any
			return { Modes = ALL_MODES, JumpPads = true }
		end,
		OnCompleted = function(player: any, index: number, slot: any, week: number, item: string?)
			table.insert(w.Completed, { Player = player, Index = index, Item = item })
			table.insert(w.Notes, QuestTracker.notifyPayload(player.UserId, 77, index, slot, week, item))
		end,
		Config = w.QuestConfig,
	})
	w.Core = ConsumableCore.new({
		Data = data,
		Now = function(): number
			return w.Now
		end,
		Quests = function(): any
			if w.NoQuests then
				return nil
			end
			return {
				RerollWith = function(player: any, index: number, pay: (any) -> string?): (boolean, string?)
					return w.Tracker:RerollWith(player, index, pay)
				end,
			}
		end,
		Fire = function(player: any, payload: any)
			table.insert(w.Sent, { Player = player, Payload = payload })
		end,
		Report = function(player: any, category: string, severity: string, detail: string?)
			table.insert(w.Reports, { Player = player, Category = category, Severity = severity, Detail = detail })
		end,
	})
	w.A = { UserId = 4001, Name = "Alice" }
	w.Profiles[w.A] = {
		Currency = 0,
		Inventory = { NextId = 3, Items = { i1 = { ItemId = "InkAK", Serial = 1 }, i2 = { ItemId = "InkPistol", Serial = 1 } } },
		Quests = standard(),
		Consumables = { XpBoost = 2, CoinBoost = 1, QuestReroll = 1 },
		Boosts = {},
	}
	return w :: World
end

local function stored(w: World): any
	return w.Profiles[w.A]
end

return function(t: TestKit.Context)
	t.describe("ConsumableConfig", function()
		t.it("has the three items of the contract, in Order, with icons, and is frozen", function()
			local ids: { string } = {}
			for _, item in ConsumableConfig.List do
				table.insert(ids, item.Id)
			end
			t.expect(ids).toEqual({ "XpBoost", "CoinBoost", "QuestReroll" })
			local xp, coins, reroll = ConsumableConfig.Items.XpBoost, ConsumableConfig.Items.CoinBoost, ConsumableConfig.Items.QuestReroll
			t.expect({ xp.Name, xp.Kind, xp.Boost, xp.Minutes, xp.Order }).toEqual({ "2× XP Boost", "Boost", "Xp", 30, 1 })
			t.expect({ coins.Name, coins.Kind, coins.Boost, coins.Minutes, coins.Order }).toEqual({ "2× Coin Boost", "Boost", "Coins", 30, 2 })
			t.expect({ reroll.Name, reroll.Kind, reroll.Order }).toEqual({ "Quest Reroll", "QuestReroll", 3 })
			t.expect(reroll.Boost).toBeNil()
			t.expect(xp.Icon).toBe("rbxassetid://101572024976062")
			t.expect(coins.Icon).toBe("rbxassetid://76431255525009")
			t.expect(reroll.Icon).toBe("rbxassetid://135136708363230")
			for _, item in ConsumableConfig.List do
				t.expect(#item.Desc > 20).toBe(true)
			end
			t.expect(ConsumableConfig.MaxOwned).toBe(999)
			t.expect(ConsumableConfig.MaxBoostMinutes).toBe(600)
			t.expect(ConsumableConfig.Multiplier).toBe(2)
			t.expect(ConsumableConfig.QuestRewards).toEqual({ "XpBoost", "CoinBoost", "QuestReroll" })
			t.expect(#ConsumableConfig.QuestRewards).toBe(QuestConfig.SlotsPerWeek)
			t.expect(ConsumableConfig.IsItem("XpBoost")).toBe(true)
			t.expect(ConsumableConfig.IsItem("Nope")).toBe(false)
			t.expect(ConsumableConfig.IsItem(7)).toBe(false)
			t.expect(ConsumableConfig.boostOf("CoinBoost")).toBe("Coins")
			t.expect(ConsumableConfig.boostOf("QuestReroll")).toBeNil()
			t.expect(table.isfrozen(ConsumableConfig)).toBe(true)
			t.expect(table.isfrozen(ConsumableConfig.Items.XpBoost)).toBe(true)
		end)

		t.it("extend: max(now, until) + 30 min, capped at now + 600 min, never shorter; multiplier while active", function()
			t.expect(ConsumableConfig.extend(nil, NOW, 30)).toBe(NOW + 1800)
			t.expect(ConsumableConfig.extend(NOW - 99, NOW, 30)).toBe(NOW + 1800) -- expired: from now
			t.expect(ConsumableConfig.extend(NOW + 600, NOW, 30)).toBe(NOW + 2400) -- stacks
			t.expect(ConsumableConfig.extend(NOW + 35000, NOW, 30)).toBe(NOW + 36000) -- clamped
			t.expect(ConsumableConfig.extend(NOW + 36000, NOW, 30)).toBe(NOW + 36000) -- at the cap
			t.expect(ConsumableConfig.extend(NOW + 40000, NOW, 30)).toBe(NOW + 40000) -- never shortened
			t.expect(ConsumableConfig.extend(nil, NOW + 0.7, 30)).toBe(NOW + 1800) -- whole seconds
			local boosts = { Xp = NOW + 10 }
			t.expect(ConsumableConfig.isActive(boosts, "Xp", NOW)).toBe(true)
			t.expect(ConsumableConfig.multiplierOf(boosts, "Xp", NOW)).toBe(2)
			t.expect(ConsumableConfig.multiplierOf(boosts, "Xp", NOW + 10)).toBe(1)
			t.expect(ConsumableConfig.multiplierOf(boosts, "Coins", NOW)).toBe(1)
			t.expect(ConsumableConfig.multiplierOf(nil, "Xp", NOW)).toBe(1)
			t.expect(ConsumableConfig.multiplierOf({ Xp = 0 / 0 }, "Xp", NOW)).toBe(1)
			t.expect(ConsumableConfig.remaining(boosts, "Xp", NOW)).toBe(10)
			t.expect(ConsumableConfig.remaining(boosts, "Coins", NOW)).toBe(0)
		end)
	end)

	t.describe("Give / Count", function()
		t.it("adds, clamps to MaxOwned, saves only when something was added", function()
			local w = world()
			t.expect(w.Core:Count(w.A, "XpBoost")).toBe(2)
			t.expect({ w.Core:Give(w.A, "XpBoost", 5) }).toEqual({ true, 7, 5 })
			t.expect(stored(w).Consumables.XpBoost).toBe(7)
			t.expect(#w.Saves).toBe(1)
			-- (audit 2026-11-13, Lows: server_meta#32) one Give is at most ConsumableConfig.MaxGive: the clamp is reached from 950
			stored(w).Consumables.QuestReroll = 950
			t.expect({ w.Core:Give(w.A, "QuestReroll", ConsumableConfig.MaxGive) }).toEqual({ true, 999, 49 })
			t.expect({ w.Core:Give(w.A, "QuestReroll", 1) }).toEqual({ true, 999, 0 })
			t.expect(#w.Saves).toBe(2)
			t.expect(w.Core:Count(w.A, "Nope")).toBe(0)
		end)

		t.it("refuses unknown ids, bad counts, unloaded profiles and profiles without consumable data", function()
			local w = world()
			t.expect({ w.Core:Give(w.A, "Nope", 1) }).toEqual({ false, M.Unknown })
			for _, bad in { 0, -1, 1.5, 0 / 0, "1" :: any } do
				t.expect({ w.Core:Give(w.A, "XpBoost", bad) }).toEqual({ false, M.GiveCount })
			end
			t.expect({ w.Core:Give({ UserId = 9, Name = "Nobody" }, "XpBoost", 1) }).toEqual({ false, M.NotLoaded })
			stored(w).Consumables = nil -- a v9 profile
			t.expect({ w.Core:Give(w.A, "XpBoost", 1) }).toEqual({ false, M.NotReady })
			t.expect(w.Writes).toBe(1) -- the refused write changed nothing
			t.expect(stored(w).Consumables).toBeNil()
		end)
	end)

	t.describe("Use: boosts", function()
		t.it("runs 30 min from now in one write, takes one, saves; Multiplier 2 until it ends", function()
			local w = world()
			t.expect(w.Core:Multiplier(w.A, "Xp")).toBe(1)
			local ok, result = w.Core:Use(w.A, "XpBoost")
			t.expect(ok).toBe(true)
			t.expect(result).toEqual({ Ok = true, ItemId = "XpBoost", Until = NOW + 1800 })
			t.expect(w.Writes).toBe(1)
			t.expect(stored(w).Consumables.XpBoost).toBe(1)
			t.expect(stored(w).Boosts).toEqual({ Xp = NOW + 1800 })
			t.expect(w.Saves).toEqual({ w.A })
			t.expect(w.Core:BoostActive(w.A, "Xp")).toBe(true)
			t.expect(w.Core:Multiplier(w.A, "Xp")).toBe(2)
			t.expect(w.Core:Multiplier(w.A, "Coins")).toBe(1)
			w.Now = NOW + 1800
			t.expect(w.Core:BoostActive(w.A, "Xp")).toBe(false)
			t.expect(w.Core:Multiplier(w.A, "Xp")).toBe(1)
		end)

		t.it("stacks onto a running boost, starts from now after one ended", function()
			local w = world()
			w.Core:Use(w.A, "XpBoost")
			w.Now = NOW + 600
			local _, again = w.Core:Use(w.A, "XpBoost")
			t.expect(again.Until).toBe(NOW + 3600)
			t.expect(stored(w).Consumables.XpBoost).toBe(0)
			stored(w).Boosts.Coins = NOW - 50 -- an old coin boost
			local _, coins = w.Core:Use(w.A, "CoinBoost")
			t.expect(coins.Until).toBe(NOW + 600 + 1800)
			t.expect(stored(w).Boosts).toEqual({ Xp = NOW + 3600, Coins = NOW + 2400 })
		end)

		t.it("clamps to the 600 min cap and refuses Capped (nothing spent) when the cap leaves nothing to add", function()
			local w = world()
			stored(w).Boosts.Xp = NOW + 35000
			local _, clamped = w.Core:Use(w.A, "XpBoost")
			t.expect(clamped.Until).toBe(NOW + 36000)
			local ok, capped = w.Core:Use(w.A, "XpBoost")
			t.expect(ok).toBe(false)
			t.expect(capped).toEqual({ Ok = false, Reason = R.Capped, ItemId = "XpBoost" })
			t.expect(stored(w).Consumables.XpBoost).toBe(1)
			t.expect(stored(w).Boosts.Xp).toBe(NOW + 36000)
		end)

		t.it("refuses Unknown, NotLoaded, NotEnough and Error (no consumable data) without writing", function()
			local w = world()
			t.expect(select(2, w.Core:Use(w.A, "Nope"))).toEqual({ Ok = false, Reason = R.Unknown, ItemId = "Nope" })
			t.expect(select(2, w.Core:Use(w.A, 7))).toEqual({ Ok = false, Reason = R.Unknown })
			t.expect(select(2, w.Core:Use({ UserId = 9, Name = "Nobody" }, "XpBoost"))).toEqual({ Ok = false, Reason = R.NotLoaded, ItemId = "XpBoost" })
			stored(w).Consumables.CoinBoost = 0
			t.expect(select(2, w.Core:Use(w.A, "CoinBoost"))).toEqual({ Ok = false, Reason = R.NotEnough, ItemId = "CoinBoost" })
			stored(w).Consumables = nil
			t.expect(select(2, w.Core:Use(w.A, "XpBoost"))).toEqual({ Ok = false, Reason = R.Error, ItemId = "XpBoost" })
			t.expect(w.Writes).toBe(0)
			t.expect(#w.Saves).toBe(0)
		end)
	end)

	t.describe("Use: Quest Reroll (the real QuestTracker)", function()
		t.it("swaps the slot for a different quest of its tier, progress 0, the reroll taken in the same write", function()
			local w = world()
			stored(w).Quests.Slots[3].Progress = 1200
			local before = deepCopy(stored(w).Quests)
			local ok, result = w.Core:Use(w.A, "QuestReroll", 3)
			t.expect(ok).toBe(true)
			t.expect(result).toEqual({ Ok = true, ItemId = "QuestReroll", Slot = 3 })
			t.expect(w.Writes).toBe(1)
			local after = stored(w).Quests
			t.expect(after.Slots[3].Template).never.toBe("Turf")
			t.expect(after.Slots[3].Tier).toBe("Hard")
			t.expect(after.Slots[3].Progress).toBe(0)
			t.expect(after.Slots[1]).toEqual(before.Slots[1])
			t.expect(after.Slots[2]).toEqual(before.Slots[2])
			t.expect(stored(w).Consumables.QuestReroll).toBe(0)
			t.expect(w.Saves).toEqual({ w.A })
			-- none left: refused before any write
			t.expect(select(2, w.Core:Use(w.A, "QuestReroll", 1))).toEqual({ Ok = false, Reason = R.NotEnough, ItemId = "QuestReroll" })
			t.expect(w.Writes).toBe(1)
		end)

		t.it("refuses NoSlot for a slot that isn't 1..3 and QuestDone for a finished quest (nothing spent)", function()
			local w = world()
			local slots: { any } = { { V = nil }, { V = 0 }, { V = 4 }, { V = 1.5 }, { V = "1" } }
			for _, case in slots do
				local ok, result = w.Core:Use(w.A, "QuestReroll", case.V)
				t.expect(ok).toBe(false)
				t.expect(result.Reason).toBe(R.NoSlot)
			end
			stored(w).Quests.Slots[1].Paid = true
			stored(w).Quests.Slots[1].Progress = 15
			t.expect(select(2, w.Core:Use(w.A, "QuestReroll", 1))).toEqual({ Ok = false, Reason = R.QuestDone, ItemId = "QuestReroll", Slot = 1 })
			stored(w).Quests.Slots[2].Progress = 25 -- reached but not paid yet: the write pays it first, then it's done
			t.expect(select(2, w.Core:Use(w.A, "QuestReroll", 2)).Reason).toBe(R.QuestDone)
			t.expect(stored(w).Consumables.QuestReroll).toBe(1)
			t.expect(stored(w).Quests.Slots[3].Template).toBe("Turf")
		end)

		t.it("NoQuests while quests are off, Error without QuestService, NotEnough when the write finds none", function()
			local w = world()
			w.QuestConfig.Enabled = false
			t.expect(select(2, w.Core:Use(w.A, "QuestReroll", 3)).Reason).toBe(R.NoQuests)
			w.QuestConfig.Enabled = true
			w.NoQuests = true
			t.expect(select(2, w.Core:Use(w.A, "QuestReroll", 3)).Reason).toBe(R.Error)
			w.NoQuests = false
			-- the pay step re-checks inside the write: a count that dropped to 0 meanwhile cancels the reroll
			local ok, why = w.Tracker:RerollWith(w.A, 3, function(profile: any): string?
				profile.Consumables.QuestReroll = 0
				return ConsumableCore.take(profile, "QuestReroll")
			end)
			t.expect(ok).toBe(false)
			t.expect(why).toBe(R.NotEnough)
			t.expect(stored(w).Quests.Slots[3].Template).toBe("Turf")
			t.expect(select(2, w.Tracker:RerollWith(w.A, 3, nil :: any))).toBe("BadArgs")
		end)
	end)

	t.describe("HandleUseRequest (RequestUseItem)", function()
		t.it("answers the player with Notify UseItemResult: Data = the result, Text = the refusal line", function()
			local w = world()
			local result = w.Core:HandleUseRequest(w.A, { ItemId = "CoinBoost" })
			t.expect(#w.Sent).toBe(1)
			t.expect(w.Sent[1].Player).toBe(w.A)
			t.expect(w.Sent[1].Payload.Kind).toBe("UseItemResult")
			t.expect(w.Sent[1].Payload.Text).toBe("")
			t.expect(w.Sent[1].Payload.Data).toBe(result)
			t.expect(keysOf(result)).toEqual({ "ItemId", "Ok", "Until" })
			local again = w.Core:HandleUseRequest(w.A, { ItemId = "CoinBoost" })
			t.expect(again).toEqual({ Ok = false, Reason = R.NotEnough, ItemId = "CoinBoost" })
			t.expect(w.Sent[2].Payload.Text).toBe("You don't have any 2× Coin Boost")
			local reroll = w.Core:HandleUseRequest(w.A, { ItemId = "QuestReroll", Slot = 2 })
			t.expect(keysOf(reroll)).toEqual({ "ItemId", "Ok", "Slot" })
			local noSlot = w.Core:HandleUseRequest(w.A, { ItemId = "XpBoost", Slot = 2 })
			t.expect(noSlot.Ok).toBe(true) -- a boost ignores Slot
			t.expect(#w.Reports).toBe(0)
		end)

		t.it("reports an unknown id (Low) and never raises on a malformed payload", function()
			local w = world()
			w.Core:HandleUseRequest(w.A, { ItemId = "QaNoSuchItem", Slot = 99 })
			t.expect(#w.Reports).toBe(1)
			t.expect(w.Reports[1].Category).toBe("Inventory.UseItem")
			t.expect(w.Reports[1].Severity).toBe("Low")
			t.expect(w.Reports[1].Detail).toBe("Unknown: QaNoSuchItem")
			t.expect(w.Sent[1].Payload.Text).toBe(M.Unknown)
			local payloads: { any } = { { V = nil }, { V = 5 }, { V = "x" }, { V = {} }, { V = { ItemId = 7 } } }
			for _, case in payloads do
				local ok, result = pcall(w.Core.HandleUseRequest, w.Core, w.A, case.V)
				t.expect(ok).toBe(true)
				t.expect(result.Reason).toBe(R.Unknown)
			end
			t.expect(w.Writes).toBe(0)
		end)

		t.it("every reason has a line", function()
			for _, reason in R do
				t.expect(#ConsumableCore.messageOf(reason, "XpBoost") > 0).toBe(true)
			end
			t.expect(ConsumableCore.messageOf(nil)).toBe("")
		end)
	end)

	t.describe("quest completions give the slot's consumable (QuestTracker)", function()
		t.it("slot i pays QuestRewards[i] in the completion's own write; the Notify carries Item", function()
			local w = world()
			stored(w).Consumables = {}
			stored(w).Quests.Slots[1].Progress = 14
			local done = w.Tracker:Feed(w.A, { { Source = "Splat", WeaponId = "InkAK" } })
			t.expect(#done).toBe(1)
			t.expect(done[1].Item).toBe("XpBoost")
			t.expect(stored(w).Consumables).toEqual({ XpBoost = 1 })
			t.expect(stored(w).Currency).toBe(250)
			t.expect(w.Writes).toBe(1)
			t.expect(w.Completed[1].Item).toBe("XpBoost")
			t.expect(w.Notes[1].Data.Item).toBe("XpBoost")
			t.expect((w.Tracker:Complete(w.A, 3))).toBe(true)
			t.expect(stored(w).Consumables).toEqual({ XpBoost = 1, QuestReroll = 1 })
			t.expect(w.Notes[2].Data.Item).toBe("QuestReroll")
			t.expect(w.Notes[2].Data.Slot).toBe(3)
		end)

		t.it("gives nothing (and the Notify has no Item) while the profile has no Consumables (before v10)", function()
			local w = world()
			stored(w).Consumables = nil
			t.expect((w.Tracker:Complete(w.A, 2))).toBe(true)
			t.expect(stored(w).Consumables).toBeNil()
			t.expect(stored(w).Currency).toBe(500)
			t.expect(w.Completed[1].Item).toBeNil()
			t.expect(keysOf(w.Notes[1].Data)).toEqual({ "CombatantId", "Reward", "Slot", "Tier", "UserId", "Week" })
		end)

		t.it("stops at MaxOwned (no Item)", function()
			local w = world()
			stored(w).Consumables = { CoinBoost = ConsumableConfig.MaxOwned }
			w.Tracker:Complete(w.A, 2)
			t.expect(stored(w).Consumables.CoinBoost).toBe(ConsumableConfig.MaxOwned)
			t.expect(w.Completed[1].Item).toBeNil()
		end)
	end)

	t.describe("match rewards with boosts (Progression)", function()
		local function grant(boosts: { [string]: number }?): (any, any, { any })
			local profile: any = ProfileSchema.new(NOW - 1000)
			profile.Boosts = boosts
			local player = { UserId = 5001, Name = "Booster" }
			local sent: { any } = {}
			local progression = Progression.new({
				Data = {
					GetView = function(_player: any): any
						return nil
					end,
					Update = function(_player: any, mutator: (any) -> ()): (boolean, string?)
						mutator(profile)
						return true, nil
					end,
				},
				ResolvePlayer = function(id: number): any
					return if id == 1 then player else nil
				end,
				SendReward = function(_player: any, payload: any)
					table.insert(sent, payload)
				end,
				Now = function(): number
					return NOW
				end,
			})
			local reports = progression:GrantMatchRewards({
				MatchId = "boost-1",
				ModeId = "TurfWar",
				MapId = "SpecArena",
				DurationPlayed = 180,
				Winner = { Kind = "Team", TeamId = 2, Reason = "Most turf" },
				Teams = { { TeamId = 1, Score = 0.4, TurfFraction = 0.4 }, { TeamId = 2, Score = 0.6, TurfFraction = 0.6 } },
				Combatants = {
					{ CombatantId = 1, TeamId = 1, Score = 0, Kills = 0, Deaths = 3, Assists = 0, TurfPoints = 0, Medals = {} },
				},
			})
			return reports[1], profile, sent
		end

		t.it("x1 without boosts (and with an ended one)", function()
			local report, profile, sent = grant(nil)
			t.expect(report.Xp).toBe(500)
			t.expect(report.Currency).toBe(80)
			t.expect(report.XpBoost).toBe(0)
			t.expect(report.CoinBoost).toBe(0)
			t.expect(profile.Xp).toBe(500)
			t.expect(profile.Currency).toBe(80)
			for _, line in sent[1].Lines do
				t.expect(line.Label).never.toBe(ConsumableConfig.XpBoostLabel)
			end
			local ended = grant({ Xp = NOW, Coins = NOW - 1 })
			t.expect(ended.Xp).toBe(500)
			t.expect(ended.Currency).toBe(80)
		end)

		t.it("2× XP and 2× coins while the boosts run; the extra XP is one more line, the lines sum to Xp", function()
			local report, profile, sent = grant({ Xp = NOW + 60, Coins = NOW + 60 })
			t.expect(report.Xp).toBe(1000)
			t.expect(report.Currency).toBe(160)
			t.expect(report.XpBoost).toBe(500)
			t.expect(report.CoinBoost).toBe(80)
			t.expect(profile.Xp).toBe(1000)
			t.expect(profile.TotalXp).toBe(1000)
			t.expect(profile.Currency).toBe(160)
			t.expect(profile.RecentMatches[1].Xp).toBe(1000)
			t.expect(profile.RecentMatches[1].Currency).toBe(160)
			local payload = sent[1]
			t.expect(payload.Xp).toBe(1000)
			t.expect(payload.Currency).toBe(160)
			local total = 0
			for _, line in payload.Lines do
				total += line.Amount
			end
			t.expect(total).toBe(1000)
			t.expect(payload.Lines[#payload.Lines]).toEqual({ Label = ConsumableConfig.XpBoostLabel, Amount = 500 })
		end)

		t.it("each boost doubles only its own reward", function()
			local coinsOnly = grant({ Coins = NOW + 60 })
			t.expect(coinsOnly.Xp).toBe(500)
			t.expect(coinsOnly.Currency).toBe(160)
			local _, _, plain = grant(nil)
			local xpOnly, _, sent = grant({ Xp = NOW + 60 })
			t.expect(xpOnly.Xp).toBe(1000)
			t.expect(xpOnly.Currency).toBe(80)
			t.expect(#sent[1].Lines).toBe(#plain[1].Lines + 1)
		end)
	end)

	t.describe("the unit and the shared contract", function()
		t.it("is a loader unit with the contract API; RequestUseItem is registered only while declared", function()
			local unit = require(ConsumableFolder) :: any
			t.expect(unit.Name).toBe("ConsumableService")
			t.expect(unit.Dependencies).toEqual({ "DataService", "QuestService", "SecurityService" })
			for _, fn in { "Init", "Start", "Stop", "Give", "Count", "Use", "BoostActive", "Multiplier" } do
				t.expect(type(unit[fn])).toBe("function")
			end
			local source = (ConsumableFolder :: any).Source
			t.expect(string.find(source, "(Remotes :: any)[REQUEST] ~= nil", 1, true)).never.toBeNil()
			t.expect(string.find(source, 'local REQUEST = "RequestUseItem"', 1, true)).never.toBeNil()
			local quest = require(Services.QuestService) :: any
			t.expect(type(quest.RerollWith)).toBe("function")
		end)

		t.it("the admin `item` command: giveitem / consumable, Data 436, players + item (ids, all) + amount 1..100", function()
			local module = Services.AdminService.Commands:FindFirstChild("item")
			t.expect(module).never.toBeNil()
			local def = require(module :: any) :: any
			t.expect(def.Name).toBe("item")
			t.expect(def.Aliases).toEqual({ "giveitem", "consumable" })
			t.expect(def.Group).toBe("Data")
			t.expect(def.Order).toBe(436)
			t.expect(def.Args[2].Options.Choices).toEqual({ "XpBoost", "CoinBoost", "QuestReroll", "all" })
			t.expect(def.Args[3].Options).toEqual({ Min = 1, Max = ConsumableConfig.MaxGive, Integer = true, Presets = { 1, 5, 10, 25 } })
			local gives: { any } = {}
			local service = {
				Give = function(_self: any, player: any, itemId: string, count: number): (boolean, any, number?)
					table.insert(gives, { player.Name, itemId, count })
					return true, count, if itemId == "CoinBoost" then 0 else count
				end,
			}
			local function ctx(): any
				local c: any = { IsStudio = false, Services = { ConsumableService = service } }
				local function fmt(f: string, ...: any): string
					return if select("#", ...) == 0 then f else string.format(f, ...)
				end
				function c.Ok(f: string, ...: any): any
					return { Ok = true, Text = fmt(f, ...) }
				end
				function c.Fail(f: string, ...: any): any
					return { Ok = false, Text = fmt(f, ...) }
				end
				function c.Lines(text: string, lines: { string }): any
					return { Ok = true, Text = text, Lines = lines }
				end
				function c.Describe(targets: any): string
					local list = if targets.Kind ~= nil then { targets } else targets
					return if #list == 1 then list[1].Name else string.format("%d players", #list)
				end
				return c
			end
			local alice = { UserId = 3001, Name = "Alice" }
			local target = { Kind = "Player", Player = alice, UserId = 3001, Name = "Alice" }
			t.expect(def.Run(ctx(), { target }, "XpBoost", 3).Text).toBe("Gave 3 × 2× XP Boost to Alice")
			t.expect(gives[1]).toEqual({ "Alice", "XpBoost", 3 })
			local all = def.Run(ctx(), { target }, "all", 2)
			t.expect(all.Text).toBe("Gave 2 × each item to Alice (2× Coin Boost at the 999 cap)")
			t.expect(#gives).toBe(4)
			t.expect(def.Run(ctx(), { target }, "Nope", 1).Text).toBe("Pick an item")
			t.expect(def.Run(ctx(), { target }, "XpBoost", 101).Text).toBe("Pick an amount from 1 to 100")
			t.expect(def.Run(ctx(), {}, "XpBoost", 1).Text).toBe("Pick at least one player")
			local source = (module :: any).Source
			t.expect(string.find(source, "Fire%(") == nil).toBe(true)
			t.expect(string.find(source, "Shared%.Networking") == nil).toBe(true)
		end)

		local definition = (Remotes :: any).RequestUseItem
		if definition == nil then
			t.skip("Remotes.RequestUseItem (lands with the shared hunks)", function() end)
		else
			t.it("Remotes.RequestUseItem: reliable c2s UseItemRequest owned by ConsumableService, burst 3 at 1/s", function()
				t.expect(definition.Direction).toBe("ClientToServer")
				t.expect(definition.Reliability).toBe("Reliable")
				t.expect(definition.Owner).toBe("ConsumableService")
				t.expect(definition.Payload).toBe("UseItemRequest")
				t.expect(definition.RateLimit.Burst).toBe(3)
				t.expect(definition.RateLimit.PerSecond).toBe(1)
			end)
		end

		local validator = (RequestSchemas.Validators :: any).RequestUseItem
		if validator == nil then
			t.skip("RequestSchemas.RequestUseItem (lands with the shared hunks)", function() end)
		else
			t.it("RequestSchemas.RequestUseItem: an id and an optional whole Slot 1..3, nothing else", function()
				for _, good in { { ItemId = "XpBoost" }, { ItemId = "QuestReroll", Slot = 3 }, { ItemId = "QaNoSuchItem", Slot = 1 } } do
					t.expect((validator(good))).toBe(true)
				end
				for _, bad in {
					{},
					{ Slot = 1 },
					{ ItemId = "" },
					{ ItemId = string.rep("A", 65) },
					{ ItemId = 7 },
					{ ItemId = "QuestReroll", Slot = 0 },
					{ ItemId = "QuestReroll", Slot = 4 },
					{ ItemId = "QuestReroll", Slot = 1.5 },
					{ ItemId = "QuestReroll", Slot = "1" },
					{ ItemId = "XpBoost", Count = 2 },
				} do
					t.expect((validator(bad))).never.toBe(true)
				end
			end)
		end

		local fresh: any = ProfileSchema.new(NOW)
		if type(fresh.Consumables) ~= "table" then
			t.skip("ProfileSchema v10 Consumables / Boosts (lands with the shared hunks)", function() end)
		else
			t.it("ProfileSchema v10: new profiles start empty, the view carries copies, validate bounds them", function()
				t.expect(fresh.Consumables).toEqual({})
				t.expect(fresh.Boosts).toEqual({})
				fresh.Consumables = { XpBoost = 3 }
				fresh.Boosts = { Xp = NOW + 60 }
				t.expect((ProfileSchema.validate(fresh))).toBe(true)
				local view: any = ProfileSchema.toView(fresh)
				t.expect(view.Consumables).toEqual({ XpBoost = 3 })
				t.expect(view.Boosts).toEqual({ Xp = NOW + 60 })
				t.expect(view.Consumables ~= fresh.Consumables).toBe(true)
				-- (audit 2026-11-12, server_meta#1) an item id / boost kind this build doesn't know (a newer build's) is kept,
				-- unseen: the view lists known ones only
				fresh.Consumables = { Nope = 1 }
				fresh.Boosts = { Speed = NOW }
				t.expect((ProfileSchema.validate(fresh))).toBe(true)
				local hidden: any = ProfileSchema.toView(fresh)
				t.expect(hidden.Consumables).toEqual({})
				t.expect(hidden.Boosts).toEqual({})
				fresh.Boosts = { Xp = NOW + 60 }
				for _, bad in { { XpBoost = -1 }, { XpBoost = 1000 }, { XpBoost = 1.5 } } do
					fresh.Consumables = bad
					t.expect((ProfileSchema.validate(fresh))).toBe(false)
				end
				fresh.Consumables = {}
				for _, bad in { { Xp = -1 }, { Xp = 0.5 }, { Xp = "1" } } do
					fresh.Boosts = bad
					t.expect((ProfileSchema.validate(fresh))).toBe(false)
				end
			end)
		end
	end)
end
