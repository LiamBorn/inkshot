FILE = "RespawnService.lua"
EDITS = [
(
"""function RespawnService:GetPutBacks(combatantId: CombatantId): number
	return current("GetPutBacks"):GetPutBacks(combatantId)
end
""",
"""function RespawnService:GetPutBacks(combatantId: CombatantId): number
	return current("GetPutBacks"):GetPutBacks(combatantId)
end

--[[
	(+, 2026-10-12, live fix: slow devices; reference/live_fix_mapready) `player`'s client sent MapReady: it has a map
	(MatchService checked the MapId: `current` = the active map). From then on its spawns wait for its confirmation of
	each new map instead of the MapSettle timer (ClientArea; at most Respawn.ClientArea.MapWait).
]]
function RespawnService:NoteMapReady(player: Player, current: boolean)
	local area = clientArea
	if area ~= nil then
		area:NoteMapReady(player, current == true)
	end
end

-- (+, 2026-10-12) Whether nothing keeps `player`'s client from having the current map (ClientArea:HasMap; true
-- before Init). MatchService's Loading waits for every player's (MatchConfig.MapReady).
function RespawnService:HasClientMap(player: Player): boolean
	local area = clientArea
	return area == nil or area:HasMap(player)
end
""",
),
(
"""	* (Chat 46) Safe spawns for humans: before a player's character is created its client gets the spawn area
	  (Adapter PrepareSpawn: the persistent map sent + RequestStreamAroundAsync, bounded); and the fall guard
	  registered with DamageService:SetWorldDeathGuard puts a player that falls into the sea / a kill volume right
	  after a spawn back on it instead of splatting it (RespawnModel.HandleWorldFall).
""",
"""	* (Chat 46) Safe spawns for humans: before a player's character is created its client gets the spawn area
	  (Adapter PrepareSpawn: the persistent map sent + RequestStreamAroundAsync, bounded); and the fall guard
	  registered with DamageService:SetWorldDeathGuard puts a player that falls into the sea / a kill volume right
	  after a spawn back on it instead of splatting it (RespawnModel.HandleWorldFall).
	  (2026-10-12) "The map sent" includes the client's own confirmation of each new map (MatchService passes its
	  MapReady on: NoteMapReady); HasClientMap answers MatchService's Loading.
""",
),
]
