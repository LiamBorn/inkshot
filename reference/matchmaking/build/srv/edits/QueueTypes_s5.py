SRC = "../after/QueueTypes.lua"  # live after step 2 (2689 / 1599695974)
OUT = "../after/QueueTypes.s5.lua"

EDITS = [
    (
        """	AccessCode: string, -- TeleportService reserved-server access code
	TeamId: number,
	CreatedAt: number,
}""",
        """	AccessCode: string, -- TeleportService reserved-server access code
	TeamId: number,
	CreatedAt: number,
	-- (matchmaking 2026-10-20) players per team (MatchFound / TeleportData), and an arcade late join (the match runs
	-- already: the arrival screen skips the roster wait)
	TeamSize: number?,
	Late: boolean?,
}""",
    ),
    (
        """	-- True when this server may form matches for the playlist now (phase 2 leader election).
	AcquireLease: (self: QueuePool, queueId: string) -> boolean,
	PostTicket: (self: QueuePool, userId: number, ticket: MatchTicket) -> boolean,
	TakeTicket: (self: QueuePool, userId: number) -> MatchTicket?,
}""",
        """	-- True when this server may form matches for the playlist now (phase 2 leader election).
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
}""",
    ),
]
