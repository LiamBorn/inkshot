--!strict
--[[
	RendererCore — one visual paint renderer instance (the PaintRenderer unit owns one; the DevTools harness and
	tests create their own).

	Pipeline per confirmed SplatRecord (PAINT_API.md §7):
	  record queue --(face selection, budgeted)--> one stamp per face the splat reaches
	  --(PaintRenderScheduler lanes: one FIFO per face, nearest/visible first)--> SplatGenerator entries
	  --(playback: growth animation by arrival bucket)--> SurfaceCanvas composite --> dirty rects
	  --(Flush: WritePixelsBuffer, texel budget)--> EditableImage pages shown by one Texture per face.
	Fresh ink dries (one colour pass) DrySeconds after it finished landing. Everything runs inside Step(budget);
	gameplay never waits for any of it. If EditableImages are unavailable, DecalFallback draws instead.

	Owner: Chat 05 (private helper of PaintRenderer).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local TurfGrid = require(ReplicatedStorage.Shared.Paint.TurfGrid)

local AtlasLayout = require(script.Parent.AtlasLayout)
local DecalFallback = require(script.Parent.DecalFallback)
local GridRebuild = require(script.Parent.GridRebuild)
local Scheduler = require(script.Parent.PaintRenderScheduler)
local SplatGenerator = require(script.Parent.SplatGenerator)
local SplatShape = require(script.Parent.SplatShape)
local SurfaceCanvas = require(script.Parent.SurfaceCanvas)

type PaintSurface = PaintTypes.PaintSurface
type SplatRecord = PaintTypes.SplatRecord

export type QualityName = "Low" | "Medium" | "High"

type QualitySettings = {
	Rank: number,
	MaxPages: number,
	FloorDensity: number,
	WallDensity: number,
	BudgetScale: number,
	Rays: boolean,
	Satellites: boolean,
	Spatter: boolean,
	Drips: boolean,
	Wet: boolean,
	Halo: boolean,
	Growth: boolean,
}

export type CoreOptions = {
	Quality: QualityName?,
	UseImages: boolean?, -- false = CPU-only canvases (unit tests); default true
	ForceFallback: boolean?,
	FallbackParent: Instance?,
	PaletteRoot: Instance?, -- where the PaintOwners folder lives (default ReplicatedStorage)
	Warn: ((message: string) -> ())?,
	Clock: (() -> number)?, -- animation clock (default os.clock); budgets always use os.clock
	IgnoreCamera: boolean?, -- treat everything as visible (tests / worst-case measurements)
	ServerClock: (() -> number)?, -- (Chat 37) server time for the paint latency statistics (default GetServerTimeNow)
	View: (() -> Scheduler.View?)?, -- (Chat 37) tests: the camera view (default: Workspace.CurrentCamera)
}

type SurfaceInfo = {
	Surface: PaintSurface,
	Key: number,
	IsWall: boolean,
	IsFloor: boolean,
	Origin: Vector3,
	U: Vector3,
	V: Vector3,
	Normal: Vector3,
	Center: Vector3,
	BoundRadius: number,
	AabbMin: Vector3,
	AabbMax: Vector3,
	Axes: AtlasLayout.TextureAxes?,
	Placement: AtlasLayout.Placement?,
	Transform: AtlasLayout.FaceTransform?,
	Visit: number,
}

type Stamp = {
	Info: SurfaceInfo,
	Page: number,
	Job: SplatGenerator.StampJob,
	Owner: number,
	Color: SurfaceCanvas.InkColor,
	StampByte: number,
	Erase: boolean,
	Wet: boolean,
	Cursor: number,
	Start: number,
	Arrived: number,
	Position: Vector3,
	Instant: boolean,
	Decided: boolean,
	Queued: QueuedRecord?, -- (Chat 37) the record it draws (latency statistics)
	Predicted: boolean?, -- (Chat 37) the local player's predicted ink (never drawn lite)
	Urgent: boolean?, -- (Chat 37) in view near the camera at intake (full detail even behind a backlog)
	Cancelled: boolean?, -- (Chat 37) an unconfirmed prediction expired before it was drawn: skip it
	Rect: Scheduler.Rect?, -- (Chat 37) the texels it may write (scheduling; repaints of expired predictions)
}

type DryItem = {
	Stamp: Stamp,
	Due: number,
	Cursor: number,
}

type QueuedRecord = {
	Record: SplatRecord,
	Arrived: number,
	-- (Chat 37) latency statistics: server paint -> arrival (s), the local player's own ink, near the camera at
	-- arrival, and when its first texels reached the canvas (nil = not yet; -1 = composited this step)
	Lag: number,
	Own: boolean,
	Near: boolean,
	DrawnAt: number?,
	Predicted: boolean?, -- (Chat 37) a visual-only prediction of the local player's ink (PredictRecord)
	Prediction: Prediction?, -- (Chat 37) the prediction a predicted record belongs to
	Confirms: boolean?, -- (Chat 37) a confirmed record that matched a prediction (already visible: no growth)
	-- (Chat 37) the replica grid says it changed no cell's owner (the painter's ink over its own ink): when nobody
	-- sees it (off screen or far) it is not drawn at all - the ink there already has its colour
	Unchanged: boolean?,
}

-- (Chat 37) One predicted splat of the local player and the stamps drawn for it.
type Prediction = {
	Record: SplatRecord,
	Created: number,
	Stamps: { Stamp },
	Matched: boolean,
}

export type GridSampler = GridRebuild.CellSampler
export type GridBulkSampler = GridRebuild.BulkSampler

local GROWTH = PaintVisualConfig.Growth
local FACES = PaintVisualConfig.Faces
local PREDICTION = PaintVisualConfig.Prediction
-- Face acceptance uses the gameplay claim's own numbers (PAINT_API.md §3), so a splat is drawn on exactly the
-- faces the grid can claim (plus nearby faces its cosmetic features reach).
local BEHIND = PaintConfig.MaxBehindDistance
local MIN_FOOTPRINT = PaintConfig.MinFootprintRadius
local MIN_PROJECTED = PaintConfig.MinProjectedDirection
local BACKFACE_DOT = PaintConfig.BackFaceRejectDot
local WOBBLE_CLIP = PaintConfig.WobbleClip
local STRIPE_HALF_LENGTH = PaintConfig.StripeHalfLength
local STRIPE_HALF_WIDTH = PaintConfig.StripeHalfWidth
local STRIPE_CORNER = PaintConfig.StripeCorner
local STRIPE_MARGIN = PaintConfig.StripeExtentMargin
local QUALITY = PaintVisualConfig.Quality :: { [string]: QualitySettings }
local PADDING = PaintVisualConfig.PagePadding
local LOD = PaintVisualConfig.Lod
local FLUSH = PaintVisualConfig.Flush
local MAX_DRY_QUEUE = 800
local PLAYBACK_SLICE = 8192 -- entries composited per stamp per frame at most
local DRY_SLICE = 2048 -- entries dried per slice (deadline checked between slices)
local RECT_MARGIN_TEXELS = 4 -- (Chat 37) soft edge + halo + rounding around a stamp's scheduling rect
local LATENCY_SAMPLES = 4096 -- (Chat 37) drawn records kept for the latency statistics
local LATENCY_NEAR_STUDS = 80 -- (Chat 37) "near the camera" in the latency statistics
local OWN_RECENT = 2048 -- (Chat 37) the local player's (team's) last drawn records kept for shot timelines

local RendererCore = {}
RendererCore.__index = RendererCore

export type RendererCore = typeof(setmetatable(
	{} :: {
		_quality: QualitySettings,
		_qualityName: QualityName,
		_useImages: boolean,
		_forceFallback: boolean,
		_imageError: string?, -- EditableImages were refused at runtime (upload failed): decals from then on
		_fallbackParent: Instance?,
		_paletteRoot: Instance,
		_warn: (message: string) -> (),
		_warned: { [string]: boolean },
		_clock: () -> number,
		_ignoreCamera: boolean,
		_surfaces: { PaintSurface },
		_infos: { SurfaceInfo },
		_infoByKey: { [number]: SurfaceInfo },
		_hash: { [number]: { SurfaceInfo } },
		_visit: number,
		_canvas: SurfaceCanvas.SurfaceCanvas?,
		_pack: AtlasLayout.PackResult?,
		_fallback: DecalFallback.DecalFallback?,
		_scheduler: Scheduler.Scheduler,
		_records: { QueuedRecord },
		_recordHead: number,
		_active: { Stamp },
		_playbackOffset: number,
		_activeBySurface: { [number]: { [Stamp]: boolean } },
		_dry: { DryItem },
		_dryHead: number,
		_gridSampler: GridSampler?,
		_gridBulk: GridBulkSampler?,
		_view: Scheduler.View?,
		_stats: { [string]: number },
		_destroyed: boolean,
		-- (Chat 37) paint latency statistics
		_serverClock: () -> number,
		_localOwner: number,
		_drawnPending: { QueuedRecord },
		_latQueue: { number },
		_latTotal: { number },
		_latKind: { number },
		_latCursor: number,
		_ownRecent: { { Position: Vector3, Radius: number, ServerTime: number, Arrived: number, DrawnAt: number, Predicted: boolean } },
		_ownCursor: number,
		-- (Chat 37) predicted ink
		_predictedQueue: { QueuedRecord },
		_predictions: { Prediction },
		_predLag: { number }, -- ms from a prediction to its confirmed record's arrival
		_predCursor: number,
		_viewProvider: (() -> Scheduler.View?)?,
	},
	RendererCore
))

local log = Log.new("PaintRenderer")

local function defaultWarn(message: string)
	log:Warn("%s", message)
end

