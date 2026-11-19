"""Step 5 edits: QueueCore, QueueService, QueueConfig (EntryTtl), DataConfig, ProfileManager."""
import os

HERE = os.path.dirname(os.path.abspath(__file__))


def edit(src, out, pairs):
    s = open(os.path.join(HERE, src), encoding="utf-8").read()
    for old, new in pairs:
        n = s.count(old)
        assert n == 1, (src, n, old[:100])
        s = s.replace(old, new)
    open(os.path.join(HERE, out), "w", encoding="utf-8").write(s)
    data = s.encode()
    h = 0
    for b in data:
        h = (h * 31 + b) % 4294967296
    print(len(data), h, out)


edit("../after/QueueCore.lua", "../after/QueueCore.s5.lua", [
    (
        """	QueueService wires one QueueCore to remotes, PartyService and Players; specs drive it directly.
	Owner: Chat 21.""",
        """	QueueService wires one QueueCore to remotes, PartyService and Players; specs drive it directly.
	(matchmaking 2026-10-20, BACKEND D2-D3) A formed match shows "Found" (MATCH FOUND!) until the server calls the
	teleport (SetJoining: "Joining", held while the teleport and its retries run); a failed teleport re-queues the
	player with the original search start (Join's EnqueuedAt option) and the reason "TeleportFailed".
	Owner: Chat 21.""",
    ),
    (
        """export type FoundInfo = { MatchId: string, Teleporting: boolean }""",
        """-- (matchmaking 2026-10-20) Hold: seconds "Found" lasts (default FoundHold; a teleporting match holds it until the
-- teleport, SetJoining).
export type FoundInfo = { MatchId: string, Teleporting: boolean, Hold: number? }
-- (matchmaking 2026-10-20) Join options: a re-queue keeps its original search start and says why.
export type JoinOptions = { EnqueuedAt: number?, Reason: string? }""",
    ),
    (
        """type FoundRecord = { QueueId: string, State: "Found" | "Joining", Until: number }""",
        """type FoundRecord = { QueueId: string, State: "Found" | "Joining", Until: number, EnqueuedAt: number? }""",
    ),
    (
        """function QueueCore.Join(self: QueueCore, player: Player, queueId: string): (boolean, string?)""",
        """function QueueCore.Join(self: QueueCore, player: Player, queueId: string, options: JoinOptions?): (boolean, string?)""",
    ),
    (
        """		EnqueuedAt = self._now(),
		SourceJobId = self._jobId,""",
        """		-- (matchmaking 2026-10-20) a re-queue after a failed teleport keeps its place
		EnqueuedAt = if options ~= nil and options.EnqueuedAt ~= nil then options.EnqueuedAt else self._now(),
		SourceJobId = self._jobId,""",
    ),
    (
        """	for _, memberId in userIds do
		self:PublishStatus(memberId)
	end
	self:_notifyChanged(queueId)
	return true, nil
end""",
        """	for _, memberId in userIds do
		self:PublishStatus(memberId, if options ~= nil then options.Reason else nil)
	end
	self:_notifyChanged(queueId)
	return true, nil
end""",
    ),
    (
        """	Matchmaking formed a match with these entries: they stop searching locally and their players
	see "Found" ("Joining" when teleporting) for FoundHold seconds. Returns the entries it removed.
	The pool side is handled by the matchmaker.""",
        """	Matchmaking formed a match with these entries: they stop searching locally and their players
	see "Found" for FoundHold seconds (info.Hold: a teleporting match keeps "Found" until SetJoining). Returns the
	entries it removed. The pool side is handled by the matchmaker.""",
    ),
    (
        """				self._found[userId] = {
					QueueId = entry.QueueId,
					State = if info.Teleporting then "Joining" else "Found",
					Until = now + self._foundHold,
				}""",
        """				self._found[userId] = {
					QueueId = entry.QueueId,
					-- (matchmaking 2026-10-20) MATCH FOUND!; "Joining" only once the teleport is called (SetJoining)
					State = "Found",
					Until = now + (info.Hold or self._foundHold),
					EnqueuedAt = entry.EnqueuedAt,
				}""",
    ),
    (
        """-- Search timeouts, Found -> Idle transitions and periodic EstimatedWait refreshes.""",
        """--[[
	(matchmaking 2026-10-20, BACKEND D3) The server calls TeleportAsync now: these found players see "Joining" for
	`hold` seconds (the teleport and its retries). `reason` = "TeleportRetry" on a retry.
]]
function QueueCore.SetJoining(self: QueueCore, userIds: { number }, hold: number, reason: string?)
	local now = self._now()
	for _, userId in userIds do
		local found = self._found[userId]
		if found then
			found.State = "Joining"
			found.Until = now + hold
			self:PublishStatus(userId, reason)
		end
	end
end

-- (matchmaking 2026-10-20) The found record of `userId` (playlist, state, the search's start), or nil.
function QueueCore.GetFound(self: QueueCore, userId: number): { QueueId: string, State: string, EnqueuedAt: number? }?
	local found = self._found[userId]
	if found == nil then
		return nil
	end
	return { QueueId = found.QueueId, State = found.State, EnqueuedAt = found.EnqueuedAt }
end

-- (matchmaking 2026-10-20) Ends a found record now (a teleport given up): Idle with `reason`.
function QueueCore.ClearFound(self: QueueCore, userId: number, reason: string?)
	if self._found[userId] ~= nil then
		self._found[userId] = nil
		self:PublishStatus(userId, reason)
	end
end

-- Search timeouts, Found -> Idle transitions and periodic EstimatedWait refreshes.""",
    ),
])

