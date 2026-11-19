#!/usr/bin/env python3
"""Draft R9E (round 8b, the lead's item 1): the two-frame bot tick split, behind BotService's SPLIT_TICK (default false =
today's tick exactly) and the dev / A-B option BotService:SetTickOptions { SplitFrames }.

Why: in the 10 v 10 TestingMap playtest (R8-3) BotService's tick averaged 11.4 ms and the per-frame step had a p95 of 30 ms:
the whole tick lands on one frame (a 30 Hz tick on a 60 Hz server: every other frame). With the split on, a due tick runs
the bots at even loop positions at once (frame 1: snapshots, context, the first half) and queues the others; the top of the
next tick() call (frame 2, before a new tick can start) runs the queued half with the tick's dt, context and brain stagger
and a fresh clock (their requests carry the server time they are sent at), then the shared path search, the nav ink step
and EndTick, which today run after the agents loop. Each bot still updates once per tick with that tick's dt. One CPU budget
over both halves: Scheduler.PauseTick / ResumeTick (the second half sees the first half's time in CanAffordOptional and
TakeExpansions; EndTick records both halves, not the gap). Off, or with fewer than 2 bots: one frame, as today (the agent
step and the tick's end moved into stepAgent / finishTick unchanged). BotService:Stop drops a pending half; a bot removed
meanwhile is skipped. BotConfig is audit-gameplay's file: the switch is a BotService constant.

Bases: BotService r6/after8 (live 1685925386, R8B's after); Scheduler pull/ (1447572299, to be checked live before the
push). Spec Audit/Server/BotTickSplit (new).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r9e_ticksplit.py
"""
import os

NAME = "R9E"
NOTE = "(audit 2026-11-14, round 8b: the bot tick split)"
S = "ServerScriptService.Server."
HERE = os.path.dirname(os.path.abspath(__file__))
BOT_BASE = os.path.join(HERE, "..", "r6", "after8", "ServerScriptService.Server.Services.BotService.lua")

_bot = open(BOT_BASE, encoding="utf-8").read().replace("\t", "⇥")
_loop_start = _bot.index("⇥local brainEvery = math.max(1, brainEveryOverride or BotConfig.Tick.BrainEvery)\n")
_end_marker = "⇥Scheduler.EndTick(scheduler)\nend\n"
_loop_end = _bot.index(_end_marker, _loop_start) + len(_end_marker)
LOOP_AND_TAIL = _bot[_loop_start:_loop_end]  # tick(): the agents loop, the path search, nav ink, EndTick
_tail_start = _bot.index("⇥-- Shared path-search budget (Chat 37)", _loop_start)
TAIL = _bot[_tail_start:_loop_end - len("end\n")]  # from the path search to EndTick (one tab deep)
assert TAIL.endswith("⇥Scheduler.EndTick(scheduler)\n")
# in tick() the tail re-used the loop's local sectionStart; moved into finishTick it declares its own (the one change)
_FIRST = "⇥sectionStart = os.clock()\n⇥local waiting: { Agent } = {}\n"
assert TAIL.count(_FIRST) == 1
TAIL_MOVED = TAIL.replace(_FIRST, "⇥local sectionStart = os.clock()\n⇥local waiting: { Agent } = {}\n")

