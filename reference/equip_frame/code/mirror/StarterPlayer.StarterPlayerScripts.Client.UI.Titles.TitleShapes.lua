--!strict
--[[
	TitleShapes — the engine.js shapes, drawn through a TitlePainter (titles build, helper B1, 2026-10-12;
	CONTRACT §3 + §4). Same names and argument order as engine.js with the painter first and the layer z last:
	  star4(ctx, x, y, r, rot, color, alpha, glow)  ->  Sh.star4(P, x, y, r, rot, color, alpha, z, glow?)
	Sizes follow the TitleTextures art (reference/titles/preview/src/textures.js), so a shape covers the same pixels
	as in the preview. White art is tinted with the colour; shapes that the art can't tint exactly (white star bodies
	with a coloured glow) are a tinted SoftDot under a lightened texture.

	  softDot, dot, star4, star5, drop, drip, bubble, ring, flame, flameC, diamond, splat, shard, card,
	  strokePath (+ decimate), ribbon, firework, beam, puffCloud
]]

local TitleMath = require(script.Parent.TitleMath)
local TitlePainter = require(script.Parent.TitlePainter)

type Painter = TitlePainter.Painter

local hash, lerp, clamp01, mix = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01, TitleMath.mix
local E = TitleMath.E
local TAU = TitleMath.TAU
local WHITE = Color3.new(1, 1, 1)

local Sh = {}

function Sh.softDot(P: Painter, x: number, y: number, r: number, color: Color3, alpha: number, z: number)
	if alpha <= 0.002 or r <= 0.05 then
		return
	end
	P:Image("SoftDot", x, y, r * 2, r * 2, 0, color, alpha, z)
end

function Sh.dot(P: Painter, x: number, y: number, r: number, color: Color3, alpha: number, z: number)
	if alpha <= 0.002 or r <= 0.05 then
		return
	end
	P:Circle(x, y, r, color, alpha, z)
end

-- 4-point twinkle (Star4 art: r = 50 of 128, glow to 1.25 r). The body is near-white, the glow takes the colour.
function Sh.star4(
	P: Painter,
	x: number,
	y: number,
	r: number,
	rot: number,
	color: Color3,
	alpha: number,
	z: number,
	glow: boolean?
)
	if alpha <= 0.002 or r <= 0.05 then
		return
	end
	if glow ~= false then
		P:Image("SoftDot", x, y, r * 2.5, r * 2.5, 0, color, 0.55 * alpha, z)
		P:Image("Star4", x, y, r * 2.56, r * 2.56, rot, mix(color, WHITE, 0.92), alpha, z + 0.1)
	else
		P:Image("Star4", x, y, r * 2.56, r * 2.56, rot, mix(color, WHITE, 0.92), alpha, z)
	end
end

-- 5-point star with its glow (Star5 art: r = 34 of 128, centre 2 px low).
function Sh.star5(P: Painter, x: number, y: number, r: number, rot: number, color: Color3, alpha: number, z: number)
	if alpha <= 0.002 or r <= 0.1 then
		return
	end
	P:Image("SoftDot", x, y, r * 3.6, r * 3.6, 0, color, 0.45 * alpha, z)
	local k = r / 34
	P:Image("Star5", x, y - 2 * k, 128 * k, 128 * k, rot, mix(color, WHITE, 0.8), alpha, z + 0.1)
end

-- A falling drop, tip up (Drop art: r = 34, stretch 1.15, centre at (64, 74) of 128). shine = white glint on top.
function Sh.drop(
	P: Painter,
	x: number,
	y: number,
	r: number,
	stretch: number,
	color: Color3,
	alpha: number,
	z: number,
	shine: boolean?
)
	if alpha <= 0.002 or r <= 0.05 then
		return
	end
	local k = r / 34
	local fy = (1.6 * stretch + 1.15) / (1.6 * 1.15 + 1.15)
	P:Image("Drop", x, y - 10 * k * fy, 128 * k, 128 * k * fy, 0, color, alpha, z)
	if shine ~= false then
		P:Circle(x - r * 0.35, y - r * 0.05, r * 0.28, WHITE, alpha * 0.8, z + 0.1)
	end
end

-- A drip hanging from (x, y): a thin stem of length len and a bulb of radius r (+ a white highlight).
function Sh.drip(
	P: Painter,
	x: number,
	y: number,
	len: number,
	r: number,
	color: Color3,
	alpha: number,
	z: number,
	highlight: boolean?
)
	if alpha <= 0.002 then
		return
	end
	if len > 0.2 then
		-- neck: wide where it leaves the letter, thin below
		P:Rect(x, y + len * 0.12, r * 1.6, len * 0.3 + 1, 0, color, alpha, z, r * 0.6)
		P:Rect(x, y + len * 0.5, r * 0.85, len + 1, 0, color, alpha, z, r * 0.4)
	end
	if r > 0.05 then
		P:Circle(x, y + len, r, color, alpha, z)
		if highlight ~= false then
			P:Circle(x - r * 0.35, y + len - r * 0.2, r * 0.3, WHITE, alpha * 0.7, z + 0.1)
		end
	end
