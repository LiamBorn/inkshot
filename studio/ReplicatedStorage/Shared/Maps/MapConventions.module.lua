--!strict
--[[
	MapConventions — the numbers and names behind the map authoring conventions.

	Every map model (ServerStorage.Maps.<MapId>) follows Documentation/MAP_AUTHORING.md. This module
	holds the values the validator, the builders and the specs share, so a convention lives in one
	place. Attribute names and tags come from Types/Keys; player-body and sea values come from
	PlayerConfig (Chat 03/08 own them) so the validator always checks against the live numbers.

	Folder names are listed here until the integrator adds them to Keys.Instances (requested in
	Documentation/handoffs/16-maps.md).

	Reference: INKWAVE @ 53b9aa3 (MIT, (c) 2026 Jayden Davis) — src/world/maps.js, src/world/level.js
	and HEAD build/check-maps.mjs; values converted at 4 studs per metre.
	Owner: Chat 16.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)
-- (audit 2026-11-12, shared#29) the paint thresholds below are PaintConfig's (they were copies)
local PaintConfig = require(script.Parent.Parent.Config.PaintConfig)

return Immutable.deepFreeze({
	-- Direct children of a map model.
	Folders = {
		Geometry = "Geometry", -- collidable level pieces (PaintSurface / NoPaint parts)
		Spawns = "Spawns", -- SpawnPoint pads
		Volumes = "Volumes", -- KillVolume and MapBounds markers
		Objectives = "Objectives", -- ObjectiveMarker parts/attachments (optional)
		BotNodes = "BotNodes", -- BotNode markers (optional)
		Decor = "Decor", -- non-colliding, non-query, NoPaint visuals: water surface, lamps, plants (optional)
		-- (2026-10-11, base forcefields) TeamForcefields.<TeamId>: field panels (tag BaseForcefield) and the protected
		-- zone (tag BaseZone) of each team's base; all non-colliding, non-query (Shared/Maps/BaseFields)
		TeamForcefields = "TeamForcefields",
		-- (2026-10-21, Top 3 show) Showcase: the match end's stage markers, invisible and never collidable or queried:
		-- Showcase.Top3 holds the announce spots (Shared/Maps/Top3Spots); MatchEndShow also reads MvpSpot / MvpCamera /
		-- LineupSpot / LineupCamera there
		Showcase = "Showcase",
	},
	RequiredFolders = { "Geometry", "Spawns", "Volumes" },
	OptionalFolders = { "Objectives", "BotNodes", "Decor" },
	-- (2026-10-11) optional feature folders the validator knows but MapKit.newMap does not create
	-- (2026-10-21) + Showcase (the Top 3 show's spots)
	FeatureFolders = { "TeamForcefields", "Showcase" },

	-- A MapId is the model name: a letter followed by letters, digits or underscores.
	MapIdPattern = "^%a[%w_]*$",
	ModeIdPattern = "^%a[%w_]*$",
	AllModes = "*",

	-- World frame every map is authored in (MapService clones maps in place, it never moves them).
	World = {
		StudsPerMeter = 4,
		FloorY = 0, -- top of the main deck/floor
		WaterSurfaceY = -6.4, -- INKWAVE waterY -1.6 m; the visible sea (decor only)
		-- The sea kill plane is PlayerConfig.SeaDeath.Height (-5.8 = INKWAVE fallDeathY -1.45 m).
		TeamAlphaSide = -1, -- Team 1 (Alpha) spawns at -Z, Team 2 (Bravo) at +Z (INKWAVE convention)
	},

	-- Spawn pads (INKWAVE: a 2.2 m radius pad disc on a deck top; barrier radius 4.2 m).
	SpawnPad = {
		Size = Vector3.new(17.6, 0.4, 17.6), -- thin enough for kids and squids to step on
		MinThickness = 0.25, -- > PAINT dead-cell probe (0.24) so the deck cells under the pad are dead
	},

	-- Limits enforced by MapValidator.
	Limits = {
		MaxRampAngle = 24, -- degrees; INKWAVE check-maps rule 5 (production maps: error; test maps: warning)
		WallMaxNormalY = PaintConfig.SlopeMinNormalY, -- |ny| below this is a wall (PAINT_API kinds; 0.5)
		TurfMinNormalY = PaintConfig.ScoreableMinNormalY, -- default Scoreable threshold (PAINT_API; 0.7)
		FloorMinNormalY = PaintConfig.FloorMinNormalY, -- PAINT_API Floor kind (0.96)
		TopSeparation = 0.32, -- overlapping solids' tops must differ by at least this (INKWAVE 0.08 m)
		PlaneTolerance = 0.05, -- coincident planes, touching parts
		BoundsTolerance = 0.05,
		SupportTolerance = 0.06, -- spawn pad bottom vs deck top
		MinPartSize = 0.05, -- any smaller dimension is degenerate
		SymmetryTolerance = 0.05, -- vertex match distance for 180-degree counterparts
		SpawnFacingMinDot = 0.5, -- pad LookVector vs direction to the map centre
		BotNodeMaxHeight = 6, -- a BotNode must sit at most this far above walkable ground
		BuriedSampleSpacing = 5, -- studs; INKWAVE _faceHidden samples every <= 1.25 m
		BuriedSampleInset = 0.2, -- INKWAVE 0.05 m
		BuriedSampleOffset = 0.12, -- INKWAVE 0.03 m off the face
	},

	-- Paint grid facts mirrored from PAINT_API §2 (used for cell statistics only).
	Paint = {
		CellSize = 1,
		DeadCellProbe = PaintConfig.DeadCellProbeOffset, -- (0.24)
		FaceNames = { "Top", "Bottom", "Front", "Back", "Left", "Right" },
	},

	-- Coarse reachability graph (INKWAVE nav @ 53b9aa3 thresholds, converted to studs).
	Reachability = {
		GridStep = 2, -- studs between columns (INKWAVE nav uses 1 m; finer here to catch narrow tops)
		HeightMerge = 0.6, -- walkable heights closer than this in one column are one node
		ClearanceHeights = { 1.28, 3.2, 5.6 }, -- probe heights above a node (0.32 / 0.8 / 1.4 m)
		ClearanceRing = 1.5, -- ring probe radius (INKWAVE 0.46 m; body radius 1.52 minus slack)
		WalkStep = 2, -- |dy| for a walk edge (0.5 m)
		JumpHeight = 5, -- highest jump edge (1.25 m)
		LookAhead = 6, -- studs scanned past an empty column for jump/climb/drop targets
		ClimbProbeHeight = 1.2, -- PlayerConfig.WallSwim.ProbeHeight
		MinReportNodes = 3, -- smaller unreachable patches are ignored (grid noise)
	},

	-- Budgets (Performance.* warnings). Tuned for a 4v4 stage on phones.
	Budgets = {
		MaxParts = 2500,
		MaxPaintFaces = 900,
		MaxPaintCells = 300000,
	},
})