function RendererCore.new(options: CoreOptions?): RendererCore
	local opts: CoreOptions = options or {}
	local qualityName: QualityName = opts.Quality or "High"
	if QUALITY[qualityName] == nil then
		error(string.format("RendererCore.new: unknown quality %q", tostring(qualityName)), 2)
	end
	local self = setmetatable({
		_quality = QUALITY[qualityName],
		_qualityName = qualityName,
		_useImages = opts.UseImages ~= false,
		_forceFallback = opts.ForceFallback == true,
		_imageError = nil,
		_fallbackParent = opts.FallbackParent,
		_paletteRoot = opts.PaletteRoot or ReplicatedStorage,
		_warn = opts.Warn or defaultWarn,
		_warned = {},
		_clock = opts.Clock or os.clock,
		_ignoreCamera = opts.IgnoreCamera == true,
		_surfaces = {},
		_infos = {},
		_infoByKey = {},
		_hash = {},
		_visit = 0,
		_canvas = nil,
		_pack = nil,
		_fallback = nil,
		_scheduler = Scheduler.new(),
		_records = {},
		_recordHead = 1,
		_active = {},
		_playbackOffset = 0,
		_activeBySurface = {},
		_dry = {},
		_dryHead = 1,
		_gridSampler = nil,
		_gridBulk = nil,
		_view = nil,
		_stats = {
			RecordsReceived = 0,
			RecordsRejected = 0,
			RecordsNoSurface = 0,
			Stamps = 0,
			StampsInstant = 0,
			StampsFinalisedEarly = 0,
			EntriesComposited = 0,
			DryPasses = 0,
			Rebuilds = 0,
			Steps = 0,
			StepMsLast = 0,
			StepMsAvg = 0,
			StepMsTotal = 0,
			TimedSteps = 0,
			StepMsMax = 0,
			StepsOverBudget = 0,
			FallbackStamps = 0,
			StampsSimplified = 0,
			StampsLite = 0, -- (Chat 37) off-screen / far: body only, instant, dry
			StampsUrgent = 0, -- (Chat 37) predicted or near-and-visible stamps
			PredictedRecords = 0, -- (Chat 37) predicted splats of the local player
			PredictionsMatched = 0, -- confirmed by a server record
			PredictionsExpired = 0, -- never confirmed: repainted from the grid
			Repaints = 0, -- rect repaints from the grid
			CatchUpSteps = 0, -- (Chat 37) steps that ran with the catch-up budget (backlog > Lod.CatchUpJobs)
			RecordsSkippedUnchanged = 0, -- (Chat 37) own ink over own ink out of sight: not drawn
			RunDecideMs = 0, -- (Chat 37) the Evaluate phase split: stamp decisions, SplatGenerator, playback start
			RunEvaluateMs = 0,
			RunBeginMs = 0,
			LayoutMs = 0,
			IntakeMsMax = 0,
			PlaybackMsMax = 0,
			EvaluateMsMax = 0,
			DryMsMax = 0,
			FlushMsMax = 0,
			IntakeMsTotal = 0,
			PlaybackMsTotal = 0,
			EvaluateMsTotal = 0,
			DryMsTotal = 0,
			FlushMsTotal = 0,
		},
		_destroyed = false,
		_serverClock = opts.ServerClock or function(): number
			return Workspace:GetServerTimeNow()
		end,
		_localOwner = 0,
		_drawnPending = {},
		_latQueue = {},
		_latTotal = {},
		_latKind = {},
		_latCursor = 0,
		_ownRecent = {},
		_ownCursor = 0,
		_predictedQueue = {},
		_predictions = {},
		_predLag = {},
		_predCursor = 0,
		_viewProvider = opts.View,
	}, RendererCore)
	return self
end

local function warnOnce(self: RendererCore, key: string, message: string)
	if not self._warned[key] then
		self._warned[key] = true
		self._warn(message)
	end
end

------------------------------------------------------------------------------------------------
-- Colours
------------------------------------------------------------------------------------------------

