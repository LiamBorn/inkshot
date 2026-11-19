--!strict
--[[
	TitleMath — the maths of the title looks (titles build, helper B1, 2026-10-12; CONTRACT §3).
	A port of reference/titles/preview/src/engine.js: the same hash (32-bit Math.imul / >>> done with bit32), easings,
	event scheduler, colour helpers and bolt generator, so every seed and timing matches the preview videos.
	Pure: no instances, no side effects on require.

	  hash(a, b?, c?, d?) -> number in [0, 1)          engine.js hash (bit-exact)
	  clamp, clamp01, lerp, inv(a, b, v), fadeIn(t, d?)
	  E.linear/outQuad/inQuad/outCubic/inCubic/inOutCubic/inOutSine/outBack(t, s?)/outElastic/smooth
	  springKick(t, freq?, damp?)
	  eachEvent(t, seed, period, life, jitter, fn(k, u, age), start?)
	  hex("#rrggbb") -> Color3 (cached), mix(a, b, t), sampleSeq(stops, p), periodic(stops, shift, n?), HSV(h, s, v)
	  boltPoints(x0, y0, x1, y1, seed, jit, rough?, depth?) -> { Vector2 }
	  bez(p0, p1, p2, p3, u) -> Vector2
	  solidLetters(chars) -> { number }  1-based letters without descenders / spaces (drips, hops)
	  INKS: { Color3 }  the eight team inks (Developer's cycling outline)
	Colours are Color3 everywhere (stops = { { p, Color3 } }).
]]

local TitleMath = {}

export type Stops = { { any } } -- { { number, Color3 } }

TitleMath.TAU = math.pi * 2

local TWO32 = 4294967296
local bxor, rshift = bit32.bxor, bit32.rshift

-- JS ToInt32/ToUint32 low 32 bits: truncate toward zero, wrap modulo 2^32.
local function u32(v: number): number
	if v ~= v or v == math.huge or v == -math.huge then
		return 0
	end
	local i = if v >= 0 then math.floor(v) else math.ceil(v)
	return i % TWO32
end

-- Math.imul on uint32 inputs (low 32 bits of the product, exact in doubles).
local function imul(a: number, b: number): number
	local al, ah = a % 65536, a // 65536
	local bl, bh = b % 65536, b // 65536
	return (al * bl + ((ah * bl + al * bh) % 65536) * 65536) % TWO32
end

local C_A, C_B, C_C, C_D = 374761393, 668265263, 2246822519, 3266489917
local C_M1, C_M2 = 2246822507, 3266489909

function TitleMath.hash(a: number, b: number?, c: number?, d: number?): number
	local h = bxor(
		2166136261,
		imul(u32(a), C_A),
		imul(u32(b or 0), C_B),
		imul(u32(c or 0), C_C),
		imul(u32(d or 0), C_D)
	)
	h = imul(bxor(h, rshift(h, 15)), C_M1)
	h = imul(bxor(h, rshift(h, 13)), C_M2)
	h = bxor(h, rshift(h, 16))
	return h / TWO32
end
local hash = TitleMath.hash

function TitleMath.clamp(v: number, a: number, b: number): number
	return if v < a then a elseif v > b then b else v
end
function TitleMath.clamp01(v: number): number
	return if v < 0 then 0 elseif v > 1 then 1 else v
end
local clamp01 = TitleMath.clamp01
function TitleMath.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
function TitleMath.inv(a: number, b: number, v: number): number
	return clamp01((v - a) / (b - a))
end
function TitleMath.fadeIn(t: number, d: number?): number
	return clamp01(t / (d or 0.12))
end

local PI = math.pi
local TAU = TitleMath.TAU
TitleMath.E = {
	linear = function(t: number): number
		return t
	end,
	outQuad = function(t: number): number
		return 1 - (1 - t) * (1 - t)
	end,
	inQuad = function(t: number): number
		return t * t
	end,
	outCubic = function(t: number): number
		return 1 - (1 - t) ^ 3
	end,
	inCubic = function(t: number): number
		return t * t * t
	end,
	inOutCubic = function(t: number): number
		return if t < 0.5 then 4 * t * t * t else 1 - (-2 * t + 2) ^ 3 / 2
	end,
	inOutSine = function(t: number): number
		return -(math.cos(PI * t) - 1) / 2
	end,
	outBack = function(t: number, s: number?): number
		local k = s or 1.70158
		return 1 + (k + 1) * (t - 1) ^ 3 + k * (t - 1) ^ 2
	end,
	outElastic = function(t: number): number
		if t == 0 or t == 1 then
			return t
		end
		return 2 ^ (-10 * t) * math.sin((t * 10 - 0.75) * (TAU / 3)) + 1
	end,
	smooth = function(t: number): number
		return t * t * (3 - 2 * t)
	end,
}

-- Damped spring response to a unit kick at time 0 (0 before it).
function TitleMath.springKick(t: number, freq: number?, damp: number?): number
	if t < 0 then
		return 0
	end
	return math.exp(-(damp or 5) * t) * math.sin(TAU * (freq or 3) * t)
end

-- Events every `period` s with a jitter: fn(k, u = age / life, age) for each event alive at t.
function TitleMath.eachEvent(
	t: number,
	seed: number,
	period: number,
	life: number,
	jitter: number,
	fn: (number, number, number) -> (),
	start: number?
)
	local tt = t - (start or 0)
	if tt < 0 then
		return
	end
	local k0 = math.max(0, math.floor((tt - life) / period) - 1)
	local k1 = math.floor(tt / period) + 1
	for k = k0, k1 do
		local t0 = k * period + hash(seed, k, 7) * jitter * period
		local age = tt - t0
		if age >= 0 and age < life then
			fn(k, age / life, age)
		end
	end
end

-- ---------- colour ----------
local HEX: { [string]: Color3 } = {}
function TitleMath.hex(s: string): Color3
	local c = HEX[s]
	if c then
		return c
	end
	local n = tonumber(string.sub(s, 2), 16) or 0
	c = Color3.fromRGB(bit32.band(rshift(n, 16), 255), bit32.band(rshift(n, 8), 255), bit32.band(n, 255))
	HEX[s] = c
	return c
end

function TitleMath.mix(a: Color3, b: Color3, t: number): Color3
	return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
end
local mix = TitleMath.mix

-- Colour of a stop list at p (clamped at the ends), like a ColorSequence.
function TitleMath.sampleSeq(stops: Stops, p: number): Color3
	local first = stops[1]
	if p <= first[1] then
		return first[2]
	end
	for i = 2, #stops do
		local s1 = stops[i]
		if p <= s1[1] then
			local s0 = stops[i - 1]
			return mix(s0[2], s1[2], (p - s0[1]) / math.max(1e-6, s1[1] - s0[1]))
		end
	end
	return stops[#stops][2]
end
local sampleSeq = TitleMath.sampleSeq

-- A periodic stop list shifted by `shift` (a looping gradient scroll). n + 1 stops (default 19 -> 20, the
-- ColorSequence maximum; engine.js used 24).
function TitleMath.periodic(stops: Stops, shift: number, n: number?): Stops
	local count = n or 19
	local out = table.create(count + 1)
	for i = 0, count do
		local p = i / count
		out[i + 1] = { p, sampleSeq(stops, ((p - shift) % 1 + 1) % 1) }
	end
	return out
end

function TitleMath.HSV(h: number, s: number, v: number): Color3
	h = (h % 1 + 1) % 1
	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p, q, u = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	local m = i % 6
	if m == 0 then
		return Color3.new(v, u, p)
	elseif m == 1 then
		return Color3.new(q, v, p)
	elseif m == 2 then
		return Color3.new(p, v, u)
	elseif m == 3 then
		return Color3.new(p, q, v)
	elseif m == 4 then
		return Color3.new(u, p, v)
	end
	return Color3.new(v, p, q)
end

-- ---------- geometry ----------
-- Lightning between two points: midpoint displacement re-jittered by `jit` (an integer that changes ~20x/s).
function TitleMath.boltPoints(
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	seed: number,
	jit: number,
	rough: number?,
	depth: number?
): { Vector2 }
	local pts = { Vector2.new(x0, y0), Vector2.new(x1, y1) }
	local amp = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) * (rough or 0.32)
	for d = 0, (depth or 4) - 1 do
		local nxt = table.create(#pts * 2 - 1)
		nxt[1] = pts[1]
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local mx, my = (a.X + b.X) / 2, (a.Y + b.Y) / 2
			local nx, ny = -(b.Y - a.Y), b.X - a.X
			local nl = math.sqrt(nx * nx + ny * ny)
			if nl == 0 then
				nl = 1
			end
			local off = (hash(seed, jit, d * 31 + i - 1, 5) - 0.5) * amp
			table.insert(nxt, Vector2.new(mx + nx / nl * off, my + ny / nl * off))
			table.insert(nxt, b)
		end
		pts = nxt
		amp *= 0.55
	end
	return pts
end

function TitleMath.bez(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, u: number): Vector2
	local v = 1 - u
	return p0 * (v * v * v) + p1 * (3 * v * v * u) + p2 * (3 * v * u * u) + p3 * (u * u * u)
end

-- Letters that drip / hop nicely (no descenders, no spaces), 1-based. `chars` = the name's characters.
local NOT_SOLID = { g = true, j = true, p = true, q = true, y = true, _ = true, ["."] = true, [","] = true }
function TitleMath.solidLetters(chars: { string }): { number }
	local out = {}
	for i, ch in chars do
		if not NOT_SOLID[ch] and not string.find(ch, "^%s$") then
			table.insert(out, i)
		end
	end
	if #out == 0 then
		out[1] = 1
	end
	return out
end

local hex = TitleMath.hex
TitleMath.INKS = {
	hex("#ff8a14"),
	hex("#2f5bff"),
	hex("#18d48c"),
	hex("#ff3f9e"),
	hex("#f2e312"),
	hex("#8a3cff"),
	hex("#10d2e6"),
	hex("#e02cd8"),
}
TitleMath.WHITE = Color3.new(1, 1, 1)
TitleMath.BLACK = Color3.new(0, 0, 0)

return TitleMath
