--!strict
--[[
	SplatShape — pure maths of a visual splat (no Instances, no side effects).

	The body outline is INKWAVE's organic blob (`blobWobble`, Reference/INKWAVE_Systems.md §1.1) evaluated by the
	SAME code as the gameplay claim mask (Shared/Paint/PaintMath, PAINT_API.md §3): `wobble` is
	PaintMath.WobbleAngle and `stretchOffset` is PaintMath.Smear, so the two can never drift apart. The rendered
	ink edge sits just outside the claimed cells (the grid claims at ratio 0.97, the visuals draw to 1.0).
	Everything else here (rays, satellite droplets, spatter, drips, growth timings) is cosmetic and seeded from the
	record's Seed, so every client draws the same splat.

	Owner: Chat 05 (private helper of PaintRenderer).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintMath = require(ReplicatedStorage.Shared.Paint.PaintMath)
local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)

local GROWTH = PaintVisualConfig.Growth
local KIND_THRESHOLDS = PaintVisualConfig.KindThresholds
local SMEAR_BEHIND = PaintConfig.SmearBehindFactor
local TWO_PI = 2 * math.pi

export type KindName = "Shot" | "Line" | "Blast" | "Bomb" | "Trail" | "Drop" | "Roll"

export type KindInfo = {
	Rays: number,
	Satellites: number,
	Spatter: number,
	Drips: number,
	Reach: number,
	Big: boolean,
}

local SplatShape = {}

SplatShape.WOBBLE_MAX = PaintMath.WOBBLE_MAX -- upper bound of wobble() (1.588: lobes + both fingers)
SplatShape.WOBBLE_MIN = PaintMath.WOBBLE_MIN -- lower bound of wobble() (0.702)
SplatShape.WOBBLE_CLIP = PaintConfig.WobbleClip -- the gameplay mask never claims beyond 1.5 r (INKWAVE WOB_MAX)
SplatShape.CLAIM_RATIO = PaintConfig.BlobEdgeThreshold -- the grid claims cells with d / (r * wobble) <= 0.97

-- GLSL-style hash: fract(sin(n) * 43758.5453123), in [0, 1).
function SplatShape.hash(n: number): number
	local x = math.sin(n) * 43758.5453123
	return x - math.floor(x)
end

-- Record seed (u16 0..65535) -> INKWAVE seed in [0, 1).
function SplatShape.seedUnit(seed: number): number
	return (math.floor(seed) % 65536) / 65536
end

-- INKWAVE blobWobble(angle, seed): organic lobes plus two narrow "fingers" (the gameplay mask's own function).
-- Range [WOBBLE_MIN, WOBBLE_MAX].
function SplatShape.wobble(angle: number, s: number): number
	return PaintMath.WobbleAngle(angle, s)
end

-- Table size for a wobble lookup: enough samples for the outline of a footprint of `radiusTexels`, multiple of 4.
function SplatShape.wobbleTableSize(radiusTexels: number): number
	local wanted = TWO_PI * math.max(radiusTexels, 1) / 1.5
	local size = PaintVisualConfig.WobbleTableMin
	while size < wanted and size < PaintVisualConfig.WobbleTableMax do
		size *= 2
	end
	return size
end

--[[
	Samples wobble() at `size` evenly spaced angles over [-pi, pi). Entry k (1-based) is angle -pi + (k-1) * 2pi/size;
	entry size+1 repeats entry 1 so linear interpolation never needs a wrap. Returns the table and its min/max.
]]
function SplatShape.buildWobbleTable(s: number, size: number): ({ number }, number, number)
	local tbl = table.create(size + 1, 0)
	local minValue, maxValue = math.huge, -math.huge
	for k = 0, size - 1 do
		local value = SplatShape.wobble(-math.pi + k * TWO_PI / size, s)
		tbl[k + 1] = value
		minValue = math.min(minValue, value)
		maxValue = math.max(maxValue, value)
	end
	tbl[size + 1] = tbl[1]
	return tbl, minValue, maxValue
end

-- Linear interpolation into a table from buildWobbleTable.
function SplatShape.sampleWobbleTable(tbl: { number }, size: number, angle: number): number
	local f = (angle + math.pi) * (size / TWO_PI)
	local i = math.floor(f)
	if i >= size then
		i -= size
		f -= size
	elseif i < 0 then
		i += size
		f += size
	end
	local w0 = tbl[i + 1]
	return w0 + (tbl[i + 2] - w0) * (f - i)
end

--[[
	The stretch transform of the gameplay mask (PaintMath.Smear): offsets ahead of the centre (along the unit
	travel direction dx, dy) are compressed by 1 + sa, offsets behind by 1 + 0.25 sa. Returns the stretched offset.
]]
function SplatShape.stretchOffset(px: number, py: number, dx: number, dy: number, sa: number): (number, number)
	if sa <= 0 then
		return px, py
	end
	return PaintMath.Smear(px, py, dx, dy, sa)
end

-- Inverse of stretchOffset (q-space -> real offsets).
function SplatShape.unstretchOffset(qx: number, qy: number, dx: number, dy: number, sa: number): (number, number)
	if sa <= 0 then
		return qx, qy
	end
	local along = qx * dx + qy * dy
	local scale = if along > 0 then 1 + sa else 1 + SMEAR_BEHIND * sa
	local delta = along * (scale - 1)
	return qx + dx * delta, qy + dy * delta
end

--[[
	Visual kind for a record (records carry no kind): stripes are roller bands; stretched splats are shots or
	charger lines; otherwise by radius (INKWAVE paint.js _kind, radii converted to studs).
]]
function SplatShape.inferKind(shape: string, radius: number, stretch: number, hasDirection: boolean): KindName
	local kind: KindName = "Trail"
	if shape == "Stripe" then
		kind = "Roll"
	elseif hasDirection and stretch > 0 then
		kind = if stretch >= KIND_THRESHOLDS.LineStretch then "Line" else "Shot"
	elseif radius >= KIND_THRESHOLDS.BombRadius then
		kind = "Bomb"
	elseif radius >= KIND_THRESHOLDS.BlastRadius then
		kind = "Blast"
	elseif radius < KIND_THRESHOLDS.DropRadius then
		kind = "Drop"
	end
	return kind
end

function SplatShape.kindInfo(kind: KindName): KindInfo
	return (PaintVisualConfig.Kinds :: any)[kind] :: KindInfo
end

-- Seconds for the body to spread (0.1 - 0.3 s): 0.085 + min(0.22, 0.075 s/m).
function SplatShape.bodyDuration(radius: number): number
	return GROWTH.BodyBaseSeconds + math.min(GROWTH.BodyMaxExtraSeconds, radius * GROWTH.BodySecondsPerStud)
end

-- Seconds wall drips keep running: 1.1 + min(2.2, 1.5 s/m).
function SplatShape.dripDuration(radius: number): number
	return GROWTH.DripBaseSeconds + math.min(GROWTH.DripMaxExtraSeconds, radius * GROWTH.DripSecondsPerStud)
end

-- Body scale at normalised time tn: 0.4 -> 1 with a quartic ease-out.
function SplatShape.bodyGrow(tn: number): number
	local t = math.clamp(tn, 0, 1)
	local eased = 1 - (1 - t) ^ GROWTH.BodyEaseExponent
	return GROWTH.BodyStartScale + (1 - GROWTH.BodyStartScale) * eased
end

--[[
	Inverse of bodyGrow: the normalised time at which a point at `ratio` = distance / final edge distance is first
	covered. 0 inside the initial 40 % disc, 1 at the final edge.
]]
function SplatShape.bodyArrivalTn(ratio: number): number
	if ratio <= GROWTH.BodyStartScale then
		return 0
	end
	if ratio >= 1 then
		return 1
	end
	local eased = (ratio - GROWTH.BodyStartScale) / (1 - GROWTH.BodyStartScale)
	return 1 - (1 - eased) ^ (1 / GROWTH.BodyEaseExponent)
end

-- Ray length fraction at tn: 1 - (1 - min(1, 1.4 tn))^3.
function SplatShape.rayGrow(tn: number): number
	local t = math.min(1, math.max(0, tn) * GROWTH.RaySpeed)
	return 1 - (1 - t) ^ 3
end

-- Inverse of rayGrow.
function SplatShape.rayArrivalTn(fraction: number): number
	if fraction <= 0 then
		return 0
	end
	if fraction >= 1 then
		return 1 / GROWTH.RaySpeed
	end
	return (1 - (1 - fraction) ^ (1 / 3)) / GROWTH.RaySpeed
end

-- Drip progress 0..1 after `t` seconds of a drip lasting `duration`: 1 - (1 - t/duration)^2.2.
function SplatShape.dripProgress(t: number, duration: number): number
	local x = math.clamp(t / duration, 0, 1)
	return 1 - (1 - x) ^ GROWTH.DripExponent
end

-- Inverse of dripProgress: seconds until the drip progress reaches `progress`.
function SplatShape.dripArrivalSeconds(progress: number, duration: number): number
	if progress <= 0 then
		return 0
	end
	if progress >= 1 then
		return duration
	end
	return duration * (1 - (1 - progress) ^ (1 / GROWTH.DripExponent))
end

-- Per-splat tone multiplier (INKWAVE: 0.93 + 0.13 * hsh(seed * 1.73)).
function SplatShape.tone(s: number): number
	local tone = PaintVisualConfig.Tone
	return tone.Min + tone.Range * SplatShape.hash(s * 1.73)
end

------------------------------------------------------------------------------------------------
-- Cosmetic features in face space (studs, relative to the footprint centre, before the stretch).
------------------------------------------------------------------------------------------------

export type Ray = {
	Ux: number, -- unit direction
	Uy: number,
	Edge: number, -- body edge distance along the ray (final)
	BaseX: number, -- base point (0.72 x edge)
	BaseY: number,
	TipX: number, -- tip (final)
	TipY: number,
	Length: number, -- ray length beyond the edge (final)
	BaseRadius: number,
	TipRadius: number,
	BeadRadius: number,
}

export type Satellite = {
	X: number, -- centre (q-space)
	Y: number,
	Ux: number, -- flight direction
	Uy: number,
	Radius: number,
	Elongation: number, -- streak factor along the flight direction
	ArrivalTn: number,
}

export type Dot = {
	X: number,
	Y: number,
	Radius: number,
	ArrivalTn: number,
}

export type Drip = {
	X: number, -- start across the face (face-space x) and top (y, negative = below the centre)
	TopY: number,
	BaseLength: number, -- length at dT = 0 (the sag)
	RunLength: number, -- extra length at dT = 1
	HalfWidth: number,
	BulbRadius: number, -- final bulb radius
	Phase: number, -- meander phase
}

export type FeatureOptions = {
	Kind: KindName,
	Seed: number, -- s in [0, 1)
	Radius: number, -- record radius R (studs)
	Footprint: number, -- footprint radius r on this face (studs)
	StretchX: number, -- unit travel direction projected on the face (0, 0 = none)
	StretchY: number,
	Stretch: number, -- sa on this face
	IsWall: boolean,
	MinRadius: number, -- smallest feature radius (studs) = about half a texel
	Rays: boolean,
	Satellites: boolean,
	Spatter: boolean,
	Drips: boolean,
}

export type Features = {
	Rays: { Ray },
	Satellites: { Satellite },
	Spatter: { Dot },
	Drips: { Drip },
}

local function bendDown(ux: number, uy: number, amount: number): (number, number)
	local bx = ux * (1 - amount)
	local by = uy * (1 - amount) - amount
	local length = math.sqrt(bx * bx + by * by)
	if length < 1e-6 then
		return 0, -1
	end
	return bx / length, by / length
end

-- All cosmetic features of one splat on one face, in their final (fully landed) state. Deterministic.
function SplatShape.features(options: FeatureOptions): Features
	local info = SplatShape.kindInfo(options.Kind)
	local s = options.Seed
	local r = options.Footprint
	local sa = options.Stretch
	local big = info.Big
	local fall = math.clamp(r / math.max(options.Radius, 1e-3), 0, 1)
	local stretched = sa > 0
	local dirAngle = if stretched then math.atan2(options.StretchY, options.StretchX) else 0
	local spread = TWO_PI + (2.5 - TWO_PI) * math.clamp(sa * 1.2, 0, 1)
	local result: Features = { Rays = {}, Satellites = {}, Spatter = {}, Drips = {} }
	local hash = SplatShape.hash

	if options.Rays then
		local count = info.Rays
		for k = 0, count - 1 do
			local h1 = hash(s * 7.31 + k * 1.93)
			local h2 = hash(s * 3.17 + k * 5.71)
			local h3 = hash(s * 11.3 + k * 2.39)
			local angle = if stretched
				then dirAngle + (h1 - 0.5) * spread
				else (k + 0.35 + 0.6 * h1) / count * TWO_PI + s * TWO_PI
			local ux, uy = math.cos(angle), math.sin(angle)
			local edge = r * SplatShape.wobble(angle, s)
			local length = r * (0.07 + (if big then 0.5 else 0.4) * h2 * h2 * h2)
			local tipRadius = math.max(r * (0.012 + 0.012 * h3), options.MinRadius)
			local side = length * 0.18 * (h1 - 0.5)
			table.insert(result.Rays, {
				Ux = ux,
				Uy = uy,
				Edge = edge,
				BaseX = ux * edge * 0.72,
				BaseY = uy * edge * 0.72,
				TipX = ux * (edge + length) - uy * side,
				TipY = uy * (edge + length) + ux * side,
				Length = length,
				BaseRadius = r * (0.055 + 0.06 * h3),
				TipRadius = tipRadius,
				BeadRadius = tipRadius * (1.6 + 1.4 * h2),
			})
		end
	end

	if options.Satellites then
		for k = 0, info.Satellites - 1 do
			local h1 = hash(s * 13.1 + k * 7.7)
			local h2 = hash(s * 5.3 + k * 3.1)
			local h3 = hash(s * 9.9 + k * 1.7)
			local angle = if stretched then dirAngle + (h1 - 0.5) * spread else h1 * TWO_PI
			local ux, uy = math.cos(angle), math.sin(angle)
			if options.IsWall then
				ux, uy = bendDown(ux, uy, 0.32)
			end
			local distance = r * (1.1 + (if big then 1.05 else 0.8) * h2 * h2)
			local radius = r * (0.028 + 0.085 * h3) * fall * (1 - 0.4 * h2) * (if big then 0.8 else 1)
			if radius >= options.MinRadius * 0.5 then
				table.insert(result.Satellites, {
					X = ux * distance,
					Y = uy * distance,
					Ux = ux,
					Uy = uy,
					Radius = math.max(radius, options.MinRadius),
					Elongation = 1 + (0.5 + 1.6 * sa) * h2,
					ArrivalTn = 0.28 + 0.95 * h2 + 0.1,
				})
			end
		end
	end

	if options.Spatter then
		for k = 0, info.Spatter - 1 do
			local h1 = hash(s * 17.9 + k * 4.13)
			local h2 = hash(s * 2.71 + k * 8.09)
			local h3 = hash(s * 6.47 + k * 3.37)
			local angle = if stretched then dirAngle + (h1 - 0.5) * spread * 1.15 else h1 * TWO_PI
			local ux, uy = math.cos(angle), math.sin(angle)
			if options.IsWall then
				ux, uy = bendDown(ux, uy, 0.25)
			end
			local distance = r * (1.3 + 1.2 * h2)
			table.insert(result.Spatter, {
				X = ux * distance,
				Y = uy * distance,
				Radius = math.max(r * (0.011 + 0.02 * h3) * fall, options.MinRadius * 2),
				ArrivalTn = 0.45 + 0.95 * h2,
			})
		end
	end

	if options.Drips and options.IsWall and info.Drips > 0 and fall > PaintVisualConfig.Faces.WallDripMinFall then
		-- INKWAVE counts extra streams per metre of radius: floor(1.2 * R_m) = floor(0.3 * R_studs).
		local count = math.min(6, info.Drips + math.floor(options.Radius * 0.3))
		for k = 0, count - 1 do
			local h1 = hash(s * 3.7 + k * 11.3)
			local h2 = hash(s * 8.1 + k * 2.9)
			local h3 = hash(s * 4.3 + k * 5.9)
			if k > 1 and h3 < 0.3 then
				continue
			end
			local x = (h1 * 2 - 1) * r * 0.72
			local c = math.sqrt(math.max(1 - (x / r) ^ 2, 0))
			local halfWidth = r * (0.042 + 0.04 * h3) * (0.75 + 0.35 * fall)
			table.insert(result.Drips, {
				X = x,
				TopY = -c * r * 0.7,
				BaseLength = c * r * 0.25,
				RunLength = r * (0.3 + 2.3 * h2 * h2) * fall,
				HalfWidth = halfWidth,
				BulbRadius = halfWidth * (1.2 + 0.35 * h2),
				Phase = s * 20 + k * 2.3,
			})
		end
	end

	return result
end

-- Distance from point (px, py) to a tapered segment a -> b with radii ra -> rb (INKWAVE sdRay).
function SplatShape.sdTaperedSegment(
	px: number,
	py: number,
	ax: number,
	ay: number,
	bx: number,
	by: number,
	ra: number,
	rb: number
): (number, number)
	local pax, pay = px - ax, py - ay
	local bax, bay = bx - ax, by - ay
	local h = math.clamp((pax * bax + pay * bay) / math.max(bax * bax + bay * bay, 1e-8), 0, 1)
	local dx, dy = pax - bax * h, pay - bay * h
	return math.sqrt(dx * dx + dy * dy) - (ra + (rb - ra) * h), h
end

--[[
	Roller band SDF (INKWAVE): rounded rectangle along the roll (half-width 0.62 r, corner 0.1 r: the gameplay
	stripe), with wavy long edges. q = (along, across). INKWAVE's waves (0.03 r + 0.018 r) are shifted outward by
	their full amplitude, so the drawn edge never dips inside the claimed band (claimed where the band SDF <=
	-0.03 r): the long edges sit 0.03 r to 0.126 r outside the claim, like a blob's 1.0 vs 0.97.
]]
SplatShape.BAND_WAVE = 0.048 -- wave amplitude (x r), also the outward shift
SplatShape.BAND_REACH_ACROSS = PaintConfig.StripeHalfWidth + 2 * 0.048 + PaintConfig.StripeCorner -- 0.816 r

function SplatShape.sdBand(
	along: number,
	across: number,
	r: number,
	halfLength: number,
	s: number
): number
	local wave = r
		* (SplatShape.BAND_WAVE + 0.03 * math.sin(along / r * 9 + s * 30) + 0.018 * math.sin(along / r * 23 + s * 11))
	local dqx = math.abs(along) - halfLength
	local dqy = math.abs(across) - (r * PaintConfig.StripeHalfWidth + wave)
	local ox, oy = math.max(dqx, 0), math.max(dqy, 0)
	return math.sqrt(ox * ox + oy * oy) + math.min(math.max(dqx, dqy), 0) - r * PaintConfig.StripeCorner
end

return SplatShape
