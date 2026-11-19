--!strict
--[[
	MapValidator/BaseFieldRules — the team base forcefields (2026-10-11, user request: base forcefields that stop
	every shot and keep enemies out; Shared/Maps/BaseFields, Shared/Config/BaseFieldConfig). The data is the optional
	TeamForcefields folder (MapConventions.Folders.TeamForcefields): one folder per team (TeamId attribute or the
	team number as its name) with the field panels (tag BaseForcefield) and the protected zone(s) (tag BaseZone).
	A map without the folder has nothing to check here.

	Rule ids:
	  Field.Team          Error    a field part with no team (> 0), or a team that has no spawn pad on the map
	  Field.Collidable    Error    a field part with CanCollide or CanQuery on (clients turn collisions on locally for
	                               the enemies; a colliding template blocks the base's own team and the bots)
	  Field.Shape         Warning  a field part that is not a block Part (panels and zones are tested as boxes)
	  Field.NoZone        Warning  a team with panels but no zone (nothing is protected or fenced)
	  Field.NoPanels      Warning  a team with a zone but no panel (only the geometry stops its enemies and shots)
	  Field.SpawnOutside  Error    a team's spawn pad (its top + 1 stud) outside every zone of that team
	  Field.EnemySpawn    Error    a spawn pad inside a zone of another team
	  Field.Overlap       Error    zones of different teams overlap
	  Field.Objective     Warning  an objective marker inside a zone (its enemies could never reach it)
	  Field.Tagged        Warning  a BaseForcefield / BaseZone tagged part outside the TeamForcefields folder (ignored)
	Owner: base forcefields helper (2026-10-11; reference/base_forcefields/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Context = require(script.Parent.Context)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields) -- (audit 2026-11-13, round 4: shared#37) server only

type Context = Context.Context

local TAGS = Keys.Tags
local report = Context.report
local OVERLAP_SLACK = 0.05 -- studs: zones that only touch do not overlap

local BaseFieldRules = {}

local function overlaps(a: BaseFields.Box, b: BaseFields.Box): boolean
	return a.Min.X < b.Max.X - OVERLAP_SLACK
		and b.Min.X < a.Max.X - OVERLAP_SLACK
		and a.Min.Y < b.Max.Y - OVERLAP_SLACK
		and b.Min.Y < a.Max.Y - OVERLAP_SLACK
		and a.Min.Z < b.Max.Z - OVERLAP_SLACK
		and b.Min.Z < a.Max.Z - OVERLAP_SLACK
end

function BaseFieldRules.run(ctx: Context)
	local map = ctx.Map
	local folder = map:FindFirstChild(MapConventions.Folders.TeamForcefields)

	-- Tagged parts outside the folder are ignored by the game: say so.
	for _, tag in { TAGS.BaseForcefield, TAGS.BaseZone } do
		for _, part in MapQuery.getTaggedParts(map, tag) do
			if folder == nil or not part:IsDescendantOf(folder) then
				report(ctx, "Field.Tagged", "Warning", string.format("tagged %s outside the TeamForcefields folder: ignored", tag), part)
			end
		end
	end
	if folder == nil then
		return
	end

	local padTeams: { [number]: { BasePart } } = MapQuery.getSpawnPads(map)

	-- Every part of the folder: a team, non-colliding, a block.
	for _, child in folder:GetChildren() do
		local teamFolder: Instance? = if child:IsA("BasePart") then nil else child
		local parts: { BasePart } = {}
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
		for _, descendant in child:GetDescendants() do
			if descendant:IsA("BasePart") then
				table.insert(parts, descendant)
			end
		end
		for _, part in parts do
			local team = BaseFields.teamOf(part, teamFolder)
			if team <= 0 then
				report(ctx, "Field.Team", "Error", "field part has no team (TeamId attribute, or a team folder named by its TeamId)", part)
			elseif padTeams[team] == nil then
				report(ctx, "Field.Team", "Error", string.format("field part of team %d, which has no spawn pad on this map", team), part)
			end
			if part.CanCollide or part.CanQuery then
				report(ctx, "Field.Collidable", "Error", "field parts must be CanCollide = false and CanQuery = false", part)
			end
			if not part:IsA("Part") or (part :: Part).Shape ~= Enum.PartType.Block then
				report(ctx, "Field.Shape", "Warning", string.format("field %s is tested as its bounding box: use a block Part", part.ClassName), part)
			end
		end
	end

	local fields = BaseFields.Collect(map)
	local panelTeams: { [number]: boolean } = {}
	local zoneTeams: { [number]: boolean } = {}
	for _, panel in fields.Panels do
		panelTeams[panel.TeamId] = true
	end
	for _, zone in fields.Zones do
		zoneTeams[zone.TeamId] = true
	end
	for team in panelTeams do
		if not zoneTeams[team] then
			report(ctx, "Field.NoZone", "Warning", string.format("team %d has field panels but no BaseZone: nothing is protected", team), folder)
		end
	end
	for team in zoneTeams do
		if not panelTeams[team] then
			report(ctx, "Field.NoPanels", "Warning", string.format("team %d has a BaseZone but no field panel", team), folder)
		end
	end

	-- Spawn pads: inside their own team's zone, never inside another team's.
	for padTeam, pads in padTeams do
		for _, pad in pads do
			local point = MapQuery.getPadTop(pad) + Vector3.new(0, 1, 0)
			if padTeam > 0 and zoneTeams[padTeam] and BaseFields.teamZoneAt(fields.Zones, padTeam, point) == nil then
				report(ctx, "Field.SpawnOutside", "Error", string.format("team %d's spawn pad is outside its BaseZone", padTeam), pad)
			end
			for _, zone in fields.Zones do
				if zone.TeamId ~= padTeam and BaseFields.contains(zone, point) then
					report(ctx, "Field.EnemySpawn", "Error", string.format("spawn pad of team %d inside team %d's BaseZone", padTeam, zone.TeamId), pad)
				end
			end
		end
	end

	-- Zones of different teams never overlap.
	for i, a in fields.Zones do
		for j = i + 1, #fields.Zones do
			local b = fields.Zones[j]
			if a.TeamId ~= b.TeamId and overlaps(a, b) then
				report(ctx, "Field.Overlap", "Error", string.format("team %d's and team %d's BaseZones overlap", a.TeamId, b.TeamId), a.Part)
			end
		end
	end

	-- Objectives stay reachable.
	for _, marker in MapQuery.getObjectiveMarkers(map) do
		local position = MapQuery.getMarkerPosition(marker)
		if position ~= nil then
			local zone = BaseFields.zoneAt(fields.Zones, position)
			if zone ~= nil then
				report(ctx, "Field.Objective", "Warning", string.format("objective marker inside team %d's BaseZone", zone.TeamId), marker)
			end
		end
	end
end

return BaseFieldRules
