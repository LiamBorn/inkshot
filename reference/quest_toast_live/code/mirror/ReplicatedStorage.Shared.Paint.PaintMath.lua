--!strict
--[[
	PaintMath — the pure maths of a splat's claim mask, shared by the gameplay grid (TurfGrid) and the
	visual renderer (PaintRenderer, Chat 05) so both agree on every edge.

	* Wobble: INKWAVE's organic blob outline `blobWobble(angle, seed)` (53b9aa3:src/world/paint.js:42-46)
	  = 1 + 0.12 sin(3a + 6.2831s) + 0.08 sin(5a + 17s) + 0.05 sin(7a + 41s) + 0.03 sin(11a + 73s)
	      + 0.018 sin(17a + 29s) + 0.17 max(cos(a - 37.7s), 0)^28 + 0.12 max(cos(a - 53.3s - 2.1), 0)^36
	  with s = Seed / 65536 in [0, 1). `WobbleAngle` is that formula verbatim. `WobbleCS` evaluates the
	  same function from (cos a, sin a) using complex powers and integer-power squaring: only + - * /,
	  which are correctly rounded IEEE operations on every CPU, so the per-cell test does not depend on
	  a platform's libm (sin/cos/atan2/pow can differ in the last bit between x86 and ARM).
	* Smear: a stretched blob is compressed ahead of the centre by 1 + stretch and behind by
	  1 + 0.25 stretch (teardrop pointing along the travel direction).
	* Round claim: d / (rr * wobble) <= 0.97, never beyond rr * 1.5 (after the smear).
	* Stripe claim (roller band): rounded rectangle SDF <= -0.03 rr.
	* Hashing helpers for the incremental grid hash and the layout hash (exact 32-bit arithmetic).

	Owner: Chat 04. Spec: Documentation/PAINT_API.md §3.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)

local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt
local abs = math.abs
local max = math.max
local min = math.min
local bxor = bit32.bxor
local rshift = bit32.rshift

local BLOB_THRESHOLD = PaintConfig.BlobEdgeThreshold
local WOBBLE_CLIP = PaintConfig.WobbleClip
local INNER_FACTOR = PaintConfig.BlobEdgeThreshold * PaintConfig.WobbleLowerBound
local SMEAR_BEHIND = PaintConfig.SmearBehindFactor
local STRIPE_EDGE = PaintConfig.StripeEdge

local TWO32 = 4294967296
local SEED_RANGE = 65536

-- INKWAVE blobWobble coefficients (shape definition, not tunables).
local A3, A5, A7, A11, A17 = 0.12, 0.08, 0.05, 0.03, 0.018
local P3, P5, P7, P11, P17 = 6.2831, 17.0, 41.0, 73.0, 29.0
local FINGER1_AMP, FINGER1_PHASE = 0.17, 37.7 -- power 28
local FINGER2_AMP, FINGER2_PHASE, FINGER2_OFFSET = 0.12, 53.3, 2.1 -- power 36

export type WobbleParams = {
	C3: number,
	S3: number,
	C5: number,
	S5: number,
	C7: number,
	S7: number,
	C11: number,
	S11: number,
	C17: number,
	S17: number,
	F1C: number,
	F1S: number,
	F2C: number,
	F2S: number,
}

local PaintMath = {}

PaintMath.SEED_RANGE = SEED_RANGE
PaintMath.WOBBLE_MIN = 1 - (A3 + A5 + A7 + A11 + A17) -- 0.702: sines at their minimum, fingers off
PaintMath.WOBBLE_MAX = 1 + (A3 + A5 + A7 + A11 + A17) + FINGER1_AMP + FINGER2_AMP -- 1.588

-- Maps a record seed (integer 0..65535) to INKWAVE's seed in [0, 1).
function PaintMath.SeedToUnit(seed: number): number
	return seed / SEED_RANGE
end

-- Per-splat constants of the wobble (the phase sines/cosines). Computed once per record.
function PaintMath.MakeWobble(seed: number): WobbleParams
	local s = seed / SEED_RANGE
	local p3, p5, p7, p11, p17 = s * P3, s * P5, s * P7, s * P11, s * P17
	local q1 = s * FINGER1_PHASE
	local q2 = s * FINGER2_PHASE + FINGER2_OFFSET
	return {
		C3 = cos(p3),
		S3 = sin(p3),
		C5 = cos(p5),
		S5 = sin(p5),
		C7 = cos(p7),
		S7 = sin(p7),
		C11 = cos(p11),
		S11 = sin(p11),
		C17 = cos(p17),
		S17 = sin(p17),
		F1C = cos(q1),
		F1S = sin(q1),
		F2C = cos(q2),
		F2S = sin(q2),
	}
end

--[[
	blobWobble at the angle whose cosine/sine are (c, s) (a unit vector). Identical in value to
	WobbleAngle(atan2(s, c), seed / 65536) up to floating-point rounding.
]]
function PaintMath.WobbleCS(c: number, s: number, w: WobbleParams): number
	-- z^k = cos(k a) + i sin(k a) by repeated complex multiplication
	local c2 = c * c - s * s
	local s2 = 2 * c * s
	local c3 = c2 * c - s2 * s
	local s3 = s2 * c + c2 * s
	local c4 = c2 * c2 - s2 * s2
	local s4 = 2 * c2 * s2
	local c5 = c4 * c - s4 * s
	local s5 = s4 * c + c4 * s
	local c6 = c3 * c3 - s3 * s3
	local s6 = 2 * c3 * s3
	local c7 = c5 * c2 - s5 * s2
	local s7 = s5 * c2 + c5 * s2
	local c11 = c7 * c4 - s7 * s4
	local s11 = s7 * c4 + c7 * s4
	local c17 = c11 * c6 - s11 * s6
	local s17 = s11 * c6 + c11 * s6
	-- sin(k a + p) = sin(k a) cos p + cos(k a) sin p
	local value = 1
		+ A3 * (s3 * w.C3 + c3 * w.S3)
		+ A5 * (s5 * w.C5 + c5 * w.S5)
		+ A7 * (s7 * w.C7 + c7 * w.S7)
		+ A11 * (s11 * w.C11 + c11 * w.S11)
		+ A17 * (s17 * w.C17 + c17 * w.S17)
	-- fingers: max(cos(a - q), 0)^n with cos(a - q) = cos a cos q + sin a sin q
	local f = c * w.F1C + s * w.F1S
	if f > 0 then
		local f2 = f * f
		local f4 = f2 * f2
		local f8 = f4 * f4
		value += FINGER1_AMP * (f8 * f8 * f8 * f4) -- f^28
	end
	local g = c * w.F2C + s * w.F2S
	if g > 0 then
		local g2 = g * g
		local g4 = g2 * g2
		local g8 = g4 * g4
		local g32 = g8 * g8 * g8 * g8
		value += FINGER2_AMP * (g32 * g4) -- g^36
	end
	return value
end

-- INKWAVE blobWobble verbatim (angle in radians, seed01 in [0, 1)). Reference and visuals helper.
function PaintMath.WobbleAngle(angle: number, seed01: number): number
	return 1
		+ A3 * sin(3 * angle + seed01 * P3)
		+ A5 * sin(5 * angle + seed01 * P5)
		+ A7 * sin(7 * angle + seed01 * P7)
		+ A11 * sin(11 * angle + seed01 * P11)
		+ A17 * sin(17 * angle + seed01 * P17)
		+ FINGER1_AMP * max(cos(angle - seed01 * FINGER1_PHASE), 0) ^ 28
		+ FINGER2_AMP * max(cos(angle - seed01 * FINGER2_PHASE - FINGER2_OFFSET), 0) ^ 36
end

--[[
	Stretch smear in face space: (px, py) relative to the footprint centre, (du, dv) the unit travel
	direction in the face, smear >= 0. Returns the point in the blob's unsmeared space.
]]
function PaintMath.Smear(px: number, py: number, du: number, dv: number, smear: number): (number, number)
	local along = px * du + py * dv
	local qx, qy = px - along * du, py - along * dv
	local t = along / (if along > 0 then 1 + smear else 1 + SMEAR_BEHIND * smear)
	return qx + du * t, qy + dv * t
end

--[[
	The Round claim test for the cell centre at (px, py) from the footprint centre (face space).
	rr = footprint radius on this face; (du, dv, smear) as in Smear (smear 0 = no smear).
]]
function PaintMath.RoundContains(
	px: number,
	py: number,
	rr: number,
	du: number,
	dv: number,
	smear: number,
	w: WobbleParams
): boolean
	if smear > 0 then
		local along = px * du + py * dv
		local t = along / (if along > 0 then 1 + smear else 1 + SMEAR_BEHIND * smear)
		px, py = px - along * du + du * t, py - along * dv + dv * t
	end
	local d = sqrt(px * px + py * py)
	if d > rr * WOBBLE_CLIP then
		return false
	end
	if d <= rr * INNER_FACTOR then
		return true -- inside for every possible wobble (wobble >= 0.702)
	end
	return d / (rr * PaintMath.WobbleCS(px / d, py / d, w)) <= BLOB_THRESHOLD
end

-- Signed distance to the roller band: rounded rectangle along (du, dv).
function PaintMath.StripeSdf(
	px: number,
	py: number,
	du: number,
	dv: number,
	halfLength: number,
	halfWidth: number,
	corner: number
): number
	local qa = abs(px * du + py * dv) - halfLength
	local qb = abs(-px * dv + py * du) - halfWidth
	local ma, mb = max(qa, 0), max(qb, 0)
	return sqrt(ma * ma + mb * mb) + min(max(qa, qb), 0) - corner
end

function PaintMath.StripeContains(
	px: number,
	py: number,
	du: number,
	dv: number,
	halfLength: number,
	halfWidth: number,
	corner: number,
	rr: number
): boolean
	return PaintMath.StripeSdf(px, py, du, dv, halfLength, halfWidth, corner) <= -STRIPE_EDGE * rr
end

------------------------------------------------------------------------------------------------
-- Hashing (exact 32-bit integer arithmetic on doubles: every product stays below 2^53)
------------------------------------------------------------------------------------------------

local function mix32(h: number): number
	h = bxor(h, rshift(h, 16))
	h = (h * 524979) % TWO32
	h = bxor(h, rshift(h, 15))
	h = (h * 542411) % TWO32
	return bxor(h, rshift(h, 16))
end

--[[
	Contribution of a painted cell to the grid hash. The grid hash is the sum (mod 2^32) of
	CellHash(k, owner) over every cell whose owner is not 0, so it is a pure function of the grid
	and can be updated incrementally in O(1) per changed cell.
]]
function PaintMath.CellHash(cellIndex: number, owner: number): number
	local h = (cellIndex * 2654435761 + owner * 2246822519) % TWO32
	h = bxor(h, rshift(h, 15))
	h = (h * 668265) % TWO32
	h = bxor(h, rshift(h, 13))
	h = (h * 374761) % TWO32
	return bxor(h, rshift(h, 16))
end

-- (a + b) mod 2^32 for a, b in [-2^32, 2^32]; always returns [0, 2^32).
function PaintMath.AddMod32(a: number, b: number): number
	return (a + b) % TWO32
end

-- Order-sensitive combination of an integer in [0, 2^32) into a running hash.
function PaintMath.HashCombine(h: number, value: number): number
	return mix32((h * 31 + value) % TWO32)
end

local scratch = buffer.create(8)

-- Combines the exact bit pattern of a double into a running hash.
function PaintMath.HashNumber(h: number, value: number): number
	buffer.writef64(scratch, 0, value)
	h = PaintMath.HashCombine(h, buffer.readu32(scratch, 0))
	return PaintMath.HashCombine(h, buffer.readu32(scratch, 4))
end

return PaintMath
