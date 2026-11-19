--!strict
--[[
	Scheduler — the bots' fixed server tick and its CPU budget.

	  * Accumulate(dt) returns the dt of a due tick (Tick.Rate Hz, at most Tick.MaxDt after a hitch),
	    or nil: every bot's brain and CharacterDriver step together on that tick;
	  * BeginTick / EndTick measure the tick's CPU time (os.clock); CanAffordOptional() turns false once
	    the tick has used Tick.OptionalWorkShare of Tick.BudgetMs, so optional work (perception,
	    look-ahead, goal sampling, path search, nav ink refresh) waits for the next tick while driving,
	    aiming and firing always run;
	  * a shared A* expansion budget per tick (TakeExpansions). (Chat 37) The first Tick.PathExpansionsMin
	    expansions of every tick are GUARANTEED (granted even after the optional-work share is spent): with
	    15 bots the agents alone used more than the share, so path searches never advanced and bots waiting
	    for a path stood still for minutes; the rest of the budget stays optional;
	  * rolling statistics over the last Tick.StatsWindow ticks (average, p95, max, over-budget count).
	  * (audit 2026-11-14, round 8b: the bot tick split) PauseTick / ResumeTick: a tick BotService splits over two frames
	    keeps ONE budget: the second half sees the first half's CPU time (CanAffordOptional; TakeExpansions keeps the
	    tick's path budget) and EndTick records both halves, not the gap between the frames. BeginTick drops a pause
	    that was never resumed.
	Pure (clock injectable) so specs can drive it.
	Owner: Chat 17; guaranteed path budget: Chat 37.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)

local TICK = BotConfig.Tick

export type Stats = {
	Ticks: number,
	AverageMs: number,
	P95Ms: number,
	MaxMs: number,
	LastMs: number,
	OverBudget: number,
	BudgetMs: number,
	Deferred: number, -- optional work skipped for the budget
	PathExpansions: number,
	Window: number,
}

export type Scheduler = {
	Interval: number,
	BudgetMs: number,
	Clock: () -> number,
	_accumulator: number,
	_tickStart: number,
	_optionalLimit: number, -- seconds of tick time after which optional work waits
	_expansionsLeft: number,
	_guaranteedLeft: number, -- expansions of this tick still granted regardless of the time spent
	_lastGuaranteed: number, -- the guaranteed part of the last grant (ReturnExpansions)
	_lastGrant: number, -- the whole last grant (ReturnExpansions)
	_samples: { number },
	_cursor: number,
	_ticks: number,
	_overBudget: number,
	_maxMs: number,
	_lastMs: number,
	_deferred: number,
	_expansions: number,
	_inTick: boolean,
	_pausedSpent: number?, -- (audit 2026-11-14, round 8b: the bot tick split) a paused tick's CPU time so far (PauseTick)
}

local SchedulerModule = {}

function SchedulerModule.new(clock: (() -> number)?, budgetMs: number?, rate: number?): Scheduler
	local budget = budgetMs or TICK.BudgetMs
	return {
		Interval = 1 / (rate or TICK.Rate),
		BudgetMs = budget,
		Clock = clock or os.clock,
		_accumulator = 0,
		_tickStart = 0,
		_optionalLimit = budget / 1000 * TICK.OptionalWorkShare,
		_expansionsLeft = 0,
		_guaranteedLeft = 0,
		_lastGuaranteed = 0,
		_lastGrant = 0,
		_samples = {},
		_cursor = 0,
		_ticks = 0,
		_overBudget = 0,
		_maxMs = 0,
		_lastMs = 0,
		_deferred = 0,
		_expansions = 0,
		_inTick = false,
		_pausedSpent = nil, -- (audit 2026-11-14, round 8b: the bot tick split)
	}
end

-- Adds a frame's dt; returns the tick dt when a tick is due, else nil.
function SchedulerModule.Accumulate(scheduler: Scheduler, dt: number): number?
	if not (dt > 0) then
		return nil
	end
	scheduler._accumulator = math.min(scheduler._accumulator + dt, TICK.MaxDt)
	if scheduler._accumulator + 1e-6 < scheduler.Interval then
		return nil
	end
	local tickDt = scheduler._accumulator
	scheduler._accumulator = 0
	return tickDt
end

function SchedulerModule.BeginTick(scheduler: Scheduler)
	scheduler._tickStart = scheduler.Clock()
	scheduler._pausedSpent = nil -- (audit 2026-11-14, round 8b: the bot tick split) a new tick drops a pause never resumed
	scheduler._expansionsLeft = TICK.PathExpansionsPerTick
	scheduler._guaranteedLeft = math.min(TICK.PathExpansionsMin, TICK.PathExpansionsPerTick)
	scheduler._inTick = true
end

-- Optional work may run now (always true outside a tick).
function SchedulerModule.CanAffordOptional(scheduler: Scheduler): boolean
	if not scheduler._inTick then
		return true
	end
	if scheduler.Clock() - scheduler._tickStart < scheduler._optionalLimit then
		return true
	end
	scheduler._deferred += 1
	return false
end

--[[
	Takes up to `wanted` A* expansions from this tick's budget: the guaranteed part (Tick.PathExpansionsMin)
	first, whatever the time spent; past it only while the tick is inside its optional-work share.
]]
function SchedulerModule.TakeExpansions(scheduler: Scheduler, wanted: number): number
	local available = scheduler._expansionsLeft
	local guaranteed = math.max(0, math.min(wanted, scheduler._guaranteedLeft, available))
	local optional = 0
	if guaranteed < wanted and not (scheduler._inTick and scheduler.Clock() - scheduler._tickStart >= scheduler._optionalLimit) then
		optional = math.max(0, math.min(wanted - guaranteed, available - guaranteed))
	end
	scheduler._guaranteedLeft -= guaranteed
	scheduler._expansionsLeft -= guaranteed + optional
	scheduler._lastGrant = guaranteed + optional
	scheduler._lastGuaranteed = guaranteed
	return guaranteed + optional
end

--[[
	Hands back the unused part of the last grant (a search finished early). The expansions used count against
	the guaranteed share first, so what is left of it stays guaranteed for the next search of this tick.
]]
function SchedulerModule.ReturnExpansions(scheduler: Scheduler, unused: number)
	local grant = scheduler._lastGrant
	unused = math.clamp(unused, 0, grant)
	if unused <= 0 then
		return
	end
	local used = grant - unused
	scheduler._expansionsLeft += unused
	scheduler._guaranteedLeft += scheduler._lastGuaranteed - math.min(used, scheduler._lastGuaranteed)
	scheduler._lastGrant = 0
	scheduler._lastGuaranteed = 0
end

function SchedulerModule.ReportExpansions(scheduler: Scheduler, used: number)
	scheduler._expansions += used
end

-- Ends the tick; returns its CPU time in milliseconds.
function SchedulerModule.EndTick(scheduler: Scheduler): number
	local ms = (scheduler.Clock() - scheduler._tickStart) * 1000
	scheduler._inTick = false
	scheduler._ticks += 1
	scheduler._lastMs = ms
	if ms > scheduler._maxMs then
		scheduler._maxMs = ms
	end
	if ms > scheduler.BudgetMs then
		scheduler._overBudget += 1
	end
	local window = TICK.StatsWindow
	scheduler._cursor = scheduler._cursor % window + 1
	scheduler._samples[scheduler._cursor] = ms
	return ms
end

--[[
	(audit 2026-11-14, round 8b: the bot tick split) Leaves the running tick for now (BotService's split: the rest of its
	bots run on the next frame). Its CPU time so far is kept; outside the tick CanAffordOptional is true, as between
	ticks. No effect outside a tick.
]]
function SchedulerModule.PauseTick(scheduler: Scheduler)
	if not scheduler._inTick then
		return
	end
	scheduler._pausedSpent = scheduler.Clock() - scheduler._tickStart
	scheduler._inTick = false
end

-- (audit 2026-11-14, round 8b: the bot tick split) Re-enters a paused tick: its start moves back by the time already spent,
-- so the optional-work share, the path budget and EndTick count both halves. No effect without a pause.
function SchedulerModule.ResumeTick(scheduler: Scheduler)
	local spent = scheduler._pausedSpent
	if spent == nil then
		return
	end
	scheduler._pausedSpent = nil
	scheduler._tickStart = scheduler.Clock() - spent
	scheduler._inTick = true
end

-- (audit 2026-11-14, round 8b: the bot tick split) Whether a tick is paused, waiting for its second half.
function SchedulerModule.IsPaused(scheduler: Scheduler): boolean
	return scheduler._pausedSpent ~= nil
end

function SchedulerModule.GetStats(scheduler: Scheduler): Stats
	local samples = table.clone(scheduler._samples)
	table.sort(samples)
	local total = 0
	for _, ms in samples do
		total += ms
	end
	local n = #samples
	return {
		Ticks = scheduler._ticks,
		AverageMs = if n > 0 then total / n else 0,
		P95Ms = if n > 0 then samples[math.max(1, math.ceil(n * 0.95))] else 0,
		MaxMs = scheduler._maxMs,
		LastMs = scheduler._lastMs,
		OverBudget = scheduler._overBudget,
		BudgetMs = scheduler.BudgetMs,
		Deferred = scheduler._deferred,
		PathExpansions = scheduler._expansions,
		Window = n,
	}
end

function SchedulerModule.ResetStats(scheduler: Scheduler)
	table.clear(scheduler._samples)
	scheduler._cursor = 0
	scheduler._ticks = 0
	scheduler._overBudget = 0
	scheduler._maxMs = 0
	scheduler._lastMs = 0
	scheduler._deferred = 0
	scheduler._expansions = 0
end

return table.freeze(SchedulerModule)
