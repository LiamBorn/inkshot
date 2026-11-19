FILE = "Remotes.lua"
EDITS = [
(
"""	RequestRespawnNow      = c2s("ClientReady", "MatchService", 3, 1, "RESPAWN NOW on the splatted screen: skip the rest of the respawn timer (empty payload table; MatchService RespawnNowRules decide)."),
""",
"""	RequestRespawnNow      = c2s("ClientReady", "MatchService", 3, 1, "RESPAWN NOW on the splatted screen: skip the rest of the respawn timer (empty payload table; MatchService RespawnNowRules decide)."),
	-- (2026-10-12, live fix: slow devices; reference/live_fix_mapready) one per new Workspace.ActiveMap a client has.
	MapReady               = c2s("MapReadyRequest", "MatchService", 4, 0.5, "The client has the new map (PaintController bound it): MatchService checks MapId against the active map; spawns and Loading wait for it (capped)."),
""",
),
]