NEW_LOOP = (
    "⇥local brainEvery = math.max(1, brainEveryOverride or BotConfig.Tick.BrainEvery)\n"
    f"⇥-- {NOTE} SPLIT_TICK / SetTickOptions SplitFrames: the bots at odd loop positions\n"
    "⇥-- wait for the top of the next frame (finishPendingHalf); off (today), or a single bot: all of them now\n"
    "⇥local split = n >= 2 and (if splitOverride ~= nil then splitOverride else SPLIT_TICK)\n"
    "⇥local deferred: { CombatantId }? = if split then {} else nil\n"
    "⇥local sectionStart = os.clock()\n"
    "⇥sectionTotals.Snapshots += (sectionStart - now) * 1000\n"
    "⇥for k = 0, n - 1 do\n"
    "⇥⇥local id = order[(rotation + k - 1) % n + 1]\n"
    "⇥⇥if deferred ~= nil and k % 2 == 1 then\n"
    "⇥⇥⇥table.insert(deferred, id)\n"
    "⇥⇥else\n"
    "⇥⇥⇥stepAgent(id, dt, now, serverNow, context, brainEvery, tickIndex)\n"
    "⇥⇥end\n"
    "⇥end\n"
    "⇥local agentsMs = (os.clock() - sectionStart) * 1000\n"
    "⇥if deferred ~= nil then\n"
    f"⇥⇥-- {NOTE} the rest at the top of the next frame; the tick's one CPU budget\n"
    "⇥⇥-- waits with it (PauseTick)\n"
    "⇥⇥sectionTotals.Agents += agentsMs\n"
    "⇥⇥pendingHalf = {\n"
    "⇥⇥⇥Ids = deferred,\n"
    "⇥⇥⇥Dt = dt,\n"
    "⇥⇥⇥Context = context,\n"
    "⇥⇥⇥BrainEvery = brainEvery,\n"
    "⇥⇥⇥TickIndex = tickIndex,\n"
    "⇥⇥⇥Count = n,\n"
    "⇥⇥⇥AgentsMs = agentsMs,\n"
    "⇥⇥}\n"
    "⇥⇥Scheduler.PauseTick(scheduler)\n"
    "⇥⇥return\n"
    "⇥end\n"
    "⇥sectionTimes.Agents = math.max(sectionTimes.Agents, agentsMs)\n"
    "⇥sectionTotals.Agents += agentsMs\n"
    "⇥finishTick(n)\n"
    "end\n"
)

HELPERS = (
    f"-- {NOTE} one bot's step of a tick (moved out of tick() unchanged): the agents loop,\n"
    "-- and a split tick's second half one frame later\n"
    "local function stepAgent(\n"
    "⇥id: CombatantId,\n"
    "⇥dt: number,\n"
    "⇥now: number,\n"
    "⇥serverNow: number,\n"
    "⇥context: TickContext,\n"
    "⇥brainEvery: number,\n"
    "⇥index: number\n"
    ")\n"
    "⇥local agent = agents[id]\n"
    "⇥if agent ~= nil then\n"
    "⇥⇥local agentStart = os.clock()\n"
    "⇥⇥local think = (index + agent.Phase) % brainEvery == 0\n"
    "⇥⇥local ok, problem = pcall(tickAgent :: any, agent, dt, now, serverNow, context, think)\n"
    "⇥⇥if not ok then\n"
    "⇥⇥⇥log:Error(\"bot %d tick failed: %s\", id, tostring(problem))\n"
    "⇥⇥end\n"
    "⇥⇥sectionTimes.Agent = math.max(sectionTimes.Agent, (os.clock() - agentStart) * 1000)\n"
    "⇥end\n"
    "end\n"
    "\n"
    f"-- {NOTE} the end of a tick (moved out of tick(), unchanged but for its own\n"
    "-- sectionStart; `n` = #order when the tick began): the shared path search, the nav ink step and EndTick. A tick that\n"
    "-- is not split runs it at once.\n"
    "local function finishTick(n: number)\n"
    + TAIL_MOVED +
    "end\n"
    "\n"
    "--[[\n"
    f"⇥{NOTE} A split tick's second half, at the top of the next tick() call (before a new\n"
    "⇥tick can start): the queued bots (one removed meanwhile is skipped) with the tick's dt, context and brain stagger,\n"
    "⇥inside the same CPU budget as the first half (Scheduler.ResumeTick), on a fresh clock: their requests carry the\n"
    "⇥server time they are sent at. Then the end of the tick.\n"
    "]]\n"
    "local function finishPendingHalf()\n"
    "⇥local half = pendingHalf\n"
    "⇥if half == nil then\n"
    "⇥⇥return\n"
    "⇥end\n"
    "⇥pendingHalf = nil\n"
    "⇥Scheduler.ResumeTick(scheduler)\n"
    "⇥local now = os.clock()\n"
    "⇥local serverNow = Workspace:GetServerTimeNow()\n"
    "⇥for _, id in half.Ids do\n"
    "⇥⇥stepAgent(id, half.Dt, now, serverNow, half.Context, half.BrainEvery, half.TickIndex)\n"
    "⇥end\n"
    "⇥local agentsMs = (os.clock() - now) * 1000\n"
    "⇥sectionTimes.Agents = math.max(sectionTimes.Agents, half.AgentsMs + agentsMs)\n"
    "⇥sectionTotals.Agents += agentsMs\n"
    "⇥finishTick(half.Count)\n"
    "end\n"
    "\n"
)

