--!strict
--[[
	Grates and rails in maps and paint (Chat 06B, MAP_AUTHORING §5a):
	  * Grates.IsGrate / IsRail from the tags; the rail-top math behind INKWAVE's _railFeet
	    (footprint overlap, centre-line offset, vertical window, rotated and tilted rails);
	  * TurfGrid never registers a grate (even one tagged PaintSurface) and a grate never buries
	    paint: the floor under a grate lying on it stays fully paintable;
	  * MapPaint.isPaintable is false for grates; the validator's GrateRules (NotSolid, Paintable,
	    RailShape, NotBasePart) and no Paint.Untagged for grates; a valid map with a grate and a rail
	    has no errors.
	Unparented fixtures (Edit mode).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint)
local MapValidator = require(game:GetService("ServerStorage").DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
local Grates = require(ReplicatedStorage.Shared.Movement.Grates)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local MapFixtures = require(script.Parent.Parent.Maps.MapFixtures)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local TAGS = Keys.Tags
local BODY = PlayerConfig.Body
local R = BODY.FootProbeRadius

local RAIL_CFRAME = CFrame.new(0, 1.75, 0)
local RAIL_SIZE = Vector3.new(0.6, 0.5, 16) -- long axis Z, top at y = 2

local function tagged(tag: string): Part
	local part = Instance.new("Part")
	part:AddTag(tag)
	return part
end

local function hasIssue(report: MapValidator.Report, rule: string, severity: string?): boolean
	for _, list in { report.Errors, report.Warnings } do
		for _, issue in list do
			if issue.Rule == rule and (severity == nil or issue.Severity == severity) then
				return true
			end
		end
	end
	return false
end

return function(t: TestKit.Context)
	t.describe("Grates module", function()
		t.it("recognises grates and rails by their tags", function()
			local grate, rail, plain = tagged(TAGS.Grate), tagged(TAGS.Rail), Instance.new("Part")
			t.expect(Grates.IsGrate(grate)).toBe(true)
			t.expect(Grates.IsGrate(rail)).toBe(true)
			t.expect(Grates.IsRail(rail)).toBe(true)
			t.expect(Grates.IsRail(grate)).toBe(false)
			t.expect(Grates.IsGrate(plain)).toBe(false)
			t.expect(Grates.IsGrate(Instance.new("Folder"))).toBe(false)
			for _, part in { grate, rail, plain } do
				part:Destroy()
			end
		end)

		t.it("finds the rail top under a footprint that overlaps it, with the centre-line offset", function()
			local topY, normal, offset = Grates.RailTopUnder(RAIL_CFRAME, RAIL_SIZE, Vector3.new(0.2, 2, 3), 1.4, 1.8, R)
			t.expect(topY).toBeCloseTo(2, 1e-6)
			t.expect(normal).toBeCloseTo(Vector3.yAxis, 1e-6)
			t.expect(offset).toBeCloseTo(Vector3.new(0.2, 0, 0), 1e-6)
			-- The circle still overlaps 0.3 + R - epsilon off the centre line, not beyond.
			t.expect((Grates.RailTopUnder(RAIL_CFRAME, RAIL_SIZE, Vector3.new(0.3 + R - 0.01, 2, 0), 1.4, 1.8, R))).never.toBeNil()
			t.expect((Grates.RailTopUnder(RAIL_CFRAME, RAIL_SIZE, Vector3.new(0.3 + R + 0.01, 2, 0), 1.4, 1.8, R))).toBeNil()
			-- Past the end (z = 8) by less / more than the radius.
			t.expect((Grates.RailTopUnder(RAIL_CFRAME, RAIL_SIZE, Vector3.new(0, 2, 8 + R - 0.01), 1.4, 1.8, R))).never.toBeNil()
			t.expect((Grates.RailTopUnder(RAIL_CFRAME, RAIL_SIZE, Vector3.new(0, 2, 8 + R + 0.01), 1.4, 1.8, R))).toBeNil()
		end)

		t.it("honours the vertical window and the rail's orientation", function()
			-- From the floor the top (2 studs up) is beyond a kid's 1.4 step, but within a 2.5 reach.
			t.expect((Grates.RailTopUnder(RAIL_CFRAME, RAIL_SIZE, Vector3.zero, BODY.KidStepUp, BODY.StepDown, R))).toBeNil()
			t.expect((Grates.RailTopUnder(RAIL_CFRAME, RAIL_SIZE, Vector3.zero, 2.5, BODY.StepDown, R))).toBeCloseTo(2, 1e-6)
			-- Too far below the feet.
			t.expect((Grates.RailTopUnder(RAIL_CFRAME, RAIL_SIZE, Vector3.new(0, 4, 0), 1.4, 1.8, R))).toBeNil()
			-- A rail along X: the offset is along Z.
			local turned = RAIL_CFRAME * CFrame.Angles(0, math.pi / 2, 0)
			local topY, _, offset = Grates.RailTopUnder(turned, RAIL_SIZE, Vector3.new(5, 2, 0.25), 1.4, 1.8, R)
			t.expect(topY).toBeCloseTo(2, 1e-6)
			t.expect(math.abs((offset :: Vector3).Z)).toBeCloseTo(0.25, 1e-6)
			t.expect(math.abs((offset :: Vector3).X)).toBeCloseTo(0, 1e-6)
			-- A rail sloping down along +Z (tilted 10 degrees about X): the top height follows the slope
			-- under the feet (plane through the top centre: 1.75 + 0.25 / cos - z * tan).
			local tilt = math.rad(10)
			local sloped = RAIL_CFRAME * CFrame.Angles(tilt, 0, 0)
			local slopedY = Grates.RailTopUnder(sloped, RAIL_SIZE, Vector3.new(0, 2, 4), 2, 2, R) :: number
			local expected = 1.75 + 0.25 / math.cos(tilt) - 4 * math.tan(tilt)
			t.expect(math.abs(slopedY - expected)).toBeLessThan(1e-3)
			-- A rail lying on its side is not stood on.
			local onSide = RAIL_CFRAME * CFrame.Angles(0, 0, math.pi / 2)
			t.expect((Grates.RailTopUnder(onSide, RAIL_SIZE, Vector3.new(0, 2, 0), 1.4, 1.8, R))).toBeNil()
		end)
	end)

	t.describe("paint", function()
		t.it("never registers a grate and never lets it bury the floor under it", function()
			local model = Instance.new("Model")
			local floor = Instance.new("Part")
			floor.Name = "Floor"
			floor.Size = Vector3.new(10, 2, 10)
			floor.CFrame = CFrame.new(0, -1, 0)
			floor.Anchored = true
			floor:SetAttribute(Keys.PaintAttributes.PaintFaces, "Top")
			floor:AddTag(TAGS.PaintSurface)
			floor.Parent = model
			-- A grate lying on the floor, wrongly tagged PaintSurface too: still never inked.
			local grate = Instance.new("Part")
			grate.Name = "Grate"
			grate.Size = Vector3.new(4, 0.4, 4)
			grate.CFrame = CFrame.new(0, 0.2, 0)
			grate.Anchored = true
			grate:AddTag(TAGS.PaintSurface)
			grate:AddTag(TAGS.Grate)
			grate.Parent = model
			local grid = TurfGrid.new()
			t.expect(grid:RegisterMap(model)).toBe(1)
			local surfaces = grid:GetSurfaces()
			t.expect(surfaces[1].Part).toBe(floor)
			local cells, dead = grid:GetSurfaceCellCounts(surfaces[1].Id)
			t.expect(cells).toBe(100)
			t.expect(dead).toBe(0)
			-- The same box as a normal solid buries the 16 cells under it.
			grate:RemoveTag(TAGS.Grate)
			grate:RemoveTag(TAGS.PaintSurface)
			local solidGrid = TurfGrid.new()
			solidGrid:RegisterMap(model)
			local _, buried = solidGrid:GetSurfaceCellCounts(solidGrid:GetSurfaces()[1].Id)
			t.expect(buried).toBe(16)
			model:Destroy()
		end)

		t.it("MapPaint never treats a grate or rail as paintable", function()
			for _, tag in { TAGS.Grate, TAGS.Rail } do
				local part = tagged(tag)
				part:AddTag(TAGS.PaintSurface)
				t.expect(MapPaint.isPaintable(part)).toBe(false)
				part:Destroy()
			end
		end)
	end)

	t.describe("validator (GrateRules)", function()
		t.it("accepts a valid map with a grate and a rail (no errors, no untagged-paint warning)", function()
			local model = MapFixtures.valid()
			local grate = MapFixtures.addPart(model, { Name = "Grate", Size = Vector3.new(8, 0.4, 8), Position = Vector3.new(0, 8.2, -30) })
			grate:RemoveTag(TAGS.PaintSurface)
			grate:AddTag(TAGS.Grate)
			local rail = MapFixtures.addPart(model, { Name = "Rail", Size = Vector3.new(0.6, 0.5, 8), Position = Vector3.new(20, 1.75, 10) })
			rail:RemoveTag(TAGS.PaintSurface)
			rail:AddTag(TAGS.Rail)
			local report = MapValidator.Validate(model, { RequireSymmetry = false, Strict = false })
			for _, issue in report.Errors do
				t.expect(string.sub(issue.Rule, 1, 6) == "Grate." or issue.Rule == "Paint.Untagged").toBe(false)
			end
			t.expect(hasIssue(report, "Paint.Untagged")).toBe(false)
			t.expect(hasIssue(report, "Grate.RailShape")).toBe(false)
			t.expect(report.Stats.GrateParts).toBe(2)
			model:Destroy()
		end)

		t.it("reports non-solid grates, painted grates, badly shaped rails and tags on non-parts", function()
			local model = MapFixtures.valid()
			local ghost = MapFixtures.addPart(model, { Name = "GhostGrate", Size = Vector3.new(8, 0.4, 8), Position = Vector3.new(0, 8.2, -30) })
			ghost:AddTag(TAGS.Grate) -- keeps PaintSurface: Grate.Paintable
			ghost.CanCollide = false
			local ball = MapFixtures.addPart(model, { Name = "BallRail", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), Position = Vector3.new(20, 1, 10), Paint = false })
			ball:AddTag(TAGS.Rail)
			local folder = Instance.new("Folder")
			folder.Name = "TaggedFolder"
			folder:AddTag(TAGS.Grate)
			folder.Parent = model:FindFirstChild("Geometry")
			local report = MapValidator.Validate(model, { RequireSymmetry = false, Strict = false })
			t.expect(hasIssue(report, "Grate.NotSolid", "Error")).toBe(true)
			t.expect(hasIssue(report, "Grate.Paintable", "Warning")).toBe(true)
			t.expect(hasIssue(report, "Grate.RailShape", "Warning")).toBe(true)
			t.expect(hasIssue(report, "Grate.NotBasePart", "Error")).toBe(true)
			t.expect(report.Ok).toBe(false)
			model:Destroy()
		end)
	end)
end
