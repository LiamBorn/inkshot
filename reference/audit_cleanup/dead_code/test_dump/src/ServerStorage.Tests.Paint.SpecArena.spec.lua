--!strict
--[[
	TurfGrid on the shared SpecArena fixture (ServerStorage.Maps.SpecArena, read-only).

	Hand-computed numbers (DevTools/MapBuilders/SpecArena.luau):
	  surfaces: Floor 1 + CenterTower 5 + EndWalls 2 + SideWalls 4 + CenterRamps 2 + 5 blocks x 2 x 5
	            faces (CoverBlock, LongCover, ClimbWall, LowWall, BasePlatform) + BaseRamps 2 = 66
	  floor cells 128 x 192 = 24576; dead floor cells under solids:
	            tower 576 + center ramps 2 x 384 + cover blocks 2 x 64 + long covers 2 x 64
	            + climb walls 2 x 128 + low walls 2 x 64 + base platforms 2 x 384 + base ramps 2 x 128
	            + spawn pads 2 x 256 = 3520  -> 21056 live floor cells
	  scoreable tops: tower 576 + 2 x (64 + 64 + 128 + 64 + 384) = 1984
	  slopes: center ramps 2 x (12 x 36) + base ramps 2 x (8 x 18) = 1152
	  TotalScoreableCells = 21056 + 1984 + 1152 = 24192
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

type SplatSpec = PaintTypes.SplatSpec

local sequence = 0
local function apply(grid: TurfGrid.TurfGrid, spec: SplatSpec, owner: number, seed: number): PaintTypes.SplatResult
	sequence += 1
	return grid:ApplyRecord(PaintCodec.QuantizeSpec(spec, owner, seed, sequence, 1700000000))
end

local function arena(): Instance
	local maps = ServerStorage:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild("SpecArena")
	if map == nil then
		error("ServerStorage.Maps.SpecArena is missing (run DevTools.MapBuilders.SpecArena.Build())", 0)
	end
	return map
end

return function(t: TestKit.Context)
	t.it("registers the hand-computed surfaces, dead cells and scoreable total", function()
		local grid = TurfGrid.new()
		t.expect(grid:RegisterMap(arena())).toBe(66)
		t.expect(grid:GetTotalScoreableCells()).toBe(24192)
		local floorId = PaintFixtures.surfaceId(grid, "Floor", "Top")
		local cells, dead = grid:GetSurfaceCellCounts(floorId)
		t.expect(cells).toBe(24576)
		t.expect(dead).toBe(3520)
		t.expect(#grid:GetWarnings()).toBe(0)
		local kinds = {}
		for _, surface in grid:GetSurfaces() do
			kinds[surface.Kind] = (kinds[surface.Kind] or 0) + 1
		end
		t.expect(kinds).toEqual({ Floor = 12, Slope = 4, Wall = 50 })
	end)

	t.it("lets two owners overwrite each other on the floor, a wall and a slope", function()
		local grid = TurfGrid.new()
		grid:RegisterMap(arena())
		local cases = {
			{ Label = "floor", Point = Vector3.new(4, 0, -60), Normal = Vector3.yAxis, Kind = "Floor" },
			{ Label = "climb wall", Point = Vector3.new(-36, 8, -68), Normal = Vector3.zAxis, Kind = "Wall" },
			{ Label = "center ramp", Point = Vector3.new(0, 8, -28), Normal = Vector3.new(0, 2, -1).Unit, Kind = "Slope" },
		}
		for index, case in cases do
			local tangent = case.Normal:Cross(Vector3.xAxis)
			if tangent.Magnitude < 0.1 then
				tangent = case.Normal:Cross(Vector3.zAxis)
			end
			tangent = tangent.Unit
			local first = case.Point + case.Normal * 0.1
			local second = first + tangent * 1.5
			local a = apply(grid, { Position = first, Radius = 2.5, Normal = case.Normal }, 1, 100 + index)
			local b = apply(grid, { Position = second, Radius = 2.5, Normal = case.Normal }, 2, 200 + index)
			t.expect(a.CellsClaimed).toBeGreaterThan(5)
			t.expect((b.CellsTakenFrom[1] or 0) > 0).toBe(true)
			local atSecond = grid:GetOwnerAt(second, case.Normal)
			t.expect(atSecond.OwnerId).toBe(2)
			t.expect(atSecond.Kind).toBe(case.Kind)
			-- owner 1 takes the overlap back
			local c = apply(grid, { Position = first, Radius = 2.5, Normal = case.Normal }, 1, 100 + index)
			t.expect(c.CellsClaimed).toBe(b.CellsTakenFrom[1])
			t.expect(grid:GetOwnerAt(first, case.Normal).OwnerId).toBe(1)
			if case.Kind == "Wall" then
				t.expect(a.ScoreableCellsClaimed).toBe(0)
				t.expect(atSecond.WallSwimmable).toBe(true)
			else
				t.expect(a.ScoreableCellsClaimed).toBeGreaterThan(0)
			end
		end
		local coverage = grid:GetCoverage()
		t.expect(coverage.TotalScoreableCells).toBe(24192)
		t.expect((coverage.ByOwner[0] or 0) + (coverage.ByOwner[1] or 0) + (coverage.ByOwner[2] or 0)).toBe(24192)
	end)

	t.it("agrees with raycasts on a Workspace copy (floor, wall and wedge slope)", function()
		local folder = Instance.new("Folder")
		folder.Name = "PaintTestTemp"
		local copy = arena():Clone()
		copy.Parent = folder
		folder.Parent = Workspace
		local ok, err = pcall(function()
			local grid = TurfGrid.new()
			grid:RegisterMap(copy)
			local template = TurfGrid.new()
			template:RegisterMap(arena())
			t.expect(grid:GetLayoutHash()).toBe(template:GetLayoutHash())
			t.expect(grid:GetGeometryHash()).toBe(template:GetGeometryHash())

			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { copy }
			local probes = {
				{ Origin = Vector3.new(5, 30, -60), Direction = Vector3.new(0, -60, 0), Part = "Floor", Face = "Top" },
				{ Origin = Vector3.new(-36, 6, -50), Direction = Vector3.new(0, 0, -40), Part = "ClimbWall_South", Face = "Back" },
				{ Origin = Vector3.new(2, 40, -30), Direction = Vector3.new(0, -60, 0), Part = "CenterRamp_South", Face = "Top" },
				{ Origin = Vector3.new(-2, 40, 30), Direction = Vector3.new(0, -60, 0), Part = "CenterRamp_North", Face = "Top" },
				{ Origin = Vector3.new(40, 30, -58), Direction = Vector3.new(0, -60, 0), Part = "BaseRamp_South", Face = "Top" },
			}
			for index, probe in probes do
				local hit = Workspace:Raycast(probe.Origin, probe.Direction, params)
				assert(hit ~= nil, "probe " .. index .. " missed")
				local expectedId = PaintFixtures.surfaceId(grid, probe.Part, probe.Face)
				t.expect(hit.Instance.Name).toBe(probe.Part)
				-- paint where the ray hit, then read it back with the exact raycast query
				apply(grid, { Position = hit.Position + hit.Normal * 0.05, Radius = 1.2, Normal = hit.Normal }, 3 + index, index)
				local sample = grid:GetOwnerOnSurface(hit.Instance :: BasePart, hit.Position, hit.Normal)
				t.expect(sample.SurfaceId).toBe(expectedId)
				t.expect(sample.OwnerId).toBe(3 + index)
				local surface = grid:GetSurface(expectedId) :: any
				t.expect(surface.Normal).toBeCloseTo(hit.Normal, 1e-4)
				local nearby = grid:GetOwnerAt(hit.Position + hit.Normal * 0.3)
				t.expect(nearby.SurfaceId).toBe(expectedId)
			end
		end)
		folder:Destroy()
		if not ok then
			error(err, 0)
		end
	end)
end
