--!strict
-- MapValidator: a clean fixture passes; each deliberately broken fixture reports the right rule.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapValidator = require(game:GetService("ServerStorage").DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local MapFixtures = require(script.Parent.MapFixtures)

local TAGS = Keys.Tags
local PAINT = Keys.PaintAttributes
local MARKER = Keys.MarkerAttributes
local MAP = Keys.MapAttributes

local function describeIssues(report: MapValidator.Report): string
	return MapValidator.Format(report, 20)
end

return function(t: TestKit.Context)
	local function expectRule(report: MapValidator.Report, rule: string, severity: MapValidator.Severity?)
		if not MapValidator.HasIssue(report, rule, severity) then
			t.fail(string.format("expected %s %s in:\n%s", severity or "issue", rule, describeIssues(report)))
		end
	end

	local function breakAndValidate(mutate: (Model) -> (), options: MapValidator.Options?): MapValidator.Report
		local model = MapFixtures.valid()
		mutate(model)
		local report = MapValidator.Validate(model, options)
		model:Destroy()
		return report
	end

	t.describe("valid fixture", function()
		t.it("passes with no errors and no warnings", function()
			local model = MapFixtures.valid()
			local report = MapValidator.Validate(model)
			model:Destroy()
			if #report.Errors + #report.Warnings > 0 then
				t.fail(describeIssues(report))
			end
			t.expect(report.Ok).toBe(true)
			t.expect(report.Strict).toBe(true)
			t.expect(report.Stats.SpawnPads).toBe(2)
			t.expect(report.Stats.TurfCells).toBeGreaterThan(0)
			t.expect(report.Stats.ReachableNodes).toBe(report.Stats.WalkableNodes)
		end)

		t.it("rejects non-instances and bad options", function()
			t.expect(function()
				MapValidator.Validate((nil :: any) :: Instance)
			end).toThrow("map must be an Instance")
			t.expect(function()
				MapValidator.Validate(MapFixtures.valid(), (5 :: any) :: MapValidator.Options)
			end).toThrow("options must be a table")
		end)
	end)

	t.describe("structure and attributes", function()
		t.it("requires a Model", function()
			local report = MapValidator.Validate(Instance.new("Folder"))
			expectRule(report, "Structure.NotAModel", "Error")
			t.expect(report.Ok).toBe(false)
		end)

		t.it("requires the Geometry folder", function()
			local report = breakAndValidate(function(model)
				(model:FindFirstChild("Geometry") :: Instance):Destroy()
			end)
			expectRule(report, "Structure.MissingFolder", "Error")
			expectRule(report, "Structure.NoGeometry", "Error")
		end)

		t.it("flags missing and malformed metadata", function()
			local report = breakAndValidate(function(model)
				model:SetAttribute(MAP.DisplayName, nil)
				model:SetAttribute(MAP.MaxPlayers, 0)
				model:SetAttribute(MAP.SupportedModes, "Turf War")
			end)
			expectRule(report, "Attributes.Missing", "Error")
			expectRule(report, "Attributes.Invalid", "Error")
		end)

		t.it("flags an invalid map id", function()
			local report = breakAndValidate(function(model)
				model.Name = "9 Bad Name"
			end)
			expectRule(report, "Structure.InvalidName", "Error")
		end)

		t.it("flags unanchored parts", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "Floor").Anchored = false
			end)
			expectRule(report, "Part.NotAnchored", "Error")
		end)
	end)

	t.describe("paint", function()
		t.it("needs paint surfaces", function()
			local report = breakAndValidate(function(model)
				for _, descendant in model:GetDescendants() do
					descendant:RemoveTag(TAGS.PaintSurface)
				end
			end)
			expectRule(report, "Paint.NoSurfaces", "Error")
		end)

		t.it("rejects PaintSurface on unsupported shapes (balls, unions)", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addPair(model, {
					Name = "Ball",
					Size = Vector3.new(6, 6, 6),
					Position = Vector3.new(-20, 3, 10),
					Shape = Enum.PartType.Ball,
				})
			end)
			expectRule(report, "Paint.UnsupportedShape", "Error")
		end)

		t.it("rejects unknown PaintFaces names", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "Floor"):SetAttribute(PAINT.PaintFaces, "Top,Roof")
			end)
			expectRule(report, "Paint.InvalidPaintFaces", "Error")
		end)

		t.it("warns about fully buried registered faces", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "Floor"):SetAttribute(PAINT.PaintFaces, "Top,Front")
				MapFixtures.addPart(model, {
					Name = "EndBlock",
					Size = Vector3.new(64, 4, 4),
					Position = Vector3.new(0, -2, -66),
					Paint = false,
				})
			end)
			expectRule(report, "Paint.BuriedFace", "Warning")
		end)
	end)

	t.describe("geometry (INKWAVE check-maps rules)", function()
		t.it("keeps every piece inside MapBounds", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addPair(model, { Name = "Overhang", Size = Vector3.new(8, 4, 8), Position = Vector3.new(30, 2, -10) })
			end)
			expectRule(report, "Geometry.OutsideBounds", "Error")
		end)

		t.it("rejects overlapping pieces with coplanar tops (z-fighting)", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addPair(model, { Name = "SlabA", Size = Vector3.new(8, 2, 8), Position = Vector3.new(-20, 1, 30) })
				MapFixtures.addPair(model, { Name = "SlabB", Size = Vector3.new(8, 2, 8), Position = Vector3.new(-16, 1.1, 32) })
			end)
			expectRule(report, "Geometry.ZFighting", "Error")
		end)

		t.it("rejects overlapping pieces that share a side plane", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addPair(model, { Name = "WallA", Size = Vector3.new(4, 6, 8), Position = Vector3.new(-20, 3, 30) })
				MapFixtures.addPair(model, { Name = "WallB", Size = Vector3.new(6, 3, 6), Position = Vector3.new(-21, 1.5, 30) })
			end)
			expectRule(report, "Geometry.SharedSidePlane", "Error")
		end)

		t.it("rejects ramps steeper than 24 degrees on production maps", function()
			local report = breakAndValidate(function(model)
				-- atan(8 / 13.86) = 30 degrees
				MapFixtures.addPair(model, {
					Name = "SteepRamp",
					Class = "WedgePart",
					Size = Vector3.new(6, 8, 13.86),
					Position = Vector3.new(-20, 4, 30),
					PaintFaces = "Top",
				})
			end)
			expectRule(report, "Geometry.RampTooSteep", "Error")
		end)

		t.it("only warns about steep ramps on test maps", function()
			local report = breakAndValidate(function(model)
				model:SetAttribute(MAP.IsTestMap, true)
				MapFixtures.addPair(model, {
					Name = "SteepRamp",
					Class = "WedgePart",
					Size = Vector3.new(6, 8, 13.86),
					Position = Vector3.new(-20, 4, 30),
					PaintFaces = "Top",
				})
			end)
			expectRule(report, "Geometry.RampTooSteep", "Warning")
			t.expect(MapValidator.HasIssue(report, "Geometry.RampTooSteep", "Error")).toBe(false)
			t.expect(report.Strict).toBe(false)
		end)

		t.it("rejects slopes that are neither walkable nor climbable", function()
			local report = breakAndValidate(function(model)
				-- atan(8 / 6) = 53 degrees: steeper than the ~47 degree walkable limit, not a wall
				MapFixtures.addPair(model, {
					Name = "Scree",
					Class = "WedgePart",
					Size = Vector3.new(6, 8, 6),
					Position = Vector3.new(-20, 4, 30),
					PaintFaces = "Top",
				})
			end)
			expectRule(report, "Geometry.UnwalkableSlope", "Error")
		end)

		t.it("warns about floating pieces", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addPair(model, { Name = "Cloud", Size = Vector3.new(8, 2, 8), Position = Vector3.new(-20, 30, 30) })
			end)
			expectRule(report, "Geometry.Floating", "Warning")
		end)

		t.it("warns about tops nobody can reach", function()
			local report = breakAndValidate(function(model)
				-- 14 studs tall, never inked (no wall to climb), too high to jump
				MapFixtures.addPair(model, {
					Name = "Pillar",
					Size = Vector3.new(10, 14, 10),
					Position = Vector3.new(-20, 7, 30),
					Paint = false,
				})
			end)
			expectRule(report, "Geometry.Unreachable", "Warning")
		end)
	end)

	t.describe("spawns", function()
		t.it("requires a pad for every team", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "SpawnPad_Team2"):Destroy()
			end)
			expectRule(report, "Spawns.MissingTeam", "Error")
		end)

		t.it("requires pads to rest on a deck top", function()
			local report = breakAndValidate(function(model)
				for _, name in { "SpawnPad_Team1", "SpawnPad_Team2" } do
					local pad = MapFixtures.part(model, name)
					pad.CFrame += Vector3.new(0, 3, 0)
				end
			end)
			expectRule(report, "Spawns.NotOnDeck", "Error")
		end)

		t.it("rejects geometry in the spawn space", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addPair(model, { Name = "Lid", Size = Vector3.new(6, 1, 6), Position = Vector3.new(0, 3, -48) })
			end)
			expectRule(report, "Spawns.Blocked", "Error")
		end)

		t.it("rejects invalid TeamIds", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "SpawnPad_Team2"):SetAttribute(MARKER.TeamId, 7)
			end)
			expectRule(report, "Spawns.InvalidTeamId", "Error")
		end)

		t.it("rejects pads whose spawn barriers overlap", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "SpawnPad_Team1").CFrame = CFrame.lookAt(Vector3.new(0, 0.2, -12), Vector3.new(0, 0.2, 0))
				MapFixtures.part(model, "SpawnPad_Team2").CFrame = CFrame.lookAt(Vector3.new(0, 0.2, 12), Vector3.new(0, 0.2, 0))
			end)
			expectRule(report, "Spawns.BarrierOverlap", "Error")
		end)

		t.it("warns when a pad faces away from the arena", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "SpawnPad_Team1").CFrame = CFrame.lookAt(Vector3.new(0, 0.2, -48), Vector3.new(0, 0.2, -60))
				MapFixtures.part(model, "SpawnPad_Team2").CFrame = CFrame.lookAt(Vector3.new(0, 0.2, 48), Vector3.new(0, 0.2, 60))
			end)
			expectRule(report, "Spawns.Facing", "Warning")
			t.expect(report.Ok).toBe(true)
		end)
	end)

	t.describe("volumes and markers", function()
		t.it("requires a kill volume", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "KillVolume"):Destroy()
			end)
			expectRule(report, "Volumes.MissingKillVolume", "Error")
		end)

		t.it("rejects a kill volume that swallows the floor", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "KillVolume").CFrame = CFrame.new(0, 0, 0)
			end)
			expectRule(report, "Volumes.KillVolumeOverlapsWalkable", "Error")
		end)

		t.it("rejects collidable markers", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "KillVolume").CanCollide = true
			end)
			expectRule(report, "Volumes.CollidingMarker", "Error")
		end)

		t.it("requires MapBounds", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "MapBounds"):Destroy()
			end)
			expectRule(report, "Volumes.MissingMapBounds", "Error")
		end)

		t.it("rejects rotated MapBounds", function()
			local report = breakAndValidate(function(model)
				local bounds = MapFixtures.part(model, "MapBounds")
				bounds.CFrame = bounds.CFrame * CFrame.Angles(0, math.rad(30), 0)
			end)
			expectRule(report, "Volumes.RotatedMapBounds", "Error")
		end)

		t.it("rejects duplicate objective ids", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addObjective(model, "Flag", Vector3.new(0, 0.5, -30), 1)
				MapFixtures.addObjective(model, "Flag", Vector3.new(0, 0.5, 30), 2)
			end)
			expectRule(report, "Objectives.DuplicateId", "Error")
		end)

		t.it("accepts mirrored objective markers with swapped teams", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addObjective(model, "FlagAlpha", Vector3.new(4, 0.5, -30), 1)
				MapFixtures.addObjective(model, "FlagBravo", Vector3.new(-4, 0.5, 30), 2)
			end)
			t.expect(report.Ok).toBe(true)
			t.expect(#report.Warnings).toBe(0)
		end)

		t.it("warns about bot nodes in mid-air", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addBotNode(model, "High", Vector3.new(-24, 20, 30), 0)
				MapFixtures.addBotNode(model, "High_B", Vector3.new(24, 20, -30), 0)
			end)
			expectRule(report, "BotNodes.NotGrounded", "Warning")
		end)
	end)

	t.describe("180-degree symmetry", function()
		t.it("rejects a piece without a counterpart", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addPart(model, { Name = "Lonely", Size = Vector3.new(4, 4, 4), Position = Vector3.new(-20, 2, 30) })
			end)
			expectRule(report, "Symmetry.MissingCounterpart", "Error")
		end)

		t.it("rejects counterparts with different paint faces", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "Cover"):SetAttribute(PAINT.PaintFaces, "Top")
			end)
			expectRule(report, "Symmetry.PaintMismatch", "Error")
		end)

		t.it("rejects mirrored pads of the same team", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "SpawnPad_Team2"):SetAttribute(MARKER.TeamId, 1)
			end)
			expectRule(report, "Symmetry.TeamMismatch", "Error")
			expectRule(report, "Spawns.MissingTeam", "Error")
		end)

		t.it("can be switched off for free-for-all layouts", function()
			local report = breakAndValidate(function(model)
				MapFixtures.addPart(model, { Name = "Lonely", Size = Vector3.new(4, 4, 4), Position = Vector3.new(-20, 2, 30) })
			end, { RequireSymmetry = false })
			t.expect(MapValidator.HasIssue(report, "Symmetry.MissingCounterpart")).toBe(false)
		end)
	end)

	t.describe("report formatting", function()
		t.it("summarises and lists issues with rule ids and paths", function()
			local report = breakAndValidate(function(model)
				MapFixtures.part(model, "Floor").Anchored = false
			end)
			local text = MapValidator.Format(report)
			t.expect(text).toContain("MAP FixtureMap: FAILED")
			t.expect(text).toContain("ERROR Part.NotAnchored [Geometry.Floor]")
		end)
	end)
end
