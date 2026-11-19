FILE = "PlayerConfig.lua"
EDITS = [
(
"""		ClientArea = {
			MapWait = 6,
			MapSettle = 2, -- SPAWN opens ~1 s after a new map (MatchConfig Loading): an immediate deploy waits <= 1 s
			StreamTimeout = 2,
		},
""",
"""		-- (2026-10-12, live fix: slow devices; reference/live_fix_mapready) A client that confirms its maps (MapReady,
		-- sent by its PaintController once a new ActiveMap is bound) is held until it confirmed the new map instead of
		-- MapSettle (still at most MapWait); MapAck = false: MapSettle for everyone again (the old timers).
		ClientArea = {
			MapWait = 6,
			MapSettle = 2, -- SPAWN opens ~1 s after a new map (MatchConfig Loading): an immediate deploy waits <= 1 s
			StreamTimeout = 2,
			MapAck = true,
		},
""",
),
]
