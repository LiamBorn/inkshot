--!strict
-- The renderer end to end on CPU-only canvases (no EditableImages, no Instances created): records -> texels,
-- newest on top, colours, reset, rebuild from the grid, quality, budget, validation and the decal fallback.
-- Surfaces come from the shared registration code (TurfGrid / SurfaceMapping), and the visuals are checked
-- against a real TurfGrid fed the same records.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintMath = require(ReplicatedStorage.Shared.Paint.PaintMath)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)

local rendering = StarterPlayer.StarterPlayerScripts.Client.Rendering.PaintRenderer
local RendererCore = require(rendering.RendererCore)

type SplatRecord = PaintTypes.SplatRecord
type PaintSurface = PaintTypes.PaintSurface

local LIME = Color3.fromRGB(180, 238, 30)
local MAGENTA = Color3.fromRGB(226, 38, 196)

-- A 40 x 40 floor with a 20 x 12 wall standing on it (not parented to Workspace), registered by the shared code.
local function buildScene(): (Folder, { PaintSurface }, TurfGrid.TurfGrid)
	local folder = Instance.new("Folder")
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Size = Vector3.new(40, 2, 40)
	floor.CFrame = CFrame.new(0, -1, 0)
	floor:SetAttribute(Keys.PaintAttributes.PaintFaces, "Top")
	CollectionService:AddTag(floor, Keys.Tags.PaintSurface)
	floor.Parent = folder
	local wall = Instance.new("Part")
	wall.Name = "Wall"
	wall.Size = Vector3.new(20, 12, 2)
	wall.CFrame = CFrame.new(0, 6, 10)
	wall:SetAttribute(Keys.PaintAttributes.PaintFaces, "Front")
	CollectionService:AddTag(wall, Keys.Tags.PaintSurface)
	wall.Parent = folder
	local grid = TurfGrid.new()
	grid:RegisterMap(folder)
	return folder, grid:GetSurfaces(), grid
end

local function paletteRoot(): Folder
	local root = Instance.new("Folder")
	local owners = Instance.new("Folder")
	owners.Name = Keys.Instances.PaintOwnersFolder
	owners.Parent = root
	for id, color in { [1] = LIME, [2] = MAGENTA } do
		local value = Instance.new("Color3Value")
		value.Name = tostring(id)
		value.Value = color
		value.Parent = owners
	end
	return root
end

local sequence = 0
local function record(owner: number, position: Vector3, radius: number, seed: number?): SplatRecord
	sequence += 1
	return {
		Sequence = sequence,
		OwnerId = owner,
		Shape = "Round",
		Position = position,
		Radius = radius,
		Normal = Vector3.yAxis,
		Direction = nil,
		Stretch = 0,
		Length = nil,
		Seed = seed or 1000 + sequence,
		ServerTime = 0,
	}
end

type Setup = {
	Core: RendererCore.RendererCore,
	Surfaces: { PaintSurface },
	Grid: TurfGrid.TurfGrid,
	Folder: Folder,
	Time: { Now: number },
}

local function setup(options: { [string]: any }?): Setup
	local folder, surfaces, grid = buildScene()
	local clock = { Now = 0 }
	local opts: { [string]: any } = options or {}
	local core = RendererCore.new({
		Quality = opts.Quality or "High",
		UseImages = false,
		PaletteRoot = opts.PaletteRoot or paletteRoot(),
		ForceFallback = opts.ForceFallback,
		FallbackParent = folder :: Instance,
		IgnoreCamera = true,
		Clock = function(): number
			return clock.Now
		end,
		Warn = function() end,
	})
	core:SetSurfaces(surfaces)
	return { Core = core, Surfaces = surfaces, Grid = grid, Folder = folder, Time = clock }
end

