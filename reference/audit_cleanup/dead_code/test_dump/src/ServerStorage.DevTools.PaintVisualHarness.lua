--!strict
--[[
	PaintVisualHarness — drives a private visual paint renderer (RendererCore) with seeded SplatRecords on a map
	copy, without a playtest: the harness's synthetic-record entry point (the shipped PaintRenderer unit only
	draws PaintController's confirmed records).

	The map (default the specs' arena, DevTools/MapBuilders/SpecArena: ServerStorage.Maps.SpecArena while a test run
	holds it, else a fresh one) is cloned into Workspace and registered with the shared
	gameplay grid code (TurfGrid -> Shared/Paint/SurfaceMapping), exactly as PaintController registers it, so the
	renderer paints the real PaintSurface frames. Hundreds of seeded records (shots, trails, charger lines, roller
	bands, blasts, bombs; two owners) are fed in 20 Hz batches to both the renderer and that grid while the
	renderer steps at its per-frame budget; the report ends with the visuals-vs-grid comparison.

	Usage (Edit mode, execute_luau; fresh code every run):
		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source, "=FreshRequire")()
		local Harness = FreshRequire.new():Require(DevTools.PaintVisualHarness)
		return Harness.Run({ Count = 400, Seed = 7 }).Report   -- leaves the painted arena for screenshots
		Harness.Cleanup()                                       -- removes the arena copy and the renderer
	Owner: Chat 05 (DevTools only; never shipped to clients).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)
local SpecArena = require(script.Parent.MapBuilders.SpecArena)

local rendering = StarterPlayer.StarterPlayerScripts.Client.Rendering
local RendererCore = require(rendering.PaintRenderer.RendererCore)

type PaintSurface = PaintTypes.PaintSurface
type SplatRecord = PaintTypes.SplatRecord
type SplatSpec = PaintTypes.SplatSpec

