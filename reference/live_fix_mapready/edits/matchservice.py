FILE = "MatchService.lua"
EDITS = [
(
"""	* (admin panel 2026-10-08, match helper; reference/admin_panel CONTRACT §4, PLAN §6) EndMatch takes optional
	  { Winner?, NoRewards? }; SkipPhase / SetTimeRemaining / IsTransitioning drive the admin round commands.
""",
"""	* (admin panel 2026-10-08, match helper; reference/admin_panel CONTRACT §4, PLAN §6) EndMatch takes optional
	  { Winner?, NoRewards? }; SkipPhase / SetTimeRemaining / IsTransitioning drive the admin round commands.
	* (2026-10-12, live fix: slow devices; reference/live_fix_mapready) MapReady { MapId } (rate limited by Remotes,
	  shape and check: MapReadyRules): a client has the new map. The handler lives here (RespawnService keeps no
	  network handlers) and tells RespawnService:NoteMapReady; spawns and Loading (MatchConfig.MapReady) wait for it.
""",
),
(
"""local RespawnNowRules = require(script.RespawnNowRules)
""",
"""local RespawnNowRules = require(script.RespawnNowRules)
local MapReadyRules = require(script.MapReadyRules) -- (2026-10-12)
""",
),
(
"""		Net.Server.On("RequestRespawnNow", function(player: Player, _payload: any)
			MatchService:HandleRespawnNowRequest(player)
		end) :: any
	)
""",
"""		Net.Server.On("RequestRespawnNow", function(player: Player, _payload: any)
			MatchService:HandleRespawnNowRequest(player)
		end) :: any
	)

	-- (2026-10-12) MapReady. Net checks direction, rate (Remotes) and shape (MapReadyRules) first.
	Net.Server.SetValidator("MapReady", MapReadyRules.validateRequest)
	table.insert(
		connections,
		Net.Server.On("MapReady", function(player: Player, payload: any)
			MatchService:HandleMapReady(player, payload)
		end) :: any
	)
""",
),
(
"""	local called, ok, reason = pcall(MatchService.RespawnNow, MatchService, combatant.Id)
	if not called then
		log:Error("RespawnNow failed for %s: %s", player.Name, tostring(ok))
	elseif not ok then
		log:Debug("RESPAWN NOW from %s refused: %s", player.Name, tostring(reason))
	end
end
""",
"""	local called, ok, reason = pcall(MatchService.RespawnNow, MatchService, combatant.Id)
	if not called then
		log:Error("RespawnNow failed for %s: %s", player.Name, tostring(ok))
	elseif not ok then
		log:Debug("RESPAWN NOW from %s refused: %s", player.Name, tostring(reason))
	end
end

--[[
	(+, 2026-10-12, live fix: slow devices) MapReady handler (the payload already passed MapReadyRules.validateRequest):
	`player`'s client has the new map. A MapId that is not the active map's (Stale / NoMap: a race with a map change)
	is only logged at Debug; RespawnService hears both (a refused one still marks a client that confirms its maps).
]]
function MatchService:HandleMapReady(player: Player, payload: any)
	local mapId = if type(payload) == "table" then payload.MapId else nil
	local current, reason = MapReadyRules.check(mapId, MapService:GetActiveMapId())
	if not current then
		log:Debug("MapReady from %s ignored: %s (%s)", player.Name, tostring(reason), tostring(mapId))
	end
	local ok, problem = pcall(function()
		RespawnService:NoteMapReady(player, current)
	end)
	if not ok then
		log:Error("NoteMapReady failed for %s: %s", player.Name, tostring(problem))
	end
end
""",
),
]
