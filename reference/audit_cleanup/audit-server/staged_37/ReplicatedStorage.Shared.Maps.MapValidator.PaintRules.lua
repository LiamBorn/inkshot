--!strict
--[[
	MapValidator/PaintRules — paint surface conventions (PAINT_API §2, §8): supported shapes, tags,
	attributes, registered faces, buried faces, and the turf statistics (registered cells, dead
	cells under other solids, scoreable turf cells = the Turf War denominator).
	Rule ids: Paint.*, Performance.PaintFaceCount, Performance.PaintCellCount.
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Context = require(script.Parent.Context)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint) -- (audit 2026-11-13, round 4: shared#37) server only

type Context = Context.Context

local TAGS = Keys.Tags
local PAINT = Keys.PaintAttributes
local report = Context.report

local PaintRules = {}

-- Chat 06B: grates and rails are never inked and never bury paint (ink passes through them).
local function isGrate(part: BasePart): boolean
	return part:HasTag(TAGS.Grate) or part:HasTag(TAGS.Rail)
end

-- The first solid (other than `part`) that contains `point` and buries paint (grates do not).
local function buryingSolidAt(ctx: Context, point: Vector3, part: BasePart): boolean
	local found = Context.solidAt(ctx, point, part)
	return found ~= nil and not isGrate(found.Part)
end

local function checkBooleanAttribute(ctx: Context, part: BasePart, name: string)
	local value = part:GetAttribute(name)
	if value ~= nil and type(value) ~= "boolean" then
		report(ctx, "Paint.InvalidAttribute", "Error", string.format("attribute %s must be a boolean", name), part)
	end
end

function PaintRules.run(ctx: Context)
	local stats = ctx.Stats
	local probe = MapConventions.Paint.DeadCellProbe
	local surfaces = 0
	for _, entry in ctx.Parts do
		local part = entry.Part
		-- Grates and rails are never inked (GrateRules reports their tags).
		if isGrate(part) then
			continue
		end
		local tagged = part:HasTag(TAGS.PaintSurface)
		if not tagged then
			if entry.Role == "Geometry" and entry.Solid and not part:HasTag(TAGS.NoPaint) then
				report(
					ctx,
					"Paint.Untagged",
					"Warning",
					"geometry part has neither PaintSurface nor NoPaint (tag it explicitly)",
					part
				)
			end
			continue
		end
		surfaces += 1
		if entry.Shape.Kind ~= "Block" and entry.Shape.Kind ~= "Wedge" then
			report(
				ctx,
				"Paint.UnsupportedShape",
				"Error",
				string.format("PaintSurface on a %s (%s): only Part blocks and WedgeParts register paint", part.ClassName, entry.Shape.Kind),
				part
			)
			continue
		end
		if part:HasTag(TAGS.NoPaint) then
			report(ctx, "Paint.ConflictingTags", "Warning", "tagged both PaintSurface and NoPaint (NoPaint wins)", part)
			continue
		end
		if entry.Role ~= "Geometry" then
			report(ctx, "Paint.OutsideGeometry", "Warning", "PaintSurface part outside the Geometry folder", part)
		end
		if not entry.Solid then
			report(
				ctx,
				"Paint.NonCollidingSurface",
				"Warning",
				"PaintSurface on a CanCollide = false part (ink would land on something nobody can stand on or climb)",
				part
			)
		end
		checkBooleanAttribute(ctx, part, PAINT.Paintable)
		checkBooleanAttribute(ctx, part, PAINT.Scoreable)
		checkBooleanAttribute(ctx, part, PAINT.WallSwimmable)

		local faces, badToken = MapPaint.getPaintFaces(part, entry.Shape)
		if badToken then
			report(
				ctx,
				"Paint.InvalidPaintFaces",
				"Error",
				string.format("PaintFaces contains %q (valid: Top, Bottom, Front, Back, Left, Right)", badToken),
				part
			)
			continue
		end
		local listed = part:GetAttribute(PAINT.PaintFaces)
		if entry.Shape.Kind == "Wedge" and type(listed) == "string" then
			local set = MapPaint.parseFaceList(listed)
			if set and set.Front then
				report(ctx, "Paint.InvalidPaintFaces", "Warning", "a wedge has no Front face (its slope is Top)", part)
			end
		end
		if #faces == 0 then
			if MapPaint.isPaintable(part) then
				report(ctx, "Paint.NoRegisteredFaces", "Warning", "PaintSurface part registers no faces", part)
			end
			continue
		end
		for _, paintFace in faces do
			local face = paintFace.Face
			local buried = MapPaint.isFaceBuried(entry.Shape, face, function(point: Vector3): boolean
				return buryingSolidAt(ctx, point, part)
			end)
			if buried then
				report(
					ctx,
					"Paint.BuriedFace",
					"Warning",
					string.format("face %s is fully buried by other pieces (drop it from PaintFaces)", face.Name),
					part
				)
			end
			stats.PaintFaces += 1
			if ctx.Options.CountCells then
				MapPaint.forEachCell(entry.Shape, paintFace, function(point: Vector3)
					stats.PaintCells += 1
					if buryingSolidAt(ctx, point + face.Normal * probe, part) then
						stats.DeadCells += 1
					elseif paintFace.Scoreable then
						stats.TurfCells += 1
					elseif paintFace.Kind == "Wall" then
						stats.WallCells += 1
					end
				end)
			else
				local cells = paintFace.CellsU * paintFace.CellsV
				stats.PaintCells += cells
				if paintFace.Scoreable then
					stats.TurfCells += cells
				elseif paintFace.Kind == "Wall" then
					stats.WallCells += cells
				end
			end
		end
	end
	stats.PaintSurfaces = surfaces

	if surfaces == 0 then
		report(ctx, "Paint.NoSurfaces", "Error", "no PaintSurface parts: nothing can be inked")
	elseif stats.TurfCells == 0 then
		report(ctx, "Paint.NoTurf", "Error", "no scoreable (floor/ramp) paint cells: Turf War would have nothing to count")
	end
	local budgets = MapConventions.Budgets
	if stats.PaintFaces > budgets.MaxPaintFaces then
		report(
			ctx,
			"Performance.PaintFaceCount",
			"Warning",
			string.format("%d registered paint faces (budget %d; each is a render canvas)", stats.PaintFaces, budgets.MaxPaintFaces)
		)
	end
	if stats.PaintCells > budgets.MaxPaintCells then
		report(
			ctx,
			"Performance.PaintCellCount",
			"Warning",
			string.format("%d paint cells (budget %d)", stats.PaintCells, budgets.MaxPaintCells)
		)
	end
end

return PaintRules