export type RunOptions = {
	Count: number?, -- records (default 400)
	Seed: number?, -- default 7
	BudgetMs: number?, -- per-frame budget (default: the quality's budget)
	Quality: ("Low" | "Medium" | "High")?,
	ForceFallback: boolean?,
	RecordsPerBatch: number?, -- records per 20 Hz batch (default 6 -> 120 records/s)
	FramesPerBatch: number?, -- frames between batches (default 3 = 20 Hz at 60 fps)
	Mix: string?, -- "Full" (default) or "Floor" (floor shots only)
	MaxFrames: number?,
	Dry: boolean?, -- keep stepping (simulated time) until fresh ink has dried (default true)
	Map: string?, -- ServerStorage.Maps child to paint (default SpecArena)
	-- RendererCore module table to use instead of the one this harness required. FreshRequire loads code with
	-- setfenv, which disables Luau's builtin fast paths (~2x slower); for timing, pass a normally required
	-- clone: require(StarterPlayer...PaintRenderer:Clone().RendererCore).
	RendererCore: any?,
	UseCamera: boolean?, -- default false: every splat counts as visible (animated growth = worst case)
}

export type RunResult = {
	Report: string,
	Stats: { [string]: number },
	Frames: number,
	FrameMs: { number },
	InstancesBefore: number,
	InstancesAfter: number,
	Surfaces: { PaintSurface },
	Comparison: RendererCore.GridComparison,
}

local Harness = {}

Harness.ARENA_NAME = "_PaintVisualArena"
Harness.FALLBACK_FOLDER = "_PaintVisualFallback"
-- The copy is lifted clear of the place's Baseplate (whose top is at y = 0, like the arena floor).
Harness.ARENA_OFFSET = Vector3.new(0, 200, 0)
Harness.FRAME_SECONDS = 1 / 60

local activeCore: RendererCore.RendererCore? = nil
local activeGrid: TurfGrid.TurfGrid? = nil

-- The gameplay grid of `root` built by the shared registration code (what PaintController / TurfGridService do).
function Harness.RegisterSurfaces(root: Instance): (TurfGrid.TurfGrid, { PaintSurface })
	local grid = TurfGrid.new()
	grid:RegisterMap(root)
	return grid, grid:GetSurfaces()
end

-- Clones ServerStorage.Maps.<mapId> (default SpecArena) into Workspace (Edit or Server datamodel).
function Harness.SetupArena(mapId: string?): Model
	local existing = Workspace:FindFirstChild(Harness.ARENA_NAME)
	if existing and existing:IsA("Model") then
		if mapId == nil or existing:GetAttribute("SourceMap") == mapId then
			return existing
		end
		existing:Destroy()
	end
	local name = mapId or SpecArena.MapId
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	local template = maps and maps:FindFirstChild(name)
	local copy: Model
	if template ~= nil and template:IsA("Model") then
		copy = template:Clone()
	elseif name == SpecArena.MapId then
		-- (2026-10-18) the specs' arena is made on demand (no stored model since Test Arena left the place)
		copy = SpecArena.Make()
	else
		error(string.format("PaintVisualHarness: ServerStorage.Maps.%s is missing (run its DevTools.MapBuilders builder)", name), 2)
	end
	copy.Name = Harness.ARENA_NAME
	copy:SetAttribute("SourceMap", name)
	copy:PivotTo(copy:GetPivot() + Harness.ARENA_OFFSET)
	copy.Parent = Workspace
	return copy
end

-- Removes the arena copy, the fallback plates and the harness renderer.
function Harness.Cleanup(): string
	if activeCore then
		activeCore:Destroy()
		activeCore = nil
	end
	activeGrid = nil
	for _, name in { Harness.ARENA_NAME, Harness.FALLBACK_FOLDER } do
		local instance = Workspace:FindFirstChild(name)
		if instance then
			instance:Destroy()
		end
	end
	return "PaintVisualHarness: cleaned up"
end

local function pointOn(surface: PaintSurface, rng: Random, margin: number): (Vector3, number, number)
	local u = rng:NextNumber(margin, math.max(margin, surface.SizeU - margin))
	local v = rng:NextNumber(margin, math.max(margin, surface.SizeV - margin))
	return surface.Frame:PointToWorldSpace(Vector3.new(u, v, 0)), u, v
end

local function pickSurface(surfaces: { PaintSurface }, rng: Random, weights: { number }, total: number): PaintSurface
	local target = rng:NextNumber(0, total)
	for index, weight in weights do
		target -= weight
		if target <= 0 then
			return surfaces[index]
		end
	end
	return surfaces[#surfaces]
end

--[[
	Seeded synthetic records spread over the arena, weighted by face area (walls weighted up so drips show):
	shots (stretched, 3.4 studs), trails (1.76), charger lines, roller bands, blasts (6.8) and bombs (10.8).
]]
function Harness.MakeRecords(surfaces: { PaintSurface }, count: number, seed: number, mix: string?): { SplatRecord }
	local rng = Random.new(seed)
	local candidates: { PaintSurface } = {}
	local weights: { number } = {}
	local total = 0
	local floorOnly = mix == "Floor"
	for _, surface in surfaces do
		local area = surface.SizeU * surface.SizeV
		local weight = if surface.Kind == "Wall" then area * 2.5 else area
		if floorOnly and surface.Kind ~= "Floor" then
			continue
		end
		table.insert(candidates, surface)
		table.insert(weights, weight)
		total += weight
	end
	local records: { SplatRecord } = {}
	for index = 1, count do
		local surface = pickSurface(candidates, rng, weights, total)
		local isWall = surface.Kind == "Wall"
		local point = pointOn(surface, rng, 1)
		local normal = surface.Normal
		local roll = rng:NextNumber()
		local shape: PaintTypes.SplatShape = "Round"
		local radius, stretch = 3.4 * rng:NextNumber(0.85, 1.15), 0.7
		local direction: Vector3? = nil
		local length: number? = nil
		local heading = rng:NextNumber(0, 2 * math.pi)
		local horizontal = Vector3.new(math.cos(heading), 0, math.sin(heading))
		if roll < 0.42 then
			-- shot: travelling mostly horizontally into the surface
			if isWall then
				local side = surface.Frame.RightVector * rng:NextNumber(-0.6, 0.6)
				direction = (-normal + side + Vector3.new(0, -0.25, 0)).Unit
			else
				direction = (horizontal + Vector3.new(0, -0.35, 0)).Unit
			end
		elseif roll < 0.66 then
			radius, stretch = 1.76 * rng:NextNumber(0.8, 1.2), 0 -- trail drip
		elseif roll < 0.74 then
			radius, stretch = 2.2 * rng:NextNumber(0.8, 1.2), 1.2 -- charger line
			direction = if isWall then (-normal + surface.Frame.RightVector * 0.8).Unit else horizontal
		elseif roll < 0.86 and not isWall then
			shape, radius, stretch = "Stripe", 2.48, 0 -- roller band
			direction = horizontal
			length = 2.48 * 1.1
		elseif roll < 0.95 then
			radius, stretch = 6.8, 0 -- blast (victim burst / super-jump landing size)
		else
			radius, stretch = 10.8, 0 -- bomb
		end
		table.insert(records, {
			Sequence = index,
			OwnerId = if rng:NextNumber() < 0.5 then 1 else 2,
			Shape = shape,
			Position = point + normal * 0.05,
			Radius = radius,
			Normal = normal,
			Direction = direction,
			Stretch = stretch,
			Length = length,
			Seed = rng:NextInteger(0, 65535),
			ServerTime = 0,
		})
	end
	return records
end

-- The SplatSpec that PaintService:Paint would quantise into (roughly) this record (live playtests).
function Harness.ToSpec(record: SplatRecord): SplatSpec
	return {
		Position = record.Position,
		Radius = record.Radius,
		Normal = record.Normal,
		Direction = record.Direction,
		Stretch = record.Stretch,
		Shape = record.Shape,
		Length = record.Length,
	}
end

local function countInstances(): number
	return #Workspace:GetDescendants()
end

-- One line summarising a visuals-vs-grid comparison.
function Harness.FormatComparison(c: RendererCore.GridComparison): string
	return string.format(
		"visuals vs grid: %d faces (%d skipped), %d cells; painted %d: shown %.2f %% (other owner on top %d, bare %d); neutral %d: cosmetic ink on %.2f %%",
		c.Faces,
		c.FacesSkipped,
		c.Cells,
		c.Painted,
		100 * c.Agree / math.max(1, c.Painted),
		c.ShownOther,
		c.ShownBare,
		c.Neutral,
		100 * c.NeutralInked / math.max(1, c.Neutral)
	)
end

--[[
	Paints the arena copy: records arrive in 20 Hz batches, the renderer steps once per simulated frame at its
	budget. Frames run back to back (Edit mode has no game loop), so FrameMs is the renderer's own Luau cost per
	frame including WritePixelsBuffer; the engine's GPU upload is not included.
]]
function Harness.Run(options: RunOptions?): RunResult
	local opts: RunOptions = options or {}
	local count = opts.Count or 400
	local seed = opts.Seed or 7
	local perBatch = opts.RecordsPerBatch or 6
	local framesPerBatch = opts.FramesPerBatch or 3
	local maxFrames = opts.MaxFrames or 20000

	local arena = Harness.SetupArena(opts.Map)
	local grid, surfaces = Harness.RegisterSurfaces(arena)
	activeGrid = grid
	if activeCore then
		activeCore:Destroy()
	end
	local fallbackParent = Workspace:FindFirstChild(Harness.FALLBACK_FOLDER)
	if fallbackParent == nil then
		local folder = Instance.new("Folder")
		folder.Name = Harness.FALLBACK_FOLDER
		folder.Parent = Workspace
		fallbackParent = folder
	end
	-- Simulated animation clock: one Step = one 60 fps frame, however fast the loop runs.
	local simTime = 0
	local coreModule = opts.RendererCore or RendererCore
	local core = coreModule.new({
		Quality = opts.Quality or "High",
		ForceFallback = opts.ForceFallback,
		FallbackParent = fallbackParent,
		Clock = function(): number
			return simTime
		end,
		IgnoreCamera = opts.UseCamera ~= true,
	})
	activeCore = core
	local layoutStarted = os.clock()
	core:SetSurfaces(surfaces)
	local layoutMs = (os.clock() - layoutStarted) * 1000
	local instancesBefore = countInstances()

	local records = Harness.MakeRecords(surfaces, count, seed, opts.Mix)
	local frameMs: { number } = {}
	local fed = 0
	local frames = 0
	local started = os.clock()
	while frames < maxFrames do
		if frames % framesPerBatch == 0 and fed < #records then
			for _ = 1, math.min(perBatch, #records - fed) do
				fed += 1
				grid:ApplyRecord(records[fed]) -- the gameplay grid first, as PaintController does
				core:ApplyRecord(records[fed])
			end
		end
		frames += 1
		simTime += Harness.FRAME_SECONDS
		table.insert(frameMs, core:Step(opts.BudgetMs))
		if fed >= #records and core:IsIdle() then
			if opts.Dry == false or core:GetStats().PendingDry <= 0 then
				break
			end
		end
	end
	local wallMs = (os.clock() - started) * 1000
	local instancesAfter = countInstances()
	local stats = core:GetStats()
	local comparison = core:CompareWithGrid(grid)

	local sorted = table.clone(frameMs)
	table.sort(sorted)
	local sum = 0
	for _, ms in frameMs do
		sum += ms
	end
	local function percentile(p: number): number
		if #sorted == 0 then
			return 0
		end
		return sorted[math.clamp(math.ceil(#sorted * p), 1, #sorted)]
	end
	local lines = {
		string.format(
			"PaintVisualHarness: %d records on %d surfaces (%s quality%s), %d frames in %.0f ms wall",
			count,
			stats.Surfaces,
			opts.Quality or "High",
			if stats.Fallback == 1 then ", FALLBACK" else "",
			frames,
			wallMs
		),
		string.format(
			"frame ms: avg %.3f  p50 %.3f  p95 %.3f  max %.3f  (budget %s ms, steps over 1.25x budget: %d)",
			sum / math.max(1, #frameMs),
			percentile(0.5),
			percentile(0.95),
			percentile(1),
			if opts.BudgetMs then tostring(opts.BudgetMs) else "default",
			stats.StepsOverBudget
		),
		string.format(
			"stamps %d (instant %d, finalised early %d), entries %d, texels uploaded %d in %d calls, dry passes %d, pending dry %d",
			stats.Stamps,
			stats.StampsInstant,
			stats.StampsFinalisedEarly,
			stats.EntriesComposited,
			stats.TexelsFlushed,
			stats.FlushCalls,
			stats.DryPasses,
			stats.PendingDry
		),
		string.format(
			"phase max ms: intake %.2f playback %.2f evaluate %.2f dry %.2f flush %.2f | totals ms: %.0f / %.0f / %.0f / %.0f / %.0f",
			stats.IntakeMsMax,
			stats.PlaybackMsMax,
			stats.EvaluateMsMax,
			stats.DryMsMax,
			stats.FlushMsMax,
			stats.IntakeMsTotal,
			stats.PlaybackMsTotal,
			stats.EvaluateMsTotal,
			stats.DryMsTotal,
			stats.FlushMsTotal
		),
		string.format(
			"layout %.1f ms: %d pages, %.2f MB EditableImage, %.2f MB CPU buffers, density floor %.2f / wall %.2f texels/stud",
			layoutMs,
			stats.Pages,
			stats.ImageBytes / 1048576,
			stats.CpuBytes / 1048576,
			stats.FloorDensity,
			stats.WallDensity
		),
		string.format(
			"instances: %d before, %d after (+%d; textures %d, fallback plates %d); records without surface %d; drawable faces %d / %d",
			instancesBefore,
			instancesAfter,
			instancesAfter - instancesBefore,
			stats.Textures,
			stats.FallbackPlates,
			stats.RecordsNoSurface,
			stats.SurfacesDrawable,
			stats.Surfaces
		),
		Harness.FormatComparison(comparison),
	}
	return {
		Report = table.concat(lines, "\n"),
		Stats = stats,
		Frames = frames,
		FrameMs = frameMs,
		InstancesBefore = instancesBefore,
		InstancesAfter = instancesAfter,
		Surfaces = surfaces,
		Comparison = comparison,
	}
end

-- The renderer created by the last Run (for inspection), or nil.
function Harness.GetCore(): RendererCore.RendererCore?
	return activeCore
end

-- The gameplay grid of the last Run (fed the same records), or nil.
function Harness.GetGrid(): TurfGrid.TurfGrid?
	return activeGrid
end

-- Steps the last renderer for `seconds` of real time (lets fresh ink dry); yields.
function Harness.Settle(seconds: number): string
	local core = activeCore
	if core == nil then
		return "no renderer"
	end
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		core:Step()
		task.wait()
	end
	local stats = core:GetStats()
	return string.format("settled: dry passes %d, pending dry %d", stats.DryPasses, stats.PendingDry)
end

return Harness
