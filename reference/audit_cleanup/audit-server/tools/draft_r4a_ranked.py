#!/usr/bin/env python3
"""Draft R4A (ROUND4.md audit-server item 1; finding server_match#17): RankedService:Stop no longer drops the running
ranked match and the result writes still in flight. Ranked STAYS CLOSED: no RankedConfig switch changes (UseDataStores
stays false, so every server keeps the in-memory sandbox, whose writes finish at once: Stop never waits there).

RankedService (after/, 2708879468):
  * Stop, step by step: (1) the running ranked match's rated players who are no longer in the server (and anyone whose
    reconnect grace already ran out) are rated as abandons, the outcome of a leave whose grace runs out
    (RankedStop.abandonsAtStop -> ResultResolver.abandonSummary -> queueWrite, as processExpiry / QUIT MATCH do);
    (2) voidActive("ServerShutdown") for the players still here, unchanged (no rating change, an unrated LastResult
    with Reason ServerShutdown, MatchResolved(id, false, "ServerShutdown")); (3) maid:Cleanup(); (4) failed writes get
    one last try (retryPendingWrites, now in flight like the rest); (5) NEW: wait for every result write in flight, at
    most RankedStop.WriteDeadline (6 s), and log the ones still running at the deadline and the ones that failed their
    last try; (6) the ladder flush, unchanged.
  * every result write attempt (queueWrite's first try and each retry) runs in its own thread tracked by
    RankedStop.newWrites() (label "<UserId>/<MatchId>"); retryPendingWrites starts the retries in flight instead of
    running them one after another inside the retry loop's thread (which maid:Cleanup cancels at Stop, losing the
    batch). The 20-attempt give-up stays.

New ModuleScript RankedService/RankedStop (the stop logic, so Edit-mode specs can run it: RankedService's match, store and
players come from the live services): abandonsAtStop, the writes-in-flight tracker (Run / Pending / Wait with injectable
clock and sleep), WriteDeadline = 6, PollInterval = 0.1.
New spec Audit/Server/RankedStop (Edit mode): a fake ranked store whose writes yield (task.wait) and can be held, fake
players here or gone.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r4a_ranked.py
Text uses "⇥" for every tab.
"""

NAME = "R4A"

S = "ServerScriptService.Server.Services."
T = "ServerStorage.Tests."
NOTE = "(audit 2026-11-13, round 4: server_match#17)"


def B(text: str) -> str:
    """A block written as r\"\"\"<newline>...\"\"\": drops that first newline."""
    assert text.startswith("\n")
    return text[1:]


# ---------------------------------------------------------------------------------------------------------------------
# RankedService (after/)
# ---------------------------------------------------------------------------------------------------------------------
HEADER_OLD = "⇥servers refuse ranked, exactly as before.\n]]\n"
HEADER_NEW = "⇥servers refuse ranked, exactly as before.\n" + B(r"""
⇥(audit 2026-11-13, round 4: server_match#17) Server shutdown (:Stop): the running ranked match's rated players who are
⇥no longer in the server are rated as abandons, like a leave whose reconnect grace ran out (RankedService/RankedStop); for
⇥the players still here the match is void, as before. Every result write runs in its own tracked thread, and Stop waits
⇥for the ones in flight, at most RankedStop.WriteDeadline seconds, before DataService's profile saves.
]]
""")

WRITES_OLD = B(r"""
local function queueWrite(userId: number, summary: RankedRecord.MatchSummary, info: MatchInfo)
⇥local write: PendingWrite = { UserId = userId, Summary = summary, Info = info, Attempts = 0 }
⇥task.spawn(function()
⇥⇥write.Attempts += 1
⇥⇥if not writeSummary(write) then
⇥⇥⇥table.insert(pendingWrites, write)
⇥⇥end
⇥end)
end

local function retryPendingWrites()
⇥if #pendingWrites == 0 then
⇥⇥return
⇥end
⇥local batch = pendingWrites
⇥pendingWrites = {}
⇥for _, write in batch do
⇥⇥write.Attempts += 1
⇥⇥if not writeSummary(write) then
⇥⇥⇥if write.Attempts < 20 then
⇥⇥⇥⇥table.insert(pendingWrites, write)
⇥⇥⇥else
⇥⇥⇥⇥log:Error("gave up on the ranked result of %d for match %s", write.UserId, write.Info.MatchId)
⇥⇥⇥end
⇥⇥end
⇥end
end
""")