JOBS = [
    (S + "Services.BotService", "r6/after8", [
        ("⇥    measured CPU time per tick.\n",
         "⇥    measured CPU time per tick.\n"
         f"⇥  * {NOTE} SPLIT_TICK (default false = today; SetTickOptions SplitFrames for an\n"
         "⇥    A/B): a due tick runs half of its bots at once and the rest at the top of the next frame (the tick's dt and\n"
         "⇥    context), then the shared path search, the nav ink step and EndTick: one CPU budget over both halves\n"
         "⇥    (Scheduler.PauseTick / ResumeTick), so a 60 Hz server spreads the bot tick over two frames.\n"),
        ("local brainEveryOverride: number? = nil -- (Chat 37) dev / A-B measurements (SetTickOptions)\n",
         "local brainEveryOverride: number? = nil -- (Chat 37) dev / A-B measurements (SetTickOptions)\n"
         f"-- {NOTE} the switch, OFF (false = today: every bot of a tick on one frame). true: a due\n"
         "-- tick runs the bots at even loop positions at once and the others at the top of the next frame (the tick's dt and\n"
         "-- context, a fresh clock) inside the same CPU budget, so a 60 Hz server spreads the bot tick over two frames.\n"
         "-- SetTickOptions { SplitFrames } overrides it (dev / A-B measurements).\n"
         "local SPLIT_TICK = false\n"
         "local splitOverride: boolean? = nil\n"
         f"-- {NOTE} a split tick's second half, run at the top of the next tick() call\n"
         "type PendingHalf = {\n"
         "⇥Ids: { CombatantId },\n"
         "⇥Dt: number,\n"
         "⇥Context: TickContext,\n"
         "⇥BrainEvery: number,\n"
         "⇥TickIndex: number,\n"
         "⇥Count: number, -- #order when the tick began (the path-search pass walks the same order)\n"
         "⇥AgentsMs: number, -- the first half's agent time (sectionTimes.Agents is the whole tick's)\n"
         "}\n"
         "local pendingHalf: PendingHalf? = nil\n"),
        # the agents loop and the tick's end first, so the moved copy below (finishTick) never makes it ambiguous
        (LOOP_AND_TAIL, NEW_LOOP),
        ("local function tick(frameDt: number)\n⇥local dt = Scheduler.Accumulate(scheduler, frameDt)\n",
         HELPERS
         + "local function tick(frameDt: number)\n"
         f"⇥-- {NOTE} the last tick's second half first, before a new tick can start\n"
         "⇥if pendingHalf ~= nil then\n"
         "⇥⇥finishPendingHalf()\n"
         "⇥end\n"
         "⇥local dt = Scheduler.Accumulate(scheduler, frameDt)\n"),
        ("function BotService:Stop()\n⇥for _, connection in connections do\n⇥⇥connection:Disconnect()\n⇥end\n⇥table.clear(connections)\n",
         "function BotService:Stop()\n⇥for _, connection in connections do\n⇥⇥connection:Disconnect()\n⇥end\n⇥table.clear(connections)\n"
         f"⇥pendingHalf = nil -- {NOTE} Stop: a split tick's second half is dropped\n"),
        ("-- (Chat 37) Dev / A-B measurements only: { BrainEvery = n? } (nil = BotConfig.Tick.BrainEvery).\n"
         "function BotService:SetTickOptions(options: { BrainEvery: number? }?)\n"
         "⇥local every = if options ~= nil then options.BrainEvery else nil\n"
         "⇥brainEveryOverride = if type(every) == \"number\" and every >= 1 then math.floor(every) else nil\n"
         "end\n",
         "-- (Chat 37) Dev / A-B measurements only: { BrainEvery = n? } (nil = BotConfig.Tick.BrainEvery).\n"
         f"-- {NOTE} SplitFrames (nil = SPLIT_TICK): the bot tick split, for an A/B in a\n"
         "-- playtest. Every call replaces both options (nil = the defaults).\n"
         "function BotService:SetTickOptions(options: { BrainEvery: number?, SplitFrames: boolean? }?)\n"
         "⇥local every = if options ~= nil then options.BrainEvery else nil\n"
         "⇥brainEveryOverride = if type(every) == \"number\" and every >= 1 then math.floor(every) else nil\n"
         "⇥local split = if options ~= nil then options.SplitFrames else nil\n"
         "⇥splitOverride = if type(split) == \"boolean\" then split else nil\n"
         "end\n"),
    ]),
    (S + "Bots.Scheduler", "pull", [
        ("⇥Pure (clock injectable) so specs can drive it.\n",
         f"⇥  * {NOTE} PauseTick / ResumeTick: a tick BotService splits over two frames\n"
         "⇥    keeps ONE budget: the second half sees the first half's CPU time (CanAffordOptional; TakeExpansions keeps the\n"
         "⇥    tick's path budget) and EndTick records both halves, not the gap between the frames. BeginTick drops a pause\n"
         "⇥    that was never resumed.\n"
         "⇥Pure (clock injectable) so specs can drive it.\n"),
        ("⇥_inTick: boolean,\n}\n",
         "⇥_inTick: boolean,\n"
         f"⇥_pausedSpent: number?, -- {NOTE} a paused tick's CPU time so far (PauseTick)\n"
         "}\n"),
        ("⇥⇥_inTick = false,\n⇥}\n",
         "⇥⇥_inTick = false,\n"
         f"⇥⇥_pausedSpent = nil, -- {NOTE}\n"
         "⇥}\n"),
        ("function SchedulerModule.BeginTick(scheduler: Scheduler)\n⇥scheduler._tickStart = scheduler.Clock()\n",
         "function SchedulerModule.BeginTick(scheduler: Scheduler)\n⇥scheduler._tickStart = scheduler.Clock()\n"
         f"⇥scheduler._pausedSpent = nil -- {NOTE} a new tick drops a pause never resumed\n"),
        ("function SchedulerModule.GetStats(scheduler: Scheduler): Stats\n",
         "--[[\n"
         f"⇥{NOTE} Leaves the running tick for now (BotService's split: the rest of its\n"
         "⇥bots run on the next frame). Its CPU time so far is kept; outside the tick CanAffordOptional is true, as between\n"
         "⇥ticks. No effect outside a tick.\n"
         "]]\n"
         "function SchedulerModule.PauseTick(scheduler: Scheduler)\n"
         "⇥if not scheduler._inTick then\n"
         "⇥⇥return\n"
         "⇥end\n"
         "⇥scheduler._pausedSpent = scheduler.Clock() - scheduler._tickStart\n"
         "⇥scheduler._inTick = false\n"
         "end\n"
         "\n"
         f"-- {NOTE} Re-enters a paused tick: its start moves back by the time already spent,\n"
         "-- so the optional-work share, the path budget and EndTick count both halves. No effect without a pause.\n"
         "function SchedulerModule.ResumeTick(scheduler: Scheduler)\n"
         "⇥local spent = scheduler._pausedSpent\n"
         "⇥if spent == nil then\n"
         "⇥⇥return\n"
         "⇥end\n"
         "⇥scheduler._pausedSpent = nil\n"
         "⇥scheduler._tickStart = scheduler.Clock() - spent\n"
         "⇥scheduler._inTick = true\n"
         "end\n"
         "\n"
         f"-- {NOTE} Whether a tick is paused, waiting for its second half.\n"
         "function SchedulerModule.IsPaused(scheduler: Scheduler): boolean\n"
         "⇥return scheduler._pausedSpent ~= nil\n"
         "end\n"
         "\n"
         "function SchedulerModule.GetStats(scheduler: Scheduler): Stats\n"),
    ]),
]

