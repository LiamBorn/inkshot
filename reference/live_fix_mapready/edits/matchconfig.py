FILE = "MatchConfig.lua"
EDITS = [
(
"""	Map: { LobbyMapId: string?, DefaultMaxPlayers: number, UnloadOnReset: boolean },
""",
"""	Map: { LobbyMapId: string?, DefaultMaxPlayers: number, UnloadOnReset: boolean },
	-- (2026-10-12, live fix: slow devices) Loading waits for the players' map confirmations (see the value below)
	MapReady: { Enabled: boolean, MaxWait: number }?,
""",
),
(
"""		UnloadOnReset = true, -- a fresh copy of the lobby map is loaded after every match
	},
""",
"""		UnloadOnReset = true, -- a fresh copy of the lobby map is loaded after every match
	},

	-- (2026-10-12, live fix: slow devices; reference/live_fix_mapready) Loading ends once its timer ran out AND every
	-- human player's client confirmed the round's map (MapReady -> RespawnService:HasClientMap; players whose client
	-- never confirmed a map count after Respawn.ClientArea.MapSettle), at most MaxWait seconds after Loading began, so
	-- the intro never flies over an empty sea. Bots never wait. Enabled = false: Loading ends on its timer alone.
	MapReady = { Enabled = true, MaxWait = 6 },
""",
),
]