WRITES_NEW = B(r"""
-- (audit 2026-11-13, round 4: server_match#17) How a result write is named in the shutdown logs: "<UserId>/<MatchId>".
local function writeLabel(write: PendingWrite): string
⇥return string.format("%d/%s", write.UserId, write.Info.MatchId)
end

-- (audit 2026-11-13, round 4: server_match#17) One attempt of a result write, in its own thread tracked in `writes`
-- until it returns: Stop waits for it, and maid:Cleanup never cancels it half-way (a retry used to run inside the retry
-- loop's thread, which Stop cancels). A failed attempt waits in pendingWrites; after 20 attempts the result is given up.
local function attemptWrite(write: PendingWrite)
⇥writes:Run(writeLabel(write), function()
⇥⇥write.Attempts += 1
⇥⇥if not writeSummary(write) then
⇥⇥⇥if write.Attempts < 20 then
⇥⇥⇥⇥table.insert(pendingWrites, write)
⇥⇥⇥else
⇥⇥⇥⇥log:Error("gave up on the ranked result of %d for match %s", write.UserId, write.Info.MatchId)
⇥⇥⇥end
⇥⇥end
⇥end)
end

local function queueWrite(userId: number, summary: RankedRecord.MatchSummary, info: MatchInfo)
⇥attemptWrite({ UserId = userId, Summary = summary, Info = info, Attempts = 0 })
end

local function retryPendingWrites()
⇥if #pendingWrites == 0 then
⇥⇥return
⇥end
⇥local batch = pendingWrites
⇥pendingWrites = {}
⇥for _, write in batch do
⇥⇥attemptWrite(write) -- (audit 2026-11-13, round 4: server_match#17) each in flight (was one after another)
⇥end
end
""")

STOP_OLD = B(r"""
-- Server shutdown: an unfinished ranked match is void (nobody is rated for it); queued ladder
-- writes and failed result writes get one last try. May yield briefly.
function RankedService:Stop()
⇥running = false
⇥voidActive("ServerShutdown")
""")

STOP_NEW = B(r"""
-- Server shutdown. (audit 2026-11-13, round 4: server_match#17) The running ranked match is no longer dropped whole: its
-- rated players who are no longer in the server (and anyone whose reconnect grace already ran out) are rated as abandons
-- now, as when a grace runs out (RankedStop.abandonsAtStop: ResultResolver.abandonSummary, a loss with the abandon penalty,
-- written like every result). For the players still here the match is void, as before: no rating change, an unrated
-- result (Reason ServerShutdown). Failed result writes get one last try, then Stop waits for the result writes in flight,
-- at most RankedStop.WriteDeadline seconds (BindToClose's budget is shared with DataService's profile saves, which run
-- after this), and logs the ones still running or lost. Queued ladder writes get one last try. With nothing in flight
-- (ranked off: the sandbox writes at once) it does not wait.
function RankedService:Stop()
⇥running = false
⇥local tracker = active
⇥if tracker ~= nil then
⇥⇥local function isHere(userId: number): boolean
⇥⇥⇥return Players:GetPlayerByUserId(userId) ~= nil
⇥⇥end
⇥⇥local bots = if tracker.Dev then liveBots() else {}
⇥⇥for _, abandon in RankedStop.abandonsAtStop(tracker, isHere, os.clock(), bots) do
⇥⇥⇥log:Info("ranked match %s: %d left before the server closed: abandon", tracker.MatchId, abandon.UserId)
⇥⇥⇥queueWrite(abandon.UserId, abandon.Summary, infoOf(tracker))
⇥⇥end
⇥end
⇥voidActive("ServerShutdown")
""")

