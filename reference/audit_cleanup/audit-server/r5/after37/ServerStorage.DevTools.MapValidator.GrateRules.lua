--!strict
--[[
	MapValidator/GrateRules — grates and rails (tags Keys.Tags.Grate / Rail; MAP_AUTHORING §4-§6;
	INKWAVE level blocks, Reference/INKWAVE_Movement.md §3.6). Kids stand on them; squids, ink, shots
	and the camera pass through them; they are never inked. The server puts them in the Grate
	collision group at runtime (Shared/Movement/Grates), so authors only tag them.

	Rule ids:
	  Grate.NotBasePart      Error    the tag is on something that is not a BasePart
	  Grate.NotSolid         Error    CanCollide / CanQuery off: kids would fall through it
	  Grate.OutsideGeometry  Warning  grates and rails belong in the Geometry folder
	  Grate.Paintable        Warning  tagged PaintSurface: grates are never inked (the tag is ignored)
	  Grate.BothTags         Warning  tagged Grate and Rail (it behaves as a rail)
	  Grate.RailShape        Warning  a rail should be a Part block whose top faces up (feet snap to its
	                                  top rectangle)
	  Grate.CollisionGroup   Warning  authored in a collision group other than Default / the Grate group
	Owner: Chat 06B (validator framework: Chat 16).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Context = require(script.Parent.Context)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only

type Context = Context.Context

local TAGS = Keys.Tags
local GRATE_GROUP = Keys.CollisionGroups.Grate
local RAIL_MIN_TOP_UP = 0.7
local report = Context.report

local GrateRules = {}

function GrateRules.run(ctx: Context)
	local geometry = ctx.Map:FindFirstChild(MapConventions.Folders.Geometry)
	local count = 0
	for _, instance in ctx.Map:GetDescendants() do
		local grate = instance:HasTag(TAGS.Grate)
		local rail = instance:HasTag(TAGS.Rail)
		if not grate and not rail then
			continue
		end
		count += 1
		if not instance:IsA("BasePart") then
			report(ctx, "Grate.NotBasePart", "Error", string.format("%s tag on a %s (tag BaseParts only)", if rail then "Rail" else "Grate", instance.ClassName), instance)
			continue
		end
		local part = instance :: BasePart
		if not part.CanCollide or not part.CanQuery then
			report(ctx, "Grate.NotSolid", "Error", "grates and rails must be CanCollide and CanQuery (kids stand on them)", part)
		end
		if geometry == nil or not part:IsDescendantOf(geometry) then
			report(ctx, "Grate.OutsideGeometry", "Warning", "grates and rails belong in the Geometry folder", part)
		end
		if part:HasTag(TAGS.PaintSurface) then
			report(ctx, "Grate.Paintable", "Warning", "tagged PaintSurface: grates and rails are never inked (tag ignored)", part)
		end
		if grate and rail then
			report(ctx, "Grate.BothTags", "Warning", "tagged both Grate and Rail (it behaves as a rail)", part)
		end
		if rail then
			local block = part:IsA("Part") and (part :: Part).Shape == Enum.PartType.Block
			if not block or part.CFrame.UpVector.Y < RAIL_MIN_TOP_UP then
				report(ctx, "Grate.RailShape", "Warning", "a rail should be a Part block whose top faces up", part)
			end
		end
		local group = part.CollisionGroup
		if group ~= "Default" and group ~= GRATE_GROUP then
			report(
				ctx,
				"Grate.CollisionGroup",
				"Warning",
				string.format("collision group %q: leave Default (the server moves grates to %s)", group, GRATE_GROUP),
				part
			)
		end
	end
	ctx.Stats.GrateParts = count
end

return GrateRules