end

-- Soap bubble (Bubble art: r = 58 of 128).
function Sh.bubble(P: Painter, x: number, y: number, r: number, tint: Color3, alpha: number, z: number)
	if alpha <= 0.002 or r <= 0.1 then
		return
	end
	P:Image("Bubble", x, y, r * 2.207, r * 2.207, 0, mix(tint, WHITE, 0.35), alpha, z)
end

function Sh.ring(P: Painter, x: number, y: number, r: number, width: number, color: Color3, alpha: number, z: number)
	if alpha <= 0.002 or r <= 0.1 then
		return
	end
	P:Ring(x, y, r, width, color, alpha, z)
end

-- Flame lick, base at (x, y), height h, width w; sway leans the tip by sway * w (Flame art: base (64, 186),
-- h 180, w 92 of 128 x 192). The coloured art; flameC tints the white art with a palette { base, mid, tip, core }.
local function flameImage(
	P: Painter,
	key: string,
	x: number,
	y: number,
	h: number,
	w: number,
	sway: number,
	color: Color3,
	alpha: number,
	z: number
)
	if alpha <= 0.002 or h <= 0.2 then
		return
	end
	local iw, ih = 128 * w / 92, 192 * h / 180
	local lean = math.atan2(sway * w, h)
	-- rotate about the base: the image centre sits (186 - 96) / 192 of its height above the base
	local up = ih * 90 / 192
	P:Image(key, x + math.sin(lean) * up, y - math.cos(lean) * up, iw, ih, lean, color, alpha, z)
end

function Sh.flame(P: Painter, x: number, y: number, h: number, w: number, sway: number, alpha: number, z: number)
	flameImage(P, "Flame", x, y, h, w, sway, WHITE, alpha, z)
end

function Sh.flameC(
	P: Painter,
	x: number,
	y: number,
	h: number,
	w: number,
	sway: number,
	alpha: number,
	pal: { Color3 },
	z: number
)
	flameImage(P, "FlameWhite", x, y, h, w, sway, mix(pal[1], pal[2], 0.5), alpha, z)
end

-- Prism diamond with its glow (Diamond art: r = 38 of 128).
function Sh.diamond(P: Painter, x: number, y: number, r: number, rot: number, color: Color3, alpha: number, z: number)
	if alpha <= 0.002 or r <= 0.05 then
		return
	end
	P:Image("Diamond", x, y, r * 3.37, r * 3.37, rot, mix(color, WHITE, 0.25), alpha, z)
end

-- Ink splat (Splat1-3 art: r = 78 of 256, satellite drops baked in). The seed picks the art and its turn.
function Sh.splat(P: Painter, x: number, y: number, r: number, seed: number, color: Color3, alpha: number, z: number)
	if alpha <= 0.002 or r <= 0.1 then
		return
	end
	local key = "Splat" .. tostring(1 + math.floor(hash(seed, 3, 1) * 3) % 3)
	P:Image(key, x, y, r * 3.28, r * 3.28, hash(seed, 3, 2) * TAU, color, alpha, z)
end

-- Crystal shard (Shard art: s = 58, centre (64, 70) of 128; greyscale, tinted between c0 and c1).
function Sh.shard(
	P: Painter,
	x: number,
	y: number,
	s: number,
	rot: number,
	alpha: number,
	z: number,
	c0: Color3?,
	c1: Color3?
)
	if alpha <= 0.002 or s <= 0.2 then
		return
	end
	local k = s / 58
	local a, b = c0 or TitleMath.hex("#d9a6ff"), c1 or TitleMath.hex("#5a1aa8")
	local ox, oy = 0, -6 * k
	local cs, sn = math.cos(rot), math.sin(rot)
	P:Image("Shard", x + ox * cs - oy * sn, y + ox * sn + oy * cs, 128 * k, 128 * k, rot, mix(a, b, 0.35), alpha, z)
end

-- Playing card (Card art 128 x 180 for w = 116); flip = the card's Size.X through cos (< 0 shows the back).
function Sh.card(
	P: Painter,
	x: number,
	y: number,
	w: number,
	rot: number,
	flip: number,
	suit: number,
	alpha: number,
	z: number
)
	if alpha <= 0.002 then
		return
	end
	local key = if flip < 0 then "CardBack" elseif suit == 0 then "CardDiamond" else "CardHeart"
	local k = w / 116
	P:Image(key, x, y, 128 * k * math.max(0.06, math.abs(flip)), 180 * k, rot, WHITE, alpha, z)
end