WAIT_OLD = "⇥⇥retryPendingWrites()\n⇥end\n⇥local board = ladder\n"
WAIT_NEW = "⇥⇥retryPendingWrites()\n⇥end\n" + B(r"""
⇥-- (audit 2026-11-13, round 4: server_match#17) the result writes still in flight, with a deadline
⇥local still = writes:Wait(RankedStop.WriteDeadline)
⇥if #still > 0 then
⇥⇥log:Warn(
⇥⇥⇥"server closing: %d ranked result write(s) still running after %s s, not waited for: %s",
⇥⇥⇥#still,
⇥⇥⇥tostring(RankedStop.WriteDeadline),
⇥⇥⇥table.concat(still, ", ")
⇥⇥)
⇥end
⇥if #pendingWrites > 0 then
⇥⇥local lost: { string } = {}
⇥⇥for _, write in pendingWrites do
⇥⇥⇥table.insert(lost, writeLabel(write))
⇥⇥end
⇥⇥log:Warn(
⇥⇥⇥"server closing: %d ranked result write(s) failed their last try and are lost: %s",
⇥⇥⇥#lost,
⇥⇥⇥table.concat(lost, ", ")
⇥⇥)
⇥end
⇥local board = ladder
""")

RANKED_SERVICE = (S + "RankedService", "after", [
    (HEADER_OLD, HEADER_NEW),
    ("local RankedRecord = require(script.RankedRecord)\nlocal RankedStore = require(script.RankedStore)\n",
     "local RankedRecord = require(script.RankedRecord)\n"
     f"local RankedStop = require(script.RankedStop) -- {NOTE} the shutdown logic\n"
     "local RankedStore = require(script.RankedStore)\n"),
    ("local pendingWrites: { PendingWrite } = {}\n",
     "local pendingWrites: { PendingWrite } = {}\n"
     f"local writes = RankedStop.newWrites() -- {NOTE} result writes in flight\n"),
    (WRITES_OLD, WRITES_NEW),
    (STOP_OLD, STOP_NEW),
    (WAIT_OLD, WAIT_NEW),
])

JOBS = [
    RANKED_SERVICE,
]

