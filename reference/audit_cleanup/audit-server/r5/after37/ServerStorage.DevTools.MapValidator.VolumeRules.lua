--!strict
--[[
	MapValidator/VolumeRules — invisible markers: KillVolume (sea / pits), MapBounds (the playable
	volume), ObjectiveMarker and BotNode markers.
	Rule ids: Volumes.*, Objectives.*, BotNodes.*.
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Context = require(script.Parent.Context)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery) -- (audit 2026-11-13, round 4: shared#37) server only

type Context = Context.Context
type PartInfo = Context.PartInfo

local MARKER = Keys.MarkerAttributes
local LIMITS = MapConventions.Limits
local report = Context.report

local VolumeRules = {}

local COVERAGE_STEP = 32 -- studs between kill-coverage samples
local COVERAGE_MARGIN = 8 -- studs outside MapBounds that must also be covered

-- Invisible, non-colliding marker parts.
local function checkMarkerPart(ctx: Context, part: BasePart, label: string)
	if part.CanCollide then
		report(ctx, "Volumes.CollidingMarker", "Error", label .. " must be CanCollide = false", part)
	end
	if part.CanQuery then
		report(ctx, "Volumes.QueryableMarker", "Warning", label .. " should be CanQuery = false (raycasts would hit it)", part)
	end
	if part.Transparency < 1 then
		report(ctx, "Volumes.VisibleMarker", "Warning", label .. " should be invisible (Transparency = 1)", part)
	end
end

local function checkKillVolumes(ctx: Context)
	ctx.Stats.KillVolumes = #ctx.KillVolumes
	if #ctx.KillVolumes == 0 then
		report(ctx, "Volumes.MissingKillVolume", "Error", "no KillVolume: falling into the sea or off the map would never splat")
		return
	end
	local volumes: { BasePart } = {}
	for _, entry in ctx.KillVolumes do
		checkMarkerPart(ctx, entry.Part, "KillVolume")
		if entry.Shape.Kind ~= "Block" then
			report(ctx, "Volumes.KillVolumeShape", "Warning", "KillVolume should be a block (tests are box tests)", entry.Part)
		end
		table.insert(volumes, entry.Part)
	end

	-- No walkable surface may sit inside a kill volume.
	for _, entry in ctx.Solids do
		if not entry.Shape.Exact then
			continue
		end
		for _, face in MapGeometry.getFaces(entry.Shape) do
			if face.Normal.Y < PlayerConfig.Body.WalkableNormalY then
				continue
			end
			local lifted = face.Normal * 0.1
			local hit = MapQuery.isInKillVolume(volumes, face.Center + lifted)
			if not hit then
				for _, corner in face.Vertices do
					local inward = (face.Center - corner) * 0.02
					if MapQuery.isInKillVolume(volumes, corner + inward + lifted) then
						hit = true
						break
					end
				end
			end
			if hit and not Context.solidAt(ctx, face.Center + lifted, entry.Part) then
				report(
					ctx,
					"Volumes.KillVolumeOverlapsWalkable",
					"Error",
					string.format("the walkable %s face is inside a KillVolume", face.Name),
					entry.Part
				)
			end
		end
	end

	-- Falling off anywhere in (and just outside) the bounds must end in a kill volume.
	local bounds = ctx.Bounds
	if bounds then
		local uncovered = 0
		local x = bounds.MinX - COVERAGE_MARGIN
		while x <= bounds.MaxX + COVERAGE_MARGIN do
			local z = bounds.MinZ - COVERAGE_MARGIN
			while z <= bounds.MaxZ + COVERAGE_MARGIN do
				local covered = false
				for _, volume in volumes do
					local offset = volume.CFrame:PointToObjectSpace(Vector3.new(x, volume.Position.Y, z))
					if math.abs(offset.X) <= volume.Size.X / 2 and math.abs(offset.Z) <= volume.Size.Z / 2 then
						covered = true
						break
					end
				end
				if not covered then
					uncovered += 1
				end
				z += COVERAGE_STEP
			end
			x += COVERAGE_STEP
		end
		if uncovered > 0 then
			report(
				ctx,
				"Volumes.KillVolumeCoverage",
				"Warning",
				string.format("%d sample columns in or near MapBounds have no KillVolume below them", uncovered)
			)
		end
	end
end

local function checkBounds(ctx: Context)
	local count = #ctx.BoundsParts
	if count == 0 then
		report(ctx, "Volumes.MissingMapBounds", "Error", "no MapBounds part: bounds, minimap and navigation extents are undefined")
		return
	end
	if count > 1 then
		report(ctx, "Volumes.MultipleMapBounds", "Warning", string.format("%d MapBounds parts (only the first by name is used)", count))
	end
	for _, entry in ctx.BoundsParts do
		checkMarkerPart(ctx, entry.Part, "MapBounds")
		if not MapGeometry.isAxisAligned(entry.Shape) then
			report(ctx, "Volumes.RotatedMapBounds", "Error", "MapBounds must be axis-aligned (no rotation)", entry.Part)
		end
	end
end

local function insideBounds(ctx: Context, position: Vector3): boolean
	local bounds = ctx.Bounds
	if bounds == nil then
		return true
	end
	return position.X >= bounds.MinX
		and position.X <= bounds.MaxX
		and position.Z >= bounds.MinZ
		and position.Z <= bounds.MaxZ
		and position.Y >= bounds.MinY
		and position.Y <= bounds.MaxY
end

local function validTeamId(ctx: Context, value: any): boolean
	return type(value) == "number" and value == math.floor(value) and value >= 0 and value <= ctx.Options.TeamCount
end

local function checkObjectives(ctx: Context)
	local markers = MapQuery.getObjectiveMarkers(ctx.Map)
	ctx.Stats.ObjectiveMarkers = #markers
	local ids: { [string]: Instance } = {}
	for _, marker in markers do
		local position = MapQuery.getMarkerPosition(marker)
		if position == nil then
			report(ctx, "Objectives.InvalidMarker", "Error", "ObjectiveMarker must be a BasePart or an Attachment", marker)
			continue
		end
		local id = marker:GetAttribute(MARKER.ObjectiveId)
		if type(id) ~= "string" or string.match(id, "%S") == nil then
			report(ctx, "Objectives.MissingId", "Error", "ObjectiveMarker needs a non-empty ObjectiveId", marker)
		elseif ids[id] then
			report(ctx, "Objectives.DuplicateId", "Error", string.format("ObjectiveId %q is used twice", id), marker)
		else
			ids[id] = marker
		end
		local kind = marker:GetAttribute(MARKER.ObjectiveKind)
		if type(kind) ~= "string" or string.match(kind, "%S") == nil then
			report(ctx, "Objectives.MissingKind", "Warning", "ObjectiveMarker has no ObjectiveKind", marker)
		end
		local teamId = marker:GetAttribute(MARKER.TeamId)
		if teamId ~= nil and not validTeamId(ctx, teamId) then
			report(ctx, "Objectives.InvalidTeamId", "Error", string.format("TeamId must be an integer 0..%d", ctx.Options.TeamCount), marker)
		end
		if not insideBounds(ctx, position) then
			report(ctx, "Objectives.OutsideBounds", "Error", "ObjectiveMarker is outside MapBounds", marker)
		end
	end
end

local function checkBotNodes(ctx: Context)
	local nodes = MapQuery.getBotNodes(ctx.Map)
	ctx.Stats.BotNodes = #nodes
	local walkable = PlayerConfig.Body.WalkableNormalY
	for _, node in nodes do
		local position = MapQuery.getMarkerPosition(node)
		if position == nil then
			report(ctx, "BotNodes.InvalidMarker", "Warning", "BotNode must be a BasePart or an Attachment", node)
			continue
		end
		if node:IsA("BasePart") then
			checkMarkerPart(ctx, node, "BotNode")
		end
		local teamId = node:GetAttribute(MARKER.TeamId)
		if teamId ~= nil and not validTeamId(ctx, teamId) then
			report(ctx, "BotNodes.InvalidTeamId", "Warning", string.format("TeamId must be an integer 0..%d", ctx.Options.TeamCount), node)
		end
		if not insideBounds(ctx, position) then
			report(ctx, "BotNodes.OutsideBounds", "Warning", "BotNode is outside MapBounds", node)
		end
		local exclude = if node:IsA("BasePart") then node else nil
		if Context.solidAt(ctx, position, exclude) then
			report(ctx, "BotNodes.InsideGeometry", "Warning", "BotNode is inside solid geometry", node)
			continue
		end
		local grounded = false
		for _, entry in ctx.Solids do
			if entry.Part == exclude then
				continue
			end
			local top, normal = MapGeometry.topAt(entry.Shape, position.X, position.Z, position.Y)
			if top and normal and normal.Y >= walkable and position.Y - top <= LIMITS.BotNodeMaxHeight then
				grounded = true
				break
			end
		end
		if not grounded then
			report(
				ctx,
				"BotNodes.NotGrounded",
				"Warning",
				string.format("no walkable ground within %d studs below the BotNode", LIMITS.BotNodeMaxHeight),
				node
			)
		end
	end
end

function VolumeRules.run(ctx: Context)
	checkKillVolumes(ctx)
	checkBounds(ctx)
	checkObjectives(ctx)
	checkBotNodes(ctx)
end

return VolumeRules