SPEC = '''--!strict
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
⇥local state = { T = 100 }
⇥return state, function(): number
⇥⇥return state.T
⇥end
end

local function near(a: number, b: number): boolean
⇥return math.abs(a - b) < 1e-6
end

local function sourceOf(instance: Instance?): string?
⇥if instance == nil then
⇥⇥return nil
⇥end
⇥local ok, source = pcall(function(): any
⇥⇥return (instance :: any).Source
⇥end)
⇥return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
⇥t.describe("the bot tick split's one budget (Scheduler.PauseTick / ResumeTick)", function()
⇥⇥t.it("a split tick's CPU time is both halves, not the gap between the frames", function()
⇥⇥⇥local clock, now = fakeClock()
⇥⇥⇥local s = Scheduler.new(now, BUDGET_MS, 30)
⇥⇥⇥Scheduler.BeginTick(s)
⇥⇥⇥clock.T += 0.002 -- the first half: 2 ms
⇥⇥⇥Scheduler.PauseTick(s)
⇥⇥⇥t.expect(Scheduler.IsPaused(s)).toBe(true)
⇥⇥⇥clock.T += 0.010 -- the rest of frame 1 and the start of frame 2: not the tick's
⇥⇥⇥Scheduler.ResumeTick(s)
⇥⇥⇥t.expect(Scheduler.IsPaused(s)).toBe(false)
⇥⇥⇥clock.T += 0.0015 -- the second half: 1.5 ms
⇥⇥⇥t.expect(near(Scheduler.EndTick(s), 3.5)).toBe(true)
⇥⇥⇥local stats = Scheduler.GetStats(s)
⇥⇥⇥t.expect(stats.Ticks).toBe(1)
⇥⇥⇥t.expect(near(stats.LastMs, 3.5)).toBe(true)
⇥⇥⇥t.expect(stats.OverBudget).toBe(0)
⇥⇥end)

⇥⇥t.it("the optional-work share carries over: the second half sees the first half's time", function()
⇥⇥⇥local clock, now = fakeClock()
⇥⇥⇥local s = Scheduler.new(now, BUDGET_MS, 30)
⇥⇥⇥local share = BUDGET_MS / 1000 * TICK.OptionalWorkShare
⇥⇥⇥Scheduler.BeginTick(s)
⇥⇥⇥clock.T += share * 0.6
⇥⇥⇥t.expect(Scheduler.CanAffordOptional(s)).toBe(true)
⇥⇥⇥Scheduler.PauseTick(s)
⇥⇥⇥clock.T += 0.02
⇥⇥⇥t.expect(Scheduler.CanAffordOptional(s)).toBe(true) -- paused: outside a tick, as between ticks
⇥⇥⇥Scheduler.ResumeTick(s)
⇥⇥⇥t.expect(Scheduler.CanAffordOptional(s)).toBe(true) -- 60% of the share spent
⇥⇥⇥clock.T += share * 0.5 -- 110% over the two halves
⇥⇥⇥t.expect(Scheduler.CanAffordOptional(s)).toBe(false)
⇥⇥⇥Scheduler.EndTick(s)
⇥⇥⇥t.expect(Scheduler.GetStats(s).Deferred).toBe(1)
⇥⇥end)

⇥⇥t.it("the path budget carries over: expansions taken before the pause stay taken", function()
⇥⇥⇥local clock, now = fakeClock()
⇥⇥⇥local s = Scheduler.new(now, BUDGET_MS, 30)
⇥⇥⇥local first = math.min(100, TICK.PathExpansionsMin)
⇥⇥⇥Scheduler.BeginTick(s)
⇥⇥⇥t.expect(Scheduler.TakeExpansions(s, first)).toBe(first)
⇥⇥⇥Scheduler.PauseTick(s)
⇥⇥⇥clock.T += 0.01
⇥⇥⇥Scheduler.ResumeTick(s)
⇥⇥⇥t.expect(Scheduler.TakeExpansions(s, TICK.PathExpansionsPerTick)).toBe(TICK.PathExpansionsPerTick - first)
⇥⇥⇥Scheduler.EndTick(s)
⇥⇥end)

⇥⇥t.it("a new tick drops a pause never resumed; a tick that is not split is measured as before", function()
⇥⇥⇥local clock, now = fakeClock()
⇥⇥⇥local s = Scheduler.new(now, BUDGET_MS, 30)
⇥⇥⇥Scheduler.BeginTick(s)
⇥⇥⇥clock.T += 0.003
⇥⇥⇥Scheduler.PauseTick(s)
⇥⇥⇥clock.T += 0.02
⇥⇥⇥Scheduler.BeginTick(s) -- the pending half was dropped (BotService:Stop)
⇥⇥⇥t.expect(Scheduler.IsPaused(s)).toBe(false)
⇥⇥⇥clock.T += 0.001
⇥⇥⇥t.expect(near(Scheduler.EndTick(s), 1)).toBe(true)
⇥⇥⇥Scheduler.ResumeTick(s) -- nothing paused: no effect
⇥⇥⇥Scheduler.PauseTick(s) -- outside a tick: no effect
⇥⇥⇥t.expect(Scheduler.IsPaused(s)).toBe(false)
⇥⇥⇥Scheduler.BeginTick(s)
⇥⇥⇥clock.T += 0.005
⇥⇥⇥t.expect(near(Scheduler.EndTick(s), 5)).toBe(true)
⇥⇥⇥local stats = Scheduler.GetStats(s)
⇥⇥⇥t.expect(stats.Ticks).toBe(2)
⇥⇥⇥t.expect(stats.OverBudget).toBe(1)
⇥⇥end)
⇥end)

⇥t.describe("BotService's switch and wiring", function()
⇥⇥t.it("is off by default; SetTickOptions takes SplitFrames for an A/B; the tick wires the split", function()
⇥⇥⇥local service = ServerScriptService.Server.Services:FindFirstChild("BotService")
⇥⇥⇥local source = sourceOf(service)
⇥⇥⇥if source ~= nil then -- readable from Edit-mode runs only
⇥⇥⇥⇥local wanted = {
⇥⇥⇥⇥⇥"local SPLIT_TICK = false",
⇥⇥⇥⇥⇥"function BotService:SetTickOptions(options: { BrainEvery: number?, SplitFrames: boolean? }?)",
⇥⇥⇥⇥⇥"local split = n >= 2 and (if splitOverride ~= nil then splitOverride else SPLIT_TICK)",
⇥⇥⇥⇥⇥"Scheduler.PauseTick(scheduler)",
⇥⇥⇥⇥⇥"Scheduler.ResumeTick(scheduler)",
⇥⇥⇥⇥⇥"if pendingHalf ~= nil then",
⇥⇥⇥⇥⇥"finishTick(half.Count)",
⇥⇥⇥⇥⇥"finishTick(n)",
⇥⇥⇥⇥⇥"pendingHalf = nil -- (audit 2026-11-14, round 8b: the bot tick split) Stop",
⇥⇥⇥⇥}
⇥⇥⇥⇥for _, text in wanted do
⇥⇥⇥⇥⇥t.expect(string.find(source, text, 1, true) ~= nil).toBe(true)
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if service ~= nil then
⇥⇥⇥⇥local loaded, module = pcall(function(): any
⇥⇥⇥⇥⇥return require(service :: any)
⇥⇥⇥⇥end)
⇥⇥⇥⇥if loaded and type(module) == "table" then
⇥⇥⇥⇥⇥local bots = module :: any
⇥⇥⇥⇥⇥bots:SetTickOptions({ SplitFrames = true })
⇥⇥⇥⇥⇥bots:SetTickOptions({ SplitFrames = false, BrainEvery = 2 })
⇥⇥⇥⇥⇥bots:SetTickOptions(nil) -- back to the defaults
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "BotTickSplit.spec", SPEC),
]