-- Seeded records over the scene like gameplay produces them: shots, trails, charger lines, roller bands, blasts.
local function randomRecords(s: Setup, count: number, seed: number): { SplatRecord }
	local rng = Random.new(seed)
	local records: { SplatRecord } = {}
	for _ = 1, count do
		local surface = s.Surfaces[rng:NextInteger(1, #s.Surfaces)]
		local u = rng:NextNumber(1, surface.SizeU - 1)
		local v = rng:NextNumber(1, surface.SizeV - 1)
		local point = surface.Frame:PointToWorldSpace(Vector3.new(u, v, 0)) + surface.Normal * rng:NextNumber(-0.2, 0.6)
		local heading = rng:NextNumber(0, 2 * math.pi)
		local direction: Vector3? = (-surface.Normal + Vector3.new(math.cos(heading), 0, math.sin(heading))).Unit
		local roll = rng:NextNumber()
		local shape: PaintTypes.SplatShape = "Round"
		local radius, stretch, length = 3.4 * rng:NextNumber(0.8, 1.2), 0.7, nil
		if roll < 0.25 then
			radius, stretch, direction = 1.76 * rng:NextNumber(0.8, 1.2), 0, nil -- trail drop
		elseif roll < 0.35 then
			radius, stretch = 2.2, 1.2 -- charger line
		elseif roll < 0.5 then
			shape, radius, stretch = "Stripe", 2.48, 0 -- roller band
			length = if rng:NextNumber() < 0.5 then 2.7 else nil
		elseif roll < 0.6 then
			radius, stretch, direction = 6.8, 0, nil -- blast
		end
		sequence += 1
		table.insert(records, {
			Sequence = sequence,
			OwnerId = rng:NextInteger(1, 2),
			Shape = shape,
			Position = point,
			Radius = radius,
			Normal = surface.Normal,
			Direction = direction,
			Stretch = stretch,
			Length = length,
			Seed = rng:NextInteger(0, 65535),
			ServerTime = 0,
		})
	end
	return records
end

local function drain(s: Setup, maxFrames: number?)
	for _ = 1, maxFrames or 2000 do
		s.Time.Now += 1 / 60
		s.Core:Step(1000)
		if s.Core:IsIdle() then
			return
		end
	end
	error("renderer did not become idle")
end

local function floorId(s: Setup): number
	for _, surface in s.Surfaces do
		if surface.Kind == "Floor" then
			return surface.Id
		end
	end
	error("no floor")
end

-- Face (u, v) of a world point on the floor top.
local function floorUV(s: Setup, position: Vector3): (number, number)
	for _, surface in s.Surfaces do
		if surface.Kind == "Floor" then
			local rel = surface.Frame:PointToObjectSpace(position)
			return rel.X, rel.Y
		end
	end
	error("no floor")
end

local function close(a: number, b: number, tolerance: number): boolean
	return math.abs(a - b) <= tolerance
end

return function(t: TestKit.Context)
	t.it("lays out the scene on CPU pages and paints a record at its position in the owner's colour", function()
		local s = setup()
		t.expect(s.Core:GetSurfaceCount()).toBe(2)
		local stats = s.Core:GetStats()
		t.expect(stats.Pages).toBe(1)
		t.expect(stats.FloorDensity).toBeCloseTo(PaintVisualConfig.Quality.High.FloorDensity, 1e-9)
		s.Core:ApplyRecord(record(1, Vector3.new(-8, 0, -8), 3.4))
		drain(s)
		local u, v = floorUV(s, Vector3.new(-8, 0, -8))
		local r, g, b, a = s.Core:ReadTexel(floorId(s), u, v)
		t.expect(a).toBe(255)
		-- fresh lime (x per-splat tone 0.94 .. 1.04)
		t.expect(close(r :: number / 180, g / 238, 0.03)).toBe(true)
		t.expect(b < 60).toBe(true)
		-- far away stays bare
		local _, _, _, bare = s.Core:ReadTexel(floorId(s), 30, 30)
		t.expect(bare).toBe(0)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("keeps the newest owner on top through repeated overwrites", function()
		local s = setup()
		local spot = Vector3.new(5, 0, -5)
		local owners = { 1, 2, 1, 2, 2, 1 }
		for index, owner in owners do
			s.Core:ApplyRecord(record(owner, spot + Vector3.new(index * 0.1, 0, 0), 3.4))
		end
		drain(s)
		local u, v = floorUV(s, spot)
		local r, g = s.Core:ReadTexel(floorId(s), u, v)
		t.expect((g :: number) > (r :: number)).toBe(true) -- lime (owner 1, the last) has more green than red
		-- same records applied while earlier ones are still growing (interleaved steps)
		local s2 = setup()
		for index, owner in owners do
			s2.Core:ApplyRecord(record(owner, spot + Vector3.new(index * 0.1, 0, 0), 3.4))
			s2.Time.Now += 1 / 60
			s2.Core:Step(1000)
		end
		drain(s2)
		local r2, g2 = s2.Core:ReadTexel(floorId(s2), u, v)
		t.expect((g2 :: number) > (r2 :: number)).toBe(true)
		t.expect(s2.Core:GetStats().StampsFinalisedEarly).toBeGreaterThan(0)
		s.Folder:Destroy()
		s2.Folder:Destroy()
		s.Core:Destroy()
		s2.Core:Destroy()
	end)

	t.it("paints only the faces a splat reaches", function()
		local s = setup()
		-- a shot hitting the wall's front face (the wall's front is at z = 9, facing -Z)
		s.Core:ApplyRecord({
			Sequence = 1,
			OwnerId = 2,
			Shape = "Round",
			Position = Vector3.new(0, 6, 8.95),
			Radius = 3.4,
			Normal = -Vector3.zAxis,
			Direction = Vector3.new(0, -0.2, 1).Unit,
			Stretch = 0.7,
			Length = nil,
			Seed = 4321,
			ServerTime = 0,
		})
		drain(s)
		local wallSurface
		for _, surface in s.Surfaces do
			if surface.Kind == "Wall" then
				wallSurface = surface
			end
		end
		t.expect(wallSurface).never.toBeNil()
		local stats = s.Core:GetStats()
		t.expect(stats.Stamps).toBe(1) -- the floor is 6 studs below: out of reach
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("dries fresh ink once, after the fresh window", function()
		local s = setup()
		s.Core:ApplyRecord(record(1, Vector3.new(-8, 0, 8), 3.4, 55))
		drain(s)
		local u, v = floorUV(s, Vector3.new(-8, 0, 8))
		local freshG = select(2, s.Core:ReadTexel(floorId(s), u, v))
		for _ = 1, 400 do -- 6.7 simulated seconds
			s.Time.Now += 1 / 60
			s.Core:Step(1000)
		end
		local dryG = select(2, s.Core:ReadTexel(floorId(s), u, v))
		t.expect(dryG).toBe(math.floor(freshG * 0.9 + 0.5))
		t.expect(s.Core:GetStats().PendingDry).toBe(0)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("reads PaintOwners colours, and TeamConfig's default palette when they are missing", function()
		local s = setup()
		t.expect(s.Core:GetOwnerColor(2)).toBe(MAGENTA)
		local bare = setup({ PaletteRoot = Instance.new("Folder") })
		t.expect(bare.Core:GetOwnerColor(1)).toBe(Color3.fromHex("#ff8a14")) -- Tangerine
		t.expect(bare.Core:GetOwnerColor(2)).toBe(Color3.fromHex("#2f5bff")) -- Cobalt
		t.expect(bare.Core:GetOwnerColor(3)).toBe(Color3.fromHex("#18d48c")) -- free-for-all slot 3
		s.Folder:Destroy()
		s.Core:Destroy()
		bare.Folder:Destroy()
		bare.Core:Destroy()
	end)

	t.it("clears on Reset", function()
		local s = setup()
		s.Core:ApplyRecord(record(2, Vector3.new(0, 0, -10), 5))
		drain(s)
		local u, v = floorUV(s, Vector3.new(0, 0, -10))
		t.expect(select(4, s.Core:ReadTexel(floorId(s), u, v))).toBe(255)
		s.Core:Reset()
		t.expect(select(4, s.Core:ReadTexel(floorId(s), u, v))).toBe(0)
		t.expect(s.Core:GetStats().QueuedRecords).toBe(0)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("rebuilds visuals from the gameplay grid (snapshot joins)", function()
		local s = setup()
		local fid = floorId(s)
		-- owner 1 on cells with u < 20, owner 2 on u >= 20 (floor only)
		s.Core:RebuildFromGrid(function(surfaceId: number, cellU: number, _cellV: number): number
			if surfaceId ~= fid then
				return 0
			end
			return if cellU < 20 then 1 else 2
		end)
		drain(s)
		local r1, g1, _, a1 = s.Core:ReadTexel(fid, 5.5, 20.5)
		local r2, g2, _, a2 = s.Core:ReadTexel(fid, 35.5, 20.5)
		t.expect(a1).toBe(255)
		t.expect(a2).toBe(255)
		t.expect((g1 :: number) > (r1 :: number)).toBe(true) -- lime
		t.expect((r2 :: number) > (g2 :: number)).toBe(true) -- magenta
		-- rebuilt ink is dry (0.9 x palette)
		t.expect(close(g1, math.floor(238 * 0.9 + 0.5), 1)).toBe(true)
		t.expect(s.Core:GetStats().Rebuilds).toBe(2)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("validates records at the boundary", function()
		local s = setup()
		local bad = record(1, Vector3.new(0, 0, 0), 3)
		;(bad :: any).Radius = -1
		t.expect(function()
			s.Core:ApplyRecord(bad)
		end).toThrow("Radius")
		local nan = record(1, Vector3.new(0 / 0, 0, 0), 3)
		t.expect(function()
			s.Core:ApplyRecord(nan)
		end).toThrow("Position")
		local shape = record(1, Vector3.new(0, 0, 0), 3)
		;(shape :: any).Shape = "Square"
		t.expect(function()
			s.Core:ApplyRecord(shape)
		end).toThrow("Shape")
		t.expect(s.Core:GetStats().RecordsRejected).toBe(3)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("changes quality (visual only) and rejects unknown tiers", function()
		local s = setup()
		t.expect(function()
			s.Core:SetQuality("Ultra" :: any)
		end).toThrow("SetQuality")
		s.Core:SetQuality("Low")
		local stats = s.Core:GetStats()
		t.expect(stats.Quality).toBe(1)
		t.expect(stats.FloorDensity).toBeCloseTo(PaintVisualConfig.Quality.Low.FloorDensity, 1e-9)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("always makes progress, even with a tiny budget", function()
		local s = setup()
		for index = 1, 12 do
			s.Core:ApplyRecord(record(1 + index % 2, Vector3.new(-15 + index * 2.5, 0, 0), 3.4))
		end
		local frames = 0
		while not s.Core:IsIdle() and frames < 5000 do
			frames += 1
			s.Time.Now += 1 / 60
			s.Core:Step(0.01)
		end
		t.expect(s.Core:IsIdle()).toBe(true)
		t.expect(s.Core:GetStats().Stamps).toBe(12)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("draws late records in their final state at once (no growth replay)", function()
		local s = setup()
		s.Core:ApplyRecord(record(1, Vector3.new(10, 0, 10), 3.4))
		s.Time.Now += 2 -- the record waited 2 s (e.g. off-screen backlog)
		drain(s)
		t.expect(s.Core:GetStats().StampsInstant).toBe(1)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("falls back to pooled decal plates, bounded by the pool, when forced", function()
		local s = setup({ ForceFallback = true })
		t.expect(s.Core:IsFallback()).toBe(true)
		for index = 1, 30 do
			s.Core:ApplyRecord(record(1, Vector3.new(-15 + index, 0, -15 + index), 2))
		end
		drain(s)
		local stats = s.Core:GetStats()
		t.expect(stats.Fallback).toBe(1)
		t.expect(stats.FallbackStamps).toBe(30)
		t.expect(stats.FallbackPlates <= 320).toBe(true)
		t.expect(stats.FallbackPlates).toBeGreaterThan(29)
		local plates = s.Folder:FindFirstChild("InkPaintFallback")
		t.expect(plates).never.toBeNil()
		-- switching back restores EditableImage-style pages (CPU here) and removes the plates
		s.Core:SetForceFallback(false)
		t.expect(s.Core:IsFallback()).toBe(false)
		t.expect(s.Folder:FindFirstChild("InkPaintFallback")).toBeNil()
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("switches to the pooled decals when the pages are refused at runtime (upload failure)", function()
		local s = setup()
		s.Core:ApplyRecord(record(1, Vector3.new(4, 0, 4), 3.4))
		drain(s)
		t.expect(s.Core:IsFallback()).toBe(false)
		-- what SurfaceCanvas.Flush records when WritePixelsBuffer throws (e.g. "EditableImage is not accessible")
		local canvas = s.Core:GetCanvas()
		t.expect(canvas).never.toBeNil()
		if canvas then
			canvas.Failed = "EditableImage is not accessible (test)"
		end
		s.Core:Step(1000)
		t.expect(s.Core:IsFallback()).toBe(true)
		local stats = s.Core:GetStats()
		t.expect(stats.ImagesRefused).toBe(1)
		t.expect(stats.Pages).toBe(0)
		-- later splats are drawn by the plates
		s.Core:ApplyRecord(record(2, Vector3.new(-6, 0, -6), 3.4))
		drain(s)
		t.expect(s.Core:GetStats().FallbackStamps).toBe(1)
		t.expect(s.Folder:FindFirstChild("InkPaintFallback")).never.toBeNil()
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("runs the whole pipeline on CPU pages when asked (no images, no textures)", function()
		local s = setup() -- UseImages = false (the DevBridge "CpuOnly" switch uses SetUseImages(false))
		s.Core:SetUseImages(false)
		s.Core:ApplyRecord(record(1, Vector3.new(4, 0, -4), 3.4))
		drain(s)
		local stats = s.Core:GetStats()
		t.expect(stats.UsesImages).toBe(0)
		t.expect(stats.Textures).toBe(0)
		local u, v = floorUV(s, Vector3.new(4, 0, -4))
		t.expect(select(4, s.Core:ReadTexel(floorId(s), u, v))).toBe(255)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("draws on every face the gameplay grid claims (same acceptance, TurfGrid:GetFootprints)", function()
		local s = setup()
		local missing, claimed = 0, 0
		for _, rec in randomRecords(s, 400, 11) do
			local drawn: { [number]: boolean } = {}
			for _, id in s.Core:FacesFor(rec) do
				drawn[id] = true
			end
			for _, footprint in s.Grid:GetFootprints(rec) do
				claimed += 1
				if not drawn[footprint.SurfaceId] then
					missing += 1
				end
			end
		end
		t.expect(claimed).toBeGreaterThan(300)
		t.expect(missing).toBe(0)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("draws a long roller band onto the next floor part it reaches", function()
		-- two 20 x 20 floor slabs meeting at x = 0; a 24-stud band centred at x = -8 runs 4 studs onto the east slab
		local folder = Instance.new("Folder")
		for _, side in { -1, 1 } do
			local slab = Instance.new("Part")
			slab.Name = if side < 0 then "West" else "East"
			slab.Size = Vector3.new(20, 2, 20)
			slab.CFrame = CFrame.new(side * 10, -1, 0)
			slab:SetAttribute(Keys.PaintAttributes.PaintFaces, "Top")
			CollectionService:AddTag(slab, Keys.Tags.PaintSurface)
			slab.Parent = folder
		end
		local grid = TurfGrid.new()
		grid:RegisterMap(folder)
		local core = RendererCore.new({ UseImages = false, IgnoreCamera = true, Warn = function() end })
		core:SetSurfaces(grid:GetSurfaces())
		local band: SplatRecord = {
			Sequence = 1,
			OwnerId = 1,
			Shape = "Stripe",
			Position = Vector3.new(-8, 0.3, 0),
			Radius = 2.48,
			Normal = Vector3.yAxis,
			Direction = Vector3.xAxis,
			Stretch = 0,
			Length = 24,
			Seed = 99,
			ServerTime = 0,
		}
		local footprints = grid:GetFootprints(band)
		t.expect(#footprints).toBe(2)
		t.expect(#core:FacesFor(band)).toBe(2)
		core:Destroy()
		folder:Destroy()
	end)

	t.it("skips the back face of a thin panel behind the impact, exactly like the grid", function()
		local folder = Instance.new("Folder")
		local panel = Instance.new("Part")
		panel.Name = "Panel"
		panel.Size = Vector3.new(10, 8, 0.4)
		panel.CFrame = CFrame.new(0, 4, 0)
		panel:SetAttribute(Keys.PaintAttributes.PaintFaces, "Front,Back")
		CollectionService:AddTag(panel, Keys.Tags.PaintSurface)
		panel.Parent = folder
		local grid = TurfGrid.new()
		grid:RegisterMap(folder)
		t.expect(#grid:GetSurfaces()).toBe(2)
		local core = RendererCore.new({ UseImages = false, IgnoreCamera = true, Warn = function() end })
		core:SetSurfaces(grid:GetSurfaces())
		-- 0.05 studs in front of the front face (z = -0.2): the back face (z = +0.2) is 0.45 behind, within -0.48
		local shot: SplatRecord = {
			Sequence = 1,
			OwnerId = 2,
			Shape = "Round",
			Position = Vector3.new(0, 4, -0.25),
			Radius = 2,
			Normal = -Vector3.zAxis,
			Direction = Vector3.zAxis,
			Stretch = 0.7,
			Length = nil,
			Seed = 4242,
			ServerTime = 0,
		}
		t.expect(#grid:GetFootprints(shot)).toBe(1)
		t.expect(#core:FacesFor(shot)).toBe(1)
		-- no impact normal (an explosion): both faces, for both systems
		local blast = table.clone(shot)
		blast.Normal = nil
		t.expect(#grid:GetFootprints(blast)).toBe(2)
		t.expect(#core:FacesFor(blast)).toBe(2)
		core:Destroy()
		folder:Destroy()
	end)

	t.it("shows every claimed cell's owner through hundreds of overwrites, newest ink on top", function()
		local s = setup()
		local records = randomRecords(s, 400, 23)
		for index, rec in records do
			s.Grid:ApplyRecord(rec) -- the replica applies first, then fires RecordApplied
			s.Core:ApplyRecord(rec)
			if index % 3 == 0 then -- 20 Hz batches at 60 fps: splats land while older ones still grow
				s.Time.Now += 1 / 60
				s.Core:Step(1000)
			end
		end
		drain(s)
		-- the record that claimed each cell last (the gameplay predicates on every footprint, in order)
		local lastClaim: { [number]: { [number]: number } } = {}
		for index, rec in records do
			local wobble = PaintMath.MakeWobble(rec.Seed)
			for _, footprint in s.Grid:GetFootprints(rec) do
				local surface = s.Surfaces[footprint.SurfaceId]
				local cellU, cellV = surface.SizeU / surface.CellsU, surface.SizeV / surface.CellsV
				local claims = lastClaim[surface.Id] or {}
				lastClaim[surface.Id] = claims
				local reach = footprint.Radius * PaintConfig.WobbleClip * (1 + footprint.Smear) + footprint.HalfLength + 1
				for j = math.max(0, math.floor((footprint.V - reach) / cellV)), math.min(surface.CellsV - 1, math.floor((footprint.V + reach) / cellV)) do
					for i = math.max(0, math.floor((footprint.U - reach) / cellU)), math.min(surface.CellsU - 1, math.floor((footprint.U + reach) / cellU)) do
						local px, py = (i + 0.5) * cellU - footprint.U, (j + 0.5) * cellV - footprint.V
						local claimed = if rec.Shape == "Stripe"
							then PaintMath.StripeContains(px, py, footprint.DirU, footprint.DirV, footprint.HalfLength, footprint.HalfWidth, footprint.Corner, footprint.Radius)
							else PaintMath.RoundContains(px, py, footprint.Radius, footprint.DirU, footprint.DirV, footprint.Smear, wobble)
						if claimed then
							claims[j * surface.CellsU + i] = index
						end
					end
				end
			end
		end
		-- every cell showing another owner must be explained by a NEWER splat of that owner reaching it (its
		-- rim beyond the 0.97 claim, rays, droplets, spatter, drips); older ink never shows through
		local unexplained, checked = 0, 0
		local c = s.Core:CompareWithGrid(s.Grid, function(surfaceId: number, i: number, j: number, _owner: number, shown: number)
			if shown <= 0 then
				return
			end
			checked += 1
			local surface = s.Surfaces[surfaceId]
			local claim = (lastClaim[surfaceId] or {})[j * surface.CellsU + i] or 0
			local centre = surface.Frame:PointToWorldSpace(
				Vector3.new((i + 0.5) * surface.SizeU / surface.CellsU, (j + 0.5) * surface.SizeV / surface.CellsV, 0)
			)
			for index = claim + 1, #records do
				local rec = records[index]
				local reach = rec.Radius * (4 + 1.5 * rec.Stretch) + (rec.Length or 0) / 2
				if rec.OwnerId == shown and (rec.Position - centre).Magnitude <= reach then
					return
				end
			end
			unexplained += 1
		end)
		t.expect(c.Faces).toBe(2)
		t.expect(c.Painted).toBeGreaterThan(800)
		t.expect(c.ShownBare).toBe(0)
		t.expect(checked).toBe(c.ShownOther)
		t.expect(unexplained).toBe(0)
		-- this scene is overpainted ~9 times per cell; a match's paint is far sparser
		t.expect(c.Agree / c.Painted).toBeGreaterThan(0.9)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)

	t.it("rebuilds exactly the grid's owners from its owner buffer (the unit's bulk path)", function()
		local s = setup()
		for _, rec in randomRecords(s, 150, 5) do
			s.Grid:ApplyRecord(rec)
		end
		-- as PaintRenderer builds it: TurfGrid stores owners surface after surface, in id order
		local bases: { [number]: number } = {}
		local base = 0
		for _, surface in s.Surfaces do
			bases[surface.Id] = base
			base += surface.CellsU * surface.CellsV
		end
		local calls = 0
		s.Core:RebuildFromGrid(nil, function(surfaceId: number): buffer?
			calls += 1
			local surface = s.Surfaces[surfaceId]
			local count = surface.CellsU * surface.CellsV
			local copy = buffer.create(count)
			buffer.copy(copy, 0, s.Grid:GetOwnersBuffer(), bases[surfaceId], count)
			return copy
		end)
		drain(s)
		t.expect(calls).toBe(#s.Surfaces)
		local c = s.Core:CompareWithGrid(s.Grid)
		t.expect(c.Painted).toBeGreaterThan(300)
		t.expect(c.Agree).toBe(c.Painted)
		t.expect(c.NeutralInked).toBe(0)
		s.Folder:Destroy()
		s.Core:Destroy()
	end)
end
