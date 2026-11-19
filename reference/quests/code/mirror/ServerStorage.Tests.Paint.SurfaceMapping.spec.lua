--!strict
-- Surface registration: frames, kinds, attributes, dead/void cells, ordering, cell mapping.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

local part = PaintFixtures.part

local function names(grid: TurfGrid.TurfGrid): { string }
	local out = {}
	for _, surface in grid:GetSurfaces() do
		table.insert(out, surface.Part.Name .. "." .. surface.Face.Name)
	end
	return out
end

return function(t: TestKit.Context)
	local model: Model
	local grid: TurfGrid.TurfGrid

	t.beforeEach(function()
		model = PaintFixtures.coverageMap()
		grid = TurfGrid.new()
		grid:RegisterMap(model)
	end)
	t.afterEach(function()
		model:Destroy()
	end)

	t.describe("coverage fixture frames", function()
		t.it("registers floor, wall and slope with hand-computed frames", function()
			t.expect(names(grid)).toEqual({ "Floor.Top", "Ramp.Top", "Wall.Front" })
			t.expect(grid:GetTotalScoreableCells()).toBe(116)

			local floor = grid:GetSurface(PaintFixtures.surfaceId(grid, "Floor", "Top")) :: any
			t.expect(floor.Kind).toBe("Floor")
			t.expect(floor.Scoreable).toBe(true)
			t.expect(floor.WallSwimmable).toBe(false)
			t.expect(floor.CellsU).toBe(10)
			t.expect(floor.CellsV).toBe(10)
			t.expect(floor.Normal).toBeCloseTo(Vector3.new(0, 1, 0), 1e-6)
			t.expect(floor.Frame.RightVector).toBeCloseTo(Vector3.new(1, 0, 0), 1e-6)
			t.expect(floor.Frame.UpVector).toBeCloseTo(Vector3.new(0, 0, -1), 1e-6)
			t.expect(-floor.Frame.LookVector).toBeCloseTo(floor.Normal, 1e-6)
			t.expect(floor.Frame.Position).toBeCloseTo(Vector3.new(-5, 0, 5), 1e-6)

			local wall = grid:GetSurface(PaintFixtures.surfaceId(grid, "Wall", "Front")) :: any
			t.expect(wall.Kind).toBe("Wall")
			t.expect(wall.Scoreable).toBe(false)
			t.expect(wall.WallSwimmable).toBe(true)
			t.expect(wall.CellsU).toBe(10)
			t.expect(wall.CellsV).toBe(5)
			t.expect(wall.Normal).toBeCloseTo(Vector3.new(0, 0, -1), 1e-6)
			t.expect(wall.Frame.UpVector).toBeCloseTo(Vector3.new(0, 1, 0), 1e-6)
			t.expect(wall.Frame.RightVector).toBeCloseTo(Vector3.new(-1, 0, 0), 1e-6)
			t.expect(wall.Frame.Position).toBeCloseTo(Vector3.new(5, 0, 5), 1e-6)

			local ramp = grid:GetSurface(PaintFixtures.surfaceId(grid, "Ramp", "Top")) :: any
			t.expect(ramp.Kind).toBe("Slope")
			t.expect(ramp.Scoreable).toBe(true)
			t.expect(ramp.WallSwimmable).toBe(false)
			t.expect(ramp.CellsU).toBe(4)
			t.expect(ramp.CellsV).toBe(5)
			t.expect(ramp.SizeV).toBeCloseTo(5, 1e-9)
			t.expect(ramp.Normal).toBeCloseTo(Vector3.new(0, 0.8, -0.6), 1e-6)
			t.expect(ramp.Frame.RightVector).toBeCloseTo(Vector3.new(1, 0, 0), 1e-6)
			t.expect(ramp.Frame.UpVector).toBeCloseTo(Vector3.new(0, -0.6, -0.8), 1e-6)
			t.expect(ramp.Frame.Position).toBeCloseTo(Vector3.new(18, 3, 2), 1e-6)
		end)

		t.it("marks exactly the 4 floor cells under the crate as dead", function()
			local floorId = PaintFixtures.surfaceId(grid, "Floor", "Top")
			local cells, dead, void = grid:GetSurfaceCellCounts(floorId)
			t.expect(cells).toBe(100)
			t.expect(dead).toBe(4)
			t.expect(void).toBe(0)
			-- crate covers x in [-4,-2], z in [-4,-2]: i = floor(x + 5) in {1, 2}, j = floor(5 - z) in {7, 8}
			for _, cell in { { 1, 7 }, { 2, 7 }, { 1, 8 }, { 2, 8 } } do
				local _, isDead = grid:GetCellState(floorId, cell[1], cell[2])
				t.expect(isDead).toBe(true)
			end
			for _, cell in { { 0, 8 }, { 3, 8 }, { 1, 6 }, { 1, 9 } } do
				local _, isDead = grid:GetCellState(floorId, cell[1], cell[2])
				t.expect(isDead).toBe(false)
			end
		end)

		t.it("maps world points to cells and back", function()
			for _, surface in grid:GetSurfaces() do
				for j = 0, surface.CellsV - 1 do
					for i = 0, surface.CellsU - 1 do
						local center = grid:GetCellCenter(surface.Id, i, j)
						local ci, cj = grid:WorldToCell(surface.Id, center)
						t.expect(ci).toBe(i)
						t.expect(cj).toBe(j)
					end
				end
			end
			local floorId = PaintFixtures.surfaceId(grid, "Floor", "Top")
			t.expect(grid:GetCellCenter(floorId, 0, 0)).toBeCloseTo(Vector3.new(-4.5, 0, 4.5), 1e-9)
			t.expect(grid:GetCellCenter(floorId, 9, 9, 0.5)).toBeCloseTo(Vector3.new(4.5, 0.5, -4.5), 1e-9)
		end)
	end)

	t.describe("registration rules", function()
		t.it("registers Top and the four sides by default (Bottom is a ceiling)", function()
			local m = Instance.new("Model")
			part(m, { Name = "Box", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(0, 2, 0) })
			local g = TurfGrid.new()
			t.expect(g:RegisterMap(m)).toBe(5)
			t.expect(names(g)).toEqual({ "Box.Top", "Box.Front", "Box.Back", "Box.Left", "Box.Right" })
			m:Destroy()
		end)

		t.it("honours PaintFaces, NoPaint, Paintable and the Scoreable/WallSwimmable overrides", function()
			local m = Instance.new("Model")
			part(m, { Name = "A", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(0, 2, 0), PaintFaces = " top , LEFT,Sideways" })
			part(m, { Name = "B", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(10, 2, 0), NoPaint = true })
			part(m, {
				Name = "C",
				Size = Vector3.new(4, 4, 4),
				CFrame = CFrame.new(20, 2, 0),
				Attributes = { [Keys.PaintAttributes.Paintable] = false },
			})
			part(m, {
				Name = "D",
				Size = Vector3.new(4, 4, 4),
				CFrame = CFrame.new(30, 2, 0),
				PaintFaces = "Top,Right",
				Attributes = {
					[Keys.PaintAttributes.Scoreable] = false,
					[Keys.PaintAttributes.WallSwimmable] = true,
				},
			})
			local g = TurfGrid.new()
			g:RegisterMap(m)
			t.expect(names(g)).toEqual({ "A.Top", "A.Left", "D.Top", "D.Right" })
			local warned = false
			for _, warning in g:GetWarnings() do
				if string.find(warning, "Sideways", 1, true) then
					warned = true
				end
			end
			t.expect(warned).toBe(true)
			local dTop = g:GetSurface(3) :: any
			t.expect(dTop.Kind).toBe("Floor")
			t.expect(dTop.Scoreable).toBe(false)
			t.expect(dTop.WallSwimmable).toBe(true)
			local dRight = g:GetSurface(4) :: any
			t.expect(dRight.Kind).toBe("Wall")
			t.expect(dRight.Scoreable).toBe(false)
			t.expect(dRight.WallSwimmable).toBe(true)
			m:Destroy()
		end)

		t.it("skips unsupported shapes with a warning", function()
			local m = Instance.new("Model")
			part(m, { Name = "Ball", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(0, 2, 0), Shape = Enum.PartType.Ball })
			part(m, { Name = "Pipe", Size = Vector3.new(4, 2, 2), CFrame = CFrame.new(9, 1, 0), Shape = Enum.PartType.Cylinder })
			local g = TurfGrid.new()
			t.expect(g:RegisterMap(m)).toBe(0)
			t.expect(#g:GetWarnings()).toBe(2)
			m:Destroy()
		end)

		t.it("never registers ceilings: an upside-down block paints its Bottom as the floor", function()
			local m = Instance.new("Model")
			part(m, { Name = "Flipped", Size = Vector3.new(4, 2, 4), CFrame = CFrame.new(0, 1, 0) * CFrame.Angles(math.pi, 0, 0), PaintFaces = "Top,Bottom" })
			local g = TurfGrid.new()
			t.expect(g:RegisterMap(m)).toBe(1)
			local surface = g:GetSurface(1) :: any
			t.expect(surface.Face.Name).toBe("Bottom")
			t.expect(surface.Kind).toBe("Floor")
			t.expect(surface.Normal).toBeCloseTo(Vector3.new(0, 1, 0), 1e-6)
			m:Destroy()
		end)

		t.it("builds orthonormal frames for rotated blocks (N = U x V, walls V up, floors U toward +X)", function()
			local m = Instance.new("Model")
			part(m, { Name = "Yawed", Size = Vector3.new(6, 3, 5), CFrame = CFrame.new(0, 2, 0) * CFrame.Angles(0, math.rad(30), 0) })
			part(m, {
				Name = "Tilted",
				Size = Vector3.new(6, 3, 5),
				CFrame = CFrame.new(20, 3, 0) * CFrame.Angles(math.rad(20), math.rad(-65), math.rad(10)),
			})
			local g = TurfGrid.new()
			g:RegisterMap(m)
			t.expect(#g:GetSurfaces() >= 8).toBe(true)
			for _, surface in g:GetSurfaces() do
				local u, v, n = surface.Frame.RightVector, surface.Frame.UpVector, surface.Normal
				t.expect(u.Magnitude).toBeCloseTo(1, 1e-5)
				t.expect(v.Magnitude).toBeCloseTo(1, 1e-5)
				t.expect(math.abs(u:Dot(v))).toBeLessThan(1e-5)
				t.expect(u:Cross(v)).toBeCloseTo(n, 1e-5)
				if math.abs(n.Y) < 0.5 then
					t.expect(surface.Kind).toBe("Wall")
					t.expect(v.Y).toBeGreaterThanOrEqual(0)
				else
					t.expect(u.X).toBeGreaterThanOrEqual(0)
				end
			end
			m:Destroy()
		end)

		t.it("gives wedge side triangles void cells outside the hypotenuse", function()
			local m = Instance.new("Model")
			part(m, {
				Name = "Wedge",
				Class = "WedgePart",
				Size = Vector3.new(4, 3, 4),
				CFrame = CFrame.new(0, 1.5, 0),
				PaintFaces = "Top,Front,Back,Left,Right",
			})
			local g = TurfGrid.new()
			g:RegisterMap(m)
			-- no Front on a wedge
			t.expect(names(g)).toEqual({ "Wedge.Top", "Wedge.Back", "Wedge.Left", "Wedge.Right" })
			for _, faceName in { "Left", "Right" } do
				local id = PaintFixtures.surfaceId(g, "Wedge", faceName)
				local cells, dead, void = g:GetSurfaceCellCounts(id)
				t.expect(cells).toBe(12)
				t.expect(dead).toBe(0)
				t.expect(void).toBe(6) -- rows of 1, 2 and 3 void cells (hand-computed)
			end
			local _, _, backVoid = g:GetSurfaceCellCounts(PaintFixtures.surfaceId(g, "Wedge", "Back"))
			t.expect(backVoid).toBe(0)
			m:Destroy()
		end)

		t.it("drops faces that are completely buried and ignores non-colliding parts for dead cells", function()
			local m = Instance.new("Model")
			part(m, { Name = "A", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(0, 2, 0) })
			part(m, { Name = "B", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(4, 2, 0) })
			part(m, { Name = "Floor", Size = Vector3.new(20, 1, 20), CFrame = CFrame.new(0, -0.5, 30), PaintFaces = "Top" })
			part(m, { Name = "Ghost", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(0, 2, 30), Tagged = false, CanCollide = false })
			local g = TurfGrid.new()
			g:RegisterMap(m)
			local list = names(g)
			t.expect(table.find(list, "A.Right")).toBeNil()
			t.expect(table.find(list, "B.Left")).toBeNil()
			t.expect(#list).toBe(9)
			local _, dead = g:GetSurfaceCellCounts(PaintFixtures.surfaceId(g, "Floor", "Top"))
			t.expect(dead).toBe(0)
			m:Destroy()
		end)

		t.it("sizes cells to tile each face exactly", function()
			local m = Instance.new("Model")
			part(m, { Name = "Plank", Size = Vector3.new(10.4, 1, 0.3), CFrame = CFrame.new(0, 0.5, 0), PaintFaces = "Top" })
			local g = TurfGrid.new()
			g:RegisterMap(m)
			local surface = g:GetSurface(1) :: any
			t.expect(surface.CellsU).toBe(10)
			t.expect(surface.CellsV).toBe(1)
			t.expect(surface.SizeU / surface.CellsU).toBeCloseTo(1.04, 1e-6) -- Part.Size is float32
			m:Destroy()
		end)
	end)

	t.describe("determinism", function()
		t.it("builds the same surfaces and layout regardless of instance order", function()
			local function build(order: { number }): TurfGrid.TurfGrid
				local m = Instance.new("Model")
				local folders = {}
				for _, name in { "North", "South" } do
					local folder = Instance.new("Folder")
					folder.Name = name
					folders[name] = folder
				end
				local specs = {
					{ Folder = "North", Name = "Block", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(0, 2, 10) },
					{ Folder = "South", Name = "Block", Size = Vector3.new(4, 4, 4), CFrame = CFrame.new(0, 2, -10) },
					{ Folder = "South", Name = "Block", Size = Vector3.new(2, 6, 2), CFrame = CFrame.new(8, 3, -10) },
					{ Folder = "North", Name = "Ramp", Size = Vector3.new(4, 2, 6), CFrame = CFrame.new(8, 1, 10), Class = "WedgePart" },
				}
				for _, index in order do
					local spec = specs[index]
					part(folders[spec.Folder], {
						Name = spec.Name,
						Class = spec.Class :: any,
						Size = spec.Size,
						CFrame = spec.CFrame,
					})
				end
				folders.South.Parent = m
				folders.North.Parent = m
				local g = TurfGrid.new()
				g:RegisterMap(m)
				m:Destroy()
				return g
			end
			local a = build({ 1, 2, 3, 4 })
			local b = build({ 4, 3, 2, 1 })
			local c = build({ 2, 4, 1, 3 })
			t.expect(a:GetSurfaceCount()).toBe(b:GetSurfaceCount())
			t.expect(a:GetLayoutHash()).toBe(b:GetLayoutHash())
			t.expect(a:GetLayoutHash()).toBe(c:GetLayoutHash())
			t.expect(a:GetGeometryHash()).toBe(b:GetGeometryHash())
			t.expect(a:GetGeometryHash()).toBe(c:GetGeometryHash())
			for id = 1, a:GetSurfaceCount() do
				local sa, sb = a:GetSurface(id) :: any, b:GetSurface(id) :: any
				t.expect(sa.Face).toBe(sb.Face)
				t.expect(sa.Frame.Position).toBeCloseTo(sb.Frame.Position, 0)
			end
		end)
	end)

	t.describe("engine agreement", function()
		t.it("wedge slope geometry matches Roblox raycasts (height, normal, surface lookup)", function()
			local folder = Instance.new("Folder")
			folder.Name = "PaintTestTemp"
			local wedge = part(folder, {
				Name = "Ramp",
				Class = "WedgePart",
				Size = Vector3.new(4, 3, 4),
				CFrame = CFrame.new(500, 1.5, 500) * CFrame.Angles(0, math.rad(37), 0),
				PaintFaces = "Top",
			})
			folder.Parent = Workspace
			local ok, err = pcall(function()
				local g = TurfGrid.new()
				g:RegisterMap(folder)
				local slope = g:GetSurface(1) :: any
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { folder }
				for _, localZ in { -1.2, -0.3, 0.6, 1.4 } do
					local origin = wedge.CFrame:PointToWorldSpace(Vector3.new(0.7, 10, localZ))
					local hit = Workspace:Raycast(origin, Vector3.new(0, -20, 0), params)
					assert(hit ~= nil, "raycast missed the wedge")
					-- height of the slope above the wedge bottom: 3 * (z + 2) / 4
					t.expect(hit.Position.Y).toBeCloseTo(3 * (localZ + 2) / 4, 1e-3)
					t.expect(hit.Normal).toBeCloseTo(slope.Normal, 1e-4)
					local sample = g:GetOwnerOnSurface(wedge, hit.Position, hit.Normal)
					t.expect(sample.SurfaceId).toBe(1)
					t.expect(sample.Kind).toBe("Slope")
					local rel = hit.Position - slope.Frame.Position
					t.expect(math.abs(rel:Dot(slope.Normal))).toBeLessThan(1e-3)
				end
			end)
			folder:Destroy()
			if not ok then
				error(err, 0)
			end
		end)
	end)
end
