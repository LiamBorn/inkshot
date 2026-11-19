--!strict
--[[
	MapReadyRules — (2026-10-12, live fix: slow devices; reference/live_fix_mapready) the MapReady message, pure (no
	services, no clock). A client's PaintController (child MapAck) sends MapReady { MapId } (Types/Net.MapReadyRequest)
	once per new Workspace.ActiveMap, after it bound the map and the map settled. The Net validator (`validateRequest`)
	admits exactly one MapId string (1..MaxMapIdLength bytes); `check` then compares it with the active map
	(MapService:GetActiveMapId()):
	  NoMap   no map is loaded
	  Stale   the MapId names another map (sent for the previous map while the next one loaded, or a wrong guess)
	MatchService passes the answer to RespawnService:NoteMapReady (a refused one still marks the client as one that
	confirms its maps) and logs refusals at Debug: they are normal races, not evidence. A MapReady only ends the
	sender's own map holds early (its spawn hold, its part of the Loading hold); both are capped anyway.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Schema = require(ReplicatedStorage.Shared.Networking.Schema)

local MapReadyRules = {}

MapReadyRules.MaxMapIdLength = 64

MapReadyRules.validateRequest = Schema.table({
	MapId = Schema.string({ minLength = 1, maxLength = MapReadyRules.MaxMapIdLength }),
})

-- (true, nil) when `requestedMapId` names the active map, else (false, "NoMap" | "Stale").
function MapReadyRules.check(requestedMapId: any, activeMapId: string?): (boolean, string?)
	if type(activeMapId) ~= "string" or activeMapId == "" then
		return false, "NoMap"
	end
	if requestedMapId ~= activeMapId then
		return false, "Stale"
	end
	return true, nil
end

return table.freeze(MapReadyRules)
