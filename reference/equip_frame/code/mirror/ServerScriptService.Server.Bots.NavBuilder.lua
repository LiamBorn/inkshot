--!strict
--[[
	NavBuilder — turns a map Model (Workspace.ActiveMap, a template or a fixture) into a NavGrid:
	every colliding BasePart becomes an exact MapGeometry shape; MapBounds (else the parts' extent)
	bounds the grid; SpawnPoint pads give the spawn zones; KillVolumes remove nodes; BotNode markers
	(MAP_AUTHORING §10, with Keys.MarkerAttributes.BotNodeKind) become hints. Reads only the map.
	(map bots 2026-10-09) The map's optional BotConfig.Nav.JumpMaxAttribute (a number of studs) replaces Nav.JumpMax
	for its graph: TestingMap's flags stand 6 studs above the decks around them, a step a kid jumps.
	(2026-10-11, base forcefields) the map's base zones (Shared/Maps/BaseFields) become NavGrid BaseZones: their nodes
	belong to their team, so enemy bots never path into a base (BaseFieldConfig.Bots.NavZones).
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local BaseFields = require(ReplicatedStorage.Shared.Maps.BaseFields)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local Grates = require(ReplicatedStorage.Shared.Movement.Grates)
local NavGrid = require(script.Parent.NavGrid)

local NavBuilder = {}

-- Colliding parts of the map (anything a character stands on or bumps into).
function NavBuilder.CollectSolids(map: Instance): { BasePart }
	local parts: { BasePart } = {}
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.CanCollide then
			table.insert(parts, descendant)
		end
	end
	return parts
end

function NavBuilder.Input(map: Instance, yield: (() -> ())?): NavGrid.BuildInput
	local parts = NavBuilder.CollectSolids(map)
	local shapes: { MapGeometry.Shape } = table.create(#parts)
	local climbFaces: { [number]: { [string]: boolean } } = {}
	local grateShapes: { [number]: boolean } = {}
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = -minV
	for index, part in parts do
		local shape = MapGeometry.fromPart(part)
		table.insert(shapes, shape)
		minV = minV:Min(shape.Min)
		maxV = maxV:Max(shape.Max)
		if Grates.IsGrate(part) then
			grateShapes[index] = true -- kids stand on grates and rails; squids fall through (Chat 06B)
		end
		-- Faces a squid can swim up once inked (the TurfGrid's registration rules, MapPaint).
		local faces: { [string]: boolean }? = nil
		for _, paintFace in MapPaint.getPaintFaces(part, shape) do
			if paintFace.WallSwimmable and paintFace.Kind == "Wall" then
				faces = faces or {}
				(faces :: { [string]: boolean })[paintFace.Face.Name] = true
			end
		end
		if faces ~= nil then
			climbFaces[index] = faces
		end
	end
	local bounds: NavGrid.Bounds
	local rect = MapQuery.getBounds(map)
	if rect ~= nil then
		bounds = { MinX = rect.MinX, MaxX = rect.MaxX, MinY = rect.MinY, MaxY = rect.MaxY, MinZ = rect.MinZ, MaxZ = rect.MaxZ }
	elseif #shapes > 0 then
		bounds = { MinX = minV.X, MaxX = maxV.X, MinY = minV.Y, MaxY = maxV.Y, MinZ = minV.Z, MaxZ = maxV.Z }
	else
		bounds = { MinX = 0, MaxX = 0, MinY = 0, MaxY = 0, MinZ = 0, MaxZ = 0 }
	end

	local pads: { NavGrid.Pad } = {}
	for teamId, list in MapQuery.getSpawnPads(map) do
		for _, pad in list do
			table.insert(pads, { TeamId = teamId, Top = MapQuery.getPadTop(pad) })
		end
	end
	local volumes: { NavGrid.Volume } = {}
	for _, volume in MapQuery.getKillVolumes(map) do
		table.insert(volumes, { CFrame = volume.CFrame, Size = volume.Size })
	end
	-- (2026-10-11, base forcefields) the bases' protected zones
	local baseZones: { NavGrid.BaseZone } = {}
	if BaseFieldConfig.Enabled and BaseFieldConfig.Bots.NavZones then
		for _, zone in BaseFields.Collect(map).Zones do
			table.insert(baseZones, { TeamId = zone.TeamId, CFrame = zone.CFrame, Size = zone.Half * 2 })
		end
	end
	local markers: { NavGrid.Marker } = {}
	for _, marker in MapQuery.getBotNodes(map) do
		local position = MapQuery.getMarkerPosition(marker)
		if position ~= nil then
			local kind = marker:GetAttribute(Keys.MarkerAttributes.BotNodeKind)
			table.insert(markers, {
				Position = position,
				TeamId = MapQuery.getTeamId(marker),
				Kind = if type(kind) == "string" then kind else nil,
			})
		end
	end
	local settings: NavGrid.Settings? = nil
	local jumpMax = map:GetAttribute(BotConfig.Nav.JumpMaxAttribute)
	if type(jumpMax) == "number" and jumpMax > 0 then
		local custom = NavGrid.DefaultSettings()
		custom.JumpMax = jumpMax
		settings = custom
	end
	return {
		Shapes = shapes,
		Bounds = bounds,
		Pads = pads,
		KillVolumes = volumes,
		BaseZones = baseZones,
		Markers = markers,
		Settings = settings,
		ClimbFaces = climbFaces,
		GrateShapes = grateShapes,
		Yield = yield,
	}
end

-- A cheap signature of the map's solids (part count + rounded extent) to reuse cached graphs.
function NavBuilder.Signature(map: Instance): string
	local parts = NavBuilder.CollectSolids(map)
	local sum = Vector3.zero
	for _, part in parts do
		sum += part.Position
	end
	return string.format(
		"%d:%.0f:%.0f:%.0f:%s:%d",
		#parts,
		sum.X,
		sum.Y,
		sum.Z,
		tostring(map:GetAttribute(BotConfig.Nav.JumpMaxAttribute)),
		#BaseFields.Collect(map).Zones -- (2026-10-11, base forcefields)
	)
end

function NavBuilder.Build(map: Instance, yield: (() -> ())?): NavGrid.Graph
	return NavGrid.Build(NavBuilder.Input(map, yield))
end

return table.freeze(NavBuilder)
