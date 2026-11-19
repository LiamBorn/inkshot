--!strict
-- Audit/Server (audit 2026-11-14, round 8b: the bot tick split): BotService's SPLIT_TICK (default false = today: every bot
-- of a tick on one frame; SetTickOptions { SplitFrames } for an A/B). On: a due tick runs half of its bots at once and the
-- rest at the top of the next frame, then the shared path search, the nav ink step and EndTick, with ONE CPU budget over
-- both halves: Scheduler.PauseTick / ResumeTick, driven here on a fake clock. The split itself runs on PreSimulation (a
-- playtest only); its wiring is checked in BotService's source.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local Scheduler = require(ServerScriptService.Server.Bots.Scheduler)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local TICK = BotConfig.Tick
local BUDGET_MS = 4

local function fakeClock(): ({ T: number }, () -> number)
	local state = { T = 100 }
	return state, function(): number
		return state.T
	end
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

local function sourceOf(instance: Instance?): string?
	if instance == nil then
		return nil
	end
	local ok, source = pcall(function(): any
		return (instance :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
	t.describe("the bot tick split's one budget (Scheduler.PauseTick / ResumeTick)", function()
		t.it("a split tick's CPU time is both halves, not the gap between the frames", function()
			local clock, now = fakeClock()
			local s = Scheduler.new(now, BUDGET_MS, 30)
			Scheduler.BeginTick(s)
			clock.T += 0.002 -- the first half: 2 ms
			Scheduler.PauseTick(s)
			t.expect(Scheduler.IsPaused(s)).toBe(true)
			clock.T += 0.010 -- the rest of frame 1 and the start of frame 2: not the tick's
			Scheduler.ResumeTick(s)
			t.expect(Scheduler.IsPaused(s)).toBe(false)
			clock.T += 0.0015 -- the second half: 1.5 ms
			t.expect(near(Scheduler.EndTick(s), 3.5)).toBe(true)
			local stats = Scheduler.GetStats(s)
			t.expect(stats.Ticks).toBe(1)
			t.expect(near(stats.LastMs, 3.5)).toBe(true)
			t.expect(stats.OverBudget).toBe(0)
		end)

		t.it("the optional-work share carries over: the second half sees the first half's time", function()
			local clock, now = fakeClock()
			local s = Scheduler.new(now, BUDGET_MS, 30)
			local share = BUDGET_MS / 1000 * TICK.OptionalWorkShare
			Scheduler.BeginTick(s)
			clock.T += share * 0.6
			t.expect(Scheduler.CanAffordOptional(s)).toBe(true)
			Scheduler.PauseTick(s)
			clock.T += 0.02
			t.expect(Scheduler.CanAffordOptional(s)).toBe(true) -- paused: outside a tick, as between ticks
			Scheduler.ResumeTick(s)
			t.expect(Scheduler.CanAffordOptional(s)).toBe(true) -- 60% of the share spent
			clock.T += share * 0.5 -- 110% over the two halves
			t.expect(Scheduler.CanAffordOptional(s)).toBe(false)
			Scheduler.EndTick(s)
			t.expect(Scheduler.GetStats(s).Deferred).toBe(1)
		end)

		t.it("the path budget carries over: expansions taken before the pause stay taken", function()
			local clock, now = fakeClock()
			local s = Scheduler.new(now, BUDGET_MS, 30)
			local first = math.min(100, TICK.PathExpansionsMin)
			Scheduler.BeginTick(s)
			t.expect(Scheduler.TakeExpansions(s, first)).toBe(first)
			Scheduler.PauseTick(s)
			clock.T += 0.01
			Scheduler.ResumeTick(s)
			t.expect(Scheduler.TakeExpansions(s, TICK.PathExpansionsPerTick)).toBe(TICK.PathExpansionsPerTick - first)
			Scheduler.EndTick(s)
		end)

		t.it("a new tick drops a pause never resumed; a tick that is not split is measured as before", function()
			local clock, now = fakeClock()
			local s = Scheduler.new(now, BUDGET_MS, 30)
			Scheduler.BeginTick(s)
			clock.T += 0.003
			Scheduler.PauseTick(s)
			clock.T += 0.02
			Scheduler.BeginTick(s) -- the pending half was dropped (BotService:Stop)
			t.expect(Scheduler.IsPaused(s)).toBe(false)
			clock.T += 0.001
			t.expect(near(Scheduler.EndTick(s), 1)).toBe(true)
			Scheduler.ResumeTick(s) -- nothing paused: no effect
			Scheduler.PauseTick(s) -- outside a tick: no effect
			t.expect(Scheduler.IsPaused(s)).toBe(false)
			Scheduler.BeginTick(s)
			clock.T += 0.005
			t.expect(near(Scheduler.EndTick(s), 5)).toBe(true)
			local stats = Scheduler.GetStats(s)
			t.expect(stats.Ticks).toBe(2)
			t.expect(stats.OverBudget).toBe(1)
		end)
	end)

	t.describe("BotService's switch and wiring", function()
		t.it("is off by default; SetTickOptions takes SplitFrames for an A/B; the tick wires the split", function()
			local service = ServerScriptService.Server.Services:FindFirstChild("BotService")
			local source = sourceOf(service)
			if source ~= nil then -- readable from Edit-mode runs only
				local wanted = {
					"local SPLIT_TICK = false",
					"function BotService:SetTickOptions(options: { BrainEvery: number?, SplitFrames: boolean? }?)",
					"local split = n >= 2 and (if splitOverride ~= nil then splitOverride else SPLIT_TICK)",
					"Scheduler.PauseTick(scheduler)",
					"Scheduler.ResumeTick(scheduler)",
					"if pendingHalf ~= nil then",
					"finishTick(half.Count)",
					"finishTick(n)",
					"pendingHalf = nil -- (audit 2026-11-14, round 8b: the bot tick split) Stop",
				}
				for _, text in wanted do
					t.expect(string.find(source, text, 1, true) ~= nil).toBe(true)
				end
			end
			if service ~= nil then
				local loaded, module = pcall(function(): any
					return require(service :: any)
				end)
				if loaded and type(module) == "table" then
					local bots = module :: any
					bots:SetTickOptions({ SplitFrames = true })
					bots:SetTickOptions({ SplitFrames = false, BrainEvery = 2 })
					bots:SetTickOptions(nil) -- back to the defaults
				end
			end
		end)
	end)
end
