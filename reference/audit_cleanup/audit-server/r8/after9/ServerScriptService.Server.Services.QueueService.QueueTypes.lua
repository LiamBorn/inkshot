--!strict
--[[
	QueueTypes — the queue entry, match ticket and QueuePool interface shared by QueueService and
	MatchmakingService.

	A QueuePool is where matchmaking reads searching groups from:
	  * LocalQueuePool (phase 1, single place): in-memory, synchronous.
	  * MemoryStoreQueuePool (phase 2, lobby + match places): MemoryStoreService sorted maps shared
	    by every lobby server; methods yield; a per-playlist lease elects one matchmaker at a time;
	    matched players receive MatchTickets that their own server turns into a teleport.
	Owner: Chat 21.
]]

-- One searching group: a solo player or a whole party. Parties never split.
export type QueueEntry = {
	EntryId: string, -- unique per enqueue: "S:<userId>:<seq>" or "P:<partyId>:<seq>"
	QueueId: string, -- playlist id (QueueConfig.Playlists)
	PartyId: string?,
	LeaderUserId: number,
	UserIds: { number }, -- leader first
	EnqueuedAt: number, -- server time (workspace:GetServerTimeNow)
	SourceJobId: string?, -- phase 2: the lobby server that owns these players
	-- (matchmaking 2026-10-20) a Solo playlist's search: kept on this server only (never published to the pool);
	-- MatchmakingService's solo pass launches it alone
	Solo: boolean?,
	-- (audit 2026-11-14, round 8: Regions) the leader's region bucket (QueueConfig.Matchmaking.RegionCountries) while
	-- RegionFirst is on; nil = unknown or the switch off: fits any region (MatchFormer.Form)
	Region: string?,
}

-- Phase 2: what a matched player's lobby server needs to send them to the reserved match server.
export type MatchTicket = {
	MatchId: string,
	QueueId: string,
	ModeId: string,
	MapId: string,
	PlaceId: number,
	AccessCode: string, -- TeleportService reserved-server access code
	TeamId: number,
	CreatedAt: number,
	-- (matchmaking 2026-10-20) players per team (MatchFound / TeleportData), and an arcade late join (the match runs
	-- already: the arrival screen skips the roster wait)
	TeamSize: number?,
	Late: boolean?,
}

export type QueuePool = {
	Kind: "Local" | "MemoryStore",
	-- Adds or replaces an entry (yields for MemoryStore).
	Publish: (self: QueuePool, entry: QueueEntry) -> (boolean, string?),
	Unpublish: (self: QueuePool, queueId: string, entryId: string) -> (),
	-- Unclaimed entries, oldest first, at most `limit`.
	Snapshot: (self: QueuePool, queueId: string, limit: number) -> { QueueEntry },
	-- All-or-nothing claim of entries for one match; false if any entry is gone or already claimed.
	Claim: (self: QueuePool, queueId: string, entryIds: { string }, matchId: string) -> boolean,
	-- Undo a claim (launch failed): the entries become searchable again with their original time.
	Release: (self: QueuePool, queueId: string, entryIds: { string }, matchId: string) -> (),
	Remove: (self: QueuePool, queueId: string, entryIds: { string }) -> (),
	-- True when this server may form matches for the playlist now (phase 2 leader election).
	AcquireLease: (self: QueuePool, queueId: string) -> boolean,
	-- (matchmaking 2026-10-20, C8) gives the playlist's lease up (nobody searches it any more); no-op when not held.
	ReleaseLease: (self: QueuePool, queueId: string) -> (),
	-- (matchmaking 2026-10-20, D4) `jobId` = the player's lobby server (the entry's SourceJobId): its tickets are then
	-- read in one call (TakeTickets); without it the ticket is keyed by the UserId alone (TakeTicket).
	PostTicket: (self: QueuePool, userId: number, ticket: MatchTicket, jobId: string?) -> boolean,
	TakeTicket: (self: QueuePool, userId: number) -> MatchTicket?,
	-- (matchmaking 2026-10-20, D4) every ticket addressed to the lobby server `jobId`, taken (removed) at once:
	-- UserId -> MatchTicket.
	TakeTickets: (self: QueuePool, jobId: string) -> { [number]: MatchTicket },
	-- (matchmaking 2026-10-20, C7) re-arms the lifetime of this server's published entries (a dead server's searches
	-- vanish within EntryTtl); an entry that is gone (matched, expired) is not re-created. Returns the EntryIds not found.
	Refresh: (self: QueuePool, entries: { QueueEntry }) -> { string },
}

return {}
