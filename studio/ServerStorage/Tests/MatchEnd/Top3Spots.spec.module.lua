--!strict
-- Top 3 show spots (Top 3 build, t3-spots, 2026-10-21; reference/top3_show/build/spots/CHANGES.md): Shared/Maps/Top3Spots'
-- spot space (axes, toWorld, the end camera, the stand points for 3 / 2 / 1 players and SecondSide), list / find
-- (Enabled, Weight, Fov, name order, a repeated name counted once and flagged by check), check on a fixture map in a
-- WorldModel (floor, sight, camera room, the drop-in, MapBounds, visible decor, the spot part's format, a map outside
-- any WorldRoot), the validator's Structure rules for the Showcase folder, and every planned map in ServerStorage.Maps:
-- its spots (unique names), their format, and every spot passing check for 3, 2 and 1 players with either SecondSide
-- (on a copy of the map in a WorldModel).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local MapValidator = require(ServerStorage.DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
local Context = require(ServerStorage.DevTools.MapValidator.Context) -- (audit 2026-11-13, round 4: shared#37) server only
local StructureRules = require(ServerStorage.DevTools.MapValidator.StructureRules) -- (audit 2026-11-13, round 4: shared#37) server only
local Top3Spots = require(ReplicatedStorage.Shared.Maps.Top3Spots)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Top3SpotsBuilder = require(script.Parent.Parent.Parent.DevTools.MapBuilders.Top3Spots)
local MapFixtures = require(script.Parent.Parent.Maps.MapFixtures)

local TOP3: any = (MatchEndConfig :: any).Top3
local CAMERA: any = TOP3.Camera
local UP = Vector3.yAxis

-- the spots each map must carry (sorted, as list() returns them)
local EXPECTED: { [string]: { string } } = {
	TidewaterPlaza = { "AlphaKiosk", "AlphaKraken", "AlphaPalm", "AlphaStage", "BravoKiosk", "BravoKraken", "BravoPalm", "BravoStage", "Tower" },
	TestingMap = { "CentreNorth", "CentreSouth", "NorthYard", "SouthYard" },
	Starter1v1 = { "AlphaDeck", "BravoDeck" },
	Starter2v2 = { "AlphaDeck", "BravoDeck" },
	Starter3v3 = { "AlphaDeck", "BravoDeck" },
	Starter4v4 = { "AlphaDeck", "BravoDeck" },
}

local function names(spots: { Top3Spots.Spot }): { string }
	local list: { string } = {}
	for _, spot in spots do
		table.insert(list, spot.Name)
	end
	return list
end

local function spotPart(parent: Instance, name: string, position: Vector3, facing: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(2, 0.2, 3)
	part.CFrame = CFrame.lookAt(position, position + facing)
	part.Parent = parent
	return part
end

local function folders(model: Instance): Instance
	local showcase = Instance.new("Folder")
	showcase.Name = Top3Spots.FOLDER
	showcase.Parent = model
	local top3 = Instance.new("Folder")
	top3.Name = Top3Spots.SUB
	top3.Parent = showcase
	return top3
end

local function block(parent: Instance, name: string, size: Vector3, position: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Parent = parent
	return part
end

-- A copy of `map` in a fresh non-Archivable WorldModel under ServerStorage (rays need a WorldRoot in the DataModel).
local function inWorld(map: Instance, name: string): (WorldModel, Instance)
	local world = Instance.new("WorldModel")
	world.Name = name
	world.Archivable = false
	local copy = map:Clone()
	copy.Parent = world
	world.Parent = ServerStorage
	return world, copy
end

local function geometryOf(map: Instance): Instance
	return map:FindFirstChild("Geometry") :: Instance
end

local function hasIssue(result: Top3Spots.Check, needle: string): boolean
	for _, issue in result.Issues do
		if string.find(issue, needle, 1, true) then
			return true
		end
	end
	return false
end

return function(t: TestKit.Context)
	t.describe("spot space", function()
		t.it("axes: F is the flattened front, right = yAxis:Cross(F) (screen right as the end camera sees it)", function()
			local forward, right = Top3Spots.axes(CFrame.lookAt(Vector3.zero, Vector3.zAxis))
			t.expect(forward).toBeCloseTo(Vector3.zAxis, 1e-6)
			t.expect(right).toBeCloseTo(Vector3.xAxis, 1e-6)
			forward, right = Top3Spots.axes(CFrame.lookAt(Vector3.zero, Vector3.xAxis))
			t.expect(forward).toBeCloseTo(Vector3.xAxis, 1e-6)
			t.expect(right).toBeCloseTo(-Vector3.zAxis, 1e-6)
			-- a tilted part faces its flattened look; one pointing straight down falls back to +Z
			forward = Top3Spots.axes(CFrame.lookAt(Vector3.zero, Vector3.new(1, 1, 0)))
			t.expect(forward).toBeCloseTo(Vector3.xAxis, 1e-6)
			forward = Top3Spots.axes(CFrame.lookAt(Vector3.zero, -UP, Vector3.zAxis))
			t.expect(forward).toBeCloseTo(Vector3.zAxis, 1e-6)
		end)

		t.it("toWorld adds right * x + up * y + F * z to the spot's position", function()
			local spot = CFrame.lookAt(Vector3.new(10, 5, -20), Vector3.new(0, 5, -20)) -- facing -X: right = +Z
			t.expect(Top3Spots.toWorld(spot, 2, 3, 4)).toBeCloseTo(Vector3.new(6, 8, -18), 1e-6)
			t.expect(Top3Spots.toWorld(spot, 0, 0, 0)).toBeCloseTo(Vector3.new(10, 5, -20), 1e-6)
		end)

		t.it("camera: the end pose at (Side, Height, Back), looking along -F, Pitch degrees down", function()
			local spot = CFrame.lookAt(Vector3.new(4, 1, 2), Vector3.new(4, 1, 12))
			local pose = Top3Spots.camera(spot)
			t.expect(pose.Position).toBeCloseTo(Vector3.new(4 + CAMERA.Side, 1 + CAMERA.Height, 2 + CAMERA.Back), 1e-4)
			local pitch = math.rad(CAMERA.Pitch)
			t.expect(pose.LookVector).toBeCloseTo(Vector3.new(0, -math.sin(pitch), -math.cos(pitch)), 1e-4)
			t.expect(pose.UpVector.Y).toBeGreaterThan(0.9) -- no roll
			-- a custom table, and a partial one (the rest from MatchEndConfig.Top3.Camera)
			local custom = Top3Spots.camera(spot, { Side = 1, Height = 2, Back = 3, Pitch = 0 })
			t.expect(custom.Position).toBeCloseTo(Vector3.new(5, 3, 5), 1e-4)
			t.expect(custom.LookVector).toBeCloseTo(-Vector3.zAxis, 1e-4)
			local partial = Top3Spots.camera(spot, { Back = 10 })
			t.expect(partial.Position).toBeCloseTo(Vector3.new(4 + CAMERA.Side, 1 + CAMERA.Height, 12), 1e-4)
			-- facing +X: the camera is Back along +X, Side along right (-Z)
			local east = Top3Spots.camera(CFrame.lookAt(Vector3.zero, Vector3.xAxis))
			t.expect(east.Position).toBeCloseTo(Vector3.new(CAMERA.Back, CAMERA.Height, -CAMERA.Side), 1e-4)
		end)

		t.it("stand: the Formation for 3, 2 and 1 players; SecondSide Left mirrors X; more stand as 3", function()
			local spot = CFrame.lookAt(Vector3.new(0, 2, 0), Vector3.new(0, 2, 1))
			for count = 1, 3 do
				local formation = TOP3.Formation[count]
				for _, side in { "Right", "Left" } do
					local mirror = if side == "Left" then -1 else 1
					local points = Top3Spots.stand(spot, count, side)
					t.expect(#points).toBe(count)
					for rank, offset in formation do
						t.expect(points[rank]).toBeCloseTo(Vector3.new(offset.X * mirror, 2, offset.Y), 1e-4)
					end
				end
			end
			-- the 2nd on screen right as drawn, the 3rd left; "Left" swaps the sides
			local right = Top3Spots.stand(spot, 3, "Right")
			t.expect(right[2].X).toBeGreaterThan(0)
			t.expect(right[3].X).toBeLessThan(0)
			local left = Top3Spots.stand(spot, 3, "Left")
			t.expect(left[2].X).toBeLessThan(0)
			t.expect(left[3].X).toBeGreaterThan(0)
			t.expect(#Top3Spots.stand(spot, 0)).toBe(0)
			t.expect(#Top3Spots.stand(spot, 5)).toBe(3)
			-- the default side is MatchEndConfig.Top3.SecondSide
			local default = Top3Spots.stand(spot, 3)
			t.expect(default[2]).toBeCloseTo(if TOP3.SecondSide == "Left" then left[2] else right[2], 1e-6)
		end)

		t.it("stand follows the spot's facing (behind = -F, screen right = right)", function()
			local spot = CFrame.lookAt(Vector3.zero, -Vector3.xAxis) -- F = -X, right = +Z
			local second = TOP3.Formation[3][2]
			t.expect(Top3Spots.stand(spot, 3, "Right")[2]).toBeCloseTo(Vector3.new(-second.Y, 0, second.X), 1e-4)
		end)
	end)

	t.describe("list and find", function()
		local model: Model
		t.beforeEach(function()
			model = Instance.new("Model")
			local folder = folders(model)
			spotPart(folder, "Bravo", Vector3.new(0, 0, 10), Vector3.zAxis)
			spotPart(folder, "Alpha", Vector3.new(0, 0, -10), Vector3.new(1, 0.5, 0)) -- tilted
			spotPart(folder, "Off", Vector3.zero, Vector3.zAxis):SetAttribute("Enabled", false)
			spotPart(folder, "Zero", Vector3.zero, Vector3.zAxis):SetAttribute("Weight", 0)
			local heavy = spotPart(folder, "Heavy", Vector3.new(5, 1, 5), -Vector3.zAxis)
			heavy:SetAttribute("Weight", 2.5)
			heavy:SetAttribute("Fov", 60)
			spotPart(folder, "WideFov", Vector3.zero, Vector3.zAxis):SetAttribute("Fov", 500)
			local note = Instance.new("Folder")
			note.Name = "Notes"
			note.Parent = folder
		end)
		t.afterEach(function()
			model:Destroy()
		end)

		t.it("lists the enabled BaseParts by name, with their weight and field of view", function()
			local spots = Top3Spots.list(model)
			t.expect(names(spots)).toEqual({ "Alpha", "Bravo", "Heavy", "WideFov" })
			t.expect(spots[1].Weight).toBe(1)
			t.expect(spots[1].Fov).toBeNil()
			t.expect(spots[3].Weight).toBe(2.5)
			t.expect(spots[3].Fov).toBe(60)
			t.expect(spots[4].Fov).toBeNil() -- out of 1..120
			-- the spot frame: upright at the part, facing its flattened front
			t.expect(spots[1].CFrame.Position).toBeCloseTo(Vector3.new(0, 0, -10), 1e-5)
			t.expect(spots[1].CFrame.LookVector).toBeCloseTo(Vector3.xAxis, 1e-5)
			t.expect(spots[1].CFrame.UpVector).toBeCloseTo(UP, 1e-5)
		end)

		t.it("finds enabled spots only, and nothing without a map or folder", function()
			local heavy = Top3Spots.find(model, "Heavy")
			t.expect(heavy).never.toBeNil()
			t.expect((heavy :: Top3Spots.Spot).CFrame.Position).toBeCloseTo(Vector3.new(5, 1, 5), 1e-5)
			t.expect(Top3Spots.find(model, "Off")).toBeNil()
			t.expect(Top3Spots.find(model, "Zero")).toBeNil()
			t.expect(Top3Spots.find(model, "Missing")).toBeNil()
			t.expect(Top3Spots.find(nil, "Alpha")).toBeNil()
			t.expect(Top3Spots.find(model, nil)).toBeNil()
			t.expect(#Top3Spots.list(nil)).toBe(0)
			t.expect(#Top3Spots.list(Instance.new("Model"))).toBe(0)
			t.expect(Top3Spots.FOLDER).toBe("Showcase")
			t.expect(Top3Spots.SUB).toBe("Top3")
		end)

		t.it("counts a repeated name once (the lowest position) and check flags it", function()
			local folder = (model:FindFirstChild(Top3Spots.FOLDER) :: Instance):FindFirstChild(Top3Spots.SUB) :: Instance
			spotPart(folder, "Bravo", Vector3.new(-5, 0, 10), Vector3.zAxis)
			t.expect(names(Top3Spots.list(model))).toEqual({ "Alpha", "Bravo", "Heavy", "WideFov" })
			local bravo = Top3Spots.find(model, "Bravo") :: Top3Spots.Spot
			t.expect(bravo.CFrame.Position).toBeCloseTo(Vector3.new(-5, 0, 10), 1e-5)
			t.expect(hasIssue(Top3Spots.check(model, "Bravo", 3), "names must be unique")).toBe(true)
			t.expect(hasIssue(Top3Spots.check(model, "Alpha", 3), "names must be unique")).toBe(false)
		end)
	end)

	t.describe("check (a fixture map in a WorldModel)", function()
		local world: WorldModel
		local map: Model
		local spots: Instance
		t.beforeEach(function()
			local model = Instance.new("Model")
			model.Name = "Top3Fixture"
			local geometry = Instance.new("Folder")
			geometry.Name = "Geometry"
			geometry.Parent = model
			block(geometry, "Floor", Vector3.new(120, 2, 120), Vector3.new(0, -1, 0))
			local volumes = Instance.new("Folder")
			volumes.Name = "Volumes"
			volumes.Parent = model
			local bounds = block(volumes, "MapBounds", Vector3.new(120, 60, 120), Vector3.new(0, 28, 0))
			bounds.CanCollide = false
			bounds.CanQuery = false
			bounds.Transparency = 1
			bounds:AddTag(Keys.Tags.MapBounds)
			local folder = folders(model)
			spotPart(folder, "Open", Vector3.new(0, 0, -20), Vector3.zAxis)
			spotPart(folder, "Edge", Vector3.new(52, 0, -20), Vector3.zAxis)
			spotPart(folder, "Far", Vector3.new(0, 0, 50), Vector3.zAxis)
			spotPart(folder, "Off", Vector3.new(0, 0, -20), Vector3.zAxis):SetAttribute("Enabled", false)
			local solid = spotPart(folder, "Solid", Vector3.new(-40, 0, 20), Vector3.zAxis)
			solid.CanCollide = true
			solid.CanQuery = true
			world = Instance.new("WorldModel")
			world.Name = "Top3SpotsSpecWorld"
			world.Archivable = false
			model.Parent = world
			world.Parent = ServerStorage
			map = model
			spots = folder
		end)
		t.afterEach(function()
			world:Destroy()
		end)

		t.it("passes an open floor: feet on the floor, the end camera, no notes", function()
			local result = Top3Spots.check(map, "Open", 3)
			if not result.Ok then
				t.fail(table.concat(result.Issues, "\n"))
			end
			t.expect(#result.Notes).toBe(0)
			t.expect(#result.Stand).toBe(3)
			t.expect(result.Feet[1]).toBeCloseTo(Vector3.new(0, 0, -20), 1e-3)
			t.expect(result.Feet[2]).toBeCloseTo(result.Stand[2], 1e-3)
			local spot = Top3Spots.find(map, "Open") :: Top3Spots.Spot
			t.expect((result.Camera :: CFrame).Position).toBeCloseTo(Top3Spots.camera(spot.CFrame).Position, 1e-4)
			-- every way to name the spot gives the same answer
			t.expect(Top3Spots.check(map, spot, 3).Ok).toBe(true)
			t.expect(Top3Spots.check(map, spots:FindFirstChild("Open"), 3).Ok).toBe(true)
			t.expect(Top3Spots.check(map, spot.CFrame, 3).Ok).toBe(true)
			-- a RaycastParams in place of the options table
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { map }
			t.expect(Top3Spots.check(map, "Open", 3, params).Ok).toBe(true)
			-- by name it finds a disabled spot too (a dev check)
			t.expect(Top3Spots.check(map, "Off", 3).Ok).toBe(true)
		end)

		t.it("fails a wall between the camera and the players", function()
			block(geometryOf(map), "Wall", Vector3.new(40, 20, 1), Vector3.new(0, 10, -12))
			local result = Top3Spots.check(map, "Open", 3)
			t.expect(result.Ok).toBe(false)
			t.expect(hasIssue(result, "Geometry.Wall")).toBe(true)
		end)

		t.it("fails visible decor in the view, not invisible markers", function()
			local decor = block(map, "Sign", Vector3.new(40, 20, 0.5), Vector3.new(0, 10, -12))
			decor.CanCollide = false
			decor.CanQuery = false
			t.expect(hasIssue(Top3Spots.check(map, "Open", 3), "Sign")).toBe(true)
			decor.Transparency = 1
			t.expect(Top3Spots.check(map, "Open", 3).Ok).toBe(true)
		end)

		t.it("fails a stand point with no floor near the spot's height", function()
			local result = Top3Spots.check(map, "Edge", 3) -- the 2nd stands past the floor's edge
			t.expect(hasIssue(result, "2nd: no floor")).toBe(true)
			block(geometryOf(map), "Step", Vector3.new(6, 2, 6), Vector3.new(-10, 1, -26.24))
			t.expect(hasIssue(Top3Spots.check(map, "Open", 3), "3rd: the floor under")).toBe(true)
		end)

		t.it("fails something over a stand point (the drop-in would fall through it)", function()
			block(geometryOf(map), "Roof", Vector3.new(4, 1, 4), Vector3.new(-10, 12, -26.24))
			local result = Top3Spots.check(map, "Open", 3)
			t.expect(hasIssue(result, "3rd: Geometry.Roof is over the stand point")).toBe(true)
			-- 2 players: nobody stands there
			t.expect(Top3Spots.check(map, "Open", 2).Ok).toBe(true)
		end)

		t.it("fails the end camera inside geometry", function()
			local spot = Top3Spots.find(map, "Open") :: Top3Spots.Spot
			block(geometryOf(map), "Crate", Vector3.new(6, 6, 6), Top3Spots.camera(spot.CFrame).Position)
			local result = Top3Spots.check(map, "Open", 1)
			t.expect(hasIssue(result, "the end camera")).toBe(true)
			t.expect(hasIssue(result, "Geometry.Crate")).toBe(true)
		end)

		t.it("fails a camera outside the MapBounds footprint", function()
			t.expect(hasIssue(Top3Spots.check(map, "Far", 3), "outside the MapBounds footprint")).toBe(true)
		end)

		t.it("fails a spot part that collides, is queried or touched", function()
			t.expect(hasIssue(Top3Spots.check(map, "Solid", 3), "must be Anchored")).toBe(true)
		end)

		t.it("notes a push-in that starts behind a wall, without failing", function()
			local spot = Top3Spots.find(map, "Open") :: Top3Spots.Spot
			local start = Top3Spots.toWorld(spot.CFrame, 0, CAMERA.Height, CAMERA.Back + CAMERA.StartBack * 0.6)
			block(geometryOf(map), "Fence", Vector3.new(60, 30, 1), start)
			local result = Top3Spots.check(map, "Open", 3)
			if not result.Ok then
				t.fail(table.concat(result.Issues, "\n"))
			end
			t.expect(#result.Notes).toBeGreaterThan(0)
		end)

		t.it("refuses a map no WorldRoot holds, and a missing spot", function()
			local loose = map:Clone()
			local result = Top3Spots.check(loose, "Open", 3)
			loose:Destroy()
			t.expect(result.Ok).toBe(false)
			t.expect(hasIssue(result, "not in a WorldRoot")).toBe(true)
			t.expect(hasIssue(Top3Spots.check(map, "Missing", 3), "no spot")).toBe(true)
			t.expect(Top3Spots.check(nil, "Open", 3).Ok).toBe(false)
		end)
	end)

	t.describe("the validator and the Showcase folder", function()
		t.it("knows Showcase: its spots are markers (no warnings); a colliding one warns", function()
			local model = MapFixtures.valid()
			local folder = folders(model)
			spotPart(folder, "Centre", Vector3.new(0, 0, -30), Vector3.zAxis)
			local report = MapValidator.Validate(model)
			if #report.Errors + #report.Warnings > 0 then
				t.fail(MapValidator.Format(report, 20))
			end
			local solid = spotPart(folder, "Solid", Vector3.new(0, 0, 30), -Vector3.zAxis)
			solid.CanCollide = true
			solid.CanQuery = true
			report = MapValidator.Validate(model, { CheckReachability = false, CountCells = false })
			model:Destroy()
			t.expect(MapValidator.HasIssue(report, "Structure.ShowcaseMarker", "Warning")).toBe(true)
			t.expect(MapValidator.HasIssue(report, "Structure.MisplacedPart")).toBe(false)
			t.expect(MapValidator.HasIssue(report, "Structure.UnknownChild")).toBe(false)
		end)
	end)

	t.describe("planned maps (ServerStorage.Maps)", function()
		local mapsFolder = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
		local ids: { string } = {}
		for id in EXPECTED do
			table.insert(ids, id)
		end
		table.sort(ids)
		for _, mapId in ids do
			local template = if mapsFolder ~= nil then mapsFolder:FindFirstChild(mapId) else nil
			if template == nil then
				t.skip(mapId .. " carries its spots (not in this place)", function() end)
				continue
			end
			t.it(mapId .. " carries its spots, in the format, the Structure rules quiet", function()
				t.expect(names(Top3Spots.list(template))).toEqual(EXPECTED[mapId])
				local plan = Top3SpotsBuilder.planFor(template)
				t.expect(plan).never.toBeNil()
				local folder = template:FindFirstChild(Top3Spots.FOLDER) :: Instance
				local seen: { [string]: boolean } = {}
				for _, item in (folder:FindFirstChild(Top3Spots.SUB) :: Instance):GetChildren() do
					t.expect(item:IsA("BasePart")).toBe(true)
					local part = item :: BasePart
					t.expect(seen[part.Name]).toBeNil()
					seen[part.Name] = true
					t.expect(part.Anchored).toBe(true)
					t.expect(part.CanCollide).toBe(false)
					t.expect(part.CanQuery).toBe(false)
					t.expect(part.CanTouch).toBe(false)
					t.expect(part.Transparency).toBe(1)
					t.expect(part.CFrame.UpVector).toBeCloseTo(UP, 1e-4)
					t.expect(type(part:GetAttribute("Weight"))).toBe("number")
					t.expect(part:GetAttribute("Weight") :: number).toBeGreaterThan(0)
					t.expect(part:GetAttribute("Enabled")).toBe(true)
				end
				local ctx = Context.new(template, { CheckReachability = false, CountCells = false })
				StructureRules.run(ctx)
				for _, issue in ctx.Issues do
					local path = issue.Path or ""
					if string.sub(path, 1, #Top3Spots.FOLDER) == Top3Spots.FOLDER then
						t.fail(string.format("%s %s [%s]: %s", issue.Severity, issue.Rule, path, issue.Message))
					end
				end
			end)
			t.it(mapId .. ": every spot passes check for 3, 2 and 1 players, either SecondSide", function()
				local world, copy = inWorld(template, "Top3SpotsSpecMap")
				local failures: { string } = {}
				local ok, err = pcall(function()
					for _, spot in Top3Spots.list(copy) do
						for _, side in { "Right", "Left" } do
							for count = 3, 1, -1 do
								local result = Top3Spots.check(copy, spot, count, { SecondSide = side })
								if not result.Ok then
									table.insert(failures, string.format("%s [%d %s]: %s", spot.Name, count, side, table.concat(result.Issues, " | ")))
								end
							end
						end
					end
				end)
				world:Destroy()
				if not ok then
					error(err, 0)
				end
				if #failures > 0 then
					t.fail(table.concat(failures, "\n"))
				end
			end)
		end
	end)
end
