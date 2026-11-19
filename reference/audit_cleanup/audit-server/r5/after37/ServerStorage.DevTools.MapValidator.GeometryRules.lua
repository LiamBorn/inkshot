--!strict
--[[
	MapValidator/GeometryRules — level geometry: INKWAVE check-maps rules 1-5 (inside bounds,
	no degenerate pieces [StructureRules], no coplanar overlaps, no shared side planes, ramp slope
	limit), plus walkability of slopes, floating pieces and reachability from the spawns.
	Rule ids: Geometry.*.

	Ramp threshold decision (documented in MAP_AUTHORING.md): an upward face steeper than 24 degrees
	(INKWAVE HEAD check-maps) is an error on production maps and a warning on test maps; a face
	that is neither walkable (normal Y < PlayerConfig.Body.WalkableNormalY, ~47 degrees) nor a wall
	(normal Y > 0.5, < 60 degrees) is always an error, because nobody can walk up or climb it.
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Context = require(script.Parent.Context)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint) -- (audit 2026-11-13, round 4: shared#37) server only
local MapReachability = require(script.Parent.Parent.MapReachability)
local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex) -- (audit 2026-11-13, round 4: shared#37) server only

type Context = Context.Context
type PartInfo = Context.PartInfo

local LIMITS = MapConventions.Limits
local OVERLAP_EPSILON = 0.01 -- INKWAVE uses 1 mm (0.004 studs)
local report = Context.report

local GeometryRules = {}

local function checkBounds(ctx: Context)
	local bounds = ctx.Bounds
	if bounds == nil then
		return
	end
	local tolerance = LIMITS.BoundsTolerance
	for _, entry in ctx.Geometry do
		local outside, above, below = false, false, false
		for _, v in entry.Shape.Vertices do
			if
				v.X < bounds.MinX - tolerance
				or v.X > bounds.MaxX + tolerance
				or v.Z < bounds.MinZ - tolerance
				or v.Z > bounds.MaxZ + tolerance
			then
				outside = true
			end
			if v.Y > bounds.MaxY + tolerance then
				above = true
			elseif v.Y < bounds.MinY - tolerance then
				below = true
			end
		end
		if outside then
			report(ctx, "Geometry.OutsideBounds", "Error", "footprint leaves the MapBounds rectangle", entry.Part)
		end
		if above or below then
			report(
				ctx,
				"Geometry.ExceedsHeight",
				"Warning",
				string.format("extends %s the MapBounds volume", if above then "above" else "below"),
				entry.Part
			)
		end
	end
end

local function sidePlanes(entry: PartInfo): { MapGeometry.Plane }
	local planes: { MapGeometry.Plane } = {}
	for _, bound in entry.Shape.Planes do
		if math.abs(bound.Normal.Y) < 1e-4 then
			table.insert(planes, bound)
		end
	end
	return planes
end

-- INKWAVE check-maps rules 3 and 4 over upright solid blocks of the Geometry folder.
local function checkOverlaps(ctx: Context)
	local upright: { PartInfo } = {}
	local shapes: { MapGeometry.Shape } = {}
	for _, entry in ctx.Geometry do
		if entry.Solid and MapGeometry.isUpright(entry.Shape) then
			table.insert(upright, entry)
			table.insert(shapes, entry.Shape)
		end
	end
	local index = MapSpatialIndex.new(shapes)
	local candidates: { number } = {}
	for i, a in upright do
		local shape = a.Shape
		for _, j in MapSpatialIndex.query(index, shape.Min.X, shape.Min.Z, shape.Max.X, shape.Max.Z, candidates) do
			if j <= i then
				continue
			end
			local b = upright[j]
			local other = b.Shape
			local vertical = math.min(shape.Max.Y, other.Max.Y) - math.max(shape.Min.Y, other.Min.Y)
			if vertical <= OVERLAP_EPSILON then
				continue
			end
			local depth = MapGeometry.overlapDepth(shape, other)
			if depth <= OVERLAP_EPSILON then
				continue
			end
			if math.abs(shape.Max.Y - other.Max.Y) < LIMITS.TopSeparation then
				report(
					ctx,
					"Geometry.ZFighting",
					"Error",
					string.format(
						"overlaps %s by %.2f studs with tops %.2f / %.2f (tops of overlapping pieces must differ by >= %.2f)",
						b.Path,
						depth,
						shape.Max.Y,
						other.Max.Y,
						LIMITS.TopSeparation
					),
					a.Part
				)
				continue
			end
			for _, pa in sidePlanes(a) do
				local shared = false
				for _, pb in sidePlanes(b) do
					if pa.Normal:Dot(pb.Normal) > 0.9999 and math.abs(pa.Offset - pb.Offset) < OVERLAP_EPSILON then
						shared = true
						break
					end
				end
				if shared then
					report(
						ctx,
						"Geometry.SharedSidePlane",
						"Error",
						string.format("overlaps %s sharing its %s side plane (coincident faces z-fight)", b.Path, pa.Face),
						a.Part
					)
					break
				end
			end
		end
	end
end

-- Upward faces: <= MaxRampAngle fine; up to the walkable limit a design issue; steeper but not a
-- wall is unusable (can neither walk nor climb it).
local function checkSlopes(ctx: Context)
	local cosLimit = math.cos(math.rad(LIMITS.MaxRampAngle))
	local walkable = PlayerConfig.Body.WalkableNormalY
	for _, entry in ctx.Solids do
		if not entry.Shape.Exact then
			continue
		end
		for _, face in MapGeometry.getFaces(entry.Shape) do
			local ny = face.Normal.Y
			if ny >= cosLimit or ny <= LIMITS.WallMaxNormalY then
				continue
			end
			local buried = MapPaint.isFaceBuried(entry.Shape, face, function(point: Vector3): boolean
				return Context.solidAt(ctx, point, entry.Part) ~= nil
			end)
			if buried then
				continue
			end
			local angle = MapGeometry.slopeAngle(face.Normal)
			if ny >= walkable then
				report(
					ctx,
					"Geometry.RampTooSteep",
					Context.designSeverity(ctx),
					string.format("%s face slopes %.1f degrees (limit %d; INKWAVE check-maps)", face.Name, angle, LIMITS.MaxRampAngle),
					entry.Part
				)
			else
				report(
					ctx,
					"Geometry.UnwalkableSlope",
					"Error",
					string.format(
						"%s face slopes %.1f degrees: too steep to walk (> %.0f) yet not a climbable wall (< 60)",
						face.Name,
						angle,
						math.deg(math.acos(walkable))
					),
					entry.Part
				)
			end
		end
	end
end

-- Pieces (and stacks of pieces) that touch nothing grounded.
local function checkFloating(ctx: Context)
	local solids = ctx.Solids
	local parent: { number } = {}
	for i = 1, #solids do
		parent[i] = i
	end
	local function find(i: number): number
		while parent[i] ~= i do
			parent[i] = parent[parent[i]]
			i = parent[i]
		end
		return i
	end
	local tolerance = LIMITS.SupportTolerance
	local candidates: { number } = {}
	for i, entry in solids do
		local shape = entry.Shape
		for _, j in
			MapSpatialIndex.query(
				ctx.SolidIndex,
				shape.Min.X - tolerance,
				shape.Min.Z - tolerance,
				shape.Max.X + tolerance,
				shape.Max.Z + tolerance,
				candidates
			)
		do
			if j > i and MapGeometry.overlapDepth(shape, solids[j].Shape) >= -tolerance then
				local ri, rj = find(i), find(j)
				if ri ~= rj then
					parent[ri] = rj
				end
			end
		end
	end
	local grounded: { [number]: boolean } = {}
	for i, entry in solids do
		if entry.Shape.Min.Y <= MapConventions.World.FloorY + tolerance then
			grounded[find(i)] = true
		end
	end
	local groups: { [number]: { PartInfo } } = {}
	for i, entry in solids do
		local root = find(i)
		if not grounded[root] then
			local list = groups[root]
			if list == nil then
				list = {}
				groups[root] = list
			end
			table.insert(list, entry)
		end
	end
	for _, list in groups do
		local names: { string } = {}
		for index, entry in list do
			if index > 3 then
				table.insert(names, string.format("+%d more", #list - 3))
				break
			end
			table.insert(names, entry.Path)
		end
		report(
			ctx,
			"Geometry.Floating",
			"Warning",
			string.format("floating: touches no grounded piece (%s)", table.concat(names, ", ")),
			list[1].Part
		)
	end
end

local function checkReachability(ctx: Context)
	local bounds = ctx.Bounds
	if bounds == nil or #ctx.SpawnPads == 0 then
		return
	end
	local solids: { MapReachability.Solid } = {}
	for _, entry in ctx.Solids do
		local climb: { [string]: boolean } = {}
		local faces = MapPaint.getPaintFaces(entry.Part, entry.Shape)
		for _, paintFace in faces do
			if paintFace.WallSwimmable then
				climb[paintFace.Face.Name] = true
			end
		end
		table.insert(solids, { Part = entry.Part, Shape = entry.Shape, ClimbFaces = climb })
	end
	local starts: { Vector3 } = {}
	for _, pad in ctx.SpawnPads do
		local part = pad.Part
		table.insert(starts, part.Position + part.CFrame.UpVector * (part.Size.Y / 2))
	end
	local result = MapReachability.analyze(solids, bounds, starts, { GridStep = ctx.Options.GridStep })
	ctx.Stats.WalkableNodes = result.Walkable
	ctx.Stats.ReachableNodes = result.Reachable
	if result.Starts == 0 then
		report(ctx, "Geometry.Unreachable", "Warning", "no walkable ground found at any spawn pad: reachability not checked")
		return
	end
	for _, group in result.Unreachable do
		report(
			ctx,
			"Geometry.Unreachable",
			"Warning",
			string.format(
				"top (%d walkable samples, e.g. %.0f, %.0f, %.0f) cannot be reached from a spawn by walking, jumping, dropping or climbing inkable walls",
				group.Nodes,
				group.Example.X,
				group.Example.Y,
				group.Example.Z
			),
			group.Part
		)
	end
end

function GeometryRules.run(ctx: Context)
	checkBounds(ctx)
	checkOverlaps(ctx)
	checkSlopes(ctx)
	checkFloating(ctx)
	if ctx.Options.CheckReachability then
		checkReachability(ctx)
	end
end

return GeometryRules