edit("../after/QueueService.lua", "../after/QueueService.s5.lua", [
    (
        """export type FoundInfo = QueueCore.FoundInfo
""",
        """export type FoundInfo = QueueCore.FoundInfo
export type JoinOptions = QueueCore.JoinOptions
""",
    ),
    (
        """-- Matched entries stop searching; their players see Found / Joining.
function QueueService:MarkFound(entryIds: { string }, info: FoundInfo): { QueueEntry }
	return getCore():MarkFound(entryIds, info)
end""",
        """-- Matched entries stop searching; their players see Found / Joining.
function QueueService:MarkFound(entryIds: { string }, info: FoundInfo): { QueueEntry }
	return getCore():MarkFound(entryIds, info)
end

-- (matchmaking 2026-10-20) The teleport is called now: "Joining" for `hold` s ("TeleportRetry" on a retry).
function QueueService:SetJoining(userIds: { number }, hold: number, reason: string?)
	getCore():SetJoining(userIds, hold, reason)
end

-- (matchmaking 2026-10-20) A failed teleport: back to searching with the original search start and `reason`.
function QueueService:Requeue(player: Player, queueId: string, enqueuedAt: number?, reason: string?): (boolean, string?)
	assertPlayer(player, "Requeue")
	return getCore():Join(player, queueId, { EnqueuedAt = enqueuedAt, Reason = reason })
end

-- (matchmaking 2026-10-20) The player's found record ({ QueueId, State, EnqueuedAt? }) or nil.
function QueueService:GetFound(userId: number): { QueueId: string, State: string, EnqueuedAt: number? }?
	return getCore():GetFound(userId)
end

-- (matchmaking 2026-10-20) Ends a found record now: Idle with `reason`.
function QueueService:ClearFound(userId: number, reason: string?)
	getCore():ClearFound(userId, reason)
end""",
    ),
])

edit("../after/QueueConfig.lua", "../after/QueueConfig.s5.lua", [
    (
        """		EntryTtl = 1200, -- MemoryStore expiry for published entries (phase 2); > MaxSearchTime""",
        """		-- MemoryStore expiry for published entries (phase 2). (matchmaking 2026-10-20, C7) was 1200: the lobby server
		-- re-arms its entries every Matchmaking.EntryRefresh (20 s), so a dead server's searches vanish within a minute
		EntryTtl = 60,""",
    ),
])

edit("../before/DataConfig.lua", "../after/DataConfig.s5.lua", [
    (
        """	LockRetryInterval: number,
	LockWaitMax: number,""",
        """	LockRetryInterval: number,
	LockRetryFast: number?, -- (matchmaking 2026-10-20) see the config below
	LockRetryFastFor: number?,
	LockWaitMax: number,""",
    ),
    (
        """	SessionLockTimeout = 180,
	LockRetryInterval = 5,
	LockWaitMax = 30,""",
        """	SessionLockTimeout = 180,
	LockRetryInterval = 5,
	-- (matchmaking 2026-10-20, DC1) a player arriving from another server of this place (a matchmaking teleport, the
	-- trip back to a lobby) often finds that server's lock for a moment (it releases at PlayerRemoving): retry every
	-- LockRetryFast s during the first LockRetryFastFor s of waiting, then every LockRetryInterval
	LockRetryFast = 1,
	LockRetryFastFor = 10,
	LockWaitMax = 30,""",
    ),
])

edit("../before/ProfileManager.lua", "../after/ProfileManager.s5.lua", [
    (
        """		else
			self._log:Info(
				"%s (%d): profile locked by %s; retrying in %g s",
				player.Name,
				player.UserId,
				describeSession(session, self._now()),
				config.LockRetryInterval
			)
			self._wait(config.LockRetryInterval)
			waited += config.LockRetryInterval
		end""",
        """		else
			-- (matchmaking 2026-10-20, DC1) a teleport's old server releases at PlayerRemoving: retry fast at first
			local fastFor = config.LockRetryFastFor or 0
			local interval = if waited < fastFor then (config.LockRetryFast or config.LockRetryInterval) else config.LockRetryInterval
			self._log:Info(
				"%s (%d): profile locked by %s; retrying in %g s",
				player.Name,
				player.UserId,
				describeSession(session, self._now()),
				interval
			)
			self._wait(interval)
			waited += interval
		end""",
    ),
])
