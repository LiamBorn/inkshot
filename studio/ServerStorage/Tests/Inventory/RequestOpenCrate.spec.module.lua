--!strict
--[[
	Inventory/RequestOpenCrate (InkShot Inventory build, helper S, 2026-10-13; reference/inventory/build/CONTRACT.md
	"Crates", PLAN.md §6): opening crates from the Inventory, on CrateService/CrateCore over fakes (an in-memory profile
	store, a GrantCopiesAsync that runs `apply` like Inventory's, recording FireAll / Fire / Report, a fake server clock
	and placement):
	  * CrateConfig.MenuLead (1.6 s; the admin `opencrate` keeps Timing.StartDelay 0.35);
	  * Open's options.Lead (StartAt = now + Lead, the busy lock follows; a bad Lead falls back to StartDelay) and its
	    third return, the reason code: Unknown, NotInLobby, BadCount, NotEnough, Busy, Error (not loaded, no crate data,
	    a failed save, a crash);
	  * HandleOpenRequest: Open with MenuLead, then exactly one Notify CrateResult to the opener, after the CrateShow
	    broadcast: { Ok, CrateId, Count, SessionId, StartAt, End } (End = StartAt + CrateMath.duration, Koi too) or
	    { Ok = false, Reason, CrateId?, Count? } with the refusal line as Text; an unknown crate id is reported (Low);
	    a malformed payload never raises;
	  * the unit's wiring, and (once the shared hunks land) the remote entry and its RequestSchemas validator.
	Nothing here touches the real DataService, InventoryService, a remote or the Studio profile store.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local ProgressionConfig = require(ReplicatedStorage.Shared.Config.ProgressionConfig)
local Remotes = require(ReplicatedStorage.Shared.Networking.Remotes)
local RequestSchemas = require(ReplicatedStorage.Shared.Networking.RequestSchemas)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local CrateFolder = Services.CrateService
local CrateCore = require(CrateFolder.CrateCore)
local CrateRoll = require(CrateFolder.CrateRoll)
local CratePlacement = require(CrateFolder.CratePlacement)

local M = CrateCore.Messages
local R = CrateCore.Reasons
local ORIGIN = Vector3.new(0, 260, 2600)
local YAW = 0.5
local NOW = 5000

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
	return { UserId = userId, Name = name, DisplayName = name, Deployed = false }
end

local function hasCopy(data: any, itemId: string, skinId: string?): boolean
	for _, copy in data.Inventory.Items do
		if copy.ItemId == itemId and copy.SkinId == skinId then
			return true
		end
	end
	return false
end

type World = {
	Now: number,
	Profiles: { [any]: any },
	All: { any },
	Sent: { { Player: any, Payload: any } },
	Order: { string },
	Reports: { { Player: any, Category: string, Severity: string, Detail: string? } },
	FailSave: boolean,
	RollError: boolean,
	Core: CrateCore.CrateCore,
	A: any,
	C: any,
}

local function world(): World
	local w = {
		Now = NOW,
		Profiles = {},
		All = {},
		Sent = {},
		Order = {},
		Reports = {},
		FailSave = false,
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
			if not pcall(mutator, copy) then
				return false, "MutatorError"
			end
			w.Profiles[player] = copy
			return true, nil
		end,
		RequestSave = function(_player: any) end,
	}
	w.Core = CrateCore.new({
		Data = data,
		Inventory = {
			Owns = function(player: any, id: string): boolean
				local stored = w.Profiles[player]
				local skin = CrateConfig.SkinById[id]
				return stored ~= nil and skin ~= nil and hasCopy(stored, skin.ItemId, id)
			end,
			GrantCopiesAsync = function(player: any, grants: { any }, apply: (any) -> boolean): (boolean, string?, any)
				if w.FailSave then
					return false, "UpdateFailed", nil
				end
				local result = { Applied = false }
				local ok = data.Update(player, function(p: any)
					result.Applied = false
					if apply(p) == false then
						return
					end
					for _, grant in grants do
						if not hasCopy(p, grant.ItemId, grant.SkinId) then
							local id = "i" .. tostring(p.Inventory.NextId)
							p.Inventory.NextId += 1
							p.Inventory.Items[id] = { ItemId = grant.ItemId, SkinId = grant.SkinId, Serial = 0 }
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
			table.insert(w.Order, "All:" .. payload.Kind)
		end,
		Fire = function(player: any, payload: any)
			table.insert(w.Sent, { Player = player, Payload = payload })
			table.insert(w.Order, "Fire:" .. payload.Kind)
		end,
		Now = function(): number
			return w.Now
		end,
		Clock = function(): number
			return 1791500000
		end,
		NewRandom = function(): Random
			return Random.new(7)
		end,
		NewId = function(): string
			return "S" .. tostring(#w.All + 1)
		end,
		Place = function(_player: any, count: number, crateId: string?): any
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
			return { w.A, w.C }
		end,
		CurrencyMax = ProgressionConfig.CurrencyMax,
		Roll = function(crateId: string, rng: Random, rigTier: string?): any
			if w.RollError then
				error("scripted roll error")
			end
			return CrateRoll.roll(crateId, rng, rigTier)
		end,
		Report = function(player: any, category: string, severity: string, detail: string?)
			table.insert(w.Reports, { Player = player, Category = category, Severity = severity, Detail = detail })
		end,
	})
	w.A = fakePlayer(1001, "Opener")
	w.C = fakePlayer(1003, "Deployed")
	w.C.Deployed = true
	w.Profiles[w.A] = {
		Currency = 100,
		Crates = { StreetPaint = 12, NeonArcade = 0, CosmicVault = 0, KoiCrate = 3 },
		CrateLog = {},
		Inventory = { NextId = 3, Items = { i1 = { ItemId = "InkAK", Serial = 1 }, i2 = { ItemId = "InkSniper", Serial = 1 } } },
	}
	w.Profiles[w.C] = deepCopy(w.Profiles[w.A])
	return w :: World
end

local function results(w: World): { any }
	local list = {}
	for _, entry in w.Sent do
		if entry.Payload.Kind == CrateCore.ResultKind then
			table.insert(list, entry)
		end
	end
	return list
end

local function shows(w: World): { any }
	local list = {}
	for _, payload in w.All do
		if payload.Kind == CrateCore.ShowKind then
			table.insert(list, payload)
		end
	end
	return list
end

return function(t: TestKit.Context)
	t.describe("CrateConfig.MenuLead", function()
		t.it("is 1.6 s; the admin opening keeps Timing.StartDelay 0.35; Lead is capped at CrateCore.MaxLead", function()
			t.expect(CrateConfig.MenuLead).toBe(1.6)
			t.expect(CrateConfig.Timing.StartDelay).toBe(0.35)
			t.expect(CrateCore.MaxLead >= CrateConfig.MenuLead).toBe(true)
			t.expect(CrateCore.ResultKind).toBe("CrateResult")
			t.expect(R).toEqual({
				Unknown = "Unknown",
				NotInLobby = "NotInLobby",
				BadCount = "BadCount",
				NotEnough = "NotEnough",
				Busy = "Busy",
				Error = "Error",
				Restricted = "Restricted", -- (audit 2026-11-12, D5) a paid crate where paid random items are restricted
			})
		end)
	end)

	t.describe("Open options.Lead", function()
		t.it("StartAt = now + Lead and the busy lock lasts until StartAt + duration", function()
			local w = world()
			local ok, data = w.Core:Open(w.A, "StreetPaint", 2, { Lead = CrateConfig.MenuLead })
			t.expect(ok).toBe(true)
			t.expect(data.StartAt).toBeCloseTo(NOW + 1.6, 1e-9)
			local length = CrateMath.duration(2, data.Best, "StreetPaint")
			w.Now = data.StartAt + length - 0.01
			t.expect(w.Core:IsBusy(w.A)).toBe(true)
			w.Now = data.StartAt + length + 0.01
			t.expect(w.Core:IsBusy(w.A)).toBe(false)
		end)

		t.it("without options (admin opencrate) or with a bad Lead, StartAt = now + StartDelay", function()
			local cases: { any } = { { V = nil }, { V = {} }, { V = { Lead = -1 } }, { V = { Lead = 0 / 0 } }, { V = { Lead = math.huge } }, { V = { Lead = 99 } }, { V = { Lead = "1" } } }
			for _, case in cases do
				local w = world()
				local ok, data = w.Core:Open(w.A, "StreetPaint", 1, case.V)
				t.expect(ok).toBe(true)
				t.expect(data.StartAt).toBeCloseTo(NOW + CrateConfig.Timing.StartDelay, 1e-9)
			end
			local w = world()
			local _, zero = w.Core:Open(w.A, "StreetPaint", 1, { Lead = 0 })
			t.expect(zero.StartAt).toBe(NOW)
		end)

		t.it("the CrateShow payload keys are unchanged", function()
			local w = world()
			local _, data = w.Core:Open(w.A, "StreetPaint", 3, { Lead = 1.6 })
			t.expect(keysOf(data)).toEqual({ "Best", "CrateId", "DisplayName", "Items", "Origin", "Place", "Refund", "SessionId", "StartAt", "UserId", "Yaw" })
		end)
	end)

	t.describe("Open reason codes (third return)", function()
		t.it("Unknown, NotInLobby, BadCount, NotEnough, Busy, in that order, with the same lines as before", function()
			local w = world()
			t.expect({ w.Core:Open(w.A, "Nope", 1) }).toEqual({ false, M.UnknownCrate, R.Unknown })
			t.expect({ w.Core:Open(w.C, "StreetPaint", 0) }).toEqual({ false, M.Lobby, R.NotInLobby })
			for _, bad in { 0, 11, 1.5, -1, 0 / 0, "2" :: any } do
				local ok, why, code = w.Core:Open(w.A, "StreetPaint", bad)
				t.expect(ok).toBe(false)
				t.expect(why).toBe(M.Count)
				t.expect(code).toBe(R.BadCount)
			end
			t.expect({ w.Core:Open(w.A, "NeonArcade", 1) }).toEqual({ false, "You don't have any Neon Arcade Crates", R.NotEnough })
			t.expect({ w.Core:Open(w.A, "KoiCrate", 4) }).toEqual({ false, "You only have 3 Koi Crates", R.NotEnough })
			t.expect((w.Core:Open(w.A, "StreetPaint", 1))).toBe(true)
			t.expect({ w.Core:Open(w.A, "StreetPaint", 1) }).toEqual({ false, M.Busy, R.Busy })
			t.expect(#shows(w)).toBe(1)
		end)

		t.it("Error: not loaded, no crate data, a failed save, a crash; nothing is spent or shown", function()
			local w = world()
			t.expect({ w.Core:Open(fakePlayer(9, "Nobody"), "StreetPaint", 1) }).toEqual({ false, M.NotLoaded, R.Error })
			w.Profiles[w.A].Crates = nil
			t.expect({ w.Core:Open(w.A, "StreetPaint", 1) }).toEqual({ false, M.NotReady, R.Error })
			local saveFail = world()
			saveFail.FailSave = true
			t.expect({ saveFail.Core:Open(saveFail.A, "StreetPaint", 1) }).toEqual({ false, M.SaveFailed, R.Error })
			t.expect(saveFail.Profiles[saveFail.A].Crates.StreetPaint).toBe(12)
			local crash = world()
			crash.RollError = true
			t.expect({ crash.Core:Open(crash.A, "StreetPaint", 1) }).toEqual({ false, M.Failed, R.Error })
			t.expect(crash.Core:IsBusy(crash.A)).toBe(false)
			t.expect(#shows(saveFail) + #shows(crash)).toBe(0)
		end)
	end)

	t.describe("HandleOpenRequest", function()
		t.it("opens with MenuLead and answers the opener once, after the CrateShow broadcast", function()
			local w = world()
			local result = w.Core:HandleOpenRequest(w.A, { CrateId = "StreetPaint", Count = 5 })
			-- (a Legendary roll adds an All:CrateFeed between them)
			t.expect(w.Order[1]).toBe("All:CrateShow")
			t.expect(w.Order[#w.Order]).toBe("Fire:CrateResult")
			local sent = results(w)
			t.expect(#sent).toBe(1)
			t.expect(sent[1].Player).toBe(w.A)
			local payload = sent[1].Payload
			t.expect(payload.Text).toBe("")
			t.expect(payload.Data).toBe(result)
			-- (audit 2026-11-14, round 6: client_ui_meta#32) Balance: the coins after the open
			t.expect(keysOf(result)).toEqual({ "Balance", "Count", "CrateId", "End", "Ok", "SessionId", "StartAt" })
			local show = shows(w)[1].Data
			t.expect(result.Ok).toBe(true)
			t.expect(result.CrateId).toBe("StreetPaint")
			t.expect(result.Count).toBe(5)
			t.expect(result.SessionId).toBe(show.SessionId)
			t.expect(result.StartAt).toBe(show.StartAt)
			t.expect(result.StartAt).toBeCloseTo(NOW + CrateConfig.MenuLead, 1e-9)
			t.expect(result.End).toBeCloseTo(show.StartAt + CrateMath.duration(5, show.Best, "StreetPaint"), 1e-9)
			t.expect(w.Profiles[w.A].Crates.StreetPaint).toBe(7)
			-- (audit 2026-11-14, round 6: client_ui_meta#32) the balance is the stored coins after the open, duplicate refunds included
			t.expect(result.Balance).toBe(w.Profiles[w.A].Currency)
			t.expect(result.Balance >= 100).toBe(true)
			-- the busy lock ends with the show
			w.Now = result.End - 0.01
			t.expect(w.Core:IsBusy(w.A)).toBe(true)
			w.Now = result.End + 0.01
			t.expect(w.Core:IsBusy(w.A)).toBe(false)
		end)

		t.it("End follows the crate's own show length (Koi)", function()
			local w = world()
			local result = w.Core:HandleOpenRequest(w.A, { CrateId = "KoiCrate", Count = 2 })
			local show = shows(w)[1].Data
			t.expect(result.End).toBeCloseTo(show.StartAt + CrateMath.duration(2, show.Best, "KoiCrate"), 1e-9)
			t.expect(result.End - result.StartAt > CrateMath.duration(2, show.Best, "StreetPaint")).toBe(true)
		end)

		t.it("answers every refusal with its reason and line, and shows nothing", function()
			local w = world()
			local cases = {
				{ { CrateId = "Nope", Count = 1 }, R.Unknown, M.UnknownCrate },
				{ { CrateId = "StreetPaint", Count = 11 }, R.BadCount, M.Count },
				{ { CrateId = "NeonArcade", Count = 1 }, R.NotEnough, "You don't have any Neon Arcade Crates" },
			}
			for _, case in cases do
				local result = w.Core:HandleOpenRequest(w.A, case[1])
				t.expect(result.Ok).toBe(false)
				t.expect(result.Reason).toBe(case[2])
				t.expect(keysOf(result)).toEqual({ "Count", "CrateId", "Ok", "Reason" })
				local last = results(w)[#results(w)].Payload
				t.expect(last.Text).toBe(case[3])
				t.expect(last.Data).toBe(result)
			end
			local deployed = w.Core:HandleOpenRequest(w.C, { CrateId = "StreetPaint", Count = 1 })
			t.expect(deployed.Reason).toBe(R.NotInLobby)
			t.expect(results(w)[#results(w)].Player).toBe(w.C)
			t.expect(#shows(w)).toBe(0)
			w.Core:HandleOpenRequest(w.A, { CrateId = "StreetPaint", Count = 1 })
			local busy = w.Core:HandleOpenRequest(w.A, { CrateId = "StreetPaint", Count = 1 })
			t.expect(busy.Reason).toBe(R.Busy)
			t.expect(results(w)[#results(w)].Payload.Text).toBe(M.Busy)
			t.expect(#shows(w)).toBe(1)
		end)

		t.it("reports an unknown crate id (Low) and nothing else", function()
			local w = world()
			w.Core:HandleOpenRequest(w.A, { CrateId = "QaNoSuchCrate", Count = 1 })
			w.Core:HandleOpenRequest(w.A, { CrateId = "NeonArcade", Count = 1 })
			w.Core:HandleOpenRequest(w.A, { CrateId = "StreetPaint", Count = 99 })
			t.expect(#w.Reports).toBe(1)
			t.expect(w.Reports[1].Player).toBe(w.A)
			t.expect(w.Reports[1].Category).toBe("Crates.Open")
			t.expect(w.Reports[1].Severity).toBe("Low")
			t.expect(w.Reports[1].Detail).toBe("Unknown: QaNoSuchCrate")
		end)

		t.it("never raises on a malformed payload (the validator drops these before the handler)", function()
			local w = world()
			local payloads: { any } = { { V = nil }, { V = 5 }, { V = "x" }, { V = {} }, { V = { CrateId = 7, Count = "1" } }, { V = { CrateId = "StreetPaint", Count = 0 / 0 } } }
			for _, case in payloads do
				local ok, result = pcall(w.Core.HandleOpenRequest, w.Core, w.A, case.V)
				t.expect(ok).toBe(true)
				t.expect(result.Ok).toBe(false)
			end
			t.expect(#results(w)).toBe(6)
			t.expect(#shows(w)).toBe(0)
		end)
	end)

	t.describe("the unit and the shared contract", function()
		t.it("CrateService registers RequestOpenCrate (MenuLead through HandleOpenRequest) only while it is declared", function()
			local unit = require(CrateFolder) :: any
			t.expect(table.find(unit.Dependencies, "SecurityService")).never.toBeNil()
			local source = (CrateFolder :: any).Source
			t.expect(string.find(source, "(Remotes :: any)[OPEN_REQUEST] ~= nil", 1, true)).never.toBeNil()
			t.expect(string.find(source, "current:HandleOpenRequest(player, payload)", 1, true)).never.toBeNil()
			t.expect(string.find(source, "task.spawn", 1, true)).never.toBeNil()
		end)

		local definition = (Remotes :: any).RequestOpenCrate
		if definition == nil then
			t.skip("Remotes.RequestOpenCrate (lands with the shared hunks)", function() end)
		else
			t.it("Remotes.RequestOpenCrate: reliable c2s OpenCrateRequest owned by CrateService, burst 2 at 0.67/s", function()
				t.expect(definition.Direction).toBe("ClientToServer")
				t.expect(definition.Reliability).toBe("Reliable")
				t.expect(definition.Owner).toBe("CrateService")
				t.expect(definition.Payload).toBe("OpenCrateRequest")
				t.expect(definition.RateLimit.Burst).toBe(2)
				t.expect(definition.RateLimit.PerSecond).toBe(0.67)
			end)
		end

		local validator = (RequestSchemas.Validators :: any).RequestOpenCrate
		if validator == nil then
			t.skip("RequestSchemas.RequestOpenCrate (lands with the shared hunks)", function() end)
		else
			t.it("RequestSchemas.RequestOpenCrate: an id and a whole Count 1..10, nothing else", function()
				for _, good in { { CrateId = "StreetPaint", Count = 1 }, { CrateId = "KoiCrate", Count = 10 }, { CrateId = "QaNoSuchCrate", Count = 5 } } do
					t.expect((validator(good))).toBe(true)
				end
				for _, bad in {
					{ CrateId = "StreetPaint" },
					{ Count = 1 },
					{ CrateId = "StreetPaint", Count = 0 },
					{ CrateId = "StreetPaint", Count = 11 },
					{ CrateId = "StreetPaint", Count = 1.5 },
					{ CrateId = "StreetPaint", Count = 0 / 0 },
					{ CrateId = "", Count = 1 },
					{ CrateId = string.rep("A", 65), Count = 1 },
					{ CrateId = 7, Count = 1 },
					{ CrateId = "StreetPaint", Count = 1, Lead = 0 },
				} do
					t.expect((validator(bad))).never.toBe(true)
				end
			end)
		end
	end)
end
