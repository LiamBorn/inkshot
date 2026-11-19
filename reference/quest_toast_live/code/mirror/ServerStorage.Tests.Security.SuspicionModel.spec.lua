--!strict
--[[
	SuspicionModel (Chat 24): weights, classes, decay, burst collapse, lag tolerance, join grace, flood
	promotion, levels with hysteresis, the evidence gate on kicks — and scenario runs of the shipped
	SecurityConfig: honest players on bad connections are never punished, cheaters are.
	Pure module: runs in Edit mode and in the live VM alike.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local SecurityConfig = require(ReplicatedStorage.Shared.Config.SecurityConfig)
local SuspicionModel = require(ServerScriptService.Server.Services.SecurityService.SuspicionModel)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Model = SuspicionModel.Model
type Entry = SuspicionModel.Entry

-- A simple policy with round numbers for the mechanics tests.
local function testPolicy(overrides: { [string]: any }?): SuspicionModel.Policy
	local base = SuspicionModel.mergePolicy(SecurityConfig, {
		HalfLife = 10,
		SeverityWeights = { Info = 0, Low = 1, Medium = 4, High = 10 },
		Classes = {
			Lag = { Multiplier = 0.5, LagSensitive = true, Hard = false, Cap = 1e9, Promotable = false },
			Noise = { Multiplier = 0.5, LagSensitive = true, Hard = false, Cap = 1e9, Promotable = true },
			Plausibility = { Multiplier = 1, LagSensitive = true, Hard = true, Promotable = true },
			Integrity = { Multiplier = 2, LagSensitive = false, Hard = true, Promotable = false },
		},
		Categories = { ["T.Lag"] = "Lag", ["T.Noise"] = "Noise", ["T.Plaus"] = "Plausibility", ["T.Int"] = "Integrity" },
		Incidents = { Window = 2, CountedReports = 3, SustainWindows = 3 },
		Lag = { DiscountStartMs = 200, DiscountFullMs = 500, MinFactor = 0.25, JoinGrace = 0 },
		Levels = {
			{ Name = "Watch", Enter = 10, Exit = 5 },
			{ Name = "Throttle", Enter = 20, Exit = 12, MinDuration = 5 },
			{ Name = "Ignore", Enter = 40, Exit = 25, MinDuration = 5 },
			{ Name = "Kick", Enter = 60, MinHard = 30, Exit = 45 },
		},
	})
	return SuspicionModel.mergePolicy(base, overrides)
end

-- Feeds `category` every `interval` seconds from `from` to `to`; returns the highest level seen.
local function feed(model: Model, entry: Entry, category: string, severity: string, from: number, to: number, interval: number, ping: number?): number
	local highest = entry.Level
	local now = from
	while now < to do
		local _, level = model:Record(entry, category, severity, now, ping)
		if level > highest then
			highest = level
		end
		now += interval
	end
	return highest
end

return function(t: TestKit.Context)
	t.describe("classification and weights", function()
		t.it("classifies exact categories, then prefixes, then the default class", function()
			local model = SuspicionModel.new()
			t.expect(model:Classify("Net.Direction")).toBe("Integrity")
			t.expect(model:Classify("Net.RateLimit")).toBe("Noise")
			t.expect(model:Classify("Net.Brand.New")).toBe("Plausibility")
			t.expect(model:Classify("Character.StateOwnership")).toBe("Integrity")
			t.expect(model:Classify("Character.ClockSkew")).toBe("Lag")
			t.expect(model:Classify("Movement.State")).toBe("Lag")
			t.expect(model:Classify("Movement.Speed")).toBe("Noise")
			t.expect(model:Classify("Movement.Teleport")).toBe("Plausibility")
			t.expect(model:Classify("Weapon.FireRate")).toBe("Noise")
			t.expect(model:Classify("Weapon.Malformed")).toBe("Plausibility")
			t.expect(model:Classify("Weapon.Brand.New")).toBe("Noise")
			t.expect(model:Classify("Party.Kick")).toBe(SecurityConfig.DefaultClass)
			t.expect(model:Classify("Something.New")).toBe(SecurityConfig.DefaultClass)
		end)

		t.it("weighs severity x class multiplier; Info adds nothing; unknown severities weigh as Medium", function()
			local model = SuspicionModel.new(testPolicy())
			local entry = model:NewEntry(0)
			t.expect((model:Record(entry, "T.Plaus", "Medium", 0))).toBe(4)
			t.expect((model:Record(entry, "T.Noise", "Low", 0))).toBe(0.5)
			t.expect((model:Record(entry, "T.Int", "High", 0))).toBe(20)
			t.expect((model:Record(entry, "T.Lag", "Info", 0))).toBe(0)
			t.expect((model:Record(entry, "T.Plaus", "Bogus", 0))).toBe(4)
			t.expect(entry.Score).toBeCloseTo(28.5, 1e-9)
			t.expect(entry.Hard).toBeCloseTo(28, 1e-9) -- the Noise report is not evidence
			t.expect(entry.Total).toBe(5)
			t.expect(entry.Counts["T.Plaus"]).toBe(2)
		end)
	end)

	t.describe("decay", function()
		t.it("halves the score every HalfLife seconds and ignores a clock that goes backwards", function()
			local model = SuspicionModel.new(testPolicy())
			local entry = model:NewEntry(0)
			model:Record(entry, "T.Plaus", "High", 0) -- 10
			model:Decay(entry, 10)
			t.expect(entry.Score).toBeCloseTo(5, 1e-9)
			t.expect(entry.Hard).toBeCloseTo(5, 1e-9)
			model:Decay(entry, 5)
			t.expect(entry.Score).toBeCloseTo(5, 1e-9)
			model:Decay(entry, 30)
			t.expect(entry.Score).toBeCloseTo(1.25, 1e-9)
			model:Decay(entry, 400)
			t.expect(entry.Score).toBe(0)
		end)
	end)

	t.describe("burst collapse", function()
		t.it("counts only the first reports of a category per window (a lag spike is one incident)", function()
			local model = SuspicionModel.new(testPolicy({ HalfLife = 1e9 }))
			local entry = model:NewEntry(0)
			for index = 1, 40 do
				model:Record(entry, "T.Noise", "Low", index * 0.01)
			end
			t.expect(entry.Score).toBeCloseTo(1.5, 1e-6) -- 3 counted x 0.5
			t.expect(entry.Counts["T.Noise"]).toBe(40)
			-- another category is its own incident
			model:Record(entry, "T.Lag", "Low", 0.5)
			t.expect(entry.Score).toBeCloseTo(2, 1e-6)
			-- a new window counts again
			model:Record(entry, "T.Noise", "Low", 5)
			t.expect(entry.Score).toBeCloseTo(2.5, 1e-6)
		end)
	end)

	t.describe("lag tolerance", function()
		t.it("scales lag-sensitive weights with ping (200 ms -> x1, 350 ms -> x0.625, 500+ ms -> x0.25)", function()
			local model = SuspicionModel.new(testPolicy())
			t.expect(model:LagFactor(nil)).toBe(1)
			t.expect(model:LagFactor(80)).toBe(1)
			t.expect(model:LagFactor(200)).toBe(1)
			t.expect(model:LagFactor(350)).toBeCloseTo(0.625, 1e-9)
			t.expect(model:LagFactor(500)).toBe(0.25)
			t.expect(model:LagFactor(2000)).toBe(0.25)
			t.expect(model:LagFactor(0 / 0)).toBe(1)
			local entry = model:NewEntry(0)
			t.expect((model:Record(entry, "T.Plaus", "Medium", 0, 350))).toBeCloseTo(2.5, 1e-9)
			-- Integrity is never discounted: lag cannot make a client fire server->client remotes
			t.expect((model:Record(entry, "T.Int", "High", 0, 900))).toBe(20)
		end)

		t.it("adds nothing for lag-sensitive reports during the join grace, but still counts integrity ones", function()
			local model = SuspicionModel.new(testPolicy({ Lag = { JoinGrace = 20 } }))
			local entry = model:NewEntry(100)
			t.expect((model:Record(entry, "T.Noise", "Low", 105))).toBe(0)
			t.expect((model:Record(entry, "T.Plaus", "High", 110))).toBe(0)
			t.expect((model:Record(entry, "T.Int", "Medium", 110))).toBe(8)
			t.expect((model:Record(entry, "T.Plaus", "High", 121))).toBe(10)
			t.expect(entry.Counts["T.Noise"]).toBe(1)
		end)
	end)

	t.describe("flood promotion", function()
		t.it("turns a sustained over-limit flood into evidence, but not a single spike", function()
			local model = SuspicionModel.new(testPolicy({ HalfLife = 1e9 }))
			local spike = model:NewEntry(0)
			feed(model, spike, "T.Noise", "Low", 0, 1.9, 0.001)
			t.expect(spike.Hard).toBe(0)
			t.expect(spike.Score).toBeCloseTo(1.5, 1e-6)

			local flood = model:NewEntry(0)
			feed(model, flood, "T.Noise", "Low", 0, 20, 0.01) -- 100 per second for 20 s
			t.expect(flood.Hard).toBeGreaterThan(0)
			-- windows 1-3 are Noise (1.5 each), later windows weigh as Integrity (3 x 1 x 2 = 6 each)
			t.expect(flood.Score).toBeGreaterThan(30)
		end)

		t.it("resets the streak when the flood pauses", function()
			local model = SuspicionModel.new(testPolicy({ HalfLife = 1e9 }))
			local entry = model:NewEntry(0)
			for burst = 0, 9 do
				feed(model, entry, "T.Noise", "Low", burst * 10, burst * 10 + 1, 0.01) -- 1 s spike every 10 s
			end
			t.expect(entry.Hard).toBe(0)
		end)

		t.it("never promotes the Lag class, however long it lasts", function()
			local model = SuspicionModel.new(testPolicy({ HalfLife = 1e9 }))
			local entry = model:NewEntry(0)
			feed(model, entry, "T.Lag", "Low", 0, 30, 0.01)
			t.expect(entry.Hard).toBe(0)
		end)
	end)

	t.describe("caps", function()
		t.it("keeps one capped category under its class cap, while other categories still add", function()
			local model = SuspicionModel.new(testPolicy({
				HalfLife = 1e9,
				Classes = { Noise = { Cap = 5 } },
				Incidents = { SustainWindows = 1000 },
			}))
			local entry = model:NewEntry(0)
			feed(model, entry, "T.Noise", "Medium", 0, 120, 0.5)
			t.expect(entry.Score).toBeLessThanOrEqual(5 + 1e-6)
			t.expect(entry.Score).toBeGreaterThan(4.9)
			model:Record(entry, "T.Plaus", "Medium", 130)
			t.expect(entry.Score).toBeGreaterThan(8.9)
		end)
	end)

	t.describe("levels", function()
		t.it("goes up to the highest level whose threshold is met and fires once per change", function()
			local model = SuspicionModel.new(testPolicy({ HalfLife = 1e9 }))
			local entry = model:NewEntry(0)
			local _, level, previous = model:Record(entry, "T.Plaus1", "High", 0) -- 10
			t.expect(level).toBe(1)
			t.expect(previous).toBe(0)
			t.expect(model:LevelName(level)).toBe("Watch")
			_, level, previous = model:Record(entry, "T.Plaus2", "High", 0) -- 20 (same instant: no decay)
			t.expect(level).toBe(2)
			_, level, previous = model:Record(entry, "T.Plaus3", "High", 0) -- 30
			t.expect(level).toBe(2)
			t.expect(previous).toBe(2)
			model:Record(entry, "T.Plaus4", "High", 0) -- 40
			t.expect(entry.Level).toBe(3)
			t.expect(model:LevelName(3)).toBe("Ignore")
			t.expect(model:LevelIndex("Kick")).toBe(4)
			t.expect(model:LevelIndex("Nope")).toBeNil()
		end)

		t.it("holds a level for its MinDuration, then steps down to the highest level whose Exit is met", function()
			local model = SuspicionModel.new(testPolicy())
			local entry = model:NewEntry(0)
			for index = 1, 4 do
				model:Record(entry, "T.Plaus" .. index, "High", 0) -- 40, four categories
			end
			t.expect(entry.Level).toBe(3)
			-- 10 s later: score 20 (< Ignore exit 25, >= Throttle exit 12) -> Throttle
			local level, previous = model:Refresh(entry, 10)
			t.expect(previous).toBe(3)
			t.expect(level).toBe(2)
			-- hysteresis: 11 s after that the score is ~9.3 (< 12) but MinDuration (5 s) has passed -> Watch (exit 5)
			level = model:Refresh(entry, 21)
			t.expect(level).toBe(1)
			level = model:Refresh(entry, 40)
			t.expect(level).toBe(0)
		end)

		t.it("keeps a level while the minimum duration runs even if the score collapses", function()
			local model = SuspicionModel.new(testPolicy({ HalfLife = 0.5 }))
			local entry = model:NewEntry(0)
			model:Record(entry, "T.Plaus1", "High", 0)
			model:Record(entry, "T.Plaus2", "High", 0) -- 20 -> Throttle (MinDuration 5)
			t.expect(entry.Level).toBe(2)
			t.expect((model:Refresh(entry, 3))).toBe(2)
			t.expect((model:Refresh(entry, 5.5))).toBe(0)
		end)

		t.it("never enters Kick without enough evidence, however high the noise score", function()
			local model = SuspicionModel.new(testPolicy({
				HalfLife = 1e9,
				Classes = { Noise = { Multiplier = 50, Promotable = false } },
			}))
			local noisy = model:NewEntry(0)
			feed(model, noisy, "T.Noise", "Low", 0, 10, 0.5)
			t.expect(noisy.Score).toBeGreaterThan(100)
			t.expect(noisy.Hard).toBe(0)
			t.expect(noisy.Level).toBe(3) -- Ignore at most
			model:Record(noisy, "T.Int", "High", 10) -- +20 evidence
			model:Record(noisy, "T.Int2", "High", 10) -- default class (Plausibility): +10 -> 30 >= MinHard 30
			t.expect(noisy.Level).toBe(4)
		end)
	end)

	t.describe("snapshot and reset", function()
		t.it("summarises the top categories and forgets everything on reset", function()
			local model = SuspicionModel.new(testPolicy({ HalfLife = 1e9 }))
			local entry = model:NewEntry(0)
			for _ = 1, 5 do
				model:Record(entry, "T.Plaus", "Medium", 0)
			end
			model:Record(entry, "Net.Schema", "Medium", 0)
			model:Record(entry, "Net.Direction", "High", 0)
			local snapshot = model:Snapshot(entry, 0, 2)
			t.expect(#snapshot.Top).toBe(2)
			t.expect(snapshot.Top[1].Category).toBe("T.Plaus")
			t.expect(snapshot.Top[1].Count).toBe(5)
			t.expect(snapshot.Total).toBe(7)
			t.expect(snapshot.LevelName).toBe(model:LevelName(entry.Level))
			model:Reset(entry, 1)
			t.expect(entry.Score).toBe(0)
			t.expect(entry.Level).toBe(0)
			t.expect(entry.Total).toBe(0)
			t.expect((next(entry.Incidents))).toBeNil()
		end)
	end)

	t.describe("policy validation", function()
		t.it("rejects policies that cannot work", function()
			t.expect(function()
				SuspicionModel.new(testPolicy({ HalfLife = 0 }))
			end).toThrow("HalfLife")
			t.expect(function()
				SuspicionModel.new(testPolicy({ Levels = { { Name = "Watch", Enter = 10, Exit = 10 } } }))
			end).toThrow("Exit")
			t.expect(function()
				SuspicionModel.new(testPolicy({
					Levels = { { Name = "Watch", Enter = 10, Exit = 5 }, { Name = "Kick", Enter = 9, Exit = 1 } },
				}))
			end).toThrow("ascending")
			t.expect(function()
				SuspicionModel.new(testPolicy({ Categories = { ["X.Y"] = "Nope" } }))
			end).toThrow("unknown class")
			t.expect(function()
				SuspicionModel.new(testPolicy({ Lag = { DiscountFullMs = 100 } }))
			end).toThrow("Lag")
			t.expect(function()
				SuspicionModel.new(testPolicy({ Classes = { Noise = { Cap = -1 } } }))
			end).toThrow("Cap")
		end)

		t.it("ships a valid, frozen config with ascending levels and a kick gated on evidence", function()
			SuspicionModel.validatePolicy(SecurityConfig)
			t.expect(table.isfrozen(SecurityConfig)).toBe(true)
			local levels = SecurityConfig.Levels
			t.expect(levels[#levels].Name).toBe("Kick")
			t.expect(levels[#levels].MinHard).never.toBeNil()
			t.expect(SecurityConfig.Actions.EnforceInStudio).toBe(false)
			t.expect(SecurityConfig.Classes.Integrity.LagSensitive).toBe(false)
			t.expect(SecurityConfig.Classes.Lag.Promotable).toBe(false)
			t.expect(SecurityConfig.Classes.Lag.Hard).toBe(false)
			t.expect(SecurityConfig.Classes.Noise.Hard).toBe(false)
			-- one noisy category alone can reach Watch at most, one lag category not even that
			t.expect(SecurityConfig.Classes.Noise.Cap :: number).toBeLessThan(levels[2].Enter)
			t.expect(SecurityConfig.Classes.Lag.Cap :: number).toBeLessThan(levels[1].Enter)
		end)
	end)

	-- Scenario runs with the SHIPPED SecurityConfig (times in seconds from joining).
	t.describe("scenarios with the shipped config", function()
		local function run(scenario: (model: Model, entry: Entry) -> ()): (Model, Entry, number)
			local model = SuspicionModel.new()
			local entry = model:NewEntry(0)
			local highest = 0
			local recorder = setmetatable({}, { __index = model }) :: any
			function recorder.Record(_self: any, e: Entry, category: string, severity: string, now: number, ping: number?)
				local added, level, previous = model:Record(e, category, severity, now, ping)
				if level > highest then
					highest = level
				end
				return added, level, previous
			end
			scenario(recorder :: Model, entry)
			return model, entry, highest
		end

		t.it("an honest 350 ms player with a lag spike every 20 s for 10 minutes is never punished", function()
			local _, entry, highest = run(function(model, entry)
				for spike = 0, 29 do
					local at = 30 + spike * 20
					for index = 1, 25 do
						model:Record(entry, "Net.RateLimit", "Low", at + index * 0.01, 350)
					end
					for index = 1, 6 do
						model:Record(entry, "Weapon.ClockSkew", "Low", at + 0.3 + index * 0.02, 350)
						model:Record(entry, "Weapon.Sequence", "Low", at + 0.3 + index * 0.02, 350)
						model:Record(entry, "Character.Transition", "Info", at + 0.4, 350)
					end
					model:Record(entry, "Movement.State", "Low", at + 1, 350) -- the known NotGrounded at spawn
					if spike % 3 == 0 then
						model:Record(entry, "Movement.Teleport", "Medium", at + 1.2, 350) -- a stall over 1 s
					end
				end
			end)
			t.expect(highest).toBeLessThan(2) -- never Throttle or worse
			t.expect(entry.Hard).toBeLessThan(10)
		end)

		-- Chat 24B: a client frozen in mid-air is no longer reported at all (M2, MovementValidator.spec), so
		-- Movement.Flight is plausibility evidence: a client that keeps flying is punished.
		t.it("a client flying for 3 minutes is throttled (flight is evidence since M2 was fixed)", function()
			local _, entry, highest = run(function(model, entry)
				local now = 30
				while now < 210 do
					model:Record(entry, "Movement.Flight", "Medium", now, 120) -- every 1.5 s
					now += 1.5
				end
			end)
			t.expect(highest).toBeGreaterThanOrEqual(2)
			t.expect(entry.Hard).toBeGreaterThan(0)
		end)

		t.it("a paint replica out of sync for 30 s (state requests refused every 0.3 s) stays clean", function()
			local _, _, highest = run(function(model, entry)
				local now = 30
				while now < 60 do
					model:Record(entry, "Movement.State", "Low", now, 120)
					now += 0.3
				end
			end)
			t.expect(highest).toBe(0)
		end)

		t.it("an honest player's loading hitch at join adds nothing", function()
			local _, entry, highest = run(function(model, entry)
				for index = 1, 200 do
					model:Record(entry, "Net.RateLimit", "Low", 2 + index * 0.02)
					model:Record(entry, "Character.ClockSkew", "Low", 2 + index * 0.02)
					model:Record(entry, "Movement.Teleport", "Medium", 2 + index * 0.02)
				end
			end)
			t.expect(entry.Score).toBe(0)
			t.expect(highest).toBe(0)
		end)

		t.it("a speed hack is throttled within 20 s and kicked within 60 s, even at 350 ms ping", function()
			local model, entry, _ = run(function() end)
			local throttledAt, kickedAt = nil :: number?, nil :: number?
			local now = 30
			while now < 120 and kickedAt == nil do
				local _, level = model:Record(entry, "Movement.Speed", "Medium", now, 350)
				if throttledAt == nil and level >= 2 then
					throttledAt = now - 30
				end
				if level >= 4 then
					kickedAt = now - 30
				end
				now += 0.5
			end
			t.expect(throttledAt).never.toBeNil()
			t.expect(throttledAt :: number).toBeLessThan(20)
			t.expect(kickedAt).never.toBeNil()
			t.expect(kickedAt :: number).toBeLessThan(60)
		end)

		t.it("a client firing server->client remotes is kicked within seconds", function()
			local model, entry, _ = run(function() end)
			local highest = feed(model, entry, "Net.Direction", "High", 30, 36, 0.5)
			t.expect(highest).toBe(4)
		end)

		t.it("a sustained remote flood ends up kicked, a one-off stall never does", function()
			local model, entry, _ = run(function() end)
			local highest = feed(model, entry, "Net.RateLimit", "Low", 30, 150, 0.01)
			t.expect(highest).toBe(4)
			local stall = model:NewEntry(0)
			local stallHighest = feed(model, stall, "Net.RateLimit", "Low", 30, 32, 0.002)
			t.expect(stallHighest).toBe(0)
		end)
	end)
end
