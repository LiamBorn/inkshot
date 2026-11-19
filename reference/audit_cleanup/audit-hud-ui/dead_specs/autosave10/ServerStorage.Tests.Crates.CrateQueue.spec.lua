--!strict
--[[
	Crates/CrateQueue (Lobby Minimal C11, lm-crates 2026-10-29; reference/lobby_minimal/screens/crates/NOTES.md C11, build
	record reference/lobby_minimal/build/crates/CHANGES.md): CrateCore with deps.QueueMax. The opener reads the results in
	the 2-D frame and may open more at once: a new opening while their plate show runs is accepted and queued behind it
	(StartAt = that show's end), one queued show at most (refused while the queue ends more than QueueMax from now), a
	save in progress still refuses, someone else is never held up, admin previews never queue, and QueueMax 0 / nil is
	exactly the old one-opening lock (CrateService.spec keeps covering that). CrateService passes CrateConfig.QueueMax.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig) :: any
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath) :: any
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CrateCore = require(ServerScriptService.Server.Services.CrateService.CrateCore) :: any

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

local function world(queueMax: number?): any
	local w: any = { Now = 5000, Profiles = {}, All = {}, Ids = 0, DuringSave = nil }
	local data = {
		GetData = function(player: any): any
			return deepCopy(w.Profiles[player])
		end,
		Update = function(player: any, mutator: (any) -> ()): (boolean, string?)
			local copy = deepCopy(w.Profiles[player])
			mutator(copy)
			w.Profiles[player] = copy
			return true, nil
		end,
		RequestSave = function(_player: any) end,
	}
	w.Core = CrateCore.new({
		Data = data,
		Inventory = {
			Owns = function(_player: any, _id: string): boolean
				return false
			end,
			GrantCopiesAsync = function(player: any, _grants: { any }, apply: (any) -> boolean): (boolean, string?, any)
				local ok = data.Update(player, function(p: any)
					if w.DuringSave ~= nil then
						local during = w.DuringSave
						w.DuringSave = nil
						during()
					end
					apply(p)
				end)
				return ok, nil, { Applied = true, Keys = {} }
			end,
		},
		FireAll = function(payload: any)
			table.insert(w.All, payload)
		end,
		Fire = function(_player: any, _payload: any) end,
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
			w.Ids += 1
			return "Q" .. w.Ids
		end,
		Place = function(_player: any, _count: number, _crateId: string?): any
			return { Place = "Pedestal", Yaw = 0 }
		end,
		IsDeployed = function(_player: any): boolean
			return false
		end,
		Players = function(): { any }
			return {}
		end,
		CurrencyMax = 10 ^ 9,
		QueueMax = queueMax,
	})
	w.A = { UserId = 1001, Name = "Opener", DisplayName = "Opener" }
	w.B = { UserId = 1002, Name = "Other", DisplayName = "Other" }
	for _, p in { w.A, w.B } do
		w.Profiles[p] = {
			Currency = 100,
			Crates = { StreetPaint = 20, NeonArcade = 0, CosmicVault = 0, KoiCrate = 0 },
			CrateLog = {},
			Inventory = { NextId = 1, Items = {} },
		}
	end
	return w
end

local function duration(data: any): number
	return CrateMath.duration(#data.Items, data.Best, data.CrateId)
end

return function(t: TestKit.Context)
	t.describe("CrateCore queue (Lobby Minimal C11)", function()
		t.it("CrateConfig.QueueMax is 12 s: one queued show (a ×5 or ×10 show lasts less than that)", function()
			t.expect(CrateConfig.QueueMax).toBe(12)
			t.expect(CrateMath.duration(10, 6, "KoiCrate") < CrateConfig.QueueMax).toBe(true)
		end)

		t.it("queues a new opening behind the running plate show: StartAt = its end", function()
			local w = world(12)
			local ok1, first = w.Core:Open(w.A, "StreetPaint", 5, { Lead = CrateConfig.MenuLead })
			t.expect(ok1).toBe(true)
			t.expect(first.StartAt).toBeCloseTo(5000 + CrateConfig.MenuLead, 1e-9)
			w.Now += 3.4 -- the frame's summary is up
			t.expect(w.Core:IsBusy(w.A)).toBe(true) -- the plate is still busy
			local ok2, second = w.Core:Open(w.A, "StreetPaint", 2, { Lead = CrateConfig.MenuLead })
			t.expect(ok2).toBe(true)
			t.expect(second.StartAt).toBeCloseTo(first.StartAt + duration(first), 1e-9)
			t.expect(w.Profiles[w.A].Crates.StreetPaint).toBe(13)
			-- both shows broadcast now (the second one's StartAt is in the future), each kept to its own end
			local sessions = w.Core:Sessions()
			t.expect(#sessions).toBe(2)
		end)

		t.it("refuses a third opening while the queue ends more than QueueMax from now, then lets it in", function()
			local w = world(12)
			local _, first = w.Core:Open(w.A, "StreetPaint", 5, { Lead = CrateConfig.MenuLead })
			local _, second = w.Core:Open(w.A, "StreetPaint", 5, { Lead = CrateConfig.MenuLead })
			local queueEnd = second.StartAt + duration(second)
			t.expect(queueEnd - w.Now > 12).toBe(true)
			local ok3, why = w.Core:Open(w.A, "StreetPaint", 1, { Lead = CrateConfig.MenuLead })
			t.expect(ok3).toBe(false)
			t.expect(why).toBe(CrateCore.Messages.Busy)
			t.expect(w.Core:QueueFull(w.A)).toBe(true)
			w.Now = queueEnd - 11.9
			t.expect(w.Core:QueueFull(w.A)).toBe(false)
			local ok4, third = w.Core:Open(w.A, "StreetPaint", 1, { Lead = CrateConfig.MenuLead })
			t.expect(ok4).toBe(true)
			t.expect(third.StartAt).toBeCloseTo(queueEnd, 1e-9)
			t.expect(first.StartAt < second.StartAt and second.StartAt < third.StartAt).toBe(true)
		end)

		t.it("never holds anyone else up, and a past show doesn't delay the next one", function()
			local w = world(12)
			local _, mine = w.Core:Open(w.A, "StreetPaint", 5, { Lead = CrateConfig.MenuLead })
			local okB, theirs = w.Core:Open(w.B, "StreetPaint", 1, { Lead = CrateConfig.MenuLead })
			t.expect(okB).toBe(true)
			t.expect(theirs.StartAt).toBeCloseTo(w.Now + CrateConfig.MenuLead, 1e-9)
			w.Now = mine.StartAt + duration(mine) + 1
			local _, later = w.Core:Open(w.A, "StreetPaint", 1, { Lead = CrateConfig.MenuLead })
			t.expect(later.StartAt).toBeCloseTo(w.Now + CrateConfig.MenuLead, 1e-9)
		end)

		t.it("still refuses while an opening is saving", function()
			local w = world(12)
			local nested: any = nil
			w.DuringSave = function()
				nested = table.pack(w.Core:Open(w.A, "StreetPaint", 1))
			end
			t.expect((w.Core:Open(w.A, "StreetPaint", 1))).toBe(true)
			t.expect(nested[1]).toBe(false)
			t.expect(nested[2]).toBe(CrateCore.Messages.Busy)
		end)

		t.it("QueueMax 0 / nil is the old lock: one opening per player until its show ends", function()
			for _, case in { { QueueMax = 0 }, {} :: { QueueMax: number? } } do
				local w = world(case.QueueMax)
				local _, first = w.Core:Open(w.A, "StreetPaint", 2)
				t.expect(select(2, w.Core:Open(w.A, "StreetPaint", 1))).toBe(CrateCore.Messages.Busy)
				w.Now = first.StartAt + duration(first) + 0.01
				local ok, later = w.Core:Open(w.A, "StreetPaint", 1)
				t.expect(ok).toBe(true)
				t.expect(later.StartAt).toBeCloseTo(w.Now + CrateConfig.Timing.StartDelay, 1e-9)
			end
		end)
	end)
end
