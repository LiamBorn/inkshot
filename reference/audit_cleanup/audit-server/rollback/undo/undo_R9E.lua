local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.BotService", 4277292034, 1685925386, {
	{ [==[-- (Chat 37) Dev / A-B measurements only: { BrainEvery = n? } (nil = BotConfig.Tick.BrainEvery).
-- (audit 2026-11-14, round 8b: the bot tick split) SplitFrames (nil = SPLIT_TICK): the bot tick split, for an A/B in a
-- playtest. Every call replaces both options (nil = the defaults).
function BotService:SetTickOptions(options: { BrainEvery: number?, SplitFrames: boolean? }?)
⇥local every = if options ~= nil then options.BrainEvery else nil
⇥brainEveryOverride = if type(every) == "number" and every >= 1 then math.floor(every) else nil
⇥local split = if options ~= nil then options.SplitFrames else nil
⇥splitOverride = if type(split) == "boolean" then split else nil
end
]==], [==[-- (Chat 37) Dev / A-B measurements only: { BrainEvery = n? } (nil = BotConfig.Tick.BrainEvery).
function BotService:SetTickOptions(options: { BrainEvery: number? }?)
⇥local every = if options ~= nil then options.BrainEvery else nil
⇥brainEveryOverride = if type(every) == "number" and every >= 1 then math.floor(every) else nil
end
]==] },
	{ [==[function BotService:Stop()
⇥for _, connection in connections do
⇥⇥connection:Disconnect()
⇥end
⇥table.clear(connections)
⇥pendingHalf = nil -- (audit 2026-11-14, round 8b: the bot tick split) Stop: a split tick's second half is dropped
]==], [==[function BotService:Stop()
⇥for _, connection in connections do
⇥⇥connection:Disconnect()
⇥end
⇥table.clear(connections)
]==] },
	{ [==[-- (audit 2026-11-14, round 8b: the bot tick split) one bot's step of a tick (moved out of tick() unchanged): the agents loop,
-- and a split tick's second half one frame later
local function stepAgent(
⇥id: CombatantId,
⇥dt: number,
⇥now: number,
⇥serverNow: number,
⇥context: TickContext,
⇥brainEvery: number,
⇥index: number
)
⇥local agent = agents[id]
⇥if agent ~= nil then
⇥⇥local agentStart = os.clock()
⇥⇥local think = (index + agent.Phase) % brainEvery == 0
⇥⇥local ok, problem = pcall(tickAgent :: any, agent, dt, now, serverNow, context, think)
⇥⇥if not ok then
⇥⇥⇥log:Error("bot %d tick failed: %s", id, tostring(problem))
⇥⇥end
⇥⇥sectionTimes.Agent = math.max(sectionTimes.Agent, (os.clock() - agentStart) * 1000)
⇥end
end

-- (audit 2026-11-14, round 8b: the bot tick split) the end of a tick (moved out of tick(), unchanged but for its own
-- sectionStart; `n` = #order when the tick began): the shared path search, the nav ink step and EndTick. A tick that
-- is not split runs it at once.
local function finishTick(n: number)
⇥-- Shared path-search budget (Chat 37): bots standing without a path first, then bots replanning while
⇥-- they follow an old one; round-robin slices; Tick.PathExpansionsMin of them are guaranteed every tick.
⇥local sectionStart = os.clock()
⇥local waiting: { Agent } = {}
⇥local replanning: { Agent } = {}
⇥for k = 0, n - 1 do
⇥⇥local agent = agents[order[(rotation + k - 1) % n + 1]]
⇥⇥if agent ~= nil and Navigator.IsSearching(agent.Brain.Nav) then
⇥⇥⇥table.insert(if Navigator.HasPath(agent.Brain.Nav) then replanning else waiting, agent)
⇥⇥end
⇥end
⇥sectionTotals.Searching += #waiting + #replanning
⇥sectionTotals.Waiting += #waiting
⇥local function serve(list: { Agent }): boolean
⇥⇥local progressed = true
⇥⇥while progressed do
⇥⇥⇥progressed = false
⇥⇥⇥for _, agent in list do
⇥⇥⇥⇥local brainNav = agent.Brain.Nav
⇥⇥⇥⇥if Navigator.IsSearching(brainNav) then
⇥⇥⇥⇥⇥local granted = Scheduler.TakeExpansions(scheduler, NAV.PathChunk)
⇥⇥⇥⇥⇥if granted <= 0 then
⇥⇥⇥⇥⇥⇥return false
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥local used = Navigator.Advance(brainNav, granted)
⇥⇥⇥⇥⇥Scheduler.ReportExpansions(scheduler, used)
⇥⇥⇥⇥⇥Scheduler.ReturnExpansions(scheduler, granted - used)
⇥⇥⇥⇥⇥if not Navigator.IsSearching(brainNav) and not Navigator.HasPath(brainNav) then
⇥⇥⇥⇥⇥⇥-- (Chat 37) diagnostics: the search ended without a path
⇥⇥⇥⇥⇥⇥local counters = agent.Brain.Counters
⇥⇥⇥⇥⇥⇥counters.SearchFails = (counters.SearchFails or 0) + 1
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥progressed = true
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥⇥return true
⇥end
⇥if serve(waiting) then
⇥⇥serve(replanning)
⇥end
⇥local pathsMs = (os.clock() - sectionStart) * 1000
⇥sectionTimes.Paths = math.max(sectionTimes.Paths, pathsMs)
⇥sectionTotals.Paths += pathsMs
⇥sectionStart = os.clock()
⇥local ink = nav.Ink
⇥if ink ~= nil and Scheduler.CanAffordOptional(scheduler) then
⇥⇥NavInk.Update(ink, NAV.InkBindPerTick, NAV.InkNodesPerTick)
⇥end
⇥local inkMs = (os.clock() - sectionStart) * 1000
⇥sectionTimes.Ink = math.max(sectionTimes.Ink, inkMs)
⇥sectionTotals.Ink += inkMs
⇥Scheduler.EndTick(scheduler)
end

--[[
⇥(audit 2026-11-14, round 8b: the bot tick split) A split tick's second half, at the top of the next tick() call (before a new
⇥tick can start): the queued bots (one removed meanwhile is skipped) with the tick's dt, context and brain stagger,
⇥inside the same CPU budget as the first half (Scheduler.ResumeTick), on a fresh clock: their requests carry the
⇥server time they are sent at. Then the end of the tick.
]]
local function finishPendingHalf()
⇥local half = pendingHalf
⇥if half == nil then
⇥⇥return
⇥end
⇥pendingHalf = nil
⇥Scheduler.ResumeTick(scheduler)
⇥local now = os.clock()
⇥local serverNow = Workspace:GetServerTimeNow()
⇥for _, id in half.Ids do
⇥⇥stepAgent(id, half.Dt, now, serverNow, half.Context, half.BrainEvery, half.TickIndex)
⇥end
⇥local agentsMs = (os.clock() - now) * 1000
⇥sectionTimes.Agents = math.max(sectionTimes.Agents, half.AgentsMs + agentsMs)
⇥sectionTotals.Agents += agentsMs
⇥finishTick(half.Count)
end

local function tick(frameDt: number)
⇥-- (audit 2026-11-14, round 8b: the bot tick split) the last tick's second half first, before a new tick can start
⇥if pendingHalf ~= nil then
⇥⇥finishPendingHalf()
⇥end
⇥local dt = Scheduler.Accumulate(scheduler, frameDt)
]==], [==[local function tick(frameDt: number)
⇥local dt = Scheduler.Accumulate(scheduler, frameDt)
]==] },
	{ [==[⇥local brainEvery = math.max(1, brainEveryOverride or BotConfig.Tick.BrainEvery)
⇥-- (audit 2026-11-14, round 8b: the bot tick split) SPLIT_TICK / SetTickOptions SplitFrames: the bots at odd loop positions
⇥-- wait for the top of the next frame (finishPendingHalf); off (today), or a single bot: all of them now
⇥local split = n >= 2 and (if splitOverride ~= nil then splitOverride else SPLIT_TICK)
⇥local deferred: { CombatantId }? = if split then {} else nil
⇥local sectionStart = os.clock()
⇥sectionTotals.Snapshots += (sectionStart - now) * 1000
⇥for k = 0, n - 1 do
⇥⇥local id = order[(rotation + k - 1) % n + 1]
⇥⇥if deferred ~= nil and k % 2 == 1 then
⇥⇥⇥table.insert(deferred, id)
⇥⇥else
⇥⇥⇥stepAgent(id, dt, now, serverNow, context, brainEvery, tickIndex)
⇥⇥end
⇥end
⇥local agentsMs = (os.clock() - sectionStart) * 1000
⇥if deferred ~= nil then
⇥⇥-- (audit 2026-11-14, round 8b: the bot tick split) the rest at the top of the next frame; the tick's one CPU budget
⇥⇥-- waits with it (PauseTick)
⇥⇥sectionTotals.Agents += agentsMs
⇥⇥pendingHalf = {
⇥⇥⇥Ids = deferred,
⇥⇥⇥Dt = dt,
⇥⇥⇥Context = context,
⇥⇥⇥BrainEvery = brainEvery,
⇥⇥⇥TickIndex = tickIndex,
⇥⇥⇥Count = n,
⇥⇥⇥AgentsMs = agentsMs,
⇥⇥}
⇥⇥Scheduler.PauseTick(scheduler)
⇥⇥return
⇥end
⇥sectionTimes.Agents = math.max(sectionTimes.Agents, agentsMs)
⇥sectionTotals.Agents += agentsMs
⇥finishTick(n)
end
]==], [==[⇥local brainEvery = math.max(1, brainEveryOverride or BotConfig.Tick.BrainEvery)
⇥local sectionStart = os.clock()
⇥sectionTotals.Snapshots += (sectionStart - now) * 1000
⇥for k = 0, n - 1 do
⇥⇥local id = order[(rotation + k - 1) % n + 1]
⇥⇥local agent = agents[id]
⇥⇥if agent ~= nil then
⇥⇥⇥local agentStart = os.clock()
⇥⇥⇥local think = (tickIndex + agent.Phase) % brainEvery == 0
⇥⇥⇥local ok, problem = pcall(tickAgent :: any, agent, dt, now, serverNow, context, think)
⇥⇥⇥if not ok then
⇥⇥⇥⇥log:Error("bot %d tick failed: %s", id, tostring(problem))
⇥⇥⇥end
⇥⇥⇥sectionTimes.Agent = math.max(sectionTimes.Agent, (os.clock() - agentStart) * 1000)
⇥⇥end
⇥end
⇥local agentsMs = (os.clock() - sectionStart) * 1000
⇥sectionTimes.Agents = math.max(sectionTimes.Agents, agentsMs)
⇥sectionTotals.Agents += agentsMs
⇥-- Shared path-search budget (Chat 37): bots standing without a path first, then bots replanning while
⇥-- they follow an old one; round-robin slices; Tick.PathExpansionsMin of them are guaranteed every tick.
⇥sectionStart = os.clock()
⇥local waiting: { Agent } = {}
⇥local replanning: { Agent } = {}
⇥for k = 0, n - 1 do
⇥⇥local agent = agents[order[(rotation + k - 1) % n + 1]]
⇥⇥if agent ~= nil and Navigator.IsSearching(agent.Brain.Nav) then
⇥⇥⇥table.insert(if Navigator.HasPath(agent.Brain.Nav) then replanning else waiting, agent)
⇥⇥end
⇥end
⇥sectionTotals.Searching += #waiting + #replanning
⇥sectionTotals.Waiting += #waiting
⇥local function serve(list: { Agent }): boolean
⇥⇥local progressed = true
⇥⇥while progressed do
⇥⇥⇥progressed = false
⇥⇥⇥for _, agent in list do
⇥⇥⇥⇥local brainNav = agent.Brain.Nav
⇥⇥⇥⇥if Navigator.IsSearching(brainNav) then
⇥⇥⇥⇥⇥local granted = Scheduler.TakeExpansions(scheduler, NAV.PathChunk)
⇥⇥⇥⇥⇥if granted <= 0 then
⇥⇥⇥⇥⇥⇥return false
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥local used = Navigator.Advance(brainNav, granted)
⇥⇥⇥⇥⇥Scheduler.ReportExpansions(scheduler, used)
⇥⇥⇥⇥⇥Scheduler.ReturnExpansions(scheduler, granted - used)
⇥⇥⇥⇥⇥if not Navigator.IsSearching(brainNav) and not Navigator.HasPath(brainNav) then
⇥⇥⇥⇥⇥⇥-- (Chat 37) diagnostics: the search ended without a path
⇥⇥⇥⇥⇥⇥local counters = agent.Brain.Counters
⇥⇥⇥⇥⇥⇥counters.SearchFails = (counters.SearchFails or 0) + 1
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥progressed = true
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥end
⇥⇥return true
⇥end
⇥if serve(waiting) then
⇥⇥serve(replanning)
⇥end
⇥local pathsMs = (os.clock() - sectionStart) * 1000
⇥sectionTimes.Paths = math.max(sectionTimes.Paths, pathsMs)
⇥sectionTotals.Paths += pathsMs
⇥sectionStart = os.clock()
⇥local ink = nav.Ink
⇥if ink ~= nil and Scheduler.CanAffordOptional(scheduler) then
⇥⇥NavInk.Update(ink, NAV.InkBindPerTick, NAV.InkNodesPerTick)
⇥end
⇥local inkMs = (os.clock() - sectionStart) * 1000
⇥sectionTimes.Ink = math.max(sectionTimes.Ink, inkMs)
⇥sectionTotals.Ink += inkMs
⇥Scheduler.EndTick(scheduler)
end
]==] },
	{ [==[local brainEveryOverride: number? = nil -- (Chat 37) dev / A-B measurements (SetTickOptions)
-- (audit 2026-11-14, round 8b: the bot tick split) the switch, OFF (false = today: every bot of a tick on one frame). true: a due
-- tick runs the bots at even loop positions at once and the others at the top of the next frame (the tick's dt and
-- context, a fresh clock) inside the same CPU budget, so a 60 Hz server spreads the bot tick over two frames.
-- SetTickOptions { SplitFrames } overrides it (dev / A-B measurements).
local SPLIT_TICK = false
local splitOverride: boolean? = nil
-- (audit 2026-11-14, round 8b: the bot tick split) a split tick's second half, run at the top of the next tick() call
type PendingHalf = {
⇥Ids: { CombatantId },
⇥Dt: number,
⇥Context: TickContext,
⇥BrainEvery: number,
⇥TickIndex: number,
⇥Count: number, -- #order when the tick began (the path-search pass walks the same order)
⇥AgentsMs: number, -- the first half's agent time (sectionTimes.Agents is the whole tick's)
}
local pendingHalf: PendingHalf? = nil
]==], [==[local brainEveryOverride: number? = nil -- (Chat 37) dev / A-B measurements (SetTickOptions)
]==] },
	{ [==[⇥    measured CPU time per tick.
⇥  * (audit 2026-11-14, round 8b: the bot tick split) SPLIT_TICK (default false = today; SetTickOptions SplitFrames for an
⇥    A/B): a due tick runs half of its bots at once and the rest at the top of the next frame (the tick's dt and
⇥    context), then the shared path search, the nav ink step and EndTick: one CPU budget over both halves
⇥    (Scheduler.PauseTick / ResumeTick), so a 60 Hz server spreads the bot tick over two frames.
]==], [==[⇥    measured CPU time per tick.
]==] },
} },
{ "ServerScriptService.Server.Bots.Scheduler", 4257848856, 1447572299, {
	{ [==[--[[
⇥(audit 2026-11-14, round 8b: the bot tick split) Leaves the running tick for now (BotService's split: the rest of its
⇥bots run on the next frame). Its CPU time so far is kept; outside the tick CanAffordOptional is true, as between
⇥ticks. No effect outside a tick.
]]
function SchedulerModule.PauseTick(scheduler: Scheduler)
⇥if not scheduler._inTick then
⇥⇥return
⇥end
⇥scheduler._pausedSpent = scheduler.Clock() - scheduler._tickStart
⇥scheduler._inTick = false
end

-- (audit 2026-11-14, round 8b: the bot tick split) Re-enters a paused tick: its start moves back by the time already spent,
-- so the optional-work share, the path budget and EndTick count both halves. No effect without a pause.
function SchedulerModule.ResumeTick(scheduler: Scheduler)
⇥local spent = scheduler._pausedSpent
⇥if spent == nil then
⇥⇥return
⇥end
⇥scheduler._pausedSpent = nil
⇥scheduler._tickStart = scheduler.Clock() - spent
⇥scheduler._inTick = true
end

-- (audit 2026-11-14, round 8b: the bot tick split) Whether a tick is paused, waiting for its second half.
function SchedulerModule.IsPaused(scheduler: Scheduler): boolean
⇥return scheduler._pausedSpent ~= nil
end

function SchedulerModule.GetStats(scheduler: Scheduler): Stats
]==], [==[function SchedulerModule.GetStats(scheduler: Scheduler): Stats
]==] },
	{ [==[function SchedulerModule.BeginTick(scheduler: Scheduler)
⇥scheduler._tickStart = scheduler.Clock()
⇥scheduler._pausedSpent = nil -- (audit 2026-11-14, round 8b: the bot tick split) a new tick drops a pause never resumed
]==], [==[function SchedulerModule.BeginTick(scheduler: Scheduler)
⇥scheduler._tickStart = scheduler.Clock()
]==] },
	{ [==[⇥⇥_inTick = false,
⇥⇥_pausedSpent = nil, -- (audit 2026-11-14, round 8b: the bot tick split)
⇥}
]==], [==[⇥⇥_inTick = false,
⇥}
]==] },
	{ [==[⇥_inTick: boolean,
⇥_pausedSpent: number?, -- (audit 2026-11-14, round 8b: the bot tick split) a paused tick's CPU time so far (PauseTick)
}
]==], [==[⇥_inTick: boolean,
}
]==] },
	{ [==[⇥  * (audit 2026-11-14, round 8b: the bot tick split) PauseTick / ResumeTick: a tick BotService splits over two frames
⇥    keeps ONE budget: the second half sees the first half's CPU time (CanAffordOptional; TakeExpansions keeps the
⇥    tick's path budget) and EndTick records both halves, not the gap between the frames. BeginTick drops a pause
⇥    that was never resumed.
⇥Pure (clock injectable) so specs can drive it.
]==], [==[⇥Pure (clock injectable) so specs can drive it.
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
table.insert(out, H.write("ServerStorage.Tests.Audit.Server", "BotTickSplit.spec", "ModuleScript", [=====[
--!strict
-- (audit-server undo) the fixes this spec pinned were reverted in the push window; kept as a skip (no deletions)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
return function(t: TestKit.Context)
⇥t.skip("BotTickSplit.spec: its fixes were reverted (audit-server undo)", function() end)
end
]=====], true))
return table.concat(out, "\n")
