FILE = "TypesNet.lua"
EDITS = [
(
"""export type LeaveMatchRequest = { MatchId: string }
""",
"""export type LeaveMatchRequest = { MatchId: string }

-- (2026-10-12, live fix: slow devices) MapReady: this client has the new Workspace.ActiveMap, named by MapId (the MapId
-- match attribute, else MatchConfig.Map.LobbyMapId). MatchService ignores a MapId that is not the active map's.
export type MapReadyRequest = { MapId: string }
""",
),
]
