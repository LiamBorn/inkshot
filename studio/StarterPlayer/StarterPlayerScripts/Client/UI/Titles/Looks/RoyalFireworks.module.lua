--!strict
--[[
	RoyalFireworks — "Royal Fireworks" (Epic, Set 2 showcase). Titles build, helper C2, 2026-10-12; CONTRACT §3 look.
	Port of tags2.js RoyalFireworks: a serif Merriweather name (Regular, like the preview) in a gold-to-red fill, made
	bold by a stroke in the same fill gradient plus a near-black outline glow and a soft orange bloom; two tapered gold
	calligraphy ribbons curl around it (they draw themselves in over 0.7 s) with a light glint riding each; ember smoke
	behind; a firework pops beside the name at 0.55 s, then every 1.3 s on alternating-ish sides; gold sparks fall.
	Row: one ribbon under the name, smaller fireworks every 2.4 s, sparse sparks.
	Additive ("lighter") smoke and fireworks are drawn with normal blending, the smoke a little lighter.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex, mix = TitleMath.hex, TitleMath.mix
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU
local WHITE = Color3.new(1, 1, 1)

local FILL = { Stops = { { 0, hex("#ffe08a") }, { 0.45, hex("#ff8a1a") }, { 1, hex("#c8160c") } }, Rotation = 90 }
local GOLD = { { 0, hex("#fff1a0") }, { 0.5, hex("#ffc12a") }, { 1, hex("#ff8a1a") } }
-- Additive smoke -> normal blending: each tint is what the colour adds onto the stills' grey-blue backdrop.
local BACKDROP = Color3.fromRGB(160, 170, 186)
local function lift(c: Color3, k: number): Color3
	return Color3.new(math.min(1, BACKDROP.R + c.R * k), math.min(1, BACKDROP.G + c.G * k), math.min(1, BACKDROP.B + c.B * k))
end
local CLOUD = { lift(hex("#a01208"), 0.5), lift(hex("#ff5a12"), 0.5), lift(hex("#5a0805"), 0.5) }
local CLOUD_CORE = lift(hex("#ff5a12"), 0.45) -- where the added puffs pile up behind the name
local GLINT_GLOW = hex("#fff6c0")
local GLINT = hex("#ffd23a")
local FW_GOLD = hex("#ffd23a")
local FW_ORANGE = hex("#ff7a2a")
local SPARK = hex("#ffd86a")
local FW_CORE = hex("#fff3c0")

local Z_CLOUD, Z_RIBBON, Z_GLINT, Z_FIREWORK, Z_SPARK = 2, 4, 13, 14, 15

-- A firework's per-streak constants (cos, sin, radius factor), hashed once per seed and kept in State.fw.
local function streaksOf(State, seed: number, n: number): { number }
	local cache = State.fw
	local c = cache[seed]
	if c == nil then
		State.fwCount += 1
		if State.fwCount > 8 then -- only 1-2 bursts are alive at once
			table.clear(cache)
			State.fwCount = 1
		end
		c = table.create(n * 3)
		for i = 0, n - 1 do
			local ang = (i / n) * TAU + hash(seed, i) * 0.2
			c[i * 3 + 1], c[i * 3 + 2], c[i * 3 + 3] = math.cos(ang), math.sin(ang), 0.8 + 0.3 * hash(seed, i, 2)
		end
		cache[seed] = c
	end
	return c
end

-- engine.js firework (n streaks + a fading core), drawn additively there: here the streaks are lifted toward white,
-- a little wider and more opaque so they read as bright on normal blending (Sh.firework has no alpha / tint knobs).
local function firework(ctx, x: number, y: number, R: number, u: number, color: Color3, seed: number, z: number, n: number)
	if u <= 0 or u >= 1 then
		return
	end
	local P = ctx.P
	local c = streaksOf(ctx.State, seed, n)
	local e = E.outCubic(u)
	local lit = mix(color, WHITE, 0.4)
	local a = math.min(1, (1 - u) * 0.95 * 2)
	local w = math.max(0.8, R * 0.05 * (1 - u * 0.6)) * 1.4
	local drop = R * 0.25 * u * u
	local k1 = lerp(0.2, 0.75, u)
	for i = 0, n - 1 do
		local cs, sn = c[i * 3 + 1], c[i * 3 + 2]
		local r2 = R * e * c[i * 3 + 3]
		local r1 = r2 * k1
		P:Line(x + cs * r1, y + sn * r1, x + cs * r2, y + sn * r2 + drop, w, if i % 3 ~= 0 then lit else WHITE, a, z)
	end
	ctx.Sh.softDot(P, x, y, R * 0.6 * (1 - u), FW_CORE, math.min(1, (1 - u) * 1.3), z + 0.1)
end

-- A fully drawn ribbon's pieces (exactly what Sh.ribbon draws at upto = 1), computed once: { x0, y0, x1, y1, w, colour }.
local function ribbonPieces(R: { Vector2 }, maxW: number, n: number): { { any } }
	local out = table.create(n)
	for i = 0, n - 1 do
		local u0, u1 = i / n, (i + 1) / n
		local a = TitleMath.bez(R[1], R[2], R[3], R[4], u0)
		local b = TitleMath.bez(R[1], R[2], R[3], R[4], u1)
		local w = math.max(0.6, maxW * math.sin(math.pi * clamp01(u0 * 0.95 + 0.025)))
		out[i + 1] = { a.X, a.Y, b.X, b.Y, w, TitleMath.sampleSeq(GOLD, u0) }
	end
	return out
end

-- A ribbon revealed up to u: live while it draws itself in, the cached pieces once it is whole.
local function ribbon(ctx, R: { Vector2 }, pieces: { { any } }, maxW: number, u: number, alpha: number, n: number)
	if u >= 1 then
		local P = ctx.P
		for _, p in pieces do
			P:Line(p[1], p[2], p[3], p[4], p[5], p[6], alpha, Z_RIBBON)
		end
	else
		ctx.Sh.ribbon(ctx.P, R[1], R[2], R[3], R[4], maxW, u, GOLD, alpha, Z_RIBBON, n)
	end
end

return {
	Id = "RoyalFireworks",
	Font = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Regular),
	SizeClass = "Showcase",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size = S.size
		local W = N.Width
		local k = if S.row then 0.5 else 1
		N:SetFill(FILL)
		N:SetStroke(size * 0.035, FILL) -- outline-bolded: the stroke wears the fill gradient
		N:SetGlow({ { size * 0.12, hex("#3a0500"), 0.95 }, { size * 0.3, hex("#ff5a1a"), 0.12 } })
		State.puff = {
			seed = 1401,
			n = if S.row then 4 else 7,
			rx = W * 0.45 + size * 0.3 * k,
			ry = size * 0.6 * k,
			size = { size * 0.8 * k, size * 1.4 * k },
			colors = CLOUD,
			alpha = 1, -- the Smoke art peaks at 0.42 opacity: full alpha to read like the additive smoke
			spin = 0.15,
			grow = 0,
		}
		State.R1 = {
			Vector2.new(-W * 0.62, size * 0.12),
			Vector2.new(-W * 0.3, size * 0.95 * k + size * 0.1),
			Vector2.new(W * 0.35, size * 0.85 * k + size * 0.1),
			Vector2.new(W * 0.62, -size * 0.08),
		}
		State.R2 = {
			Vector2.new(-W * 0.6, size * 0.25),
			Vector2.new(-W * 0.78, -size * 0.75),
			Vector2.new(-W * 0.1, -size * 0.9),
			Vector2.new(W * 0.18, -size * 0.55),
		}
		State.R1W, State.R1N = size * 0.13 * (if S.row then 0.7 else 1), if S.row then 10 else 18
		State.R2W, State.R2N = size * 0.1, 16
		State.R1Pieces = ribbonPieces(State.R1, State.R1W, State.R1N)
		State.R2Pieces = ribbonPieces(State.R2, State.R2W, State.R2N)
		State.fw, State.fwCount = {}, 0
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local k = if row then 0.5 else 1

		-- ember smoke (behind)
		local puff = State.puff
		puff.grow = E.outCubic(clamp01(t / 0.6))
		P:Image("SoftDot", 0, 0, (W + size * 0.8 * k) * puff.grow, size * 1.3 * k * puff.grow, 0, CLOUD_CORE, 0.4, Z_CLOUD - 0.1)
		Sh.puffCloud(P, t, puff, Z_CLOUD)

		-- calligraphy ribbons draw themselves in (behind the name)
		local R1, R2 = State.R1, State.R2
		local u1 = E.outCubic(clamp01((t - 0.1) / 0.7))
		local u2 = E.outCubic(clamp01((t - 0.35) / 0.6))
		ribbon(ctx, R1, State.R1Pieces, State.R1W, u1, 0.95, State.R1N)
		if not row then
			ribbon(ctx, R2, State.R2Pieces, State.R2W, u2, 0.9, State.R2N)
		end

		-- the name fades up from 0.9x
		local e = E.outCubic(clamp01(t / 0.45))
		N:SetTransform(0, 0, lerp(0.9, 1, e), 0, clamp01(t / 0.45))

		-- a glint rides each ribbon
		if t > 0.9 then
			for j = 1, (if row then 1 else 2) do
				local R = if j == 1 then R1 else R2
				local w = if j == 1 then 1 else 0.8
				local p = TitleMath.bez(R[1], R[2], R[3], R[4], (t * 0.35 + w) % 1)
				Sh.softDot(P, p.X, p.Y, size * 0.18 * w, GLINT_GLOW, 0.85, Z_GLINT)
				Sh.star4(P, p.X, p.Y, size * 0.12 * w, t, GLINT, 0.9, Z_GLINT + 0.2, false)
			end
		end

		-- the first firework, then one every 1.3 s
		local streaks = if row then 10 else 16
		firework(ctx, W * 0.62, -size * 0.25, size * 0.75 * k, (t - 0.55) / 0.9, FW_GOLD, 1499, Z_FIREWORK, streaks)
		TitleMath.eachEvent(t, 1402, if row then 2.4 else 1.3, 0.9, 0.6, function(kk, u)
			local side = if hash(1403, kk) < 0.5 then 1 else -1
			local x = side * (W * 0.55 + size * 0.5 * hash(1404, kk) * k)
			local y = -(size * 0.15 + hash(1405, kk) * size * 0.6 * k)
			local c = if hash(1407, kk) < 0.5 then FW_GOLD else FW_ORANGE
			firework(ctx, x, y, size * (0.5 + 0.3 * hash(1406, kk)) * k, u, c, 1408 + kk, Z_FIREWORK, streaks)
		end, 1.6)

		-- falling gold sparks
		TitleMath.eachEvent(t, 1409, if row then 0.5 else 0.14, 1.1, 1, function(kk, u)
			local x = (hash(1410, kk) - 0.5) * (W + size * k)
			local y = -size * 0.4 * k + u * size * 1.2 * k
			Sh.dot(P, x, y, size * 0.03, SPARK, (1 - u) * 0.9, Z_SPARK)
		end, 0.6)
	end,
}
