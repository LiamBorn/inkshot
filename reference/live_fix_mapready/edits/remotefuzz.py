FILE = "RemoteFuzz.spec.lua"
EDITS = [
(
"""	-- (Chat 27B) QUIT MATCH: an unknown match id is refused (NoMatch while idle, WrongMatch in a match).
	RequestLeaveMatch = { Fields = { field("MatchId", "string", "qa-fuzz-no-such-match") } },
""",
"""	-- (Chat 27B) QUIT MATCH: an unknown match id is refused (NoMatch while idle, WrongMatch in a match).
	RequestLeaveMatch = { Fields = { field("MatchId", "string", "qa-fuzz-no-such-match") } },
	-- (2026-10-12, live fix: map confirmations) an unknown map id is not the active map: ignored (Stale), only logged.
	MapReady = { Fields = { field("MapId", "string", "QaNoSuchMap") } },
""",
),
]
