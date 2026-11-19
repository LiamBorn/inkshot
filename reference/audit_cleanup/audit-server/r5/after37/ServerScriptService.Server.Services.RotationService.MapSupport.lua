--!strict
--[[
	MapSupport — can a map host a rotation mode? (wave H "map support data", Chat 31)

	A rotation round needs, besides the map listing the mode (MapService:SupportsMode, the SupportedModes
	attribute) and the mode being registered:
	  * team modes: a spawn pad (SpawnPoint tag, TeamId) for every team (TeamBase spawns);
	  * free-for-all: at least one spawn pad.
	Capture the Flag's flags stand on FlagBase ObjectiveMarkers, or (ObjectiveService / FlagSetup fallback)
	in front of each team's pad, so pads are enough; Describe reports the markers too (diagnostics).
	Checked on 2026-10-04: TestArena and TidewaterPlaza each have SpawnPad_Team1 / _Team2 and a FlagBase
	marker per team (Flag1 / Flag2), SupportedModes "*".
	Pure apart from reading the map instances (works on templates in ServerStorage.Maps and fixtures).
	Owner: Chat 31.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)

export type Description = {
	PadTeams: { number }, -- team ids with a spawn pad, sorted
	FlagBaseTeams: { number }, -- team ids with a FlagBase ObjectiveMarker, sorted
}

local MapSupport = {}

local function sortedKeys(set: { [number]: boolean }): { number }
	local list: { number } = {}
	for key in set do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

-- Which teams have spawn pads and flag bases on `map`.
function MapSupport.Describe(map: Instance): Description
	local pads: { [number]: boolean } = {}
	for teamId in MapQuery.getSpawnPads(map) do
		pads[teamId] = true
	end
	local flags: { [number]: boolean } = {}
	for _, marker in MapQuery.getObjectiveMarkers(map) do
		if marker:GetAttribute(Keys.MarkerAttributes.ObjectiveKind) == FlagConfig.MarkerKind then
			flags[MapQuery.getTeamId(marker)] = true
		end
	end
	return { PadTeams = sortedKeys(pads), FlagBaseTeams = sortedKeys(flags) }
end

-- (true, nil) when a map with this Description can host a mode of this team layout, else (false, reason).
function MapSupport.CanHost(description: Description, teamType: string, teamCount: number): (boolean, string?)
	if teamType == "Teams" then
		for teamId = 1, teamCount do
			if table.find(description.PadTeams, teamId) == nil then
				return false, string.format("no spawn pad for team %d", teamId)
			end
		end
		return true, nil
	end
	if #description.PadTeams == 0 then
		return false, "no spawn pad"
	end
	return true, nil
end

return table.freeze(MapSupport)
