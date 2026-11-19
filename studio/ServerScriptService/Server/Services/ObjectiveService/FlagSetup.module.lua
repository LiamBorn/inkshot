--!strict
--[[
	FlagSetup — where each team's flag stands on a map.

	  * A `FlagBase` ObjectiveMarker (MAP_AUTHORING.md §10: tag ObjectiveMarker, ObjectiveKind
	    "FlagBase", TeamId 1 or 2, unique ObjectiveId) is the base; several for one team: the first
	    by full name.
	  * A map without one for a team gets a base
	    FlagConfig.FallbackForward studs in front of that team's spawn pad (along the pad's flat
	    LookVector, which faces the arena), outside the enemy spawn barrier, so every map with two
	    pads can host Capture the Flag.
	  * Points are snapped to the ground below with `raycast` (origin, direction) -> hit position?.
	The ObjectiveId is the marker's (else "Flag<TeamId>"); duplicates fall back to "Flag<TeamId>".
	Pure apart from reading the map instances (works on unparented fixtures with a fake raycast).
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)

export type Base = {
	ObjectiveId: string,
	TeamId: number,
	Position: Vector3,
	Source: "Marker" | "SpawnPad",
}

export type Raycast = (origin: Vector3, direction: Vector3) -> Vector3?

local MARKER = Keys.MarkerAttributes

local FlagSetup = {}

-- The point on the ground below `point` (probing from GroundProbeUp above), or nil.
function FlagSetup.snap(point: Vector3, raycast: Raycast?): Vector3?
	if raycast == nil then
		return point
	end
	local up = FlagConfig.GroundProbeUp
	return raycast(point + Vector3.new(0, up, 0), Vector3.new(0, -(up + FlagConfig.GroundProbeDown), 0))
end

local function markerBase(marker: Instance, teamId: number, used: { [string]: boolean }): Base?
	local position = MapQuery.getMarkerPosition(marker)
	if position == nil then
		return nil
	end
	local id = marker:GetAttribute(MARKER.ObjectiveId)
	local objectiveId = if type(id) == "string" and id ~= "" and not used[id] then id else "Flag" .. tostring(teamId)
	return { ObjectiveId = objectiveId, TeamId = teamId, Position = position, Source = "Marker" }
end

local function padBase(map: Instance, teamId: number): Base?
	local pad = MapQuery.getSpawnPad(map, teamId)
	if pad == nil then
		return nil
	end
	local top = MapQuery.getPadTop(pad)
	local look = pad.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, 1)
	return {
		ObjectiveId = "Flag" .. tostring(teamId),
		TeamId = teamId,
		Position = top + forward * FlagConfig.FallbackForward,
		Source = "SpawnPad",
	}
end

--[[
	The flag bases of `map` for `teamIds`, in team order, plus human-readable problems (a team with
	neither a marker nor a pad gets no flag; a base with no ground below keeps its raw point).
]]
function FlagSetup.find(map: Instance, teamIds: { number }, raycast: Raycast?): ({ Base }, { string })
	if typeof(map) ~= "Instance" then
		error("FlagSetup.find: map must be an Instance", 2)
	end
	local markers: { [number]: Instance? } = {}
	for _, marker in MapQuery.getObjectiveMarkers(map) do
		if marker:GetAttribute(MARKER.ObjectiveKind) == FlagConfig.MarkerKind then
			local teamId = MapQuery.getTeamId(marker)
			if teamId > 0 and markers[teamId] == nil then
				markers[teamId] = marker
			end
		end
	end

	local bases: { Base } = {}
	local problems: { string } = {}
	local used: { [string]: boolean } = {}
	for _, teamId in teamIds do
		local marker = markers[teamId]
		local base = if marker ~= nil then markerBase(marker, teamId, used) else nil
		if base == nil then
			base = padBase(map, teamId)
		end
		if base == nil then
			table.insert(problems, string.format("team %d has no FlagBase marker and no spawn pad: no flag", teamId))
		else
			local found = base :: Base
			if used[found.ObjectiveId] then
				found.ObjectiveId = "Flag" .. tostring(teamId) .. "_" .. tostring(#bases + 1)
			end
			used[found.ObjectiveId] = true
			local grounded = FlagSetup.snap(found.Position, raycast)
			if grounded ~= nil then
				found.Position = grounded
			else
				table.insert(problems, string.format("team %d flag base (%s) has no ground below it", teamId, found.Source))
			end
			table.insert(bases, found)
		end
	end
	return bases, problems
end

return table.freeze(FlagSetup)
