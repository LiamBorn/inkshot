--!strict
--[[
	MapValidator/StructureRules — the model itself: class, name, metadata attributes, folders,
	stray children, anchoring, degenerate or unsupported part shapes, part budget.
	Rule ids: Structure.*, Attributes.*, Part.*, Performance.PartCount.
	Owner: Chat 16.
]]

local Context = require(script.Parent.Context)
local MapConventions = require(game:GetService("ReplicatedStorage").Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only

type Context = Context.Context

local LIMITS = MapConventions.Limits
local report = Context.report

local StructureRules = {}

function StructureRules.run(ctx: Context)
	local map = ctx.Map
	if not map:IsA("Model") then
		report(ctx, "Structure.NotAModel", "Error", string.format("a map must be a Model (this is a %s)", map.ClassName))
	end

	for _, problem in ctx.InfoProblems do
		local rule = if problem.Attribute == "Name"
			then "Structure.InvalidName"
			elseif string.find(problem.Message, "missing", 1, true) then "Attributes.Missing"
			else "Attributes.Invalid"
		report(ctx, rule, problem.Severity, problem.Message)
	end

	local known: { [string]: boolean } = {}
	-- (2026-10-11) FeatureFolders: optional folders of features (TeamForcefields, BaseFieldRules)
	for _, list in { MapConventions.RequiredFolders, MapConventions.OptionalFolders, MapConventions.FeatureFolders } do
		for _, name in list do
			known[name] = true
		end
	end
	for _, name in MapConventions.RequiredFolders do
		local child = map:FindFirstChild(name)
		if child == nil then
			report(ctx, "Structure.MissingFolder", "Error", string.format("missing required folder %q", name))
		elseif not child:IsA("Folder") then
			report(ctx, "Structure.MissingFolder", "Error", string.format("%q must be a Folder (is a %s)", name, child.ClassName), child)
		end
	end
	for _, child in map:GetChildren() do
		if not known[child.Name] then
			report(
				ctx,
				"Structure.UnknownChild",
				"Warning",
				string.format("unexpected top-level child %q (expected only the convention folders)", child.Name),
				child
			)
		end
	end

	-- (2026-10-21, Top 3 show) parts in the Showcase folder are stage markers (Showcase.Top3: the announce spots), not
	-- strays; they must stay out of collisions and queries (the show's floor and sight rays)
	local showcase = map:FindFirstChild(MapConventions.Folders.Showcase)
	local geometryCount, decorCount = 0, 0
	for _, entry in ctx.Parts do
		local part = entry.Part
		local marker = showcase ~= nil and part:IsDescendantOf(showcase)
		if entry.Role == "Geometry" then
			geometryCount += 1
		elseif entry.Role == "Decor" then
			decorCount += 1
		end
		if not part.Anchored then
			report(ctx, "Part.NotAnchored", "Error", "every map part must be Anchored", part)
		end
		if entry.Solid or entry.Role == "Geometry" then
			local size = part.Size
			if math.min(size.X, size.Y, size.Z) < LIMITS.MinPartSize then
				report(
					ctx,
					"Part.Degenerate",
					"Error",
					string.format("size %s has a dimension below %.2f studs", tostring(size), LIMITS.MinPartSize),
					part
				)
			end
		end
		if entry.Solid and not entry.Shape.Exact then
			report(
				ctx,
				"Part.UnsupportedShape",
				"Warning",
				string.format("collidable %s (%s): map checks approximate it by its bounding box; use blocks and wedges", part.ClassName, entry.Shape.Kind),
				part
			)
		end
		local role: string = entry.Role
		local stray = role == "Other" and not marker
		if marker and role == "Other" and (part.CanCollide or part.CanQuery or part.CanTouch) then
			report(
				ctx,
				"Structure.ShowcaseMarker",
				"Warning",
				"Showcase marker must be CanCollide, CanQuery and CanTouch false (it would block the show's floor and sight rays)",
				part
			)
		end
		if entry.Solid and (stray or role == "Decor") then
			report(
				ctx,
				"Structure.MisplacedPart",
				"Warning",
				"collidable part outside Geometry/Spawns (decor must be CanCollide = false, CanQuery = false)",
				part
			)
		elseif stray then
			report(ctx, "Structure.StrayPart", "Warning", "part is neither geometry, decor nor a tagged marker", part)
		end
	end
	ctx.Stats.GeometryParts = geometryCount
	ctx.Stats.DecorParts = decorCount
	if geometryCount == 0 then
		report(ctx, "Structure.NoGeometry", "Error", "the Geometry folder holds no parts")
	end

	if #ctx.Parts > MapConventions.Budgets.MaxParts then
		report(
			ctx,
			"Performance.PartCount",
			"Warning",
			string.format("%d parts (budget %d)", #ctx.Parts, MapConventions.Budgets.MaxParts)
		)
	end
end

return StructureRules
