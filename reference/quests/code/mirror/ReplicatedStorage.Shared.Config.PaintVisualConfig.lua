--!strict
--[[
	PaintVisualConfig — every tunable of the client visual paint renderer (PaintRenderer).

	Visual only: nothing here may change gameplay. Units: studs, seconds, texels (EditableImage pixels).
	Shape numbers are INKWAVE @ 53b9aa3 (Documentation/Reference/INKWAVE_Systems.md §2) converted at
	4 studs per metre. Owner: Chat 05. Spec: Documentation/PAINT_API.md §7.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

return Immutable.deepFreeze({
	-- Scheduler budget per frame at High quality (ARCHITECTURE.md §13: client paint raster <= 2 ms/frame).
	-- Each quality level scales it with BudgetScale.
	FrameBudgetMs = 2,

	-- EditableImage limits: 1024 x 1024 max per image, 16 MB of editable images on phones.
	PageMaxSize = 1024,
	MaxEditableImageBytes = 16 * 1024 * 1024,
	PagePadding = 4, -- texels around every face rectangle (bilinear/mip bleed guard, ink wraps edges)

	-- Layout: densities are shrunk by DensityShrink until every face fits the page budget (INKWAVE x0.92).
	DensityShrink = 0.92,
	MaxPackAttempts = 40,
	MinDensity = 0.75, -- texels per stud; a layout that cannot reach this falls back to decals

	-- Quality tiers. Densities are texels per stud (floors denser than walls: turf is read from above).
	Quality = {
		High = {
			Rank = 3,
			MaxPages = 4,
			FloorDensity = 6.5,
			WallDensity = 5.5, -- walls are seen up close (wall swimming); 4.5 looked blocky at 10 studs
			BudgetScale = 1,
			Rays = true,
			Satellites = true,
			Spatter = true,
			Drips = true,
			Wet = true,
			Halo = true,
			Growth = true,
		},
		Medium = {
			Rank = 2,
			MaxPages = 2,
			FloorDensity = 4.5,
			WallDensity = 4,
			BudgetScale = 0.75,
			Rays = true,
			Satellites = true,
			Spatter = false,
			Drips = true,
			Wet = true,
			Halo = false,
			Growth = true,
		},
		Low = {
			Rank = 1,
			MaxPages = 1,
			FloorDensity = 3.5,
			WallDensity = 3,
			BudgetScale = 0.5,
			Rays = true,
			Satellites = false,
			Spatter = false,
			Drips = true,
			Wet = false,
			Halo = false,
			Growth = false,
		},
	},
	DefaultQualityDesktop = "High",
	DefaultQualityTouch = "Medium", -- touch-only devices (phones/tablets) until SettingsController says otherwise

	-- Visual splat kinds (INKWAVE paint.js REACH + kindShape): feature counts and quad reach in footprint radii.
	Kinds = {
		Shot = { Rays = 5, Satellites = 7, Spatter = 8, Drips = 3, Reach = 2.45, Big = false },
		Line = { Rays = 3, Satellites = 4, Spatter = 5, Drips = 2, Reach = 2.1, Big = false },
		Blast = { Rays = 7, Satellites = 9, Spatter = 10, Drips = 4, Reach = 2.7, Big = true },
		Bomb = { Rays = 10, Satellites = 12, Spatter = 14, Drips = 5, Reach = 2.75, Big = true },
		Trail = { Rays = 3, Satellites = 4, Spatter = 4, Drips = 2, Reach = 2.3, Big = false },
		Drop = { Rays = 2, Satellites = 2, Spatter = 0, Drips = 1, Reach = 1.9, Big = false },
		Roll = { Rays = 0, Satellites = 0, Spatter = 0, Drips = 0, Reach = 1.25, Big = false },
	},
	-- Kind inference from the record (records carry no kind): INKWAVE thresholds x 4 studs.
	KindThresholds = {
		LineStretch = 1, -- stretched with Stretch >= 1 -> Line (charger), else Shot
		BombRadius = 7.6,
		BlastRadius = 4.2,
		DropRadius = 1.2,
	},

	-- Face reach of the cosmetic features. Which faces a splat touches at all (-0.48 <= dn <= R, rr > 0.08, back
	-- faces of thin panels skipped, direction projection) uses PaintConfig's gameplay numbers, never copies.
	Faces = {
		StretchReach = 1.4, -- quad reach grows by 1.4 x stretch (INKWAVE)
		DripReach = 3.9, -- walls: drips run up to 3.9 footprint radii below the centre
		WallDripMinFall = 0.3, -- drips only where the sphere really hit the wall (rr / R > 0.3)
		SpatialCellStuds = 16, -- XZ hash cell for the face broadphase
	},

	-- Growth animation (INKWAVE §2.2). Durations use the record radius in studs.
	Growth = {
		BodyBaseSeconds = 0.085,
		BodySecondsPerStud = 0.01875, -- 0.075 s per metre
		BodyMaxExtraSeconds = 0.22,
		BodyStartScale = 0.4, -- the body floods out from 40 %
		BodyEaseExponent = 4, -- quartic ease-out
		BodyDoneTn = 1.75, -- droplets and spatter land until tn = 1.75
		RaySpeed = 1.4, -- rays reach full length at tn = 1 / 1.4
		DripBaseSeconds = 1.1,
		DripSecondsPerStud = 0.375, -- 1.5 s per metre
		DripMaxExtraSeconds = 2.2,
		DripExponent = 2.2, -- viscous: fast, then creeping
		BucketSeconds = 1 / 30, -- playback granularity
		MaxBucket = 255,
		InstantAfterSeconds = 0.75, -- records rendered later than this appear in their final state at once
	},

	-- Look.
	EdgeSoftnessTexels = 1.5, -- anti-aliased edge width
	BodyEdgeBiasTexels = 0.4, -- body outline pushed out by this much (x wobble): claimed cells always show ink
	Wet = {
		DrySeconds = 4.5, -- fresh window after the splat finished landing (INKWAVE "fresh" ~4.5 s)
		DryFactor = 0.9, -- dry ink = fresh (palette) colour x 0.9: satin, a touch deeper
	},
	Tone = {
		Min = 0.94, -- per-splat tone variation (INKWAVE 0.93 + 0.13 x tone)
		Range = 0.1,
	},
	Halo = {
		Alpha = 0.2, -- soft contact shadow just outside floor ink (onto bare surface only)
		WidthTexels = 2.5,
		Tint = 0.45, -- colour = (team x Tint + Lift) x Shade
		Lift = 0.3,
		Shade = 0.75,
	},

	-- Snapshot / quality rebuilds from the gameplay grid (1-stud cells upsampled to rounded blobs).
	Rebuild = {
		NoiseAmplitude = 0.16,
		NoiseCellStuds = 0.75,
		CellsPerSlice = 256, -- grid cells sampled per job slice
	},

	-- Scheduling priority: lower score first. score = distance x (visible ? 1 : OffscreenPenalty) / (1 + age x AgeBoost).
	Priority = {
		OffscreenPenalty = 4,
		AgeBoostPerSecond = 2,
		ViewConeMarginRadians = 0.2,
		RecordsPerStepMin = 4, -- always accept at least this many queued records per frame
		-- (Chat 37) the local player's ink and ink in view within UrgentStuds of the camera are urgent: their score
		-- is divided by UrgentFactor and they may run before older jobs of their face whose texels they do not
		-- touch (looked for up to PromoteScan jobs behind the face's head)
		UrgentFactor = 20,
		UrgentStuds = 70,
		PromoteScan = 256,
	},

	-- (Chat 37) Predicted ink of the local player's own shots (impacts and trail drips, visual only): drawn at
	-- once, reconciled with the confirmed records. A confirmed record of the local player's ink matches the
	-- closest unmatched prediction within Timeout seconds whose centre is within max(MatchStuds, MatchRadii x R)
	-- and whose radius ratio lies in [RadiusRatioMin, RadiusRatioMax] (the server jitters the radius); it then
	-- lands without growth. Unmatched predictions older than Timeout are repainted from the gameplay grid.
	Prediction = {
		Timeout = 1.5,
		MatchStuds = 1.0,
		MatchRadii = 0.35,
		RadiusRatioMin = 0.65,
		RadiusRatioMax = 1.55,
	},

	-- Level of detail: splats far from the camera, off screen, or queued behind a backlog of this many jobs skip
	-- the finest detail (satellite droplets, spatter). Rays, drips and the body are always drawn.
	Lod = {
		FarStuds = 160,
		BacklogJobs = 48,
		-- (Chat 37) splats off screen or farther than this are drawn lite: body only (no rays, droplets, spatter,
		-- wall drips, halo), at once and dry (no growth, no wet pass). 70 studs: on a small map (TestArena) all
		-- 16 combatants paint within 110 studs of the camera, and full detail there let the queue back up
		LiteStuds = 70,
		-- (Chat 37) behind a backlog of more than this many jobs every splat but the local player's predicted ink is
		-- drawn lite too, and above CatchUpJobs the frame budget is scaled by CatchUpBudgetScale until the queue is
		-- short again
		BacklogLiteJobs = 120,
		CatchUpJobs = 300,
		CatchUpBudgetScale = 1.5,
		-- (Chat 37) records that changed no cell (own ink over own ink) of the small drip kinds (Trail, Drop) are
		-- skipped even in view while more than this many jobs wait (a firing shooter's trail over its own ink)
		UnchangedDripJobs = 16,
	},

	-- Texture upload (WritePixelsBuffer) batching. Uploads run last in a frame, in the share of the budget the
	-- other phases leave them (ReserveShare is kept free for them), in chunks of at most MaxTexelsPerUpload so the
	-- deadline is checked often. Past the deadline a frame still uploads MinTexelsPerFrame (progress guarantee).
	Flush = {
		MaxTexelsPerFrame = 131072, -- ~1.4 ms of copy + WritePixelsBuffer (measured ~95 texels per microsecond)
		MaxTexelsPerUpload = 32768, -- ~0.35 ms per WritePixelsBuffer call
		MinTexelsPerFrame = 16384,
		ReserveShare = 0.2, -- of the frame budget, kept for uploads (record intake, evaluation, drying stop earlier)
		MaxRectsPerPage = 24,
	},

	WobbleTableMin = 32,
	WobbleTableMax = 256,

	-- Fallback when EditableImage is unavailable (published games need "Enable Mesh / Image APIs").
	Fallback = {
		PoolSize = 320, -- pooled plates, recycled oldest first
		Image = "rbxasset://textures/whiteCircle.png", -- ships with every client
		ImageFill = 0.98, -- the disc spans 98 % of the image
		PlateThickness = 0.05,
		PlateLift = 0.03, -- studs off the surface
		PlateLiftStep = 0.0015, -- newer plates sit slightly higher (newest on top)
		PlateLiftLayers = 40,
		MaxStampsPerFrame = 24,
		Lobes = 2, -- extra discs per splat for an organic outline
	},
})
