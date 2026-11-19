--!strict
-- TurfGrid: claims, overwrite, coverage (hand-computed fixture), queries, hashes, determinism and
-- equality with the brute-force reference rasteriser.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PaintCodec = require(ReplicatedStorage.Shared.Paint.PaintCodec)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local PaintFixtures = require(script.Parent.PaintFixtures)

type SplatSpec = PaintTypes.SplatSpec
type SplatRecord = PaintTypes.SplatRecord

local sequence = 0
local function record(spec: SplatSpec, owner: number, seed: number?): SplatRecord
	sequence += 1
	return PaintCodec.QuantizeSpec(spec, owner, seed or 777, sequence, 1700000000)
end

local function testArena(): Instance?
	local maps = ServerStorage:FindFirstChild("Maps")
	return maps and maps:FindFirstChild("TestArena")
end

return function(t: TestKit.Context)
	local model: Model
	local grid: TurfGrid.TurfGrid
	local floorId, wallId, rampId

	t.beforeEach(function()
		model = PaintFixtures.coverageMap()
		grid = TurfGrid.new()
		grid:RegisterMap(model)
		floorId = PaintFixtures.surfaceId(grid, "Floor", "Top")
		wallId = PaintFixtures.surfaceId(grid, "Wall", "Front")
		rampId = PaintFixtures.surfaceId(grid, "Ramp", "Top")
	end)
	t.afterEach(function()
		model:Destroy()
	end)

	t.describe("coverage fixture (hand-computed)", function()
		t.it("walks the exact coverage numbers through overwrites", function()
			local coverage = grid:GetCoverage()
			t.expect(coverage.TotalScoreableCells).toBe(116)
			t.expect(coverage.ByOwner).toEqual({ [0] = 116 })

			-- (b) owner 1 floods the floor; the sphere also reaches the whole wall (dn = 5 < R), not the ramp
			local flood = grid:ApplyRecord(record({ Position = Vector3.new(0, 0.2, 0), Radius = 12 }, 1))
			t.expect(flood.Record).never.toBeNil()
			t.expect(flood.CellsClaimed).toBe(150) -- 100 floor (dead included) + 50 wall
			t.expect(flood.CellsChanged).toBe(150)
			t.expect(flood.ScoreableCellsClaimed).toBe(96) -- live floor cells only
			t.expect(flood.CellsTakenFrom).toEqual({ [0] = 150 })
			t.expect(grid:GetCoverage().ByOwner).toEqual({ [0] = 20, [1] = 96 })

			-- (c) owner 2 paints the whole ramp slope (20 cells) and nothing else
			local slopeCenter = Vector3.new(20, 1.5, 0) + Vector3.new(0, 0.8, -0.6) * 0.2
			local ramp = grid:ApplyRecord(record({ Position = slopeCenter, Radius = 8 }, 2))
			t.expect(ramp.CellsClaimed).toBe(20)
			t.expect(ramp.ScoreableCellsClaimed).toBe(20)
			t.expect(grid:GetCoverage().ByOwner).toEqual({ [0] = 0, [1] = 96, [2] = 20 })

			-- (d) owner 2 rolls an exact band on the floor: |x| < 2 (4 columns) x |z| < 3 (6 rows) = 24 cells
			local band = grid:ApplyRecord(record({
				Position = Vector3.new(0, 0, 0),
				Radius = 4,
				Shape = "Stripe",
				Direction = Vector3.new(1, 0, 0),
			}, 2))
			t.expect(band.CellsClaimed).toBe(24)
			t.expect(band.ScoreableCellsClaimed).toBe(24)
			t.expect(band.CellsTakenFrom).toEqual({ [1] = 24 })
			for i = 0, 9 do
				for j = 0, 9 do
					local x, z = -4.5 + i, 4.5 - j
					local inBand = math.abs(x) < 2 and math.abs(z) < 3
					t.expect(grid:GetCellOwner(floorId, i, j)).toBe(if inBand then 2 else 1)
				end
			end
			local coverage2 = grid:GetCoverage()
			t.expect(coverage2.ByOwner).toEqual({ [0] = 0, [1] = 72, [2] = 44 })
			t.expect(coverage2.TotalScoreableCells).toBe(116)

			-- (e) re-inking your own cell claims nothing but still counts as a touched record
			local again = grid:ApplyRecord(record({ Position = Vector3.new(-4.5, 0.1, 4.5), Radius = 0.6 }, 1))
			t.expect(again.Record).never.toBeNil()
			t.expect(again.CellsClaimed).toBe(0)
			t.expect(again.CellsChanged).toBe(0)
		end)

		t.it("stores ownership on walls without changing coverage", function()
			local before = grid:GetCoverage()
			local result = grid:ApplyRecord(record({
				Position = Vector3.new(0, 2.5, 4.8),
				Radius = 1.5,
				Normal = Vector3.new(0, 0, -1),
			}, 2))
			t.expect(result.CellsClaimed).toBeGreaterThan(0)
			t.expect(result.ScoreableCellsClaimed).toBe(0)
			t.expect(grid:GetCoverage()).toEqual(before)
			-- the wall cell under the centre (u = 5, v = 2.5 -> cell (4 or 5, 2)) is owner 2
			t.expect(grid:GetCellOwner(wallId, 4, 2)).toBe(2)
			local sample = grid:GetOwnerOnSurface(model:FindFirstChild("Wall") :: BasePart, Vector3.new(0.5, 2.5, 5), Vector3.new(0, 0, -1))
			t.expect(sample.OwnerId).toBe(2)
			t.expect(sample.SurfaceId).toBe(wallId)
			t.expect(sample.Kind).toBe("Wall")
			t.expect(sample.WallSwimmable).toBe(true)
		end)

		t.it("paints dead cells but never counts them", function()
			local result = grid:ApplyRecord(record({ Position = Vector3.new(-3, 0.1, -3), Radius = 1.2 }, 3))
			local _, isDead = grid:GetCellState(floorId, 1, 8)
			t.expect(isDead).toBe(true)
			t.expect(grid:GetCellOwner(floorId, 1, 8)).toBe(3)
			t.expect(result.CellsClaimed).toBeGreaterThan(result.ScoreableCellsClaimed)
			t.expect(grid:GetOwnerCells(3)).toBe(result.ScoreableCellsClaimed)
		end)
	end)

	t.describe("overwrite", function()
		t.it("newest wins between two owners and reports what was taken", function()
			local a = grid:ApplyRecord(record({ Position = Vector3.new(-1, 0.1, 0), Radius = 3 }, 1, 11))
			local b = grid:ApplyRecord(record({ Position = Vector3.new(1, 0.1, 0), Radius = 3 }, 2, 12))
			t.expect(a.CellsClaimed).toBeGreaterThan(10)
			local taken = b.CellsTakenFrom[1] or 0
			t.expect(taken).toBeGreaterThan(0)
			t.expect(taken + (b.CellsTakenFrom[0] or 0)).toBe(b.CellsClaimed)
			-- repainting A's splat takes the overlap back
			local c = grid:ApplyRecord(record({ Position = Vector3.new(-1, 0.1, 0), Radius = 3 }, 1, 11))
			t.expect(c.CellsClaimed).toBe(taken)
			t.expect(c.CellsTakenFrom).toEqual({ [2] = taken })
			t.expect(PaintFixtures.countOwned(grid, 1)).toBe(a.CellsClaimed)
		end)

		t.it("supports free-for-all owners 1..255", function()
			local m = Instance.new("Model")
			PaintFixtures.part(m, { Name = "Big", Size = Vector3.new(20, 1, 20), CFrame = CFrame.new(0, -0.5, 0), PaintFaces = "Top" })
			local g = TurfGrid.new()
			g:RegisterMap(m)
			for owner = 1, 255 do
				local i, j = (owner - 1) % 20, (owner - 1) // 20
				local center = g:GetCellCenter(1, i, j, 0.1)
				local result = g:ApplyRecord(record({ Position = center, Radius = 0.6 }, owner))
				t.expect(result.CellsClaimed).toBe(1)
			end
			local coverage = g:GetCoverage()
			t.expect(coverage.ByOwner[0]).toBe(400 - 255)
			for owner = 1, 255 do
				t.expect(coverage.ByOwner[owner]).toBe(1)
			end
			g:ApplyRecord(record({ Position = g:GetCellCenter(1, 0, 0, 0.1), Radius = 0.6 }, 255))
			local after = g:GetCoverage()
			t.expect(after.ByOwner[1]).toBeNil()
			t.expect(after.ByOwner[255]).toBe(2)
			m:Destroy()
		end)

		t.it("never paints void cells and skips back faces behind a known impact normal", function()
			local m = Instance.new("Model")
			PaintFixtures.part(m, {
				Name = "Wedge",
				Class = "WedgePart",
				Size = Vector3.new(4, 3, 4),
				CFrame = CFrame.new(0, 1.5, 0),
				PaintFaces = "Left,Right",
			})
			PaintFixtures.part(m, {
				Name = "Panel",
				Size = Vector3.new(6, 6, 0.3),
				CFrame = CFrame.new(0, 3, 20),
				PaintFaces = "Front,Back",
			})
			local g = TurfGrid.new()
			g:RegisterMap(m)
			-- one big splat just outside each triangle (the wedge centre is behind both faces)
			g:ApplyRecord(record({ Position = Vector3.new(-2.5, 1.5, 0), Radius = 6 }, 4))
			g:ApplyRecord(record({ Position = Vector3.new(2.5, 1.5, 0), Radius = 6 }, 4))
			for _, faceName in { "Left", "Right" } do
				local id = PaintFixtures.surfaceId(g, "Wedge", faceName)
				local surface = g:GetSurface(id) :: any
				local painted, void = 0, 0
				for j = 0, surface.CellsV - 1 do
					for i = 0, surface.CellsU - 1 do
						local owner, _, isVoid = g:GetCellState(id, i, j)
						if isVoid then
							void += 1
							t.expect(owner).toBe(0)
						elseif owner == 4 then
							painted += 1
						end
					end
				end
				t.expect(void).toBe(6)
				t.expect(painted).toBe(6)
			end
			-- thin panel: front face at z = 19.85 facing -Z; the back face is 0.3 behind (inside -0.48)
			local frontId = PaintFixtures.surfaceId(g, "Panel", "Front")
			local backId = PaintFixtures.surfaceId(g, "Panel", "Back")
			local hit = Vector3.new(0, 3, 19.75)
			g:ApplyRecord(record({ Position = hit, Radius = 1.5, Normal = Vector3.new(0, 0, -1) }, 5))
			t.expect(g:GetOwnerOnSurface(m:FindFirstChild("Panel") :: BasePart, Vector3.new(0, 3, 19.85), Vector3.new(0, 0, -1)).OwnerId).toBe(5)
			t.expect(g:GetOwnerOnSurface(m:FindFirstChild("Panel") :: BasePart, Vector3.new(0, 3, 20.15), Vector3.new(0, 0, 1)).OwnerId).toBe(0)
			-- without a normal (explosion) the sphere model reaches the back face too
			g:ApplyRecord(record({ Position = hit, Radius = 1.5 }, 6))
			t.expect(g:GetOwnerOnSurface(m:FindFirstChild("Panel") :: BasePart, Vector3.new(0, 3, 20.15), Vector3.new(0, 0, 1)).OwnerId).toBe(6)
			t.expect(frontId).never.toBe(backId)
			m:Destroy()
		end)

		t.it("returns no record when nothing is in range", function()
			local version = grid:GetVersion()
			local result = grid:ApplyRecord(record({ Position = Vector3.new(0, 40, 0), Radius = 3 }, 1))
			t.expect(result.Record).toBeNil()
			t.expect(result.CellsClaimed).toBe(0)
			t.expect(grid:GetVersion()).toBe(version)
			-- footprint below the 0.08 stud cut-off
			local tiny = grid:ApplyRecord(record({ Position = Vector3.new(0, 0.045, 0), Radius = 0.05 }, 1))
			t.expect(tiny.Record).toBeNil()
		end)
	end)

	t.describe("queries", function()
		t.it("answers GetOwnerAt / GetOwnerOnSurface for floor, wall and slope points", function()
			grid:ApplyRecord(record({ Position = Vector3.new(0, 0.2, 0), Radius = 12 }, 1))
			local slopeCenter = Vector3.new(20, 1.5, 0)
			local slopeNormal = Vector3.new(0, 0.8, -0.6)
			grid:ApplyRecord(record({ Position = slopeCenter + slopeNormal * 0.2, Radius = 8 }, 2))

			local floor = grid:GetOwnerAt(Vector3.new(0.5, 0.3, 0.5))
			t.expect(floor.OwnerId).toBe(1)
			t.expect(floor.SurfaceId).toBe(floorId)
			t.expect(floor.Kind).toBe("Floor")
			local wall = grid:GetOwnerAt(Vector3.new(0.5, 2.5, 4.7))
			t.expect(wall.SurfaceId).toBe(wallId)
			t.expect(wall.OwnerId).toBe(1)
			local slope = grid:GetOwnerAt(slopeCenter + slopeNormal * 0.3)
			t.expect(slope.SurfaceId).toBe(rampId)
			t.expect(slope.Kind).toBe("Slope")
			t.expect(slope.OwnerId).toBe(2)

			-- corner point: the normal filter picks the face
			local corner = Vector3.new(0, 0.2, 4.8)
			t.expect(grid:GetOwnerAt(corner, Vector3.yAxis).SurfaceId).toBe(floorId)
			t.expect(grid:GetOwnerAt(corner, Vector3.new(0, 0, -1)).SurfaceId).toBe(wallId)
			-- out of reach
			local nothing = grid:GetOwnerAt(Vector3.new(0, 5, -20))
			t.expect(nothing.OwnerId).toBe(0)
			t.expect(nothing.SurfaceId).toBeNil()
			t.expect(grid:GetOwnerAt(Vector3.new(0.5, 3, 0.5), nil, 4).SurfaceId).toBe(floorId)

			-- raycast-style exact lookups
			local rampPart = model:FindFirstChild("Ramp") :: BasePart
			local onRamp = grid:GetOwnerOnSurface(rampPart, slopeCenter, slopeNormal)
			t.expect(onRamp.SurfaceId).toBe(rampId)
			t.expect(onRamp.OwnerId).toBe(2)
			local floorPart = model:FindFirstChild("Floor") :: BasePart
			t.expect(grid:GetOwnerOnSurface(floorPart, Vector3.new(0.5, 0, 0.5), Vector3.yAxis).OwnerId).toBe(1)
			local bottom = grid:GetOwnerOnSurface(floorPart, Vector3.new(0.5, -2, 0.5), -Vector3.yAxis)
			t.expect(bottom.SurfaceId).toBeNil()
			t.expect(bottom.OwnerId).toBe(0)
			-- unknown part
			t.expect(grid:GetOwnerOnSurface(model:FindFirstChild("Crate") :: BasePart, Vector3.new(-3, 2, -3), Vector3.yAxis).SurfaceId).toBeNil()
		end)

		t.it("computes INKWAVE-style region stats", function()
			grid:ApplyRecord(record({ Position = Vector3.new(0, 0.2, 0), Radius = 12 }, 1))
			local stats = grid:GetRegionStats(Vector3.new(0, 0, 0), 3, 1)
			t.expect(stats.Samples).toBeGreaterThan(0)
			t.expect(stats.Own).toBe(1)
			t.expect(stats.Enemy).toBe(0)
			local enemyView = grid:GetRegionStats(Vector3.new(0, 0, 0), 3, 2)
			t.expect(enemyView.Enemy).toBe(1)
		end)

		t.it("reports per-face footprints for the renderer", function()
			local footprints = grid:GetFootprints(record({ Position = Vector3.new(0, 1, 4.5), Radius = 2 }, 1))
			local ids = {}
			for _, footprint in footprints do
				table.insert(ids, footprint.SurfaceId)
				t.expect(footprint.Radius).toBeGreaterThan(0)
			end
			t.expect(ids).toEqual({ floorId, wallId })
		end)
	end)

	t.describe("hashes and determinism", function()
		t.it("keeps the incremental hash equal to a full recomputation and resets to 0", function()
			local rng = Random.new(4201)
			for n = 1, 200 do
				grid:ApplyRecord(PaintFixtures.randomRecord(rng, grid, 4, n))
			end
			t.expect(grid:GetHash()).never.toBe(0)
			t.expect(grid:GetHash()).toBe(grid:ComputeHash())
			grid:ResetOwners()
			t.expect(grid:GetHash()).toBe(0)
			t.expect(grid:GetCoverage().ByOwner).toEqual({ [0] = 116 })
			t.expect(PaintFixtures.countOwned(grid, 0)).toBe(grid:GetTotalCells())
		end)

		t.it("gives two independently registered grids identical owners and hashes", function()
			local arena = testArena()
			local root: Instance = arena or model
			local a, b = TurfGrid.new(), TurfGrid.new()
			a:RegisterMap(root)
			b:RegisterMap(root)
			t.expect(a:GetLayoutHash()).toBe(b:GetLayoutHash())
			local rng = Random.new(4202)
			for n = 1, 300 do
				local r = PaintFixtures.randomRecord(rng, a, 8, n)
				local ra, rb = a:ApplyRecord(r), b:ApplyRecord(r)
				t.expect(ra.CellsChanged).toBe(rb.CellsChanged)
			end
			t.expect(a:GetHash()).toBe(b:GetHash())
			t.expect(buffer.tostring(a:GetOwnersBuffer())).toBe(buffer.tostring(b:GetOwnersBuffer()))
			t.expect(a:GetCoverage()).toEqual(b:GetCoverage())
		end)

		t.it("claims exactly the cells of the brute-force reference rasteriser", function()
			local roots: { Instance } = { model }
			local arena = testArena()
			if arena ~= nil then
				table.insert(roots, arena)
			end
			local rng = Random.new(4203)
			local checked, mismatched = 0, 0
			for _, root in roots do
				local g = TurfGrid.new()
				g:RegisterMap(root)
				local reference = PaintFixtures.ownerArray(g)
				for n = 1, if root == model then 250 else 150 do
					local r = PaintFixtures.randomRecord(rng, g, 6, n)
					local result = g:ApplyRecord(r)
					local expected = PaintFixtures.referenceApply(g, reference, r)
					checked += 1
					if result.CellsChanged ~= expected then
						mismatched += 1
					end
				end
				local actual = PaintFixtures.ownerArray(g)
				local differing = 0
				for k, owner in reference do
					if actual[k] ~= owner then
						differing += 1
					end
				end
				t.expect(differing).toBe(0)
			end
			t.expect(checked).toBeGreaterThan(0)
			t.expect(mismatched).toBe(0)
		end)
	end)
end