# ---------------------------------------------------------------------------------------------------------------------
# New module: RankedService/RankedStop (the stop logic, runnable in Edit mode)
# ---------------------------------------------------------------------------------------------------------------------
RANKED_STOP = B(r"""
--!strict
--[[
⇥RankedService/RankedStop — (audit 2026-11-13, round 4: server_match#17) what RankedService:Stop does with the running
⇥ranked match and the result writes still in flight when the server closes. A module of its own so specs can run it:
⇥RankedService itself can't run in Edit mode (its match, store and players come from the live services).
⇥  * abandonsAtStop(tracker, isHere, now, bots?): the rated players who are gone become abandons now, the outcome a leave
⇥    gets when its reconnect grace runs out. Graces that already ran out go first (MatchTracker:Expire, as on every tick:
⇥    also a player who came back too late); then every other rated player who is not in the server (MatchTracker:Quit: a
⇥    grace still running counts from the moment they left, so the remake rule is the one an expired grace uses). Returns
⇥    { UserId, Summary } in the tracker's order, Summary = ResultResolver.abandonSummary (a loss at the widest margin
⇥    flagged Abandon: extra points, no demotion protection, the queue lockout), which RankedService writes like every
⇥    result. Players still here are never made abandoners by it, nobody is rated twice (an abandoner is skipped) and an
⇥    ended match gives nothing.
⇥  * newWrites(): the result writes in flight. :Run(label, body) runs `body` in its own thread, counted under `label` until
⇥    it returns (a thread that dies, by an error or a cancel, counts as finished; an error is reported as any thread's
⇥    is), and returns that thread; :Pending() lists the labels still running, sorted; :Wait(deadline, clock?, sleep?)
⇥    yields until none is running or `deadline` seconds have passed, checking every PollInterval, and returns the labels
⇥    still running then (empty: all done). With nothing running it returns at once, without yielding.
⇥  * WriteDeadline: how long Stop waits. BindToClose allows about 30 s in all, and DataService's profile saves run after
⇥    RankedService:Stop.
⇥No Roblox services; the clock and the waits are injectable. Owner: audit-server (RankedService: Chat 22).
]]

local MatchTracker = require(script.Parent.MatchTracker)
local RankedRecord = require(script.Parent.RankedRecord)
local ResultResolver = require(script.Parent.ResultResolver)

export type Abandon = {
⇥UserId: number,
⇥Summary: RankedRecord.MatchSummary,
}

type WritesData = {
⇥_running: { [thread]: string }, -- the thread of each write in flight -> its label
}

local RankedStop = {}

RankedStop.WriteDeadline = 6 -- seconds RankedService:Stop waits for the result writes in flight
RankedStop.PollInterval = 0.1 -- seconds between checks while it waits

local Writes = {}
Writes.__index = Writes

export type Writes = typeof(setmetatable({} :: WritesData, Writes))

-- The rated players of `tracker` (the running match) who are gone, rated as abandons now (see the header). isHere(userId):
-- whether that player is in this server; now: the tracker's clock (os.clock); bots: bots per team (Studio DevRanked).
function RankedStop.abandonsAtStop(
⇥tracker: MatchTracker.MatchTracker,
⇥isHere: (userId: number) -> boolean,
⇥now: number,
⇥bots: { [number]: number }?
): { Abandon }
⇥local abandons: { Abandon } = {}
⇥if tracker.Ended then
⇥⇥return abandons
⇥end
⇥local gone: { [number]: boolean } = {}
⇥for _, userId in tracker:Expire(now) do
⇥⇥gone[userId] = true
⇥end
⇥for _, userId in tracker:GetUserIds() do
⇥⇥if not gone[userId] and not isHere(userId) and tracker:Quit(userId, now) then
⇥⇥⇥gone[userId] = true
⇥⇥end
⇥end
⇥for _, userId in tracker:GetUserIds() do
⇥⇥local summary = if gone[userId] then ResultResolver.abandonSummary(tracker, userId, bots) else nil
⇥⇥if summary ~= nil then
⇥⇥⇥table.insert(abandons, { UserId = userId, Summary = summary })
⇥⇥end
⇥end
⇥return abandons
end

function RankedStop.newWrites(): Writes
⇥local self: WritesData = { _running = {} }
⇥return setmetatable(self, Writes)
end

-- Runs `body` in its own thread, in flight under `label` until it returns. Returns the thread.
function Writes.Run(self: Writes, label: string, body: () -> ()): thread
⇥return task.spawn(function()
⇥⇥local thread = coroutine.running()
⇥⇥self._running[thread] = label
⇥⇥body()
⇥⇥self._running[thread] = nil
⇥end)
end

-- The labels of the writes still running, sorted (a thread that died is forgotten: it finished).
function Writes.Pending(self: Writes): { string }
⇥local labels: { string } = {}
⇥for thread, label in self._running do
⇥⇥if coroutine.status(thread) == "dead" then
⇥⇥⇥self._running[thread] = nil
⇥⇥else
⇥⇥⇥table.insert(labels, label)
⇥⇥end
⇥end
⇥table.sort(labels)
⇥return labels
end

-- Yields until no write is running or `deadline` seconds have passed (clock: default os.clock; sleep: default task.wait).
-- Returns the labels still running then (empty: every write finished). Never yields when nothing is running.
function Writes.Wait(self: Writes, deadline: number, clock: (() -> number)?, sleep: ((seconds: number) -> ())?): { string }
⇥local pending = self:Pending()
⇥if #pending == 0 then
⇥⇥return pending
⇥end
⇥local now: () -> number = clock or os.clock
⇥local pause: (seconds: number) -> () = sleep or function(seconds: number)
⇥⇥task.wait(seconds)
⇥end
⇥local started = now()
⇥while #pending > 0 and now() - started < deadline do
⇥⇥pause(RankedStop.PollInterval)
⇥⇥pending = self:Pending()
⇥end
⇥return pending
end

return RankedStop
""")

