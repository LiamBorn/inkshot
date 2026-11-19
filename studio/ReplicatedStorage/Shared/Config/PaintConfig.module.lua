--!strict
--[[
	PaintConfig — every gameplay-paint number (TurfGrid, claim masks, queries, replication).

	Values follow INKWAVE @ 53b9aa3 (src/world/paint.js, src/world/level.js) converted at 4 studs per
	metre; see Documentation/PAINT_API.md and Reference/INKWAVE_Systems.md §1. The organic blob outline
	itself (INKWAVE blobWobble) is part of the shape definition and lives in Shared/Paint/PaintMath so
	gameplay and visuals share one implementation.
	Owner: Chat 04.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

return Immutable.deepFreeze({
	-- Grid ----------------------------------------------------------------------------------------
	CellSize = 1, -- target cell edge in studs; actual edge = SizeU / CellsU (cells tile a face exactly)
	PointsPerCell = 1 / 16, -- turf points per newly claimed cell (INKWAVE: 1 point per m^2 = 16 cells)
	MaxOwnerId = 255, -- owners are u8; 0 = neutral

	-- Surface kinds from the world normal's Y (PAINT_API §2) ------------------------------------------
	FloorMinNormalY = 0.96, -- ny >= this: Floor
	SlopeMinNormalY = 0.5, -- SlopeMinNormalY <= ny < FloorMinNormalY: Slope
	CeilingMaxNormalY = -0.5, -- ny <= this: Ceiling (never registered)
	ScoreableMinNormalY = 0.7, -- default Scoreable = ny > this (floors and ramps are turf, walls are not)
	WallFrameMaxAbsNormalY = 0.5, -- |ny| < this: wall frame (+V toward world up); else floor frame (+U toward +X)
	AxisSnapEpsilon = 1e-6, -- rotation components this close to 0 or +-1 are snapped (removes sin(pi) noise)
	AxisTieEpsilon = 1e-6, -- frame axis choice treats alignments closer than this as a tie (first axis wins)

	-- Dead cells: a cell whose centre, pushed out along the normal, lies inside another solid part.
	DeadCellProbeOffset = 0.24, -- studs (INKWAVE 0.06 m)

	-- Claim masks (PAINT_API §3) ----------------------------------------------------------------------
	MaxBehindDistance = 0.48, -- a face is accepted when -0.48 <= dn <= R (INKWAVE -0.12 m)
	MinFootprintRadius = 0.08, -- rr <= this claims nothing (INKWAVE 0.02 m)
	BlobEdgeThreshold = 0.97, -- Round: claimed when d / (rr * wobble) <= 0.97
	WobbleClip = 1.5, -- Round: cells farther than rr * 1.5 (after smear) are never claimed (INKWAVE WOB_MAX)
	WobbleLowerBound = 0.7, -- proven lower bound of the wobble (1 - 0.298) minus a margin; fast path only
	SmearBehindFactor = 0.25, -- stretched blobs compress the distance behind the centre by 1 + 0.25 * stretch
	MinProjectedDirection = 0.2, -- a direction whose in-face projection is shorter than this is ignored
	StripeHalfLength = 0.55, -- x footprint radius, along Direction (when Length is nil)
	StripeHalfWidth = 0.62, -- x footprint radius, across Direction
	StripeCorner = 0.1, -- x footprint radius
	StripeEdge = 0.03, -- claimed where the band SDF <= -StripeEdge * rr
	StripeExtentMargin = 0.05, -- x footprint radius, cell-loop margin around the band
	-- With a known impact Normal, faces BEHIND the impact point (dn < 0) that face away from it
	-- (dot < this) are skipped, so thin panels do not bleed ink through to their back face.
	BackFaceRejectDot = -0.5,

	-- Limits (validated at PaintService:Paint) --------------------------------------------------------
	MaxSplatRadius = 64, -- studs
	MaxStretch = 255 / 32, -- u8 at 1/32
	MaxStripeLength = 512, -- studs
	StretchStep = 1 / 32,
	LengthStep = 1 / 32,

	-- Queries (PAINT_API §4) ---------------------------------------------------------------------------
	DefaultQueryDistance = 1, -- GetOwnerAt maxDistance default, studs
	QueryNormalMinDot = 0.5, -- GetOwnerAt normal filter: face normal . normal >= this
	SurfaceNormalMinDot = 0.5, -- GetOwnerOnSurface: the part's face whose normal best matches, if >= this
	RegionStatsMaxPlaneDistance = 10, -- GetRegionStats: faces within this distance of the query point (INKWAVE 2.5 m)
	RegionStatsStride = 2, -- GetRegionStats samples every 2nd cell in u and v (INKWAVE)

	-- Broadphase ----------------------------------------------------------------------------------------
	BroadphaseCellSize = 16, -- studs, XZ spatial hash of surface AABBs (INKWAVE 4 m)
	LargeGridWarningCells = 2000000,

	-- Replication (PAINT_API §6, NETWORK §4) ------------------------------------------------------------
	MaxRecordsPerBatch = 256, -- a flush larger than this is split into several PaintSplatBatch messages
	TimeTicksPerSecond = 1024, -- SplatRecord.ServerTime resolution (exact binary fraction)
	ClientQueueLimit = 600, -- batches buffered by a client that is not in sync yet (~30 s at 20 Hz)
	LayoutRetryDelay = 0.5, -- seconds between client map re-registration attempts while the layout mismatches
	LayoutRetryLimit = 40,
	MismatchLogInterval = 10, -- seconds between client hash-mismatch warnings
})
