--!strict
--[[
	RankedService/RankedStop — (audit 2026-11-13, round 4: server_match#17) what RankedService:Stop does with the running
	ranked match and the result writes still in flight when the server closes. A module of its own so specs can run it:
	RankedService itself can't run in Edit mode (its match, store and players come from the live services).
	  * abandonsAtStop(tracker, isHere, now, bots?): the rated players who are gone become abandons now, the outcome a leave
	    gets when its reconnect grace runs out. Graces that already ran out go first (MatchTracker:Expire, as on every tick:
	    also a player who came back too late); then every other rated player who is not in the server (MatchTracker:Quit: a
	    grace still running counts from the moment they left, so the remake rule is the one an expired grace uses). Returns
	    { UserId, Summary } in the tracker's order, Summary = ResultResolver.abandonSummary (a loss at the widest margin
	    flagged Abandon: extra points, no demotion protection, the queue lockout), which RankedService writes like every
	    result. Players still here are never made abandoners by it, nobody is rated twice (an abandoner is skipped) and an
	    ended match gives nothing.
	  * newWrites(): the result writes in flight. :Run(label, body) runs `body` in its own thread, counted under `label` until
	    it returns (a thread that dies, by an error or a cancel, counts as finished; an error is reported as any thread's
	    is), and returns that thread; :Pending() lists the labels still running, sorted; :Wait(deadline, clock?, sleep?)
	    yields until none is running or `deadline` seconds have passed, checking every PollInterval, and returns the labels
	    still running then (empty: all done). With nothing running it returns at once, without yielding.
	  * WriteDeadline: how long Stop waits. BindToClose allows about 30 s in all, and DataService's profile saves run after
	    RankedService:Stop.
	No Roblox services; the clock and the waits are injectable. Owner: audit-server (RankedService: Chat 22).
]]

local MatchTracker = require(script.Parent.MatchTracker)
local RankedRecord = require(script.Parent.RankedRecord)
local ResultResolver = require(script.Parent.ResultResolver)

export type Abandon = {
	UserId: number,
	Summary: RankedRecord.MatchSummary,
}

type WritesData = {
	_running: { [thread]: string }, -- the thread of each write in flight -> its label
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
	tracker: MatchTracker.MatchTracker,
	isHere: (userId: number) -> boolean,
	now: number,
	bots: { [number]: number }?
): { Abandon }
	local abandons: { Abandon } = {}
	if tracker.Ended then
		return abandons
	end
	local gone: { [number]: boolean } = {}
	for _, userId in tracker:Expire(now) do
		gone[userId] = true
	end
	for _, userId in tracker:GetUserIds() do
		if not gone[userId] and not isHere(userId) and tracker:Quit(userId, now) then
			gone[userId] = true
		end
	end
	for _, userId in tracker:GetUserIds() do
		local summary = if gone[userId] then ResultResolver.abandonSummary(tracker, userId, bots) else nil
		if summary ~= nil then
			table.insert(abandons, { UserId = userId, Summary = summary })
		end
	end
	return abandons
end

function RankedStop.newWrites(): Writes
	local self: WritesData = { _running = {} }
	return setmetatable(self, Writes)
end

-- Runs `body` in its own thread, in flight under `label` until it returns. Returns the thread.
function Writes.Run(self: Writes, label: string, body: () -> ()): thread
	return task.spawn(function()
		local thread = coroutine.running()
		self._running[thread] = label
		body()
		self._running[thread] = nil
	end)
end

-- The labels of the writes still running, sorted (a thread that died is forgotten: it finished).
function Writes.Pending(self: Writes): { string }
	local labels: { string } = {}
	for thread, label in self._running do
		if coroutine.status(thread) == "dead" then
			self._running[thread] = nil
		else
			table.insert(labels, label)
		end
	end
	table.sort(labels)
	return labels
end

-- Yields until no write is running or `deadline` seconds have passed (clock: default os.clock; sleep: default task.wait).
-- Returns the labels still running then (empty: every write finished). Never yields when nothing is running.
function Writes.Wait(self: Writes, deadline: number, clock: (() -> number)?, sleep: ((seconds: number) -> ())?): { string }
	local pending = self:Pending()
	if #pending == 0 then
		return pending
	end
	local now: () -> number = clock or os.clock
	local pause: (seconds: number) -> () = sleep or function(seconds: number)
		task.wait(seconds)
	end
	local started = now()
	while #pending > 0 and now() - started < deadline do
		pause(RankedStop.PollInterval)
		pending = self:Pending()
	end
	return pending
end

return RankedStop
