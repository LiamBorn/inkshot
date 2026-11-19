--!strict
-- Scheduler (fixed bot tick + CPU budget) and FillPlan (match fill, difficulty names).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local Scheduler = (require :: any)(Bots:WaitForChild("Scheduler"))
local FillPlan = (require :: any)(Bots:WaitForChild("FillPlan"))

return function(t: TestKit.Context)
	t.describe("Scheduler", function()
		t.it("ticks at 30 Hz from 60 Hz frames and at every frame at 30 Hz", function()
			local scheduler = Scheduler.new(function()
				return 0
			end, 4, 30)
			local ticks, simulated = 0, 0
			for _ = 1, 600 do -- ten seconds of 60 Hz frames
				local dt = Scheduler.Accumulate(scheduler, 1 / 60)
				if dt ~= nil then
					ticks += 1
					simulated += dt
				end
			end
			t.expect(ticks).toBe(300)
			t.expect(simulated).toBeCloseTo(10, 1e-6)
			local slow = Scheduler.new(nil, 4, 30)
			local slowTicks = 0
			for _ = 1, 30 do
				if Scheduler.Accumulate(slow, 1 / 30) ~= nil then
					slowTicks += 1
				end
			end
			t.expect(slowTicks).toBe(30)
			-- A hitch simulates at most MaxDt.
			t.expect(Scheduler.Accumulate(slow, 1)).toBeCloseTo(BotConfig.Tick.MaxDt, 1e-9)
		end)

		t.it("defers optional work once the tick used its share of the budget, and measures ticks", function()
			local clock = 0
			local scheduler = Scheduler.new(function()
				return clock
			end, 4, 30)
			Scheduler.BeginTick(scheduler)
			t.expect(Scheduler.CanAffordOptional(scheduler)).toBe(true)
			local guaranteed = BotConfig.Tick.PathExpansionsMin
			t.expect(Scheduler.TakeExpansions(scheduler, guaranteed + 100)).toBe(guaranteed + 100)
			clock += 0.004 * BotConfig.Tick.OptionalWorkShare + 1e-6
			t.expect(Scheduler.CanAffordOptional(scheduler)).toBe(false)
			-- (Chat 37) past the share only the guaranteed path budget is granted, and it was used up
			t.expect(Scheduler.TakeExpansions(scheduler, 100)).toBe(0)
			clock += 0.002
			local ms = Scheduler.EndTick(scheduler)
			t.expect(ms).toBeCloseTo(3 + 2 + 0.001, 0.01)
			local stats = Scheduler.GetStats(scheduler)
			t.expect(stats.Ticks).toBe(1)
			t.expect(stats.OverBudget).toBe(1)
			t.expect(stats.Deferred).toBe(1)
			-- A cheap tick: under budget.
			Scheduler.BeginTick(scheduler)
			clock += 0.001
			Scheduler.EndTick(scheduler)
			stats = Scheduler.GetStats(scheduler)
			t.expect(stats.Ticks).toBe(2)
			t.expect(stats.OverBudget).toBe(1)
			t.expect(stats.AverageMs).toBeCloseTo((5.001 + 1) / 2, 0.01)
			t.expect(stats.MaxMs).toBeCloseTo(5.001, 0.01)
		end)

		t.it("caps the path-search expansions per tick", function()
			local scheduler = Scheduler.new(function()
				return 0
			end, 4, 30)
			Scheduler.BeginTick(scheduler)
			local budget = BotConfig.Tick.PathExpansionsPerTick
			t.expect(Scheduler.TakeExpansions(scheduler, budget - 10)).toBe(budget - 10)
			t.expect(Scheduler.TakeExpansions(scheduler, 100)).toBe(10)
			t.expect(Scheduler.TakeExpansions(scheduler, 100)).toBe(0)
			Scheduler.EndTick(scheduler)
			Scheduler.BeginTick(scheduler)
			t.expect(Scheduler.TakeExpansions(scheduler, 100)).toBe(100)
			Scheduler.EndTick(scheduler)
		end)

		-- (Chat 37) With 15 bots the agents alone passed the optional share every tick, so path searches got
		-- nothing and bots waiting for a path stood still for minutes: a share is guaranteed every tick.
		t.it("guarantees Tick.PathExpansionsMin expansions every tick, even after the optional share is spent", function()
			local clock = 0
			local scheduler = Scheduler.new(function()
				return clock
			end, 4, 30)
			local guaranteed = BotConfig.Tick.PathExpansionsMin
			t.expect(guaranteed > 0).toBe(true)
			for _ = 1, 3 do
				Scheduler.BeginTick(scheduler)
				clock += 0.010 -- an expensive tick: far past the optional share before the path searches run
				t.expect(Scheduler.CanAffordOptional(scheduler)).toBe(false)
				local first = Scheduler.TakeExpansions(scheduler, 150)
				local second = Scheduler.TakeExpansions(scheduler, guaranteed)
				t.expect(first).toBe(math.min(150, guaranteed))
				t.expect(first + second).toBe(guaranteed)
				t.expect(Scheduler.TakeExpansions(scheduler, 150)).toBe(0)
				Scheduler.EndTick(scheduler)
			end
		end)

		t.it("hands unused expansions back to the guaranteed share they came from", function()
			local clock = 0
			local scheduler = Scheduler.new(function()
				return clock
			end, 4, 30)
			local guaranteed = BotConfig.Tick.PathExpansionsMin
			Scheduler.BeginTick(scheduler)
			clock += 0.010
			local granted = Scheduler.TakeExpansions(scheduler, 150)
			-- the search finished after 20 expansions: the other 130 stay guaranteed for the next search
			Scheduler.ReturnExpansions(scheduler, granted - 20)
			local rest = 0
			while true do
				local more = Scheduler.TakeExpansions(scheduler, 50)
				if more <= 0 then
					break
				end
				rest += more
			end
			t.expect(rest).toBe(guaranteed - 20)
			Scheduler.EndTick(scheduler)
		end)
	end)

	t.describe("FillPlan", function()
		t.it("fills a Turf War 4v4 up to 8 with humans first", function()
			local turfWar = { TeamType = "Teams", TeamCount = 2, MaxPlayers = 8 }
			local capacity = FillPlan.Capacity(turfWar, nil, 8)
			t.expect(capacity).toBe(8)
			t.expect(FillPlan.BotsNeeded(capacity, 0, 0)).toBe(8)
			t.expect(FillPlan.BotsNeeded(capacity, 1, 0)).toBe(7)
			t.expect(FillPlan.BotsNeeded(capacity, 3, 2)).toBe(3)
			t.expect(FillPlan.BotsNeeded(capacity, 12, 0)).toBe(0)
			-- Team size and the map's MaxPlayers limit it.
			t.expect(FillPlan.Capacity(turfWar, 2, 8)).toBe(4)
			t.expect(FillPlan.Capacity(turfWar, nil, 6)).toBe(6)
			local ffa = { TeamType = "FreeForAll", TeamCount = 0, MaxPlayers = 8 }
			t.expect(FillPlan.Capacity(ffa, 4, nil)).toBe(8)
		end)

		t.it("balances FillTeams per team and names bots", function()
			t.expect(FillPlan.TeamDelta(4, 1, 0)).toBe(3)
			t.expect(FillPlan.TeamDelta(4, 4, 3)).toBe(0)
			t.expect(FillPlan.TeamDelta(2, 5, 2)).toBe(-2) -- only bots can be removed
			t.expect(FillPlan.TeamDelta(2, 5, 4)).toBe(-3)
			local names = BotConfig.Fill.Names
			t.expect(FillPlan.Name(1)).toBe(names[1])
			t.expect(FillPlan.Name(#names + 1)).toBe(names[1] .. " 2")
		end)

		t.it("resolves difficulty names (canonical list, INKWAVE aliases, default)", function()
			t.expect(BotConfig.DifficultyOrder).toEqual({ "Chill", "Fresh", "Fierce" })
			t.expect(FillPlan.ResolveDifficulty("Fierce")).toBe("Fierce")
			t.expect(FillPlan.ResolveDifficulty("easy")).toBe("Chill")
			t.expect(FillPlan.ResolveDifficulty("Normal")).toBe("Fresh")
			t.expect(FillPlan.ResolveDifficulty("hard")).toBe("Fierce")
			t.expect(FillPlan.ResolveDifficulty(nil)).toBe(BotConfig.DefaultDifficulty)
			t.expect(FillPlan.ResolveDifficulty("Unknown")).toBe("Fresh")
			t.expect(FillPlan.IsDifficulty("Chill")).toBe(true)
			t.expect(FillPlan.IsDifficulty("easy")).toBe(false)
		end)
	end)
end