-- Drops points closer than minSeg to the last kept one (bolts at small sizes: fewer, longer segments).
function Sh.decimate(pts: { Vector2 }, minSeg: number): { Vector2 }
	if minSeg <= 0 or #pts <= 2 then
		return pts
	end
	local out = { pts[1] }
	local last = pts[1]
	for i = 2, #pts - 1 do
		local p = pts[i]
		if (p - last).Magnitude >= minSeg then
			table.insert(out, p)
			last = p
		end
	end
	table.insert(out, pts[#pts])
	return out
end

-- A round-capped polyline (engine.js strokePath). minSeg > 0 decimates; edge = a UIStroke rim of edgeColor.
function Sh.strokePath(
	P: Painter,
	pts: { Vector2 },
	width: number,
	color: Color3,
	alpha: number,
	z: number,
	minSeg: number?,
	edge: number?,
	edgeColor: Color3?,
	edgeAlpha: number?
)
	if alpha <= 0.002 or #pts < 2 then
		return
	end
	P:Poly(Sh.decimate(pts, minSeg or 0), width, color, alpha, z, edge, edgeColor, edgeAlpha)
end

-- A tapered ribbon along a cubic bezier, revealed up to `upto` (0..1); n segments (engine.js used 40).
function Sh.ribbon(
	P: Painter,
	p0: Vector2,
	p1: Vector2,
	p2: Vector2,
	p3: Vector2,
	maxW: number,
	upto: number,
	stops: { { any } },
	alpha: number,
	z: number,
	n: number?
)
	if alpha <= 0.002 or upto <= 0 then
		return
	end
	local N = n or 16
	for i = 0, N - 1 do
		local u0, u1 = i / N, (i + 1) / N
		if u0 > upto then
			break
		end
		local a = TitleMath.bez(p0, p1, p2, p3, u0)
		local b = TitleMath.bez(p0, p1, p2, p3, math.min(u1, upto))
		local w = math.max(0.6, maxW * math.sin(math.pi * clamp01(u0 * 0.95 + 0.025)))
		P:Line(a.X, a.Y, b.X, b.Y, w, TitleMath.sampleSeq(stops, u0), alpha, z)
	end
end

-- Firework burst at progress u (0..1): n streaks + a fading core.
function Sh.firework(
	P: Painter,
	x: number,
	y: number,
	R: number,
	u: number,
	color: Color3,
	seed: number,
	z: number,
	n: number?
)
	if u <= 0 or u >= 1 then
		return
	end
	local count = n or 16
	local e = E.outCubic(u)
	for i = 0, count - 1 do
		local a = (i / count) * TAU + hash(seed, i) * 0.2
		local r2 = R * e * (0.8 + 0.3 * hash(seed, i, 2))
		local r1 = r2 * lerp(0.2, 0.75, u)
		local c = if i % 3 ~= 0 then color else WHITE
		P:Line(
			x + math.cos(a) * r1,
			y + math.sin(a) * r1,
			x + math.cos(a) * r2,
			y + math.sin(a) * r2 + R * 0.25 * u * u,
			math.max(0.8, R * 0.05 * (1 - u * 0.6)),
			c,
			(1 - u) * 0.95,
			z
		)
	end
	Sh.softDot(P, x, y, R * 0.6 * (1 - u), TitleMath.hex("#fff3c0"), 1 - u, z + 0.1)
end

-- A tapered light beam from (x0, y0) to (x1, y1) (a SoftLine streak turned along it).
function Sh.beam(
	P: Painter,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	w0: number,
	w1: number,
	color: Color3,
	alpha: number,
	t: number,
	seed: number,
	z: number
)
	if alpha <= 0.002 then
		return
	end
	local dx, dy = x1 - x0, y1 - y0
	local len = math.sqrt(dx * dx + dy * dy)
	local w = (w0 + w1) / 2 * (0.85 + 0.15 * math.sin(t * 7 + seed))
	P:Image("SoftLine", (x0 + x1) / 2, (y0 + y1) / 2, len * 1.1, w * 2, math.atan2(dy, dx), color, 0.55 * alpha, z)
end

export type PuffOptions = {
	seed: number,
	n: number?,
	rx: number,
	ry: number,
	cx: number?,
	cy: number?,
	size: { number },
	colors: { Color3 },
	alpha: number?,
	spin: number?,
	grow: number?,
}

-- A cloud of turning, breathing smoke puffs (Smoke1 / Smoke2 art, white, tinted).
function Sh.puffCloud(P: Painter, t: number, o: PuffOptions, z: number)
	local n = o.n or 9
	for i = 0, n - 1 do
		local a = hash(o.seed, i, 1) * TAU
		local d = math.sqrt(hash(o.seed, i, 2))
		local x = (o.cx or 0) + math.cos(a) * d * o.rx + math.sin(t * 0.35 + i * 1.7) * o.rx * 0.08
		local y = (o.cy or 0) + math.sin(a) * d * o.ry + math.cos(t * 0.3 + i * 2.3) * o.ry * 0.08
		local r = lerp(o.size[1], o.size[2], hash(o.seed, i, 4)) * (1 + 0.08 * math.sin(t * 0.9 + i)) * (o.grow or 1)
		if r > 0.5 then
			local rot = hash(o.seed, i, 5) * TAU + t * (o.spin or 0.25) * (if hash(o.seed, i, 6) < 0.5 then -1 else 1)
			local col = o.colors[i % #o.colors + 1]
			local al = (o.alpha or 0.4) * (0.75 + 0.25 * math.sin(t * 0.7 + i * 3.1))
			P:Image(if i % 2 == 0 then "Smoke1" else "Smoke2", x, y, r * 2, r * 2, rot, col, al, z)
		end
	end
end

return Sh
