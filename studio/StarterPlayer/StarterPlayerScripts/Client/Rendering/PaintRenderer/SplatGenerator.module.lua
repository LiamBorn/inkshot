--!strict
--[[
	SplatGenerator — rasterises one splat on one face ("stamp") into a list of texel entries.

	Each entry is one texel of the page that the stamp covers: its index, coverage (alpha 0..255), whether it is
	contact-shadow halo, and its ARRIVAL bucket (when, during the growth animation, the texel is first covered).
	Entries are counting-sorted by bucket, so playback composites exactly the texels that arrived since the last
	frame: the whole growth animation costs one write per texel, and the shape maths runs once.

	Speed (this is the renderer's hot path, all in Luau):
	  * body: the organic outline (wobble table, stretch) is turned into a polygon in page-texel space and
	    scanned: texels well inside are filled without any trigonometry; only texels within the anti-aliasing
	    band (or the floor halo) of the outline are evaluated exactly (angle -> wobble -> signed distance). Cost is
	    area x (cheap fill) + perimeter x (exact), instead of area x (exact);
	  * rays, droplets, spatter and wall drips are rasterised as small primitives in their own per-row spans;
	  * entries are single f64 writes (index + alpha + halo + bucket packed), sorted by bucket afterwards.
	Work is resumable: Evaluate(job, deadline) processes rows until the deadline and continues next frame.

	All geometry is in page texels; the face -> texel map is a 90-degree rotation/reflection (distances are
	preserved), and angles are mapped back to face space for the wobble lookup (the outline is defined in face
	space, like INKWAVE and the gameplay claim mask).
	Owner: Chat 05 (private helper of PaintRenderer).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local SplatShape = require(script.Parent.SplatShape)

-- (audit 2026-11-12, client_gameplay#65) a smeared blob reaches 1 + BEHIND * stretch behind its centre: the grid's rule
local BEHIND = PaintConfig.SmearBehindFactor

local GROWTH = PaintVisualConfig.Growth
local HALO = PaintVisualConfig.Halo
local SOFT = PaintVisualConfig.EdgeSoftnessTexels
local HALF_SOFT = SOFT / 2
local INV_SOFT_255 = 255 / SOFT
local BUCKET_SECONDS = GROWTH.BucketSeconds
local MAX_BUCKET = GROWTH.MaxBucket
local ARRIVAL_STEPS = 64
local ARRIVAL_START = GROWTH.BodyStartScale
local ARRIVAL_SCALE = ARRIVAL_STEPS / (1 - ARRIVAL_START)
local BAND_ACROSS = SplatShape.BAND_REACH_ACROSS -- a roller band's widest half-width (x footprint)
local BODY_BIAS = PaintVisualConfig.BodyEdgeBiasTexels
local HALO_END = HALF_SOFT + HALO.WidthTexels
local HALO_SCALE = 255 * HALO.Alpha
local INV_HALO_WIDTH = 1 / HALO.WidthTexels

-- entry = index + alpha * 2^20 + halo * 2^28 + bucket * 2^29 (exact in a double); sorted entries drop the bucket
local ALPHA_SHIFT = 1048576
local HALO_FLAG = 268435456
local BUCKET_SHIFT = 536870912
local MAX_CROSSINGS = 8 -- per scan line

local PI = math.pi
local TWO_PI = 2 * math.pi
local sqrt = math.sqrt
local atan2 = math.atan2
local floor = math.floor
local ceil = math.ceil
local min = math.min
local max = math.max
local abs = math.abs
local sin = math.sin
local cos = math.cos
local writef64 = buffer.writef64
local readf64 = buffer.readf64
local writef32 = buffer.writef32
local readf32 = buffer.readf32
local writeu32 = buffer.writeu32
local readu8 = buffer.readu8
local writeu8 = buffer.writeu8

export type KindName = SplatShape.KindName

export type StampParams = {
	PageWidth: number,
	ClipX0: number, -- writable texel rect (the face rect including padding), [X0, X1) x [Y0, Y1)
	ClipY0: number,
	ClipX1: number,
	ClipY1: number,
	Cx: number, -- footprint centre in page texels
	Cy: number,
	Density: number, -- texels per stud
	Lxu: number, -- orthonormal face -> texel directions
	Lxv: number,
	Lyu: number,
	Lyv: number,
	Kind: KindName,
	Seed: number, -- s in [0, 1)
	Radius: number, -- record radius R (studs)
	Footprint: number, -- footprint radius r on this face (studs)
	StretchU: number, -- unit travel direction in face space (0, 0 = none)
	StretchV: number,
	Stretch: number, -- sa
	BandHalfLength: number, -- Roll only (studs)
	IsWall: boolean,
	IsFloor: boolean,
	WobbleTable: { number },
	WobbleSize: number,
	WobbleMin: number,
	WobbleMax: number,
	Rays: boolean,
	Satellites: boolean,
	Spatter: boolean,
	Drips: boolean,
	Halo: boolean,
	Growth: boolean,
	BodyDuration: number,
	DripDuration: number,
}

-- One cosmetic feature (exactly one field set).
export type Feature = {
	Ray: SplatShape.Ray?,
	Drop: SplatShape.Satellite?,
	Dot: SplatShape.Dot?,
	Drip: SplatShape.Drip?,
}

export type StampJob = {
	Params: StampParams,
	Features: { Feature }?, -- cosmetic features, rasterised one per slice in phase 1
	FeatureIndex: number,
	Phase: number, -- 1 extras, 2 body setup, 3 body rows, 4 sort, 5 done
	Row: number,
	RowEnd: number,
	Count: number,
	Capacity: number,
	Estimate: number, -- expected entry count (the scratch is sized from it when evaluation starts)
	Entries: buffer, -- f64 per entry (unsorted)
	MinX: number,
	MinY: number,
	MaxX: number,
	MaxY: number,
	-- body constants (texels)
	Rpx: number,
	DirX: number,
	DirY: number,
	InvAhead: number,
	InvBehind: number,
	ArrivalTable: { number },
	FastThresholds: { number }, -- squared distance at which fast-filled texels step to the next bucket
	BucketCounts: { number }, -- entries per bucket (index bucket + 1), counted at emission
	-- scan-line crossings of the body outline: line j is at y = LineY0 + j * 0.5
	LineY0: number,
	LineCount: number,
	Crossings: buffer, -- f32 x MAX_CROSSINGS per line
	CrossingCounts: buffer, -- u8 per line
	-- output (after the sort)
	Sorted: buffer?, -- u32 per entry: index + alpha * 2^20 + halo * 2^28
	BucketEnds: { number }?,
	LastBucket: number,
}

local SplatGenerator = {}

SplatGenerator.ALPHA_SHIFT = ALPHA_SHIFT
SplatGenerator.HALO_FLAG = HALO_FLAG
-- Optional profiling (DevTools): seconds per phase and texel counts, accumulated while this is a table.
SplatGenerator.Profile = nil :: { [string]: number }?

------------------------------------------------------------------------------------------------
-- Buffer pool: stamps allocate and drop several buffers each; recycling them keeps the Luau GC (whose
-- incremental steps are charged to whoever allocates) out of the per-frame budget.
------------------------------------------------------------------------------------------------

local pool: { [number]: { buffer } } = {}
local POOL_PER_SIZE = 6

local function acquire(bytes: number): buffer
	local size = 256
	while size < bytes do
		size *= 2
	end
	local list = pool[size]
	if list and #list > 0 then
		return table.remove(list) :: buffer
	end
	return buffer.create(size)
end

local function release(b: buffer?)
	if b == nil then
		return
	end
	local size = buffer.len(b)
	if size < 256 then
		return
	end
	local list = pool[size]
	if list == nil then
		list = {}
		pool[size] = list
	end
	if #list < POOL_PER_SIZE then
		table.insert(list, b)
	end
end

local EMPTY = buffer.create(0)

local function bucketOf(seconds: number): number
	local bucket = floor(seconds / BUCKET_SECONDS)
	if bucket > MAX_BUCKET then
		return MAX_BUCKET
	elseif bucket < 0 then
		return 0
	end
	return bucket
end

-- normalised arrival time for body ratios 0.4 .. 1 in 64 steps (shared by every stamp)
local ARRIVAL_TN = table.create(ARRIVAL_STEPS + 1, 0)
for k = 0, ARRIVAL_STEPS do
	ARRIVAL_TN[k + 1] = SplatShape.bodyArrivalTn(ARRIVAL_START + (1 - ARRIVAL_START) * (k / ARRIVAL_STEPS))
end

-- body ratio (distance / final edge) -> bucket for one stamp's body duration
local function buildArrivalTable(bodyDuration: number, growth: boolean): { number }
	local tbl = table.create(ARRIVAL_STEPS + 1, 0)
	if growth then
		for k = 1, ARRIVAL_STEPS + 1 do
			tbl[k] = bucketOf(ARRIVAL_TN[k] * bodyDuration)
		end
	end
	return tbl
end

local function arrivalBucket(job: StampJob, ratio: number): number
	if ratio <= ARRIVAL_START then
		return 0
	end
	local k = floor((ratio - ARRIVAL_START) * ARRIVAL_SCALE)
	if k >= ARRIVAL_STEPS then
		return job.ArrivalTable[ARRIVAL_STEPS + 1]
	end
	return job.ArrivalTable[k + 1]
end

local function ensureCapacity(job: StampJob, extra: number)
	local needed = job.Count + extra
	if needed <= job.Capacity then
		return
	end
	local entries = acquire(needed * 8 * 2)
	buffer.copy(entries, 0, job.Entries, 0, job.Count * 8)
	release(job.Entries)
	job.Entries = entries
	job.Capacity = buffer.len(entries) // 8
end

-- Appends one entry (callers ensure capacity). alpha 1..255, bucket 0..255.
local function emit(job: StampJob, x: number, y: number, alpha: number, bucket: number, halo: boolean)
	local value = y * job.Params.PageWidth + x + alpha * ALPHA_SHIFT + bucket * BUCKET_SHIFT
	if halo then
		value += HALO_FLAG
	end
	writef64(job.Entries, job.Count * 8, value)
	job.Count += 1
	job.BucketCounts[bucket + 1] += 1
	if x < job.MinX then
		job.MinX = x
	end
	if x > job.MaxX then
		job.MaxX = x
	end
	if y < job.MinY then
		job.MinY = y
	end
	if y > job.MaxY then
		job.MaxY = y
	end
end

local function alphaOf(sd: number): number
	if sd <= -HALF_SOFT then
		return 255
	end
	return floor((HALF_SOFT - sd) * INV_SOFT_255 + 0.5)
end

-- q-space (stretched) point -> real texel offset (inverse of the gameplay stretch).
local function unstretch(job: StampJob, qx: number, qy: number): (number, number)
	local sa = job.Params.Stretch
	if sa <= 0 then
		return qx, qy
	end
	local along = qx * job.DirX + qy * job.DirY
	local delta = along * ((if along > 0 then 1 + sa else 1 + BEHIND * sa) - 1)
	return qx + job.DirX * delta, qy + job.DirY * delta
end

-- face-space direction (u, v) -> texel-space direction
local function faceToTexel(params: StampParams, u: number, v: number): (number, number)
	return params.Lxu * u + params.Lxv * v, params.Lyu * u + params.Lyv * v
end

--[[
	x-interval (texel coordinates) of row centre `yc` where both linear constraints hold:
	lo1 <= (x - ax) * c1x + (yc - ay) * c1y <= hi1 and lo2 <= (x - ax) * c2x + (yc - ay) * c2y <= hi2.
]]
local function slabSpan(
	yc: number,
	ax: number,
	ay: number,
	c1x: number,
	c1y: number,
	lo1: number,
	hi1: number,
	c2x: number,
	c2y: number,
	lo2: number,
	hi2: number
): (number?, number)
	local xa, xb = -math.huge, math.huge
	local k1 = (yc - ay) * c1y
	if abs(c1x) > 1e-9 then
		local p, q = (lo1 - k1) / c1x, (hi1 - k1) / c1x
		xa, xb = max(xa, min(p, q)), min(xb, max(p, q))
	elseif k1 < lo1 or k1 > hi1 then
		return nil, 0
	end
	local k2 = (yc - ay) * c2y
	if abs(c2x) > 1e-9 then
		local p, q = (lo2 - k2) / c2x, (hi2 - k2) / c2x
		xa, xb = max(xa, min(p, q)), min(xb, max(p, q))
	elseif k2 < lo2 or k2 > hi2 then
		return nil, 0
	end
	if xb < xa then
		return nil, 0
	end
	return ax + xa, ax + xb
end

------------------------------------------------------------------------------------------------
-- Extras (rays, satellites, spatter, drips), rasterised in real texel space.
------------------------------------------------------------------------------------------------

local function rasteriseRay(job: StampJob, ray: SplatShape.Ray, d: number, bodyDuration: number)
	local params = job.Params
	-- q-space geometry -> real texel offsets (endpoints exact; widths kept: rays are thin)
	local bqx, bqy = faceToTexel(params, ray.BaseX * d, ray.BaseY * d)
	local tqx, tqy = faceToTexel(params, ray.TipX * d, ray.TipY * d)
	local bx, by = unstretch(job, bqx, bqy)
	local tx, ty = unstretch(job, tqx, tqy)
	local rb, rt, bead = ray.BaseRadius * d, ray.TipRadius * d, ray.BeadRadius * d
	local edge, length = ray.Edge * d, ray.Length * d
	local ex, ey = tx - bx, ty - by
	local segment = sqrt(ex * ex + ey * ey)
	if segment < 1e-6 then
		return
	end
	ex, ey = ex / segment, ey / segment
	local reach = max(rb, bead) + HALF_SOFT + 0.5
	local baseRadial = 0.72 * edge
	local tipRadial = edge + length
	local growthOn = params.Growth
	local cx, cy = params.Cx, params.Cy
	local ax, ay = cx + bx, cy + by
	local y0 = max(params.ClipY0, floor(min(ay, cy + ty) - reach))
	local y1 = min(params.ClipY1 - 1, ceil(max(ay, cy + ty) + reach))
	local invSegment2 = 1 / (segment * segment)
	for y = y0, y1 do
		local yc = y + 0.5
		local xa, xb = slabSpan(yc, ax, ay, ex, ey, -reach, segment + reach, -ey, ex, -reach, reach)
		if xa == nil then
			continue
		end
		local x0 = max(params.ClipX0, ceil(xa - 0.5))
		local x1 = min(params.ClipX1 - 1, floor(xb - 0.5))
		if x1 < x0 then
			continue
		end
		ensureCapacity(job, x1 - x0 + 1)
		local py = yc - ay
		for x = x0, x1 do
			local px = x + 0.5 - ax
			local h = (px * ex * segment + py * ey * segment) * invSegment2
			if h < 0 then
				h = 0
			elseif h > 1 then
				h = 1
			end
			local dx, dy = px - ex * segment * h, py - ey * segment * h
			local sd = sqrt(dx * dx + dy * dy) - (rb + (rt - rb) * h)
			local ox, oy = px - ex * segment, py - ey * segment
			local beadSd = sqrt(ox * ox + oy * oy) - bead
			if beadSd < sd then
				sd = beadSd
				h = 1
			end
			if sd >= HALF_SOFT then
				continue
			end
			local bucket = 0
			if growthOn then
				local radial = baseRadial + h * (tipRadial - baseRadial)
				local tn
				if radial <= edge then
					tn = SplatShape.bodyArrivalTn(radial / max(edge, 1e-3))
				else
					tn = SplatShape.rayArrivalTn((radial - edge) / max(length, 1e-3))
				end
				bucket = bucketOf(tn * bodyDuration)
			end
			emit(job, x, y, alphaOf(sd), bucket, false)
		end
	end
end

-- Satellite droplet: a disc streaked along its flight direction (an ellipse in real space).
local function rasteriseDroplet(
	job: StampJob,
	qx: number,
	qy: number,
	uqx: number,
	uqy: number,
	radius: number,
	elongation: number,
	bucket: number
)
	local params = job.Params
	local sx, sy = unstretch(job, qx, qy)
	-- flight direction and elongation after the stretch (linear on the droplet's side of the centre)
	local fx, fy = uqx, uqy
	local stretchFactor = 1
	if params.Stretch > 0 then
		local side = qx * job.DirX + qy * job.DirY
		local s = if side > 0 then 1 + params.Stretch else 1 + BEHIND * params.Stretch
		local along = fx * job.DirX + fy * job.DirY
		fx += job.DirX * along * (s - 1)
		fy += job.DirY * along * (s - 1)
		stretchFactor = sqrt(fx * fx + fy * fy)
		fx, fy = fx / stretchFactor, fy / stretchFactor
	end
	local el = elongation * stretchFactor
	local squash = 1 - 1 / el
	local halfLength = radius * el + HALF_SOFT + 0.5 -- along the flight direction
	local halfWidth = radius + HALF_SOFT + 0.5 -- across it
	local cx, cy = params.Cx + sx, params.Cy + sy
	local y0 = max(params.ClipY0, floor(cy - halfLength))
	local y1 = min(params.ClipY1 - 1, ceil(cy + halfLength))
	for y = y0, y1 do
		local oy0 = y + 0.5 - cy
		local xa, xb = slabSpan(y + 0.5, cx, cy, fx, fy, -halfLength, halfLength, -fy, fx, -halfWidth, halfWidth)
		if xa == nil then
			continue
		end
		local x0 = max(params.ClipX0, ceil(xa - 0.5))
		local x1 = min(params.ClipX1 - 1, floor(xb - 0.5))
		if x1 < x0 then
			continue
		end
		ensureCapacity(job, x1 - x0 + 1)
		for x = x0, x1 do
			local ox = x + 0.5 - cx
			local oy = oy0
			local along = (ox * fx + oy * fy) * squash
			ox -= fx * along
			oy -= fy * along
			local sd = sqrt(ox * ox + oy * oy) - radius
			if sd < HALF_SOFT then
				emit(job, x, y, alphaOf(sd), bucket, false)
			end
		end
	end
end

-- Wall drip: a stream running down face -V from the body, thinning toward a bulb (INKWAVE, final state).
-- The face's V axis (the drip's depth) runs along texel rows or texel columns; everything that depends only on
-- the depth (meander, taper, arrival) is computed once per depth line, and each line only visits the narrow
-- cross range around the stream.
local function rasteriseDrip(job: StampJob, drip: SplatShape.Drip, d: number, dripDuration: number)
	local params = job.Params
	local r = params.Footprint
	local w = drip.HalfWidth
	local length = drip.BaseLength + drip.RunLength
	local bulb = drip.BulbRadius
	local growthOn = params.Growth
	local depthOnRows = params.Lyv ~= 0
	-- texel coordinate along the depth axis for face v: rows use y = Cy + Lyv * v * d, columns x = Cx + Lxv * v * d
	local depthSign = if depthOnRows then params.Lyv else params.Lxv
	local crossSign = if depthOnRows then params.Lxu else params.Lyu
	local depthCentre = if depthOnRows then params.Cy else params.Cx
	local crossCentre = if depthOnRows then params.Cx else params.Cy
	local depthMin = if depthOnRows then params.ClipY0 else params.ClipX0
	local depthMax = if depthOnRows then params.ClipY1 - 1 else params.ClipX1 - 1
	local crossMin = if depthOnRows then params.ClipX0 else params.ClipY0
	local crossMax = if depthOnRows then params.ClipX1 - 1 else params.ClipY1 - 1
	-- face v range of the drip (studs, relative to the footprint centre): from just above its top to below the bulb
	local vTop = drip.TopY + w
	local vBottom = drip.TopY - length - bulb * 1.3
	local l0 = depthCentre + depthSign * vTop * d
	local l1 = depthCentre + depthSign * vBottom * d
	local lineStart = max(depthMin, floor(min(l0, l1) - 1))
	local lineEnd = min(depthMax, ceil(max(l0, l1) + 1))
	local crossReach = max(w * 1.4, bulb) + (HALF_SOFT + 0.5) / d
	local baseLength, runLength = drip.BaseLength, max(drip.RunLength, 1e-4)
	for line = lineStart, lineEnd do
		local fv = (line + 0.5 - depthCentre) / (depthSign * d)
		local qy = fv - drip.TopY
		local ty = -qy / length
		if ty < 0 then
			ty = 0
		elseif ty > 1 then
			ty = 1
		end
		local wave = sin(qy / r * 9 + drip.Phase) * w * 0.35 * ty
		local taper = (ty - 0.05) / 0.8
		if taper < 0 then
			taper = 0
		elseif taper > 1 then
			taper = 1
		end
		taper = taper * taper * (3 - 2 * taper)
		local halfWidth = w * (1 - 0.4 * taper)
		local vertical = max(qy, -length - qy)
		local tqy = (qy + length - w * 0.3) * 0.8
		local streamBucket, bulbBucket = 0, 0
		if growthOn then
			local depth = -qy
			streamBucket = bucketOf(SplatShape.dripArrivalSeconds((depth - baseLength) / runLength, dripDuration))
			bulbBucket = bucketOf(SplatShape.dripArrivalSeconds((depth - bulb - baseLength) / runLength, dripDuration))
		end
		-- cross range around the (meandering) stream centre
		local centreU = drip.X - wave
		local c0 = crossCentre + crossSign * (centreU - crossReach) * d
		local c1 = crossCentre + crossSign * (centreU + crossReach) * d
		local crossStart = max(crossMin, floor(min(c0, c1)))
		local crossEnd = min(crossMax, ceil(max(c0, c1)))
		if crossEnd < crossStart then
			continue
		end
		ensureCapacity(job, crossEnd - crossStart + 1)
		for cross = crossStart, crossEnd do
			local fu = (cross + 0.5 - crossCentre) / (crossSign * d)
			local qx = fu - drip.X + wave
			local stream = max(abs(qx) - halfWidth, vertical)
			local bulbSd = sqrt(qx * qx + tqy * tqy) - bulb
			local sd = (if bulbSd < stream then bulbSd else stream) * d
			if sd < HALF_SOFT then
				local x = if depthOnRows then cross else line
				local y = if depthOnRows then line else cross
				emit(job, x, y, alphaOf(sd), if bulbSd < stream then bulbBucket else streamBucket, false)
			end
		end
	end
end

-- The stamp's cosmetic features in rasterisation order (computed once, when evaluation starts).
local function featureList(job: StampJob): { Feature }
	local params = job.Params
	local features = SplatShape.features({
		Kind = params.Kind,
		Seed = params.Seed,
		Radius = params.Radius,
		Footprint = params.Footprint,
		StretchX = params.StretchU,
		StretchY = params.StretchV,
		Stretch = params.Stretch,
		IsWall = params.IsWall,
		MinRadius = 0.45 / params.Density,
		Rays = params.Rays,
		Satellites = params.Satellites,
		Spatter = params.Spatter,
		Drips = params.Drips,
	})
	local list: { Feature } = {}
	for _, ray in features.Rays do
		table.insert(list, { Ray = ray })
	end
	for _, drop in features.Satellites do
		table.insert(list, { Drop = drop })
	end
	for _, dot in features.Spatter do
		table.insert(list, { Dot = dot })
	end
	for _, drip in features.Drips do
		table.insert(list, { Drip = drip })
	end
	return list
end

local function rasteriseFeature(job: StampJob, feature: Feature)
	local params = job.Params
	local d = params.Density
	local bodyDuration = params.BodyDuration
	local growthOn = params.Growth
	local ray, drop, dot, drip = feature.Ray, feature.Drop, feature.Dot, feature.Drip
	if ray then
		rasteriseRay(job, ray, d, bodyDuration)
	elseif drop then
		local qx, qy = faceToTexel(params, drop.X * d, drop.Y * d)
		local ux, uy = faceToTexel(params, drop.Ux, drop.Uy)
		local bucket = if growthOn then bucketOf(drop.ArrivalTn * bodyDuration) else 0
		rasteriseDroplet(job, qx, qy, ux, uy, drop.Radius * d, drop.Elongation, bucket)
	elseif dot then
		local qx, qy = faceToTexel(params, dot.X * d, dot.Y * d)
		local bucket = if growthOn then bucketOf(dot.ArrivalTn * bodyDuration) else 0
		rasteriseDroplet(job, qx, qy, 1, 0, dot.Radius * d, 1, bucket)
	elseif drip then
		rasteriseDrip(job, drip, d, params.DripDuration)
	end
end

------------------------------------------------------------------------------------------------
-- Body: outline polygon -> scan-line crossings -> spans.
------------------------------------------------------------------------------------------------

-- Margin (texels) around the outline where texels are evaluated exactly: AA band, halo, rounding.
local function exactMargin(params: StampParams): number
	return HALF_SOFT + 0.25 + (if params.Halo then HALO.WidthTexels else 0)
end

--[[
	Builds the outline polygon of the final body (wobble table samples, stretched) in texel offsets and records
	where it crosses every half-texel scan line. Sets the job's body row range.
]]
local function setupBody(job: StampJob)
	local params = job.Params
	local size = params.WobbleSize
	local tbl = params.WobbleTable
	local rpx = job.Rpx
	local vx = table.create(size, 0)
	local vy = table.create(size, 0)
	local minY, maxY = math.huge, -math.huge
	for k = 0, size - 1 do
		local angle = -PI + k * TWO_PI / size
		local fu, fv = cos(angle), sin(angle)
		local tx, ty = faceToTexel(params, fu, fv)
		local radius = rpx * tbl[k + 1]
		local x, y = unstretch(job, tx * radius, ty * radius)
		vx[k + 1] = x
		vy[k + 1] = y
		minY = min(minY, y)
		maxY = max(maxY, y)
	end
	local margin = exactMargin(params)
	local lineY0 = floor(params.Cy + minY - margin) - 1
	local lineCount = ceil((maxY - minY + 2 * margin + 3) * 2) + 1
	local crossings = acquire(lineCount * MAX_CROSSINGS * 4)
	local counts = acquire(lineCount)
	buffer.fill(counts, 0, 0, lineCount)
	local cy = params.Cy
	for k = 1, size do
		local k2 = if k == size then 1 else k + 1
		local ya, yb = cy + vy[k], cy + vy[k2]
		if ya == yb then
			continue
		end
		local xa, xb = params.Cx + vx[k], params.Cx + vx[k2]
		local lo, hi = min(ya, yb), max(ya, yb)
		-- lines with lo <= Y < hi (half-open: a vertex on a line counts once)
		local j0 = max(0, ceil((lo - lineY0) * 2))
		local j1 = min(lineCount - 1, ceil((hi - lineY0) * 2) - 1)
		local slope = (xb - xa) / (yb - ya)
		for j = j0, j1 do
			local lineY = lineY0 + j * 0.5
			if lineY < lo or lineY >= hi then
				continue
			end
			local count = readu8(counts, j)
			if count < MAX_CROSSINGS then
				writef32(crossings, (j * MAX_CROSSINGS + count) * 4, xa + (lineY - ya) * slope)
				writeu8(counts, j, count + 1)
			end
		end
	end
	-- sort each line's crossings (insertion sort; lines hold 2..MAX_CROSSINGS values)
	for j = 0, lineCount - 1 do
		local count = readu8(counts, j)
		local base = j * MAX_CROSSINGS * 4
		for a = 1, count - 1 do
			local value = readf32(crossings, base + a * 4)
			local b = a - 1
			while b >= 0 and readf32(crossings, base + b * 4) > value do
				writef32(crossings, base + (b + 1) * 4, readf32(crossings, base + b * 4))
				b -= 1
			end
			writef32(crossings, base + (b + 1) * 4, value)
		end
	end
	job.LineY0 = lineY0
	job.LineCount = lineCount
	job.Crossings = crossings
	job.CrossingCounts = counts
	-- fast-fill arrival thresholds: bucket b holds ratios below bodyGrow(end of bucket b), measured against the
	-- mean outline radius (only texels well inside use them; the exact edge uses the true outline)
	local thresholds: { number } = {}
	if params.Growth then
		local meanEdge = rpx * (params.WobbleMin + params.WobbleMax) * 0.5
		local lastBucket = floor(params.BodyDuration / BUCKET_SECONDS)
		for b = 0, math.min(lastBucket, MAX_BUCKET) - 1 do
			local ratio = SplatShape.bodyGrow(math.min(1, (b + 1) * BUCKET_SECONDS / params.BodyDuration))
			table.insert(thresholds, (ratio * meanEdge) ^ 2)
		end
	end
	job.FastThresholds = thresholds
	job.Row = max(params.ClipY0, floor(cy + minY - margin))
	job.RowEnd = min(params.ClipY1 - 1, ceil(cy + maxY + margin))
end

-- Scratch for the per-row "well inside" intervals (bodyRow runs to completion, so module scratch is safe).
local insideLo: { number } = table.create(MAX_CROSSINGS, 0)
local insideHi: { number } = table.create(MAX_CROSSINGS, 0)
local tempLo: { number } = table.create(MAX_CROSSINGS, 0)
local tempHi: { number } = table.create(MAX_CROSSINGS, 0)
local INSIDE_INSET = HALF_SOFT + 0.5 -- texels between a fast-filled texel centre and the outline, horizontally

--[[
	Intersects the current inside intervals (insideLo/Hi, `n` of them) with line j's spans shrunk by the inset.
	Returns the new interval count.
]]
local function intersectLine(job: StampJob, j: number, n: number): number
	if j < 0 or j >= job.LineCount then
		return 0
	end
	local count = readu8(job.CrossingCounts, j)
	local base = j * MAX_CROSSINGS * 4
	local crossings = job.Crossings
	local m = 0
	for k = 0, count - 2, 2 do
		local a = readf32(crossings, base + k * 4) + INSIDE_INSET
		local b = readf32(crossings, base + (k + 1) * 4) - INSIDE_INSET
		if b < a then
			continue
		end
		for i = 1, n do
			local lo = max(a, insideLo[i])
			local hi = min(b, insideHi[i])
			if hi >= lo and m < MAX_CROSSINGS then
				m += 1
				tempLo[m] = lo
				tempHi[m] = hi
			end
		end
	end
	for i = 1, m do
		insideLo[i] = tempLo[i]
		insideHi[i] = tempHi[i]
	end
	return m
end

--[[
	One body row: texels inside the outline by more than the margin are filled (no angle); texels near the
	outline are evaluated exactly (angle -> wobble -> signed distance -> coverage/halo); others are skipped.
]]
local function bodyRow(job: StampJob, y: number)
	local rowStarted = if SplatGenerator.Profile then os.clock() else 0
	local params = job.Params
	local margin = exactMargin(params)
	local lineY0 = job.LineY0
	local jMid = floor((y + 0.5 - lineY0) * 2 + 0.5)
	local reachLines = ceil(margin * 2)
	-- candidate x range: union of spans on the lines within the margin, widened by the margin
	local lo, hi = math.huge, -math.huge
	local counts = job.CrossingCounts
	local crossings = job.Crossings
	for j = max(0, jMid - reachLines), min(job.LineCount - 1, jMid + reachLines) do
		local count = readu8(counts, j)
		if count >= 2 then
			local base = j * MAX_CROSSINGS * 4
			lo = min(lo, readf32(crossings, base))
			hi = max(hi, readf32(crossings, base + (count - 1) * 4))
		end
	end
	if hi < lo then
		return
	end
	local cx = params.Cx
	local x0 = max(params.ClipX0, ceil(lo - margin - 0.5))
	local x1 = min(params.ClipX1 - 1, floor(hi + margin - 0.5))
	if x1 < x0 then
		return
	end

	ensureCapacity(job, x1 - x0 + 1)
	local entries = job.Entries
	local count = job.Count
	local rowBase = y * params.PageWidth
	local py = y + 0.5 - params.Cy
	local stretched = params.Stretch > 0
	local dirX, dirY, invAhead, invBehind = job.DirX, job.DirY, job.InvAhead, job.InvBehind
	local lxu, lyu, lxv, lyv = params.Lxu, params.Lyu, params.Lxv, params.Lyv
	local tbl, size = params.WobbleTable, params.WobbleSize
	local wobScale = size / TWO_PI
	local rpx = job.Rpx
	local growthOn = params.Growth
	local haloOn = params.Halo
	local arrivalTable = job.ArrivalTable
	local lastArrival = arrivalTable[ARRIVAL_STEPS + 1]
	local startCount = count

	-- "well inside" intervals: inside the outline on this row's centre line and one texel above and below,
	-- by INSIDE_INSET horizontally; texels there cannot be within the anti-aliasing band
	insideLo[1], insideHi[1] = -math.huge, math.huge
	local insideCount = intersectLine(job, jMid, 1)
	insideCount = intersectLine(job, jMid - 2, insideCount)
	insideCount = intersectLine(job, jMid + 2, insideCount)
	local interval = 1
	local nextLo = if insideCount >= 1 then insideLo[1] else math.huge
	local nextHi = if insideCount >= 1 then insideHi[1] else -math.huge
	-- fast-fill arrival: squared distances (against the mean outline) at which the bucket steps up
	local thresholds = job.FastThresholds
	local lastFast = #thresholds
	local fastBucket = 0
	local fullBase = rowBase + 255 * ALPHA_SHIFT
	local bucketCounts = job.BucketCounts
	local exactTexels = 0
	local loopStarted = if SplatGenerator.Profile then os.clock() else 0

	local x = x0
	while x <= x1 do
		local xc = x + 0.5
		while xc > nextHi and interval < insideCount do
			interval += 1
			nextLo, nextHi = insideLo[interval], insideHi[interval]
		end
		if xc >= nextLo and xc <= nextHi then
			-- a run of texels well inside the outline: full coverage, no angle
			local runEnd = min(x1, floor(nextHi - 0.5))
			if growthOn then
				for xx = x, runEnd do
					local px = xx + 0.5 - cx
					local qx, qy = px, py
					if stretched then
						local along = px * dirX + py * dirY
						local delta = along * ((if along > 0 then invAhead else invBehind) - 1)
						qx += dirX * delta
						qy += dirY * delta
					end
					local d2 = qx * qx + qy * qy
					while fastBucket < lastFast and d2 >= thresholds[fastBucket + 1] do
						fastBucket += 1
					end
					while fastBucket > 0 and d2 < thresholds[fastBucket] do
						fastBucket -= 1
					end
					writef64(entries, count * 8, fullBase + xx + fastBucket * BUCKET_SHIFT)
					bucketCounts[fastBucket + 1] += 1
					count += 1
				end
			else
				for xx = x, runEnd do
					writef64(entries, count * 8, fullBase + xx)
					count += 1
				end
				bucketCounts[1] += runEnd - x + 1
			end
			x = runEnd + 1
			continue
		end
		-- near the outline: exact evaluation
		exactTexels += 1
		local px = xc - cx
		local qx, qy = px, py
		if stretched then
			local along = px * dirX + py * dirY
			local delta = along * ((if along > 0 then invAhead else invBehind) - 1)
			qx += dirX * delta
			qy += dirY * delta
		end
		local dist = sqrt(qx * qx + qy * qy)
		local f = (atan2(lxv * qx + lyv * qy, lxu * qx + lyu * qy) + PI) * wobScale
		local i = floor(f)
		if i >= size then
			i = size - 1
		end
		local w0 = tbl[i + 1]
		local edge = rpx * (w0 + (tbl[i + 2] - w0) * (f - i))
		local sd = dist - edge
		if sd < HALF_SOFT then
			local alpha = if sd <= -HALF_SOFT then 255 else floor((HALF_SOFT - sd) * INV_SOFT_255 + 0.5)
			if alpha > 0 then
				local bucket = 0
				if growthOn then
					local ratio = dist / edge
					if ratio > ARRIVAL_START then
						local k = floor((ratio - ARRIVAL_START) * ARRIVAL_SCALE)
						bucket = if k >= ARRIVAL_STEPS then lastArrival else arrivalTable[k + 1]
					end
				end
				writef64(entries, count * 8, rowBase + x + alpha * ALPHA_SHIFT + bucket * BUCKET_SHIFT)
				bucketCounts[bucket + 1] += 1
				count += 1
			end
		elseif haloOn and sd < HALO_END then
			local haloAlpha = floor(HALO_SCALE * (1 - (sd - HALF_SOFT) * INV_HALO_WIDTH) + 0.5)
			if haloAlpha > 0 then
				writef64(entries, count * 8, rowBase + x + haloAlpha * ALPHA_SHIFT + HALO_FLAG + lastArrival * BUCKET_SHIFT)
				bucketCounts[lastArrival + 1] += 1
				count += 1
			end
		end
		x += 1
	end
	job.Count = count
	local profile = SplatGenerator.Profile
	if profile then
		local now = os.clock()
		profile.RowSetup = (profile.RowSetup or 0) + (loopStarted - rowStarted)
		profile.RowLoop = (profile.RowLoop or 0) + (now - loopStarted)
		profile.RowsCount = (profile.RowsCount or 0) + 1
		profile.ExactTexels = (profile.ExactTexels or 0) + exactTexels
		profile.CandidateTexels = (profile.CandidateTexels or 0) + (x1 - x0 + 1)
	end
	if count > startCount then
		-- conservative row bbox (the candidate range)
		if x0 < job.MinX then
			job.MinX = x0
		end
		if x1 > job.MaxX then
			job.MaxX = x1
		end
		if y < job.MinY then
			job.MinY = y
		end
		if y > job.MaxY then
			job.MaxY = y
		end
	end
end

-- Roller band body (no stretch; oriented along the travel direction). Small: evaluated per texel.
local function bandRow(job: StampJob, y: number)
	local params = job.Params
	local d = params.Density
	local r = params.Footprint * d
	local halfLength = params.BandHalfLength * d
	local py = y + 0.5 - params.Cy
	local dirX, dirY = job.DirX, job.DirY
	local reach = sqrt((halfLength + r * 0.1) ^ 2 + (r * BAND_ACROSS) ^ 2) + HALO.WidthTexels + SOFT
	local x0 = max(params.ClipX0, floor(params.Cx - reach))
	local x1 = min(params.ClipX1 - 1, ceil(params.Cx + reach))
	if x1 < x0 then
		return
	end
	ensureCapacity(job, x1 - x0 + 1)
	local seed = params.Seed
	for x = x0, x1 do
		local px = x + 0.5 - params.Cx
		local along = px * dirX + py * dirY
		local across = -px * dirY + py * dirX
		local sd = SplatShape.sdBand(along, across, r, halfLength, seed)
		if sd < HALF_SOFT then
			local bucket = 0
			if params.Growth then
				bucket = arrivalBucket(job, abs(along) / max(halfLength, 1e-3))
			end
			emit(job, x, y, alphaOf(sd), bucket, false)
		elseif params.Halo and sd < HALO_END then
			local haloAlpha = floor(HALO_SCALE * (1 - (sd - HALF_SOFT) * INV_HALO_WIDTH) + 0.5)
			if haloAlpha > 0 then
				emit(job, x, y, haloAlpha, job.ArrivalTable[ARRIVAL_STEPS + 1], true)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Sort.
------------------------------------------------------------------------------------------------

local function releaseScratch(job: StampJob)
	release(job.Entries)
	release(job.Crossings)
	release(job.CrossingCounts)
	job.Entries = EMPTY
	job.Capacity = 0
	job.Crossings = EMPTY
	job.CrossingCounts = EMPTY
end

local function sortEntries(job: StampJob)
	local count = job.Count
	local entries = job.Entries
	if not job.Params.Growth then
		-- every entry is in bucket 0: just narrow the entries
		local sorted = acquire(max(count, 1) * 4)
		for i = 0, count - 1 do
			writeu32(sorted, i * 4, readf64(entries, i * 8))
		end
		job.Sorted = sorted
		job.BucketEnds = { count }
		job.LastBucket = 0
		releaseScratch(job)
		return
	end
	local counts = job.BucketCounts
	local lastBucket = 0
	for b = MAX_BUCKET, 0, -1 do
		if counts[b + 1] > 0 then
			lastBucket = b
			break
		end
	end
	-- BucketEnds[k + 1] = exclusive end index of all entries with bucket <= k
	local ends = table.create(lastBucket + 1, 0)
	local offsets = table.create(lastBucket + 1, 0)
	local running = 0
	for k = 0, lastBucket do
		offsets[k + 1] = running
		running += counts[k + 1]
		ends[k + 1] = running
	end
	local sorted = acquire(max(count, 1) * 4)
	for i = 0, count - 1 do
		local value = readf64(entries, i * 8)
		local b = floor(value / BUCKET_SHIFT)
		local slot = offsets[b + 1]
		offsets[b + 1] = slot + 1
		writeu32(sorted, slot * 4, value - b * BUCKET_SHIFT)
	end
	job.Sorted = sorted
	job.BucketEnds = ends
	job.LastBucket = lastBucket
	releaseScratch(job)
end

------------------------------------------------------------------------------------------------
-- Public.
------------------------------------------------------------------------------------------------

--[[
	Body outline scale in texels: the footprint radius plus a sub-texel outward bias, so a cell the gameplay grid
	claims (ratio <= 0.97) always shows at least half coverage, even on tiny footprints where 3 % of the radius is
	less than a texel.
]]
local function bodyRadius(params: StampParams): number
	return params.Footprint * params.Density + BODY_BIAS
end
SplatGenerator.bodyRadius = bodyRadius

function SplatGenerator.newJob(params: StampParams): StampJob
	local rpx = bodyRadius(params)
	local dirX, dirY = 0, 0
	if params.Kind == "Roll" or params.Stretch > 0 then
		dirX, dirY = faceToTexel(params, params.StretchU, params.StretchV)
		local length = sqrt(dirX * dirX + dirY * dirY)
		if length > 1e-6 then
			dirX, dirY = dirX / length, dirY / length
		else
			dirX, dirY = 1, 0
		end
	end
	return {
		Params = params,
		Features = nil,
		FeatureIndex = 1,
		Phase = 1,
		Row = 0,
		RowEnd = -1,
		Count = 0,
		Capacity = 0,
		-- entry estimate: the body's bounding disc (stretched) plus room for rays, droplets and drips
		Estimate = math.max(512, floor(5 * (rpx + 4) ^ 2 * (1 + params.Stretch))),
		Entries = EMPTY,
		MinX = math.huge,
		MinY = math.huge,
		MaxX = -math.huge,
		MaxY = -math.huge,
		Rpx = rpx,
		DirX = dirX,
		DirY = dirY,
		InvAhead = 1 / (1 + params.Stretch),
		InvBehind = 1 / (1 + BEHIND * params.Stretch),
		ArrivalTable = buildArrivalTable(params.BodyDuration, params.Growth),
		FastThresholds = {},
		BucketCounts = table.create(MAX_BUCKET + 1, 0),
		LineY0 = 0,
		LineCount = 0,
		Crossings = EMPTY,
		CrossingCounts = EMPTY,
		Sorted = nil,
		BucketEnds = nil,
		LastBucket = 0,
	}
end

--[[
	Advances the job until `deadline` (os.clock seconds) or completion. Returns true when the entries are sorted
	and ready (job.Sorted, job.BucketEnds, job.LastBucket, job.Count, bbox MinX..MaxY).
]]

local function profileAdd(key: string, started: number, kind: string?)
	local profile = SplatGenerator.Profile
	if profile then
		local elapsed = os.clock() - started
		profile[key] = (profile[key] or 0) + elapsed
		if kind ~= nil then
			-- (Chat 37) per visual kind as well (which splats cost what)
			local kindKey = kind .. "." .. key
			profile[kindKey] = (profile[kindKey] or 0) + elapsed
		end
	end
end

function SplatGenerator.evaluate(job: StampJob, deadline: number): boolean
	local roll = job.Params.Kind == "Roll"
	local started = os.clock()
	local kind: string? = if SplatGenerator.Profile ~= nil then job.Params.Kind else nil
	if job.Phase == 1 then
		if job.Capacity == 0 then
			local entries = acquire(job.Estimate * 8)
			job.Entries = entries
			job.Capacity = buffer.len(entries) // 8
		end
		local features: { Feature } = job.Features or featureList(job)
		job.Features = features
		-- one feature per slice: a bomb's long wall drips never hold the frame past the deadline
		while job.FeatureIndex <= #features do
			rasteriseFeature(job, features[job.FeatureIndex])
			job.FeatureIndex += 1
			if job.FeatureIndex <= #features and os.clock() >= deadline then
				profileAdd("Extras", started, kind)
				return false
			end
		end
		job.Features = nil
		job.Phase = 2
		profileAdd("Extras", started, kind)
		started = os.clock()
		if #features > 0 and started >= deadline then
			return false -- the outline setup starts next slice
		end
	end
	if job.Phase == 2 then
		if roll then
			local params = job.Params
			local d = params.Density
			local reach = sqrt((params.BandHalfLength * d + params.Footprint * d * 0.1) ^ 2 + (params.Footprint * d * BAND_ACROSS) ^ 2)
				+ HALO.WidthTexels
				+ SOFT
			job.Row = max(params.ClipY0, floor(params.Cy - reach))
			job.RowEnd = min(params.ClipY1 - 1, ceil(params.Cy + reach))
		else
			setupBody(job)
		end
		job.Phase = 3
		profileAdd("Setup", started, kind)
		started = os.clock()
	end
	if job.Phase == 3 then
		local row = job.Row
		local rowEnd = job.RowEnd
		while row <= rowEnd do
			if roll then
				bandRow(job, row)
			else
				bodyRow(job, row)
			end
			row += 1
			if row % 4 == 0 and os.clock() >= deadline then
				break
			end
		end
		job.Row = row
		profileAdd("Rows", started, kind)
		started = os.clock()
		if row <= rowEnd then
			return false
		end
		job.Phase = 4
		if started >= deadline then
			return false -- sort in the next slice (a bomb's sort alone is ~1 ms)
		end
	end
	if job.Phase == 4 then
		sortEntries(job)
		job.Phase = 5
		profileAdd("Sort", started, kind)
		local profile = SplatGenerator.Profile
		if profile ~= nil and kind ~= nil then
			profile[kind .. ".Stamps"] = (profile[kind .. ".Stamps"] or 0) + 1
			profile[kind .. ".Entries"] = (profile[kind .. ".Entries"] or 0) + job.Count
		end
	end
	return true
end

--[[
	Returns a finished job's entry buffer to the pool (call once nothing reads job.Sorted any more).
	The sorted buffer may be larger than Count * 4 bytes: readers only use the first Count entries.
]]
function SplatGenerator.releaseJob(job: StampJob)
	release(job.Sorted)
	job.Sorted = nil
	if job.Phase < 5 then
		releaseScratch(job)
	end
end

-- Evaluates a job to completion (tests, instant rendering).
function SplatGenerator.evaluateAll(job: StampJob)
	while not SplatGenerator.evaluate(job, math.huge) do
		-- evaluate returns true once done; math.huge never interrupts
	end
end

-- Decodes one sorted entry into (index, alpha, isHalo).
function SplatGenerator.decode(value: number): (number, number, boolean)
	local index = value % ALPHA_SHIFT
	local rest = (value - index) / ALPHA_SHIFT
	local alpha = rest % 256
	return index, alpha, rest >= 256
end

--[[
	Reference (slow, exact) body coverage at texel (x, y) for tests: alpha 0..255 of the body alone (no halo,
	no extras), evaluating the stretched offset, the face-space angle and the interpolated wobble directly.
]]
function SplatGenerator.referenceBodyAlpha(params: StampParams, x: number, y: number): number
	local rpx = bodyRadius(params)
	local px, py = x + 0.5 - params.Cx, y + 0.5 - params.Cy
	local dirX, dirY = faceToTexel(params, params.StretchU, params.StretchV)
	local length = sqrt(dirX * dirX + dirY * dirY)
	local qx, qy = px, py
	if params.Stretch > 0 and length > 1e-6 then
		qx, qy = SplatShape.stretchOffset(px, py, dirX / length, dirY / length, params.Stretch)
	end
	local fu = params.Lxu * qx + params.Lyu * qy
	local fv = params.Lxv * qx + params.Lyv * qy
	local edge = rpx * SplatShape.sampleWobbleTable(params.WobbleTable, params.WobbleSize, atan2(fv, fu))
	local sd = sqrt(qx * qx + qy * qy) - edge
	if sd >= HALF_SOFT then
		return 0
	end
	return alphaOf(sd)
end

return SplatGenerator