# ---------------------------------------------------------------------------------------------------------------------
# New spec: Audit/Server/RankedStop (Edit mode)
# ---------------------------------------------------------------------------------------------------------------------
RANKED_STOP_SPEC = B(r"""
--!strict
-- Audit/Server (2026-11-13, round 4) server_match#17: RankedService:Stop no longer drops the running ranked match and the
-- result writes still in flight. The logic lives in RankedService/RankedStop (RankedService needs the live services, so it
-- can't run in Edit mode); this spec pins it with a fake ranked store whose writes yield (task.wait) and can be held, and
-- fake players here or gone:
--   * the rated players who are gone at Stop are rated as abandons, the outcome of a leave whose reconnect grace ran out
--     (ResultResolver.abandonSummary; the remake rule at the moment they left), and the abandon is written; the players
--     still here are not abandoners (RankedService voids the match for them, as before); nobody is rated twice;
--   * Stop waits for a write still running and returns once it lands; it returns by RankedStop.WriteDeadline when a write
--     hangs (an injected clock) and names it; with nothing in flight (ranked off: the sandbox writes at once) it returns
--     at once;
--   * RankedService:Stop's own source (Edit mode only) runs those steps in that order.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) :: any
local RankedFolder = ServerScriptService.Server.Services.RankedService
local MatchTracker = require(RankedFolder.MatchTracker) :: any
local RankedRecord = require(RankedFolder.RankedRecord) :: any
local RankedStop = require(RankedFolder.RankedStop) :: any
local RankedStore = require(RankedFolder.RankedStore) :: any
local ResultResolver = require(RankedFolder.ResultResolver) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local NOW = 1790000000 -- unix seconds the records are written at
local SEASON = 1
local GRACE = 60
local REMAKE = 60
local PLAYING_AT = 100 -- the tracker's clock (os.clock) when the match reached Playing

-- A 2v2 ranked match in Playing: 101 and 102 on team 1, 201 and 202 on team 2.
local function newMatch(): any
⇥local roster = {}
⇥for _, userId in { 101, 102, 201, 202 } do
⇥⇥table.insert(roster, {
⇥⇥⇥UserId = userId,
⇥⇥⇥TeamId = if userId < 200 then 1 else 2,
⇥⇥⇥Rating = if userId < 200 then 1600 else 1400,
⇥⇥⇥Rd = 100,
⇥⇥})
⇥end
⇥local match = MatchTracker.new({
⇥⇥MatchId = "M17",
⇥⇥QueueId = "RankedTurfWar",
⇥⇥ModeId = "TurfWar",
⇥⇥SeasonId = SEASON,
⇥⇥Dev = false,
⇥⇥Roster = roster,
⇥⇥LaunchedAt = 0,
⇥⇥ReconnectGrace = GRACE,
⇥⇥RemakeWindow = REMAKE,
⇥})
⇥match:MarkPlaying(PLAYING_AT)
⇥return match
end

-- The players in the server (isHere).
local function here(userIds: { number }): ((number) -> boolean)
⇥local set: { [number]: boolean } = {}
⇥for _, userId in userIds do
⇥⇥set[userId] = true
⇥end
⇥return function(userId: number): boolean
⇥⇥return set[userId] == true
⇥end
end

local function idsOf(abandons: { any }): { number }
⇥local ids: { number } = {}
⇥for _, abandon in abandons do
⇥⇥table.insert(ids, abandon.UserId)
⇥end
⇥return ids
end

local function quietLog(): any
⇥local noop = function() end
⇥return { Debug = noop, Info = noop, Warn = noop, Error = noop }
end

-- Every gate a test made: released after each test, so a failing expectation never leaves a write waiting.
local gates: { any } = {}

-- A ranked store whose writes yield (task.wait) and then wait while their gate is Held: a DataStore request still running
-- when the server closes. Reads do not wait.
local function heldStore(): (any, any, any)
⇥local backend: any = RankedStore.newMockBackend()
⇥local gate = { Held = true, Writes = 0 }
⇥table.insert(gates, gate)
⇥local update = backend.UpdateAsync
⇥backend.UpdateAsync = function(self: any, key: string, transform: any): any
⇥⇥gate.Writes += 1
⇥⇥task.wait()
⇥⇥while gate.Held do
⇥⇥⇥task.wait()
⇥⇥end
⇥⇥return update(self, key, transform)
⇥end
⇥local store = RankedStore.new({ Kind = "Mock", Backend = backend, KeyPrefix = "Spec_", Attempts = 1, Log = quietLog() })
⇥return store, gate, backend
end

-- What RankedService's writeSummary does with one summary: RankedRecord.applyMatch inside the store's atomic update.
local function write(store: any, userId: number, summary: any)
⇥store:UpdateAsync(userId, function(old: any): any
⇥⇥local record = RankedRecord.reconcile(old, SEASON, NOW)
⇥⇥record = (RankedRecord.prepare(record, SEASON, NOW))
⇥⇥local updated = RankedRecord.applyMatch(record, summary, NOW)
⇥⇥return updated
⇥end)
end

return function(t: TestKit.Context)
⇥t.afterEach(function()
⇥⇥for _, gate in gates do
⇥⇥⇥gate.Held = false
⇥⇥end
⇥⇥table.clear(gates)
⇥end)

⇥t.describe("server_match#17: the running ranked match at Stop", function()
⇥⇥t.it("rates every rated player who is gone as an abandon; the players still here are not abandoners", function()
⇥⇥⇥local match = newMatch()
⇥⇥⇥t.expect(match:Disconnected(102, PLAYING_AT + 300)).toBe(true) -- left; the grace still runs at Stop
⇥⇥⇥-- 202 is gone without the tracker seeing it leave (still Present); 101 and 201 are here
⇥⇥⇥local abandons = RankedStop.abandonsAtStop(match, here({ 101, 201 }), PLAYING_AT + 300 + GRACE - 10, {})
⇥⇥⇥t.expect(idsOf(abandons)).toEqual({ 102, 202 })
⇥⇥⇥for _, abandon in abandons do
⇥⇥⇥⇥-- the outcome of a leave whose grace ran out: a loss at the widest margin, flagged Abandon (the penalty)
⇥⇥⇥⇥t.expect(abandon.Summary).toEqual(ResultResolver.abandonSummary(match, abandon.UserId, {}))
⇥⇥⇥⇥t.expect(abandon.Summary.MatchId).toBe("M17")
⇥⇥⇥⇥t.expect(abandon.Summary.Outcome).toBe("Loss")
⇥⇥⇥⇥t.expect(abandon.Summary.Abandon).toBe(true)
⇥⇥⇥⇥t.expect(abandon.Summary.MarginFactor).toBe(RankedConfig.Margin.MaxFactor)
⇥⇥⇥⇥t.expect(match:GetPresence(abandon.UserId)).toBe("Abandoned")
⇥⇥⇥end
⇥⇥⇥t.expect(match:GetPresence(101)).toBe("Present")
⇥⇥⇥t.expect(match:GetPresence(201)).toBe("Present")
⇥⇥⇥-- both left long after Playing: no remake; each abandoner's team is marked (teammate loss forgiveness)
⇥⇥⇥t.expect(match.Remade).toBe(false)
⇥⇥⇥t.expect(match.AbandonTeams).toEqual({ [1] = 1, [2] = 1 })
⇥⇥end)

⇥⇥t.it("judges the remake rule at the moment they left, as an expired grace does", function()
⇥⇥⇥local match = newMatch()
⇥⇥⇥match:Disconnected(102, PLAYING_AT + REMAKE - 10) -- inside the remake window
⇥⇥⇥local abandons = RankedStop.abandonsAtStop(match, here({ 101, 201, 202 }), PLAYING_AT + REMAKE + 20, {})
⇥⇥⇥t.expect(idsOf(abandons)).toEqual({ 102 })
⇥⇥⇥t.expect(match.Remade).toBe(true)
⇥⇥end)

⇥⇥t.it("a grace that ran out is an abandon, also for a player back too late; nobody is rated twice", function()
⇥⇥⇥local match = newMatch()
⇥⇥⇥match:Disconnected(102, PLAYING_AT + 200)
⇥⇥⇥t.expect(match:Reconnected(102, PLAYING_AT + 200 + GRACE + 5)).toBe(false) -- back after the grace: still Disconnected
⇥⇥⇥t.expect(match:Quit(202, PLAYING_AT + 250)).toBe(true) -- QUIT MATCH: rated as an abandon back then
⇥⇥⇥local present = here({ 101, 102, 201 })
⇥⇥⇥local abandons = RankedStop.abandonsAtStop(match, present, PLAYING_AT + 200 + GRACE + 10, {})
⇥⇥⇥t.expect(idsOf(abandons)).toEqual({ 102 })
⇥⇥⇥t.expect(match:GetPresence(102)).toBe("Abandoned")
⇥⇥⇥t.expect(match:GetPresence(101)).toBe("Present")
⇥⇥⇥t.expect(#RankedStop.abandonsAtStop(match, present, PLAYING_AT + 1000, {})).toBe(0)
⇥⇥end)

⇥⇥t.it("gives nothing once the match ended", function()
⇥⇥⇥local match = newMatch()
⇥⇥⇥match:Disconnected(102, PLAYING_AT + 10)
⇥⇥⇥match:End()
⇥⇥⇥t.expect(#RankedStop.abandonsAtStop(match, here({}), PLAYING_AT + 20, {})).toBe(0)
⇥⇥⇥t.expect(match:GetPresence(102)).toBe("Disconnected")
⇥⇥end)
⇥end)

⇥t.describe("server_match#17: the result writes in flight at Stop", function()
⇥⇥t.it("waits for a write still running and returns once the abandon is recorded", function()
⇥⇥⇥local match = newMatch()
⇥⇥⇥match:Disconnected(102, PLAYING_AT + 300)
⇥⇥⇥local abandons = RankedStop.abandonsAtStop(match, here({ 101, 201, 202 }), PLAYING_AT + 310, {})
⇥⇥⇥t.expect(idsOf(abandons)).toEqual({ 102 })
⇥⇥⇥local store, gate, backend = heldStore()
⇥⇥⇥local writes = RankedStop.newWrites()
⇥⇥⇥writes:Run("102/M17", function()
⇥⇥⇥⇥write(store, 102, abandons[1].Summary)
⇥⇥⇥end)
⇥⇥⇥t.expect(writes:Pending()).toEqual({ "102/M17" })
⇥⇥⇥local sleeps = 0
⇥⇥⇥local started = os.clock()
⇥⇥⇥local still = writes:Wait(RankedStop.WriteDeadline, nil, function(_seconds: number)
⇥⇥⇥⇥sleeps += 1
⇥⇥⇥⇥if sleeps == 2 then
⇥⇥⇥⇥⇥gate.Held = false -- the request completes while Stop waits
⇥⇥⇥⇥end
⇥⇥⇥⇥task.wait()
⇥⇥⇥end)
⇥⇥⇥t.expect(still).toEqual({})
⇥⇥⇥t.expect(sleeps >= 2).toBe(true)
⇥⇥⇥t.expect(os.clock() - started < RankedStop.WriteDeadline).toBe(true)
⇥⇥⇥t.expect(gate.Writes).toBe(1)
⇥⇥⇥-- written before Stop returned: a loss and an abandon, the match counted once
⇥⇥⇥local record = RankedRecord.reconcile(backend.Data["Spec_102"], SEASON, NOW)
⇥⇥⇥t.expect(record.Career.Abandons).toBe(1)
⇥⇥⇥t.expect(record.Season.Losses).toBe(1)
⇥⇥⇥t.expect(table.find(record.RecentMatchIds, "M17") ~= nil).toBe(true)
⇥⇥end)

⇥⇥t.it("returns by the deadline when a write hangs and names it; the write itself is not cut off", function()
⇥⇥⇥local store, gate, backend = heldStore()
⇥⇥⇥local writes = RankedStop.newWrites()
⇥⇥⇥writes:Run("202/M17", function()
⇥⇥⇥⇥write(store, 202, ResultResolver.abandonSummary(newMatch(), 202, {}))
⇥⇥⇥end)
⇥⇥⇥local now = 0
⇥⇥⇥local still = writes:Wait(RankedStop.WriteDeadline, function(): number
⇥⇥⇥⇥return now
⇥⇥⇥end, function(seconds: number)
⇥⇥⇥⇥now += seconds -- an injected clock: the deadline passes without real waiting
⇥⇥⇥end)
⇥⇥⇥t.expect(still).toEqual({ "202/M17" })
⇥⇥⇥t.expect(now >= RankedStop.WriteDeadline).toBe(true)
⇥⇥⇥t.expect(now < RankedStop.WriteDeadline + RankedStop.PollInterval + 0.001).toBe(true)
⇥⇥⇥-- the write keeps running: once its request completes it lands
⇥⇥⇥gate.Held = false
⇥⇥⇥for _ = 1, 30 do
⇥⇥⇥⇥if #writes:Pending() == 0 then
⇥⇥⇥⇥⇥break
⇥⇥⇥⇥end
⇥⇥⇥⇥task.wait()
⇥⇥⇥end
⇥⇥⇥t.expect(writes:Pending()).toEqual({})
⇥⇥⇥t.expect(backend.Data["Spec_202"] ~= nil).toBe(true)
⇥⇥end)

⇥⇥t.it("returns at once when nothing is in flight (ranked off: the sandbox store writes at once)", function()
⇥⇥⇥local writes = RankedStop.newWrites()
⇥⇥⇥local sleeps = 0
⇥⇥⇥local function sleep(_seconds: number)
⇥⇥⇥⇥sleeps += 1
⇥⇥⇥end
⇥⇥⇥t.expect(writes:Wait(RankedStop.WriteDeadline, nil, sleep)).toEqual({})
⇥⇥⇥-- RankedStore's in-memory sandbox never yields: the write is done before Run returns
⇥⇥⇥local backend = RankedStore.newMockBackend()
⇥⇥⇥local sandbox = RankedStore.new({ Kind = "Mock", Backend = backend, KeyPrefix = "Spec_", Log = quietLog() })
⇥⇥⇥writes:Run("101/M17", function()
⇥⇥⇥⇥write(sandbox, 101, ResultResolver.abandonSummary(newMatch(), 101, {}))
⇥⇥⇥end)
⇥⇥⇥t.expect(writes:Pending()).toEqual({})
⇥⇥⇥t.expect(writes:Wait(RankedStop.WriteDeadline, nil, sleep)).toEqual({})
⇥⇥⇥t.expect(sleeps).toBe(0)
⇥⇥⇥t.expect(backend.Data["Spec_101"] ~= nil).toBe(true)
⇥⇥end)

⇥⇥t.it("a write whose thread died (an error, a cancel) no longer holds Stop", function()
⇥⇥⇥local store = heldStore()
⇥⇥⇥local writes = RankedStop.newWrites()
⇥⇥⇥local thread = writes:Run("201/M17", function()
⇥⇥⇥⇥write(store, 201, ResultResolver.abandonSummary(newMatch(), 201, {}))
⇥⇥⇥end)
⇥⇥⇥t.expect(writes:Pending()).toEqual({ "201/M17" })
⇥⇥⇥task.cancel(thread)
⇥⇥⇥local sleeps = 0
⇥⇥⇥t.expect(writes:Wait(RankedStop.WriteDeadline, nil, function(_seconds: number)
⇥⇥⇥⇥sleeps += 1
⇥⇥⇥end)).toEqual({})
⇥⇥⇥t.expect(sleeps).toBe(0)
⇥⇥end)

⇥⇥t.it("waits a few seconds at most: BindToClose's budget is shared with the profile saves after it", function()
⇥⇥⇥t.expect(RankedStop.WriteDeadline >= 5).toBe(true)
⇥⇥⇥t.expect(RankedStop.WriteDeadline <= 8).toBe(true)
⇥⇥end)
⇥end)

⇥t.describe("server_match#17: RankedService:Stop", function()
⇥⇥t.it("rates the gone players, voids the match, then waits for the writes in flight with the deadline", function()
⇥⇥⇥local ok, source = pcall(function(): string
⇥⇥⇥⇥return (RankedFolder :: any).Source
⇥⇥⇥end)
⇥⇥⇥if not ok or type(source) ~= "string" then
⇥⇥⇥⇥return -- ModuleScript.Source is readable in Edit mode only (the suite's runs); skipped elsewhere
⇥⇥⇥end
⇥⇥⇥local stop = string.match(source, "\nfunction RankedService:Stop%(%)\n(.-)\nend\n")
⇥⇥⇥if stop == nil then
⇥⇥⇥⇥t.fail("RankedService:Stop() not found")
⇥⇥⇥⇥return
⇥⇥⇥end
⇥⇥⇥local from = 1
⇥⇥⇥for _, step in {
⇥⇥⇥⇥"RankedStop.abandonsAtStop(",
⇥⇥⇥⇥"queueWrite(",
⇥⇥⇥⇥"voidActive(\"ServerShutdown\")",
⇥⇥⇥⇥"maid:Cleanup()",
⇥⇥⇥⇥"writes:Wait(RankedStop.WriteDeadline)",
⇥⇥⇥⇥"board:Flush(",
⇥⇥⇥} do
⇥⇥⇥⇥local at = string.find(stop, step, from, true)
⇥⇥⇥⇥if at == nil then
⇥⇥⇥⇥⇥t.fail("RankedService:Stop no longer runs " .. step .. " in this order")
⇥⇥⇥⇥⇥return
⇥⇥⇥⇥end
⇥⇥⇥⇥from = at + #step
⇥⇥⇥end
⇥⇥⇥-- every result write (a first try, a retry) runs as a tracked write
⇥⇥⇥t.expect(string.find(source, "writes:Run(", 1, true) ~= nil).toBe(true)
⇥⇥end)
⇥end)
end
""")

NEW_MODULES = [
    (S + "RankedService", "RankedStop", RANKED_STOP),
    (T + "Audit.Server", "RankedStop.spec", RANKED_STOP_SPEC),
]