--[[
	Owner colour from ReplicatedStorage.PaintOwners.<OwnerId> (Color3Value, written by TeamService). Until that
	exists (bare Studio runs), owners 1 and 2 use TeamConfig's default palette and others its free-for-all colours.
]]
function RendererCore.GetOwnerColor(self: RendererCore, ownerId: number): Color3
	local folder = self._paletteRoot:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	if folder then
		local value = folder:FindFirstChild(tostring(ownerId))
		if value and value:IsA("Color3Value") then
			return value.Value
		end
	end
	if ownerId == 1 or ownerId == 2 then
		for _, palette in TeamConfig.Palettes do
			if palette.Id == TeamConfig.DefaultPaletteId then
				return palette.Colors[ownerId]
			end
		end
	end
	local colors = TeamConfig.FreeForAllColors
	return colors[((math.max(ownerId, 1) - 1) % #colors) + 1]
end

local function to255(value: number): number
	return math.clamp(math.floor(value * 255 + 0.5), 0, 255)
end

local function inkColor(self: RendererCore, ownerId: number, tone: number, fresh: boolean): SurfaceCanvas.InkColor
	local color = self:GetOwnerColor(ownerId)
	local factor = tone * (if fresh then 1 else PaintVisualConfig.Wet.DryFactor)
	local halo = PaintVisualConfig.Halo
	return {
		R = to255(color.R * factor),
		G = to255(color.G * factor),
		B = to255(color.B * factor),
		HaloR = to255((color.R * halo.Tint + halo.Lift) * halo.Shade),
		HaloG = to255((color.G * halo.Tint + halo.Lift) * halo.Shade),
		HaloB = to255((color.B * halo.Tint + halo.Lift) * halo.Shade),
	}
end

------------------------------------------------------------------------------------------------
-- Surfaces and layout
------------------------------------------------------------------------------------------------

local function hashKey(cx: number, cz: number): number
	return (cx + 32768) * 65536 + (cz + 32768)
end

local function buildInfo(surface: PaintSurface): SurfaceInfo
	local frame = surface.Frame
	local u, v = frame.RightVector, frame.UpVector
	local origin = frame.Position
	local corners = {
		origin,
		origin + u * surface.SizeU,
		origin + v * surface.SizeV,
		origin + u * surface.SizeU + v * surface.SizeV,
	}
	local minV, maxV = corners[1], corners[1]
	for _, corner in corners do
		minV = minV:Min(corner)
		maxV = maxV:Max(corner)
	end
	local isWall = surface.Kind == "Wall"
	return {
		Surface = surface,
		Key = surface.Id,
		IsWall = isWall,
		IsFloor = surface.Kind == "Floor" or surface.Kind == "Slope",
		Origin = origin,
		U = u,
		V = v,
		Normal = surface.Normal,
		Center = origin + u * (surface.SizeU / 2) + v * (surface.SizeV / 2),
		BoundRadius = math.sqrt(surface.SizeU ^ 2 + surface.SizeV ^ 2) / 2,
		AabbMin = minV,
		AabbMax = maxV,
		Axes = AtlasLayout.textureAxes(surface.Part, surface.Face),
		Placement = nil,
		Transform = nil,
		Visit = 0,
	}
end

local function destroyCanvas(self: RendererCore)
	if self._canvas then
		self._canvas:Destroy()
		self._canvas = nil
	end
	if self._fallback then
		self._fallback:Destroy()
		self._fallback = nil
	end
	self._pack = nil
end

local function clearWork(self: RendererCore)
	self._scheduler:Clear()
	table.clear(self._records)
	self._recordHead = 1
	table.clear(self._active)
	table.clear(self._activeBySurface)
	table.clear(self._dry)
	self._dryHead = 1
	table.clear(self._drawnPending)
	table.clear(self._predictedQueue)
	table.clear(self._predictions)
end

local function enterFallback(self: RendererCore, reason: string)
	if self._canvas then
		self._canvas:Destroy()
		self._canvas = nil
	end
	if self._fallback == nil then
		self._fallback = DecalFallback.new(self._fallbackParent)
	end
	warnOnce(self, "fallback:" .. reason, "EditableImage unavailable (" .. reason .. "); using the pooled-decal fallback")
end

local function buildLayout(self: RendererCore)
	local started = os.clock()
	local quality = self._quality
	local faces: { AtlasLayout.FaceInput } = {}
	for _, info in self._infos do
		local axes = info.Axes
		if axes then
			table.insert(faces, {
				Id = info.Key,
				TexWidth = axes.Width,
				TexHeight = axes.Height,
				Density = if info.IsWall then quality.WallDensity else quality.FloorDensity,
			})
		end
	end
	if self._forceFallback then
		enterFallback(self, "forced")
		return
	end
	if self._imageError then
		enterFallback(self, self._imageError :: string)
		return
	end
	if #faces == 0 then
		return
	end
	local maxPages = quality.MaxPages
	while maxPages >= 1 do
		local pack = AtlasLayout.pack(faces, {
			PageMaxSize = PaintVisualConfig.PageMaxSize,
			MaxPages = maxPages,
			Padding = PADDING,
			Shrink = PaintVisualConfig.DensityShrink,
			MaxAttempts = PaintVisualConfig.MaxPackAttempts,
			MinDensity = PaintVisualConfig.MinDensity,
		})
		if pack == nil then
			enterFallback(self, "the map does not fit the texture budget")
			return
		end
		local canvas, created, reason = SurfaceCanvas.new(pack.Pages, self._useImages)
		if canvas then
			self._canvas = canvas
			self._pack = pack
			for _, id in pack.Unplaced do
				warnOnce(self, "unplaced:" .. id, string.format("surface %d is too large for a paint page; not drawn", id))
			end
			for _, info in self._infos do
				local placement = pack.Placements[info.Key]
				local axes = info.Axes
				if placement and axes then
					local surface = info.Surface
					local transform, why =
						AtlasLayout.faceTransform(surface.Frame, surface.SizeU, surface.SizeV, axes, placement, PADDING)
					if transform then
						info.Placement = placement
						info.Transform = transform
					else
						warnOnce(
							self,
							"transform:" .. info.Key,
							string.format("surface %d (%s) skipped: %s", info.Key, surface.Part:GetFullName(), tostring(why))
						)
					end
				end
			end
			self._stats.LayoutMs = (os.clock() - started) * 1000
			return
		end
		if created < 1 then
			enterFallback(self, reason or "creation failed")
			return
		end
		maxPages = math.min(maxPages - 1, created)
	end
	enterFallback(self, "no page could be created")
end

local function buildHash(self: RendererCore)
	table.clear(self._hash)
	local cell = FACES.SpatialCellStuds
	for _, info in self._infos do
		local x0 = math.floor(info.AabbMin.X / cell)
		local x1 = math.floor(info.AabbMax.X / cell)
		local z0 = math.floor(info.AabbMin.Z / cell)
		local z1 = math.floor(info.AabbMax.Z / cell)
		for cx = x0, x1 do
			for cz = z0, z1 do
				local key = hashKey(cx, cz)
				local bucket = self._hash[key]
				if bucket == nil then
					bucket = {}
					self._hash[key] = bucket
				end
				table.insert(bucket, info)
			end
		end
		self._scheduler:SetLaneFocus(info.Key, info.Center, info.BoundRadius)
	end
end

--[[
	Replaces the registered surfaces (a map load or a quality relayout). Clears all visual paint; call
	RebuildFromGrid afterwards to redraw existing gameplay paint.
]]
function RendererCore.SetSurfaces(self: RendererCore, surfaces: { PaintSurface })
	if type(surfaces) ~= "table" then
		error("RendererCore:SetSurfaces: surfaces must be an array of PaintSurface", 2)
	end
	clearWork(self)
	destroyCanvas(self)
	self._surfaces = surfaces
	table.clear(self._infos)
	table.clear(self._infoByKey)
	for _, surface in surfaces do
		if surface.Kind == "Ceiling" then
			continue
		end
		local info = buildInfo(surface)
		if info.Axes == nil then
			warnOnce(
				self,
				"shape:" .. surface.Id,
				string.format("surface %d (%s %s) is not a supported face; not drawn", surface.Id, surface.Part:GetFullName(), surface.Face.Name)
			)
		end
		table.insert(self._infos, info)
		self._infoByKey[info.Key] = info
	end
	buildLayout(self)
	buildHash(self)
end

function RendererCore.GetSurfaceCount(self: RendererCore): number
	return #self._infos
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isFiniteVector(value: any): boolean
	return typeof(value) == "Vector3" and isFiniteNumber(value.X) and isFiniteNumber(value.Y) and isFiniteNumber(value.Z)
end

-- Boundary validation of a SplatRecord. Returns false and the reason for malformed records.
function RendererCore.ValidateRecord(record: any): (boolean, string?)
	if type(record) ~= "table" then
		return false, "record must be a table"
	end
	if not isFiniteVector(record.Position) then
		return false, "Position must be a finite Vector3"
	end
	if not isFiniteNumber(record.Radius) or record.Radius <= 0 or record.Radius > 512 then
		return false, "Radius must be in (0, 512]"
	end
	if not isFiniteNumber(record.OwnerId) or record.OwnerId < 0 or record.OwnerId > 255 or record.OwnerId % 1 ~= 0 then
		return false, "OwnerId must be an integer 0..255"
	end
	if not isFiniteNumber(record.Seed) or record.Seed < 0 or record.Seed > 65535 then
		return false, "Seed must be 0..65535"
	end
	if record.Shape ~= "Round" and record.Shape ~= "Stripe" then
		return false, "Shape must be Round or Stripe"
	end
	if not isFiniteNumber(record.Stretch) or record.Stretch < 0 then
		return false, "Stretch must be a finite number >= 0"
	end
	if record.Direction ~= nil and not isFiniteVector(record.Direction) then
		return false, "Direction must be a finite Vector3 or nil"
	end
	if record.Normal ~= nil and not isFiniteVector(record.Normal) then
		return false, "Normal must be a finite Vector3 or nil"
	end
	if record.Length ~= nil and (not isFiniteNumber(record.Length) or record.Length <= 0) then
		return false, "Length must be a positive number or nil"
	end
	return true, nil
end

local matchPrediction: (self: RendererCore, record: SplatRecord, now: number) -> Prediction?

--[[
	Queues a confirmed record for drawing (budgeted in Step). Errors on malformed records.
]]
function RendererCore.ApplyRecord(self: RendererCore, record: SplatRecord, changedCells: number?)
	local ok, reason = RendererCore.ValidateRecord(record)
	if not ok then
		self._stats.RecordsRejected += 1
		error("PaintRenderer:ApplyRecord: " .. tostring(reason), 2)
	end
	self._stats.RecordsReceived += 1
	local view = self._view
	local now = self._clock()
	local queued: QueuedRecord = {
		Record = record,
		Arrived = now,
		Lag = math.max(0, self._serverClock() - record.ServerTime),
		Own = record.OwnerId ~= 0 and record.OwnerId == self._localOwner,
		Near = view == nil or (record.Position - view.Position).Magnitude < LATENCY_NEAR_STUDS,
		DrawnAt = nil,
		Unchanged = changedCells == 0,
	}
	-- (Chat 37) the confirmed copy of a predicted splat: already visible, so it lands without growth
	if queued.Own and #self._predictions > 0 then
		local prediction = matchPrediction(self, record, now)
		if prediction ~= nil then
			prediction.Matched = true
			queued.Confirms = true
			self._stats.PredictionsMatched += 1
			local cursor = self._predCursor % LATENCY_SAMPLES + 1
			self._predCursor = cursor
			self._predLag[cursor] = (now - prediction.Created) * 1000
		end
	end
	table.insert(self._records, queued)
end

------------------------------------------------------------------------------------------------
-- (Chat 37) Predicted ink of the local player's own shots (visual only)
------------------------------------------------------------------------------------------------

--[[
	A predicted splat: the local player's shot hit the world (or dropped a trail drip) on this client; the server's
	record of it arrives a round trip + a paint batch later. Drawn at once with top priority; reconciled with the
	confirmed records: a confirmed own record that matches it (same ink, close position and radius, within
	Prediction.Timeout) lands without growth over it; a prediction nobody confirms (the server's round hit a body,
	the shot was refused) is repainted from the gameplay grid. Gameplay never reads any of it.
]]
function RendererCore.PredictRecord(self: RendererCore, record: SplatRecord)
	local ok, reason = RendererCore.ValidateRecord(record)
	if not ok then
		error("RendererCore:PredictRecord: " .. tostring(reason), 2)
	end
	if self._fallback ~= nil or self._canvas == nil or #self._infos == 0 then
		return -- decals (or no layout yet): only confirmed records draw
	end
	local now = self._clock()
	local prediction: Prediction = { Record = record, Created = now, Stamps = {}, Matched = false }
	local queued: QueuedRecord = {
		Record = record,
		Arrived = now,
		Lag = 0,
		Own = true,
		Near = true,
		DrawnAt = nil,
		Predicted = true,
		Prediction = prediction,
	}
	table.insert(self._predictions, prediction)
	table.insert(self._predictedQueue, queued)
	self._stats.PredictedRecords += 1
end

-- The oldest unmatched prediction this confirmed record of the local player's ink stands for, or nil.
function matchPrediction(self: RendererCore, record: SplatRecord, now: number): Prediction?
	local best: Prediction? = nil
	local bestDistance = math.huge
	local window = PREDICTION.Timeout
	for _, prediction in self._predictions do
		if prediction.Matched or now - prediction.Created > window then
			continue
		end
		local predicted = prediction.Record
		if predicted.Shape ~= record.Shape or predicted.OwnerId ~= record.OwnerId then
			continue
		end
		local ratio = record.Radius / predicted.Radius
		if ratio < PREDICTION.RadiusRatioMin or ratio > PREDICTION.RadiusRatioMax then
			continue
		end
		local distance = (record.Position - predicted.Position).Magnitude
		if distance <= math.max(PREDICTION.MatchStuds, PREDICTION.MatchRadii * record.Radius) and distance < bestDistance then
			best, bestDistance = prediction, distance
		end
	end
	return best
end

------------------------------------------------------------------------------------------------
-- (Chat 37) Paint latency statistics: server paint -> arrival -> first texels on the canvas (uploaded by the
-- flush at the end of the same Step). Always on: a few field writes per record.
------------------------------------------------------------------------------------------------

-- The stamp's first texels were composited: its record counts as drawn at the end of this Step.
local function markDrawn(self: RendererCore, stamp: Stamp)
	local queued = stamp.Queued
	if queued ~= nil and queued.DrawnAt == nil then
		queued.DrawnAt = -1
		table.insert(self._drawnPending, queued)
	end
end

local function settleDrawn(self: RendererCore)
	local pending = self._drawnPending
	if #pending == 0 then
		return
	end
	local now = self._clock()
	for _, queued in pending do
		queued.DrawnAt = now
		local cursor = self._latCursor % LATENCY_SAMPLES + 1
		self._latCursor = cursor
		local queueMs = (now - queued.Arrived) * 1000
		self._latQueue[cursor] = queueMs
		self._latTotal[cursor] = queueMs + queued.Lag * 1000
		self._latKind[cursor] = if queued.Own then 1 elseif queued.Near then 2 else 3
		if queued.Own then
			-- the local player's (team's) last drawn records: a ring for shot timelines in Studio diagnostics
			local ownCursor = self._ownCursor % OWN_RECENT + 1
			self._ownCursor = ownCursor
			self._ownRecent[ownCursor] = {
				Position = queued.Record.Position,
				Radius = queued.Record.Radius,
				ServerTime = queued.Record.ServerTime,
				Arrived = queued.Arrived,
				DrawnAt = now,
				Predicted = queued.Predicted == true,
			}
		end
	end
	table.clear(pending)
end

-- Records drawn on the canvas are owned by the local player when their OwnerId is this (0 = none).
function RendererCore.SetLocalOwner(self: RendererCore, ownerId: number)
	self._localOwner = if type(ownerId) == "number" then ownerId else 0
end

local function distribution(values: { number }): { [string]: number }
	local count = #values
	if count == 0 then
		return { Count = 0, Avg = 0, P50 = 0, P95 = 0, Max = 0 }
	end
	table.sort(values)
	local total = 0
	for _, value in values do
		total += value
	end
	return {
		Count = count,
		Avg = total / count,
		P50 = values[math.max(1, math.ceil(count * 0.5))],
		P95 = values[math.max(1, math.ceil(count * 0.95))],
		Max = values[count],
	}
end

--[[
	Latency of the last LATENCY_SAMPLES drawn records (ms): Queue = arrival -> first texels on the canvas,
	Total = server paint -> first texels (adds the batching and network delay). Split: Own (the local player's
	ink), Near (others within LATENCY_NEAR_STUDS of the camera at arrival), Far. Plus the current backlog.
	`reset` clears the samples afterwards.
]]
function RendererCore.GetLatency(self: RendererCore, reset: boolean?): { [string]: any }
	local groups: { [string]: { Queue: { number }, Total: { number } } } = {
		All = { Queue = {}, Total = {} },
		Own = { Queue = {}, Total = {} },
		Near = { Queue = {}, Total = {} },
		Far = { Queue = {}, Total = {} },
	}
	local names = { "Own", "Near", "Far" }
	for index, queueMs in self._latQueue do
		local group = groups[names[self._latKind[index]]]
		table.insert(group.Queue, queueMs)
		table.insert(group.Total, self._latTotal[index])
		table.insert(groups.All.Queue, queueMs)
		table.insert(groups.All.Total, self._latTotal[index])
	end
	local result: { [string]: any } = {
		Backlog = {
			Records = #self._records - self._recordHead + 1,
			Jobs = self._scheduler:Pending(),
			Active = #self._active,
			Dry = #self._dry - self._dryHead + 1,
		},
	}
	for name, group in groups do
		result[name] = { Queue = distribution(group.Queue), Total = distribution(group.Total) }
	end
	local recent = {}
	local ring = self._ownRecent
	local count = #ring
	for k = 1, count do
		-- oldest first (the ring's next slot holds the oldest entry once it wrapped)
		table.insert(recent, ring[(self._ownCursor + k - 1) % count + 1])
	end
	result.OwnRecent = recent
	-- (Chat 37) predictions: how long after a predicted splat its confirmed record arrived (ms)
	result.PredictionToConfirmed = distribution(table.clone(self._predLag))
	result.Predictions = {
		Predicted = self._stats.PredictedRecords,
		Matched = self._stats.PredictionsMatched,
		Expired = self._stats.PredictionsExpired,
		Pending = #self._predictions,
	}
	if reset then
		table.clear(self._latQueue)
		table.clear(self._latTotal)
		table.clear(self._latKind)
		self._latCursor = 0
		table.clear(self._ownRecent)
		self._ownCursor = 0
		table.clear(self._predLag)
		self._predCursor = 0
	end
	return result
end

local function stampByteAt(now: number): number
	return math.floor(now * 16) % 255 + 1
end

type Selection = {
	Info: SurfaceInfo,
	Footprint: number,
	Lu: number,
	Lv: number,
	StretchU: number,
	StretchV: number,
	Stretch: number,
}

--[[
	Faces a record reaches, with the per-face footprint (INKWAVE paint.js splat()). Acceptance is the gameplay
	grid's (TurfGrid faceFootprint): -0.48 <= dn <= R, rr = sqrt(R^2 - dn^2) > 0.08, and with a known impact
	normal the back face of a thin panel behind the impact is skipped. The drawn quad then reaches further than
	the claim (rays, droplets, drips), so a face next to the claimed area can receive cosmetic ink.
]]
local function selectFaces(self: RendererCore, record: SplatRecord, kind: SplatShape.KindName): { Selection }
	local info = SplatShape.kindInfo(kind)
	local radius = record.Radius
	local position = record.Position
	local direction = record.Direction
	local hasDirection = direction ~= nil and direction.Magnitude > 1e-6
	local stretchAmount = if hasDirection and kind ~= "Roll" then record.Stretch else 0
	-- Quad reach in footprint radii: the kind's reach plus the stretch smear, never less than the claim's own
	-- extent (WobbleClip x (1 + stretch); a roller band's full length), so every face the grid claims is drawn.
	local quadReach = math.max(info.Reach + FACES.StretchReach * stretchAmount, WOBBLE_CLIP * (1 + stretchAmount))
	if kind == "Roll" then
		local length = record.Length
		local halfLength = (if length then length / 2 else STRIPE_HALF_LENGTH * radius) / radius
		local bandReach = math.sqrt(halfLength * halfLength + STRIPE_HALF_WIDTH * STRIPE_HALF_WIDTH) + STRIPE_CORNER + STRIPE_MARGIN
		quadReach = math.max(quadReach, bandReach)
	end
	local reach = radius * math.max(3.2, quadReach + 0.3, FACES.DripReach)
	local impactNormal: Vector3? = nil
	local recordNormal = record.Normal
	if recordNormal ~= nil and recordNormal.Magnitude > 0 then
		impactNormal = recordNormal.Unit
	end
	local cell = FACES.SpatialCellStuds
	self._visit += 1
	local visit = self._visit
	local selections: { Selection } = {}
	for cx = math.floor((position.X - reach) / cell), math.floor((position.X + reach) / cell) do
		for cz = math.floor((position.Z - reach) / cell), math.floor((position.Z + reach) / cell) do
			local bucket = self._hash[hashKey(cx, cz)]
			if bucket == nil then
				continue
			end
			for _, face in bucket do
				if face.Visit == visit then
					continue
				end
				face.Visit = visit
				if face.Transform == nil and self._fallback == nil then
					continue
				end
				if
					position.X < face.AabbMin.X - reach
					or position.X > face.AabbMax.X + reach
					or position.Y < face.AabbMin.Y - reach
					or position.Y > face.AabbMax.Y + reach
					or position.Z < face.AabbMin.Z - reach
					or position.Z > face.AabbMax.Z + reach
				then
					continue
				end
				local rel = position - face.Origin
				local dn = rel:Dot(face.Normal)
				if dn > radius or dn < -BEHIND then
					continue
				end
				if impactNormal and dn < 0 and impactNormal:Dot(face.Normal) < BACKFACE_DOT then
					continue -- back face of a thin panel behind the impact (the grid skips it too)
				end
				local footprint = math.sqrt(math.max(0, radius * radius - dn * dn))
				if footprint <= MIN_FOOTPRINT then
					continue
				end
				local lu, lv = rel:Dot(face.U), rel:Dot(face.V)
				local extent = footprint * quadReach
				local down = if face.IsWall then footprint * FACES.DripReach else 0
				local surface = face.Surface
				if lu < -extent or lu > surface.SizeU + extent or lv < -extent - down or lv > surface.SizeV + extent then
					continue
				end
				local su, sv, sa = 0, 0, 0
				if hasDirection then
					local du = (direction :: Vector3):Dot(face.U)
					local dv = (direction :: Vector3):Dot(face.V)
					local length = math.sqrt(du * du + dv * dv) / (direction :: Vector3).Magnitude
					if length > MIN_PROJECTED then
						local norm = math.sqrt(du * du + dv * dv)
						su, sv = du / norm, dv / norm
						sa = stretchAmount * length
					elseif kind == "Roll" then
						su, sv = 1, 0
					end
				elseif kind == "Roll" then
					su, sv = 1, 0
				end
				table.insert(selections, {
					Info = face,
					Footprint = footprint,
					Lu = lu,
					Lv = lv,
					StretchU = su,
					StretchV = sv,
					Stretch = sa,
				})
			end
		end
	end
	-- deterministic order (hash iteration visits buckets in a fixed order, but keep it explicit)
	table.sort(selections, function(a: Selection, b: Selection)
		return a.Info.Key < b.Info.Key
	end)
	return selections
end

--[[
	Marks the texels of entries [from, to) of a stamp dirty. Small batches get their exact bounding box (a wall
	drip advances a few texels per frame for seconds; uploading the whole splat each frame would dominate the
	frame), big batches the stamp's box.
]]
local EXACT_DIRTY_LIMIT = 768
local function markEntries(canvas: SurfaceCanvas.SurfaceCanvas, stamp: Stamp, from: number, to: number)
	local job = stamp.Job
	local sorted = job.Sorted
	if sorted == nil or to - from > EXACT_DIRTY_LIMIT then
		canvas:MarkDirty(stamp.Page, job.MinX, job.MinY, job.MaxX + 1, job.MaxY + 1)
		return
	end
	local width = canvas.Pages[stamp.Page].Width
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for i = from, to - 1 do
		local index = bit32.band(buffer.readu32(sorted, i * 4), 0xFFFFF)
		local x = index % width
		local y = (index - x) // width
		if x < minX then
			minX = x
		end
		if x > maxX then
			maxX = x
		end
		if y < minY then
			minY = y
		end
		if y > maxY then
			maxY = y
		end
	end
	if maxX >= minX then
		canvas:MarkDirty(stamp.Page, minX, minY, maxX + 1, maxY + 1)
	end
end

local function finishStamp(self: RendererCore, stamp: Stamp, now: number)
	local job = stamp.Job
	local canvas = self._canvas
	local sorted = job.Sorted
	if canvas and sorted and stamp.Cursor < job.Count then
		if stamp.Cursor == 0 then
			markDrawn(self, stamp)
		end
		canvas:Composite(stamp.Page, sorted, stamp.Cursor, job.Count, stamp.Color, stamp.StampByte, stamp.Erase)
		self._stats.EntriesComposited += job.Count - stamp.Cursor
		markEntries(canvas, stamp, stamp.Cursor, job.Count)
	end
	stamp.Cursor = job.Count
	if stamp.Wet then
		table.insert(self._dry, { Stamp = stamp, Due = now + PaintVisualConfig.Wet.DrySeconds, Cursor = 0 })
	else
		SplatGenerator.releaseJob(job)
	end
end

local function removeActive(self: RendererCore, stamp: Stamp)
	local set = self._activeBySurface[stamp.Info.Key]
	if set then
		set[stamp] = nil
	end
	local active = self._active
	for index = #active, 1, -1 do
		if active[index] == stamp then
			active[index] = active[#active]
			active[#active] = nil
			break
		end
	end
end

local function isVisible(view: Scheduler.View?, position: Vector3, radius: number): boolean
	if view == nil then
		return true
	end
	local offset = position - view.Position
	local length = offset.Magnitude
	if length <= radius then
		return true
	end
	return offset:Dot(view.Look) / length + math.min(1, radius / length) >= view.CosLimit
end

-- A stamp finished evaluating: newest-on-top housekeeping, texture, then animate or draw at once.
local function beginPlayback(self: RendererCore, stamp: Stamp)
	local job = stamp.Job
	local canvas = self._canvas
	if canvas == nil or job.Count == 0 then
		SplatGenerator.releaseJob(job)
		return
	end
	local now = self._clock()
	local info = stamp.Info
	local placement = info.Placement :: AtlasLayout.Placement
	canvas:CreateTexture(info.Key, info.Surface.Part, info.Surface.Face, placement, PADDING)
	-- An older splat of another owner still growing under this one finishes now, so the newer ink ends up on
	-- top wherever they overlap (matches "newest wins" on the gameplay grid).
	local set = self._activeBySurface[info.Key]
	if set then
		for other in set do
			local otherJob = other.Job
			if
				other.Owner ~= stamp.Owner
				and otherJob.MinX <= job.MaxX
				and job.MinX <= otherJob.MaxX
				and otherJob.MinY <= job.MaxY
				and job.MinY <= otherJob.MaxY
			then
				finishStamp(self, other, now)
				removeActive(self, other)
				self._stats.StampsFinalisedEarly += 1
			end
		end
	end
	stamp.Start = now
	-- nobody sees a late or off-screen splat grow: draw its final state at once
	local instant = stamp.Instant or (now - stamp.Arrived) > GROWTH.InstantAfterSeconds
	if instant then
		-- composited by playback in slices (no growth), so a huge splat never blows one frame
		self._stats.StampsInstant += 1
		stamp.Instant = true
	end
	table.insert(self._active, stamp)
	local surfaceSet = self._activeBySurface[info.Key]
	if surfaceSet == nil then
		surfaceSet = {}
		self._activeBySurface[info.Key] = surfaceSet
	end
	surfaceSet[stamp] = true
	if instant then
		return
	end
	-- first frame: everything that arrives at t = 0 (the 40 % body)
	local ends = job.BucketEnds :: { number }
	local first = math.min(ends[1], PLAYBACK_SLICE)
	if first > 0 then
		markDrawn(self, stamp)
		canvas:Composite(stamp.Page, job.Sorted :: buffer, 0, first, stamp.Color, stamp.StampByte, stamp.Erase)
		self._stats.EntriesComposited += first
		stamp.Cursor = first
		canvas:MarkDirty(stamp.Page, job.MinX, job.MinY, job.MaxX + 1, job.MaxY + 1)
	end
end

--[[
	Decided when evaluation starts (Chat 05): a late or off-screen splat skips the growth maths entirely; far splats
	and splats queued behind a backlog drop the finest detail (droplets, spatter).
	(Chat 37) A splat nobody sees now (off screen) or far away (LOD.LiteStuds) is drawn LITE: the body only (no rays,
	droplets, spatter, wall drips or halo), at once and already dry (no growth, no wet -> dry pass). The claimed area
	looks the same; only cosmetic detail goes, and it costs about half (16 combatants paint ~200 stamps/s).
]]
local function decideStamp(self: RendererCore, stamp: Stamp)
	stamp.Decided = true
	local params = stamp.Job.Params
	local view = self._view
	local visible = isVisible(view, stamp.Position, params.Footprint * 3)
	local distance = if view ~= nil then (stamp.Position - view.Position).Magnitude else 0
	local queued = stamp.Queued
	local confirms = queued ~= nil and queued.Confirms == true
	if not self._quality.Growth or (self._clock() - stamp.Arrived) > GROWTH.InstantAfterSeconds or not visible or confirms then
		-- (Chat 37) a confirmed copy of a predicted splat is already on screen: no second growth
		stamp.Instant = true
		params.Growth = false
	end
	if confirms then
		-- (Chat 37) its prediction already drew the rays and droplets: the confirmed copy only settles the body
		-- (the claimed cells), wet like the prediction
		params.Rays = false
		params.Satellites = false
		params.Spatter = false
		params.Drips = false
		params.Halo = false
		self._stats.StampsLite += 1
		return
	end
	local backlogged = self._scheduler:Pending() > LOD.BacklogLiteJobs
	if not stamp.Predicted and (not visible or distance > LOD.LiteStuds or backlogged) then
		params.Rays = false
		params.Satellites = false
		params.Spatter = false
		params.Drips = false
		params.Halo = false
		params.Growth = false
		stamp.Instant = true
		if stamp.Wet then
			stamp.Wet = false
			stamp.StampByte = 0
			stamp.Color = inkColor(self, stamp.Owner, SplatShape.tone(params.Seed), false)
		end
		self._stats.StampsLite += 1
		return
	end
	local far = view ~= nil and distance > LOD.FarStuds
	if far or not visible or self._scheduler:Pending() > LOD.BacklogJobs then
		params.Satellites = false
		params.Spatter = false
		self._stats.StampsSimplified += 1
	end
end

-- (Chat 37) How far (in record radii) a record's stamp may write around its centre: the quad reach used to pick the
-- faces (rays, droplets, drips, a roller band's length), for the scheduler's overlap rects.
local function recordReachFactor(record: SplatRecord, kind: SplatShape.KindName, hasDirection: boolean): number
	local info = SplatShape.kindInfo(kind)
	local stretchAmount = if hasDirection and kind ~= "Roll" then record.Stretch else 0
	local factor = math.max(3.2, info.Reach + FACES.StretchReach * stretchAmount + 0.3, WOBBLE_CLIP * (1 + stretchAmount) + 0.3, FACES.DripReach)
	if kind == "Roll" then
		local length = record.Length
		local halfLength = (if length then length / 2 else STRIPE_HALF_LENGTH * record.Radius) / record.Radius
		factor = math.max(factor, math.sqrt(halfLength * halfLength + STRIPE_HALF_WIDTH * STRIPE_HALF_WIDTH) + STRIPE_CORNER + STRIPE_MARGIN + 0.3)
	end
	return factor
end

local function intake(self: RendererCore, queued: QueuedRecord): number
	local record = queued.Record
	local direction = record.Direction
	local hasDirection = direction ~= nil and direction.Magnitude > 1e-6
	local kind: SplatShape.KindName = SplatShape.inferKind(record.Shape, record.Radius, record.Stretch, hasDirection)
	if queued.Unchanged and not queued.Confirms and self._fallback == nil then
		-- (Chat 37) own ink over own ink, out of sight (or behind a backlog): nothing to show (in view it splashes).
		-- Small drips (trail drops) over own ink are skipped in view too once a short backlog builds: a firing
		-- shooter drops ~30 per round, mostly over its own trail, and on a small map they filled the queue
		local view = self._view
		local pending = self._scheduler:Pending()
		if
			view ~= nil
			and (
				(record.Position - view.Position).Magnitude > LOD.LiteStuds
				or pending > LOD.BacklogLiteJobs
				or ((kind == "Trail" or kind == "Drop") and pending > LOD.UnchangedDripJobs)
				or not isVisible(view, record.Position, record.Radius * 3)
			)
		then
			self._stats.RecordsSkippedUnchanged += 1
			return 0
		end
	end
	local selections = selectFaces(self, record, kind)
	if #selections == 0 then
		self._stats.RecordsNoSurface += 1
		return 0
	end
	local s = SplatShape.seedUnit(record.Seed)
	local quality = self._quality
	local erase = record.OwnerId == 0
	local wet = quality.Wet and not erase
	local color = inkColor(self, record.OwnerId, SplatShape.tone(s), wet)

	local fallback = self._fallback
	if fallback then
		if erase then
			return 0
		end
		-- the face the splat hit hardest carries it
		local best = selections[1]
		for _, selection in selections do
			if selection.Footprint > best.Footprint then
				best = selection
			end
		end
		local ownerColor = Color3.fromRGB(color.R, color.G, color.B)
		fallback:ApplyStamp({
			Frame = best.Info.Surface.Frame,
			SizeU = best.Info.Surface.SizeU,
			SizeV = best.Info.Surface.SizeV,
			Lu = best.Lu,
			Lv = best.Lv,
			Footprint = best.Footprint,
			Seed = s,
			StretchU = best.StretchU,
			StretchV = best.StretchV,
			Stretch = best.Stretch,
			Color = ownerColor,
		})
		self._stats.FallbackStamps += 1
		if queued.DrawnAt == nil then
			queued.DrawnAt = -1
			table.insert(self._drawnPending, queued)
		end
		return 1
	end

	-- one wobble table per record, sized for its largest footprint
	local largest = 0
	for _, selection in selections do
		local placement = selection.Info.Placement :: AtlasLayout.Placement
		largest = math.max(largest, selection.Footprint * placement.Density)
	end
	local tableSize = SplatShape.wobbleTableSize(largest)
	local wobble, wobbleMin, wobbleMax = SplatShape.buildWobbleTable(s, tableSize)
	local bodyDuration = SplatShape.bodyDuration(record.Radius)
	local dripDuration = SplatShape.dripDuration(record.Radius)
	local stampByte = if wet then stampByteAt(self._clock()) else 0
	local canvas = self._canvas :: SurfaceCanvas.SurfaceCanvas
	-- (Chat 37) Scheduling inputs: how far the stamp may write around its centre (rect in texels, so an urgent
	-- stamp can safely overtake older ones elsewhere on the face) and whether it is urgent (the local player's
	-- predicted ink, or ink in view near the camera).
	local reachFactor = recordReachFactor(record, kind, hasDirection)
	local view = self._view
	local urgent = queued.Predicted == true
		or (
			view ~= nil
			and (record.Position - view.Position).Magnitude < PaintVisualConfig.Priority.UrgentStuds
			and isVisible(view, record.Position, record.Radius * 3)
		)
	if urgent then
		self._stats.StampsUrgent += #selections
	end

	for _, selection in selections do
		local info = selection.Info
		local placement = info.Placement :: AtlasLayout.Placement
		local transform = info.Transform :: AtlasLayout.FaceTransform
		local page = canvas.Pages[placement.Page]
		local bandHalfLength = selection.Footprint * STRIPE_HALF_LENGTH
		if kind == "Roll" and record.Length then
			bandHalfLength = (record.Length :: number) / 2 * (selection.Footprint / record.Radius)
		end
		local params: SplatGenerator.StampParams = {
			PageWidth = page.Width,
			ClipX0 = placement.X,
			ClipY0 = placement.Y,
			ClipX1 = placement.X + placement.Width,
			ClipY1 = placement.Y + placement.Height,
			Cx = transform.X0 + transform.Xu * selection.Lu + transform.Xv * selection.Lv,
			Cy = transform.Y0 + transform.Yu * selection.Lu + transform.Yv * selection.Lv,
			Density = placement.Density,
			Lxu = transform.Lxu,
			Lxv = transform.Lxv,
			Lyu = transform.Lyu,
			Lyv = transform.Lyv,
			Kind = kind,
			Seed = s,
			Radius = record.Radius,
			Footprint = selection.Footprint,
			StretchU = selection.StretchU,
			StretchV = selection.StretchV,
			Stretch = selection.Stretch,
			BandHalfLength = bandHalfLength,
			IsWall = info.IsWall,
			IsFloor = info.IsFloor,
			WobbleTable = wobble,
			WobbleSize = tableSize,
			WobbleMin = wobbleMin,
			WobbleMax = wobbleMax,
			Rays = quality.Rays,
			Satellites = quality.Satellites,
			Spatter = quality.Spatter,
			Drips = quality.Drips,
			Halo = quality.Halo and info.IsFloor and not erase,
			Growth = quality.Growth,
			BodyDuration = bodyDuration,
			DripDuration = dripDuration,
		}
		local stamp: Stamp = {
			Info = info,
			Page = placement.Page,
			Job = SplatGenerator.newJob(params),
			Owner = record.OwnerId,
			Color = color,
			StampByte = stampByte,
			Erase = erase,
			Wet = wet,
			Cursor = 0,
			Start = 0,
			Arrived = queued.Arrived,
			Position = record.Position,
			Instant = false,
			Decided = false,
			Queued = queued,
			Predicted = queued.Predicted,
			Urgent = urgent,
		}
		self._stats.Stamps += 1
		local core = self
		local reachTexels = record.Radius * reachFactor * placement.Density + RECT_MARGIN_TEXELS
		local rect: Scheduler.Rect = {
			Page = placement.Page,
			X0 = math.max(placement.X, math.floor(params.Cx - reachTexels)),
			Y0 = math.max(placement.Y, math.floor(params.Cy - reachTexels)),
			X1 = math.min(placement.X + placement.Width, math.ceil(params.Cx + reachTexels) + 1),
			Y1 = math.min(placement.Y + placement.Height, math.ceil(params.Cy + reachTexels) + 1),
		}
		stamp.Rect = rect
		local prediction = queued.Prediction
		if prediction ~= nil then
			table.insert(prediction.Stamps, stamp)
		end
		self._scheduler:Enqueue(info.Key, {
			Created = queued.Arrived,
			Focus = record.Position,
			Radius = record.Radius * reachFactor,
			Urgent = urgent,
			Rect = rect,
			-- the local player's predicted ink never waits behind a backlog (its confirmed record restores the order)
			Overtake = queued.Predicted == true,
			Run = function(_, deadline: number): boolean
				if stamp.Cancelled then
					SplatGenerator.releaseJob(stamp.Job)
					return true -- an unconfirmed prediction expired before it was drawn
				end
				local t0 = os.clock()
				if not stamp.Decided then
					decideStamp(core, stamp)
				end
				local t1 = os.clock()
				local done = SplatGenerator.evaluate(stamp.Job, deadline)
				local t2 = os.clock()
				if done then
					beginPlayback(core, stamp)
				end
				local runStats = core._stats
				runStats.RunDecideMs += (t1 - t0) * 1000
				runStats.RunEvaluateMs += (t2 - t1) * 1000
				runStats.RunBeginMs += (os.clock() - t2) * 1000
				return done
			end,
		})
	end
	return #selections
end

------------------------------------------------------------------------------------------------
-- Per-frame work
------------------------------------------------------------------------------------------------

local function computeView(): Scheduler.View?
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	local cf = camera.CFrame
	local viewport = camera.ViewportSize
	local aspect = viewport.X / math.max(viewport.Y, 1)
	local halfVertical = math.rad(camera.FieldOfView) / 2
	local halfDiagonal = math.atan(math.tan(halfVertical) * math.sqrt(1 + aspect * aspect))
	local limit = math.min(halfDiagonal + PaintVisualConfig.Priority.ViewConeMarginRadians, math.pi / 2 - 0.01)
	return { Position = cf.Position, Look = cf.LookVector, CosLimit = math.cos(limit) }
end

--[[
	Growth playback: composites the texels whose arrival time has come. Stops at the deadline (after one stamp);
	the pass starts round-robin, so stamps cut off one frame go first the next and simply land a frame later
	(overlapping ink of another owner was already ordered by beginPlayback).
]]
local function playback(self: RendererCore, now: number, deadline: number)
	local canvas = self._canvas
	local active = self._active
	local count = #active
	if canvas == nil or count == 0 then
		return
	end
	local offset = self._playbackOffset % count
	local done: { Stamp }? = nil
	local visited = 0
	for step = 0, count - 1 do
		if step > 0 and os.clock() >= deadline then
			break
		end
		visited = step + 1
		local stamp = active[(offset + step) % count + 1]
		local job = stamp.Job
		local target = job.Count
		if not stamp.Instant then
			local bucket = math.floor((now - stamp.Start) / GROWTH.BucketSeconds)
			local ends = job.BucketEnds :: { number }
			if bucket < job.LastBucket then
				target = ends[bucket + 1]
			end
		end
		target = math.min(target, stamp.Cursor + PLAYBACK_SLICE)
		if target > stamp.Cursor then
			if stamp.Cursor == 0 then
				markDrawn(self, stamp)
			end
			canvas:Composite(stamp.Page, job.Sorted :: buffer, stamp.Cursor, target, stamp.Color, stamp.StampByte, stamp.Erase)
			self._stats.EntriesComposited += target - stamp.Cursor
			markEntries(canvas, stamp, stamp.Cursor, target)
			stamp.Cursor = target
		end
		if stamp.Cursor >= job.Count then
			local list = done or {}
			done = list
			table.insert(list, stamp)
		end
	end
	self._playbackOffset = offset + visited
	if done then
		for _, stamp in done do
			finishStamp(self, stamp, now)
			removeActive(self, stamp)
		end
	end
end

local function dryPass(self: RendererCore, now: number, deadline: number)
	local canvas = self._canvas
	local dry = self._dry
	local factor = PaintVisualConfig.Wet.DryFactor
	-- Over the cap (entry buffers pile up), a few slices run even past the deadline / before they are due.
	local forcedSlices = 0
	while self._dryHead <= #dry do
		local item = dry[self._dryHead]
		local forced = #dry - self._dryHead + 1 > MAX_DRY_QUEUE and forcedSlices < 8
		if item.Due > now and not forced then
			break
		end
		if os.clock() >= deadline then
			if not forced then
				break
			end
			forcedSlices += 1
		end
		local stamp = item.Stamp
		local job = stamp.Job
		local sorted = job.Sorted
		if canvas and sorted and item.Cursor < job.Count then
			local stop = math.min(job.Count, item.Cursor + DRY_SLICE)
			canvas:Dry(stamp.Page, sorted, item.Cursor, stop, stamp.StampByte, factor)
			item.Cursor = stop
			if stop < job.Count then
				continue
			end
			canvas:MarkDirty(stamp.Page, job.MinX, job.MinY, job.MaxX + 1, job.MaxY + 1)
			self._stats.DryPasses += 1
		end
		SplatGenerator.releaseJob(job)
		self._dryHead += 1
	end
	if self._dryHead > 256 then
		local remaining = #dry - self._dryHead + 1
		table.move(dry, self._dryHead, #dry, 1)
		for index = #dry, remaining + 1, -1 do
			dry[index] = nil
		end
		self._dryHead = 1
	end
end

--[[
	(Chat 37) Redraws a texel rect of one face from the gameplay grid, clearing whatever art was there first (queued
	behind the face's older jobs, so it shows the grid once they are drawn). Used where a predicted splat of the
	local player was never confirmed.
]]
local function repaintRect(self: RendererCore, info: SurfaceInfo, rect: Scheduler.Rect)
	local canvas = self._canvas
	local placement, transform = info.Placement, info.Transform
	local cellSampler, bulkSampler = self._gridSampler, self._gridBulk
	if canvas == nil or placement == nil or transform == nil or (cellSampler == nil and bulkSampler == nil) then
		return
	end
	local surface = info.Surface
	local page = canvas.Pages[placement.Page]
	local core = self
	local job = GridRebuild.newJob({
		SurfaceId = surface.Id,
		SizeU = surface.SizeU,
		SizeV = surface.SizeV,
		CellsU = surface.CellsU,
		CellsV = surface.CellsV,
		Transform = transform,
		PageIndex = placement.Page,
		PageWidth = page.Width,
		ClipX0 = rect.X0,
		ClipY0 = rect.Y0,
		ClipX1 = rect.X1,
		ClipY1 = rect.Y1,
		Canvas = canvas,
		Sampler = cellSampler,
		BulkSampler = bulkSampler,
		ColorFor = function(ownerId: number): SurfaceCanvas.InkColor
			return inkColor(core, ownerId, 1, true)
		end,
		DryFactor = if self._quality.Wet then PaintVisualConfig.Wet.DryFactor else 1,
		OnPainted = function()
			canvas:CreateTexture(info.Key, surface.Part, surface.Face, placement, PADDING)
		end,
		Clear = true,
	})
	self._stats.Repaints += 1
	self._scheduler:Enqueue(info.Key, {
		Created = self._clock(),
		Rect = rect,
		Run = function(_, deadline: number): boolean
			return GridRebuild.run(job, deadline)
		end,
	})
end

-- (Chat 37) Drops confirmed predictions and repaints the ones nobody confirmed within Prediction.Timeout.
local function expirePredictions(self: RendererCore, now: number)
	local list = self._predictions
	local count = 0
	for _, prediction in list do
		if not prediction.Matched then
			if now - prediction.Created <= PREDICTION.Timeout then
				break -- the rest is younger
			end
			self._stats.PredictionsExpired += 1
			for _, stamp in prediction.Stamps do
				if stamp.Start == 0 then
					stamp.Cancelled = true -- not drawn yet: skip it
				else
					if self._activeBySurface[stamp.Info.Key] ~= nil and (self._activeBySurface[stamp.Info.Key] :: any)[stamp] then
						removeActive(self, stamp)
						SplatGenerator.releaseJob(stamp.Job)
					end
					local rect = stamp.Rect
					if rect ~= nil then
						repaintRect(self, stamp.Info, rect)
					end
				end
			end
		end
		count += 1
	end
	if count > 0 then
		table.move(list, count + 1, #list, 1)
		for index = #list, #list - count + 1, -1 do
			list[index] = nil
		end
	end
end

--[[
	One frame of work within `budgetMs` (default FrameBudgetMs x quality BudgetScale). Safe to call every frame.
	Returns the milliseconds spent.
]]
function RendererCore.Step(self: RendererCore, budgetMs: number?): number
	if self._destroyed then
		return 0
	end
	local started = os.clock()
	local now = self._clock()
	local budget = budgetMs or PaintVisualConfig.FrameBudgetMs * self._quality.BudgetScale
	if budgetMs == nil and self._scheduler:Pending() > LOD.CatchUpJobs then
		-- (Chat 37) a burst (a round start: 16 combatants inking at once) is drained faster
		budget *= LOD.CatchUpBudgetScale
		self._stats.CatchUpSteps += 1
	end
	local deadline = started + budget / 1000
	-- intake, evaluation and drying leave the reserved share of the budget to the uploads
	local workDeadline = started + budget * (1 - FLUSH.ReserveShare) / 1000
	local viewProvider = self._viewProvider
	self._view = if self._ignoreCamera then nil elseif viewProvider ~= nil then viewProvider() else computeView()
	local stats = self._stats

	-- 0. (Chat 37) The local player's predicted ink first (urgent stamps), then the predictions nobody confirmed.
	local predicted = self._predictedQueue
	if #predicted > 0 then
		for _, queued in predicted do
			if #self._infos > 0 then
				intake(self, queued)
			end
		end
		table.clear(predicted)
	end
	expirePredictions(self, now)

	-- 1. Record intake (face selection, stamp jobs), FIFO.
	local records = self._records
	local processed = 0
	local drawnByFallback = 0
	while self._recordHead <= #records do
		if processed >= PaintVisualConfig.Priority.RecordsPerStepMin and os.clock() >= workDeadline then
			break
		end
		if self._fallback and drawnByFallback >= PaintVisualConfig.Fallback.MaxStampsPerFrame then
			break
		end
		local queued = records[self._recordHead]
		self._recordHead += 1
		processed += 1
		if #self._infos > 0 then
			local drawn = intake(self, queued)
			if self._fallback then
				drawnByFallback += drawn
			end
		else
			self._stats.RecordsNoSurface += 1
		end
	end
	if self._recordHead > #records then
		table.clear(records)
		self._recordHead = 1
	elseif self._recordHead > 512 then
		local remaining = #records - self._recordHead + 1
		table.move(records, self._recordHead, #records, 1)
		for index = #records, remaining + 1, -1 do
			records[index] = nil
		end
		self._recordHead = 1
	end

	local t1 = os.clock()
	-- 2. Growth playback of splats already evaluated (cheap: one composite per arriving texel).
	playback(self, now, workDeadline)
	local t2 = os.clock()
	-- 3. Evaluate stamps / rebuild faces, nearest and visible first.
	self._scheduler:Step(workDeadline, now, self._view)
	local t3 = os.clock()
	-- 4. Dry fresh ink whose time has come.
	dryPass(self, now, workDeadline)
	local t4 = os.clock()
	-- 5. Upload dirty regions: the rest of the budget in small chunks; past it, a minimum so the screen catches up.
	local canvas = self._canvas
	if canvas then
		local cap = if t4 >= deadline then FLUSH.MinTexelsPerFrame else FLUSH.MaxTexelsPerFrame
		canvas:Flush(cap, deadline, FLUSH.MaxTexelsPerUpload)
		if canvas.Failed then
			-- the pages can no longer be written: relayout onto the pooled decals (paint so far is lost)
			self._imageError = canvas.Failed
			self:SetSurfaces(self._surfaces)
		end
	end
	settleDrawn(self)
	local t5 = os.clock()

	stats.IntakeMsMax = math.max(stats.IntakeMsMax, (t1 - started) * 1000)
	stats.PlaybackMsMax = math.max(stats.PlaybackMsMax, (t2 - t1) * 1000)
	stats.EvaluateMsMax = math.max(stats.EvaluateMsMax, (t3 - t2) * 1000)
	stats.DryMsMax = math.max(stats.DryMsMax, (t4 - t3) * 1000)
	stats.FlushMsMax = math.max(stats.FlushMsMax, (t5 - t4) * 1000)
	stats.IntakeMsTotal += (t1 - started) * 1000
	stats.PlaybackMsTotal += (t2 - t1) * 1000
	stats.EvaluateMsTotal += (t3 - t2) * 1000
	stats.DryMsTotal += (t4 - t3) * 1000
	stats.FlushMsTotal += (t5 - t4) * 1000
	local spent = (t5 - started) * 1000
	stats.Steps += 1
	stats.TimedSteps += 1
	stats.StepMsTotal += spent
	stats.StepMsLast = spent
	stats.StepMsAvg = if stats.Steps == 1 then spent else stats.StepMsAvg * 0.95 + spent * 0.05
	stats.StepMsMax = math.max(stats.StepMsMax, spent)
	if spent > budget * 1.25 then
		stats.StepsOverBudget += 1
	end
	return spent
end

-- True when every queued record, stamp, playback and upload is done (drying may still be pending).
function RendererCore.IsIdle(self: RendererCore): boolean
	return self._recordHead > #self._records
		and self._scheduler:Pending() == 0
		and #self._active == 0
		and (self._canvas == nil or not self._canvas:HasDirty())
end

------------------------------------------------------------------------------------------------
-- Reset / rebuild / quality
------------------------------------------------------------------------------------------------

-- Clears all visual paint (PaintController.PaintReset). Keeps the layout.
function RendererCore.Reset(self: RendererCore)
	clearWork(self)
	if self._canvas then
		self._canvas:DestroyTextures()
		self._canvas:Clear()
	end
	if self._fallback then
		self._fallback:Reset()
	end
end

-- Where the gameplay grid can be read (PaintController). Used by RebuildFromGrid and quality changes.
function RendererCore.SetGridSource(self: RendererCore, sampler: GridSampler?, bulk: GridBulkSampler?)
	self._gridSampler = sampler
	self._gridBulk = bulk
end

--[[
	Clears the visuals and redraws every face from the gameplay grid (snapshot joins, quality changes).
	Uses the registered grid source unless samplers are given.
]]
function RendererCore.RebuildFromGrid(self: RendererCore, sampler: GridSampler?, bulk: GridBulkSampler?)
	local cellSampler = sampler or self._gridSampler
	local bulkSampler = bulk or self._gridBulk
	self:Reset()
	local canvas = self._canvas
	if canvas == nil or (cellSampler == nil and bulkSampler == nil) then
		return
	end
	local dryFactor = if self._quality.Wet then PaintVisualConfig.Wet.DryFactor else 1
	for _, info in self._infos do
		local placement = info.Placement
		local transform = info.Transform
		if placement == nil or transform == nil then
			continue
		end
		local surface = info.Surface
		local page = canvas.Pages[placement.Page]
		local core = self
		local rebuild = GridRebuild.newJob({
			SurfaceId = surface.Id,
			SizeU = surface.SizeU,
			SizeV = surface.SizeV,
			CellsU = surface.CellsU,
			CellsV = surface.CellsV,
			Transform = transform,
			PageIndex = placement.Page,
			PageWidth = page.Width,
			ClipX0 = placement.X,
			ClipY0 = placement.Y,
			ClipX1 = placement.X + placement.Width,
			ClipY1 = placement.Y + placement.Height,
			Canvas = canvas,
			Sampler = cellSampler,
			BulkSampler = bulkSampler,
			ColorFor = function(ownerId: number): SurfaceCanvas.InkColor
				return inkColor(core, ownerId, 1, true)
			end,
			DryFactor = dryFactor,
			OnPainted = function()
				canvas:CreateTexture(info.Key, surface.Part, surface.Face, placement, PADDING)
			end,
		})
		self._stats.Rebuilds += 1
		self._scheduler:Enqueue(info.Key, {
			Created = self._clock(),
			Run = function(_, deadline: number): boolean
				return GridRebuild.run(rebuild, deadline)
			end,
		})
	end
end

function RendererCore.GetQuality(self: RendererCore): QualityName
	return self._qualityName
end

-- Changes the visual quality tier. Relayouts and redraws from the grid (if a grid source is registered).
function RendererCore.SetQuality(self: RendererCore, level: QualityName)
	if QUALITY[level] == nil then
		error(string.format("PaintRenderer:SetQuality: level must be \"Low\", \"Medium\" or \"High\" (got %s)", tostring(level)), 2)
	end
	if level == self._qualityName then
		return
	end
	self._qualityName = level
	self._quality = QUALITY[level]
	if #self._surfaces > 0 then
		self:SetSurfaces(self._surfaces)
		self:RebuildFromGrid()
	end
end

--[[
	Diagnostics: false keeps the whole pipeline on CPU pages (no EditableImages, no Textures), e.g. to measure and
	compare it in a playtest where the experience does not allow EditableImages. Relayouts and redraws from the grid.
]]
function RendererCore.SetUseImages(self: RendererCore, enabled: boolean)
	if self._useImages == enabled then
		return
	end
	self._useImages = enabled
	if #self._surfaces > 0 then
		self:SetSurfaces(self._surfaces)
		self:RebuildFromGrid()
	end
end

-- Switches to (or away from) the pooled-decal fallback, as if EditableImage creation had failed.
function RendererCore.SetForceFallback(self: RendererCore, enabled: boolean)
	if self._forceFallback == enabled then
		return
	end
	self._forceFallback = enabled
	if #self._surfaces > 0 then
		self:SetSurfaces(self._surfaces)
	end
end

function RendererCore.IsFallback(self: RendererCore): boolean
	return self._fallback ~= nil
end

------------------------------------------------------------------------------------------------
-- Introspection
------------------------------------------------------------------------------------------------

function RendererCore.GetStats(self: RendererCore): { [string]: number }
	local stats: { [string]: number } = table.clone(self._stats)
	local canvas = self._canvas
	local pack = self._pack
	stats.Quality = self._quality.Rank
	stats.Surfaces = #self._infos
	local drawable = 0
	for _, info in self._infos do
		if info.Transform ~= nil then
			drawable += 1
		end
	end
	stats.SurfacesDrawable = drawable
	stats.QueuedRecords = #self._records - self._recordHead + 1
	stats.PendingJobs = self._scheduler:Pending()
	stats.ActiveStamps = #self._active
	stats.PendingDry = #self._dry - self._dryHead + 1
	stats.Fallback = if self._fallback then 1 else 0
	stats.ImagesRefused = if self._imageError then 1 else 0
	stats.UsesImages = if canvas and canvas.UsesImages then 1 else 0
	stats.FallbackPlates = if self._fallback then self._fallback:PlateCount() else 0
	stats.Pages = if canvas then #canvas.Pages else 0
	stats.ImageBytes = if canvas then canvas:ImageBytes() else 0
	stats.CpuBytes = if canvas then canvas:CpuBytes() else 0
	stats.Textures = if canvas then canvas:TextureCount() else 0
	stats.TexelsFlushed = if canvas then canvas.TexelsFlushed else 0
	stats.FlushCalls = if canvas then canvas.FlushCalls else 0
	stats.DensityScale = if pack then pack.Scale else 0
	stats.FloorDensity = if pack then self._quality.FloorDensity * pack.Scale else 0
	stats.WallDensity = if pack then self._quality.WallDensity * pack.Scale else 0
	stats.PageTexels = if pack then pack.Texels else 0
	return stats
end

-- Resets the timing maxima (measurement windows).
function RendererCore.ResetTimingStats(self: RendererCore)
	local stats = self._stats
	stats.StepMsMax = 0
	stats.StepMsTotal = 0
	stats.TimedSteps = 0
	stats.StepsOverBudget = 0
	for _, phase in { "Intake", "Playback", "Evaluate", "Dry", "Flush" } do
		stats[phase .. "MsMax"] = 0
		stats[phase .. "MsTotal"] = 0
	end
	stats.RunDecideMs = 0
	stats.RunEvaluateMs = 0
	stats.RunBeginMs = 0
end

function RendererCore.GetCanvas(self: RendererCore): SurfaceCanvas.SurfaceCanvas?
	return self._canvas
end

-- RGBA (0..255) of the texel at face point (u, v) of surface `surfaceId`; nil when the face is not drawn.
function RendererCore.ReadTexel(self: RendererCore, surfaceId: number, u: number, v: number): (number?, number, number, number)
	local info = self._infoByKey[surfaceId]
	local canvas = self._canvas
	if info == nil or canvas == nil or info.Transform == nil or info.Placement == nil then
		return nil, 0, 0, 0
	end
	local t = info.Transform :: AtlasLayout.FaceTransform
	local placement = info.Placement :: AtlasLayout.Placement
	local page = canvas.Pages[placement.Page]
	local x = math.floor(t.X0 + t.Xu * u + t.Xv * v)
	local y = math.floor(t.Y0 + t.Yu * u + t.Yv * v)
	x = math.clamp(x, placement.X, placement.X + placement.Width - 1)
	y = math.clamp(y, placement.Y, placement.Y + placement.Height - 1)
	local offset = (y * page.Width + x) * 4
	local mirror = page.Mirror
	return buffer.readu8(mirror, offset), buffer.readu8(mirror, offset + 1), buffer.readu8(mirror, offset + 2), buffer.readu8(mirror, offset + 3)
end

--[[
	What the GPU shows at face point (u, v) of surface `surfaceId`: the bilinear filter of the four nearest texels
	(colour weighted by alpha, straight RGBA 0..255 returned), clamped to the face's rect. nil when not drawn.
]]
function RendererCore.SampleTexel(self: RendererCore, surfaceId: number, u: number, v: number): (number?, number, number, number)
	local info = self._infoByKey[surfaceId]
	local canvas = self._canvas
	if info == nil or canvas == nil or info.Transform == nil or info.Placement == nil then
		return nil, 0, 0, 0
	end
	local t = info.Transform :: AtlasLayout.FaceTransform
	local placement = info.Placement :: AtlasLayout.Placement
	local page = canvas.Pages[placement.Page]
	local mirror = page.Mirror
	local gx = t.X0 + t.Xu * u + t.Xv * v - 0.5
	local gy = t.Y0 + t.Yu * u + t.Yv * v - 0.5
	local x0, y0 = math.floor(gx), math.floor(gy)
	local fx, fy = gx - x0, gy - y0
	local r, g, b, a = 0, 0, 0, 0
	for dy = 0, 1 do
		for dx = 0, 1 do
			local weight = (if dx == 0 then 1 - fx else fx) * (if dy == 0 then 1 - fy else fy)
			if weight <= 0 then
				continue
			end
			local x = math.clamp(x0 + dx, placement.X, placement.X + placement.Width - 1)
			local y = math.clamp(y0 + dy, placement.Y, placement.Y + placement.Height - 1)
			local offset = (y * page.Width + x) * 4
			local alpha = buffer.readu8(mirror, offset + 3) * weight
			r += buffer.readu8(mirror, offset) * alpha
			g += buffer.readu8(mirror, offset + 1) * alpha
			b += buffer.readu8(mirror, offset + 2) * alpha
			a += alpha
		end
	end
	if a <= 0 then
		return 0, 0, 0, 0
	end
	return r / a, g / a, b / a, a
end

-- Layout of one surface (page, rect, density) for tests and debugging.
function RendererCore.GetPlacement(self: RendererCore, surfaceId: number): AtlasLayout.Placement?
	local info = self._infoByKey[surfaceId]
	return if info then info.Placement else nil
end

-- Ids of the faces a record would be drawn on, ascending (tests and debugging). Errors on malformed records.
function RendererCore.FacesFor(self: RendererCore, record: SplatRecord): { number }
	local ok, reason = RendererCore.ValidateRecord(record)
	if not ok then
		error("RendererCore:FacesFor: " .. tostring(reason), 2)
	end
	local direction = record.Direction
	local hasDirection = direction ~= nil and direction.Magnitude > 1e-6
	local kind: SplatShape.KindName = SplatShape.inferKind(record.Shape, record.Radius, record.Stretch, hasDirection)
	local ids: { number } = {}
	for _, selection in selectFaces(self, record, kind) do
		table.insert(ids, selection.Info.Key)
	end
	return ids
end

export type GridComparison = {
	Faces: number, -- drawn faces compared
	FacesSkipped: number, -- faces not drawn (unsupported shape, unplaced) or not matching the grid's surface
	Cells: number, -- live (non-void) cells compared
	Painted: number, -- cells the grid gives an owner
	Agree: number, -- painted cells whose centre texel shows that owner's ink
	ShownOther: number, -- painted cells showing another owner's ink on top
	ShownBare: number, -- painted cells showing no ink
	Neutral: number, -- neutral cells
	NeutralInked: number, -- neutral cells showing ink (cosmetic rays / droplets / drips, the 0.97 vs 1.0 edge)
}

--[[
	Diagnostics: compares the visuals with a gameplay grid that holds the same surface list (the replica, or a
	TurfGrid fed the same records). What the GPU shows at every live cell centre (SampleTexel, bilinear) is read as
	bare (alpha < 50 %) or as the owner whose colour direction it matches best (cosine of the RGB vectors:
	independent of the per-splat tone and of drying), then checked against the cell's owner. `onMismatch(surfaceId, i, j, gridOwner, shownOwner)` is
	called for every painted cell that does not show its owner (shownOwner 0 = bare). O(cells); never per frame.
]]
function RendererCore.CompareWithGrid(
	self: RendererCore,
	grid: TurfGrid.TurfGrid,
	onMismatch: ((surfaceId: number, i: number, j: number, gridOwner: number, shownOwner: number) -> ())?
): GridComparison
	local result: GridComparison = {
		Faces = 0,
		FacesSkipped = 0,
		Cells = 0,
		Painted = 0,
		Agree = 0,
		ShownOther = 0,
		ShownBare = 0,
		Neutral = 0,
		NeutralInked = 0,
	}
	local canvas = self._canvas
	if canvas == nil then
		return result
	end
	-- the faces to compare, and every owner present on them (classification candidates)
	local faces: { SurfaceInfo } = {}
	local owners: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, info in self._infos do
		local surface = info.Surface
		if info.Transform == nil or info.Placement == nil or grid:GetSurface(surface.Id) ~= surface then
			result.FacesSkipped += 1
			continue
		end
		table.insert(faces, info)
		for j = 0, surface.CellsV - 1 do
			for i = 0, surface.CellsU - 1 do
				local owner = grid:GetCellOwner(surface.Id, i, j)
				if owner ~= 0 and not seen[owner] then
					seen[owner] = true
					table.insert(owners, owner)
				end
			end
		end
	end
	local directions: { { number } } = {}
	for index, owner in owners do
		local color = self:GetOwnerColor(owner)
		local length = math.max(1e-6, math.sqrt(color.R * color.R + color.G * color.G + color.B * color.B))
		directions[index] = { color.R / length, color.G / length, color.B / length }
	end
	for _, info in faces do
		result.Faces += 1
		local surface = info.Surface
		local cellU, cellV = surface.SizeU / surface.CellsU, surface.SizeV / surface.CellsV
		for j = 0, surface.CellsV - 1 do
			for i = 0, surface.CellsU - 1 do
				local owner, _, void = grid:GetCellState(surface.Id, i, j)
				if void then
					continue
				end
				result.Cells += 1
				local r, g, b, a = self:SampleTexel(surface.Id, (i + 0.5) * cellU, (j + 0.5) * cellV)
				local shown = 0
				if r ~= nil and a >= 128 then
					local length = math.sqrt(r * r + g * g + b * b)
					local best = -math.huge
					for index, direction in directions do
						local score = if length > 0
							then (r * direction[1] + g * direction[2] + b * direction[3]) / length
							else 0
						if score > best then
							best = score
							shown = owners[index]
						end
					end
					if shown == 0 then
						shown = -1 -- ink, but no owner is painted on these faces (cosmetic only)
					end
				end
				if owner == 0 then
					result.Neutral += 1
					if shown ~= 0 then
						result.NeutralInked += 1
					end
				else
					result.Painted += 1
					if shown == owner then
						result.Agree += 1
					else
						if shown == 0 then
							result.ShownBare += 1
						else
							result.ShownOther += 1
						end
						if onMismatch then
							onMismatch(surface.Id, i, j, owner, shown)
						end
					end
				end
			end
		end
	end
	return result
end

function RendererCore.Destroy(self: RendererCore)
	if self._destroyed then
		return
	end
	self._destroyed = true
	clearWork(self)
	destroyCanvas(self)
	table.clear(self._infos)
	table.clear(self._infoByKey)
	table.clear(self._hash)
end

return RendererCore
