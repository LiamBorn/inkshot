--!strict
--[[
	GoldVolt — "Gold Volt" (Legendary). Titles build, helper B1, 2026-10-12; CONTRACT §3 look module.
	Port of tags.js GoldVolt: gold-to-cream Montserrat name with a dark under-shadow; electric arcs crackle over and
	around it (2-3 alive, re-jittered 20x/s), square pixel glints pop, the name flashes and jolts on big strikes; on
	equip a bolt strikes the name (white flash, 1.25x pop). Row: 1 short arc at a time + glints.
	Bolts: the same boltPoints seeds as the preview, decimated to segments >= ~0.17 em so a bolt is ~8 frames.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU

local FILL = { Stops = { { 0, hex("#fff07a") }, { 0.35, hex("#ffd92e") }, { 0.72, hex("#ffe56b") }, { 1, hex("#fff6c8") } }, Rotation = 90 }
local GOLD = hex("#ffd21a")
local MID = hex("#ffe45c")
local CORE = hex("#fffbe0")
local GLINT = hex("#fff3a6")

local Z_STRIKE, Z_BOLT, Z_GLINT = 9, 13, 15

-- One bolt as two pooled layers: a wide faint glow line (coarser) and a bright core with a gold UIStroke rim
-- (engine.js draws three strokes: glow, mid, core).
-- Segment length for a polyline: at least minSeg px and at most ~`count` segments end to end (long bolts on long names).
local function segFor(pts: { Vector2 }, minSeg: number, count: number): number
	return math.max(minSeg, (pts[#pts] - pts[1]).Magnitude / count)
end

local function bolt(P, Sh, pts, size: number, glowW: number, glowA: number, midW: number, midA: number, coreW: number, coreA: number, z: number, minSeg: number)
	Sh.strokePath(P, pts, size * glowW, GOLD, glowA, z, segFor(pts, minSeg * 2, 5))
	Sh.strokePath(P, pts, size * coreW, CORE, coreA, z + 0.1, segFor(pts, minSeg, 10), size * (midW - coreW) / 2, MID, midA)
end

return {
	Id = "GoldVolt",
	Font = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, size = ctx.Name, ctx.S.size
		N:SetFill(FILL)
		N:SetGlow({ { size * 0.22, GOLD, 0.13 }, { size * 0.1, hex("#fff07a"), 0.18 } })
		N:SetShadow(0, size * 0.08, hex("#2a1a00"), 0.75)
		ctx.State.kinds = {}
		ctx.State.us = {}
		ctx.State.ages = {}
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local minSeg = math.max(3, size * 0.17)

		-- equip strike: a bolt drawn down onto the name over 0.2 s, fading by 0.45 s
		local strikeEnd = 0.2
		if t < 0.45 then
			local a = if t < strikeEnd then 1 else 1 - (t - strikeEnd) / 0.25
			local pts = TitleMath.boltPoints(size * 0.2, -size * 4, 0, -size * 0.1, 71, math.floor(t / 0.04), 0.25, 5)
			local vis = math.min(#pts, math.ceil(#pts * clamp01(t / strikeEnd)))
			if vis > 1 then
				local part = table.move(pts, 1, vis, 1, table.create(vis))
				local whole = (pts[#pts] - pts[1]).Magnitude
				Sh.strokePath(P, part, size * 0.35, GOLD, 0.18 * a, Z_STRIKE, math.max(minSeg * 2, whole / 6))
				Sh.strokePath(P, part, size * 0.05, CORE, a, Z_STRIKE + 0.1, math.max(minSeg, whole / 12), size * 0.04, MID, 0.5 * a)
			end
		end
		if t < strikeEnd then
			N:SetTransform(0, 0, 1, 0, 0)
			N:SetShine(-1, 0)
			return
		end
		local tt = t - strikeEnd
		local pop = if tt < 0.35 then lerp(1.25, 1, E.outBack(tt / 0.35, 2)) else 1

		-- which bolts are alive (they drive the flash and the jolt too)
		local ks, us, ages = State.kinds, State.us, State.ages
		table.clear(ks)
		table.clear(us)
		table.clear(ages)
		TitleMath.eachEvent(tt, 72, if row then 0.5 else 0.16, 0.22, 0.9, function(k, u, age)
			table.insert(ks, k)
			table.insert(us, u)
			table.insert(ages, age)
		end, 0.25)
		local flash = if tt < 0.35 then 1 - tt / 0.35 else 0
		local jolt = 0
		for i, k in ks do
			local age = ages[i]
			if age < 0.06 and hash(73, k) > 0.65 then
				flash = math.max(flash, 0.5 * (1 - age / 0.06))
				jolt = (hash(74, k, math.floor(t / 0.03)) - 0.5) * size * 0.06
			end
		end
		N:SetTransform(jolt, 0, pop, 0, 1)
		N:SetShine(if flash > 0.003 then 0.5 else -1, flash, 0.9, 0)
		P:Push(jolt, 0, pop, pop)

		-- bolts
		local jit = math.floor(t / 0.045)
		local reach = if row then 0.5 else 1
		for i, k in ks do
			local u = us[i]
			local kind = hash(75, k)
			local x0, y0, x1, y1
			if kind < 0.45 then -- arc over the top
				x0 = (hash(76, k) - 0.8) * W * 0.6
				y0 = -size * 0.25
				x1 = x0 + (0.35 + hash(77, k) * 0.6) * W * reach
				y1 = -size * (0.3 + 0.5 * hash(78, k) * reach)
			elseif kind < 0.75 then -- side whip
				local s = if hash(79, k) < 0.5 then -1 else 1
				x0 = s * W * (0.15 + 0.3 * hash(80, k))
				y0 = (hash(81, k) - 0.5) * size * 0.6
				x1 = s * (W * 0.5 + size * (0.6 + 1.2 * hash(82, k)) * reach)
				y1 = y0 - size * (0.2 + 0.8 * hash(83, k)) * reach
			else -- across the letters
				x0 = -W * (0.2 + 0.35 * hash(84, k))
				y0 = (hash(85, k) - 0.5) * size * 0.5
				x1 = W * (0.2 + 0.35 * hash(86, k))
				y1 = (hash(87, k) - 0.5) * size * 0.7
			end
			local pts = TitleMath.boltPoints(x0, y0, x1, y1, 88 + k, jit, 0.42, 4)
			local a = 1 - u * u
			bolt(P, Sh, pts, size, 0.26, 0.14 * a, 0.1, 0.45 * a, 0.04, 0.95 * a, Z_BOLT, minSeg)
			if not row and hash(89, k) < 0.6 then
				local m = pts[math.floor(#pts * (0.3 + 0.4 * hash(90, k))) + 1]
				local ang = math.atan2(y1 - y0, x1 - x0) + (hash(91, k) - 0.5) * 2.4
				local len = size * (0.4 + 0.6 * hash(92, k))
				local bp = TitleMath.boltPoints(m.X, m.Y, m.X + math.cos(ang) * len, m.Y + math.sin(ang) * len, 93 + k, jit, 0.45, 3)
				Sh.strokePath(P, bp, size * 0.03, CORE, 0.9 * a, Z_BOLT + 0.1, segFor(bp, minSeg, 5), size * 0.02, MID, 0.4 * a)
			end
		end

		-- pixel glints
		TitleMath.eachEvent(tt, 94, if row then 0.6 else 0.24, 0.5, 0.9, function(k, u)
			local x = (hash(95, k) - 0.5) * (W + size * 0.8)
			local y = (hash(96, k) - 0.5) * size * 1.3
			local s = size * (0.1 + 0.16 * hash(97, k)) * (if row then 0.7 else 1)
			local a = if u < 0.6 then 1 else 1 - (u - 0.6) / 0.4
			Sh.softDot(P, x, y, s * 1.6, GOLD, 0.35 * a, Z_GLINT)
			P:Rect(x, y, s, s, 0, GLINT, a, Z_GLINT + 0.1)
		end)
		if tt < 0.5 then
			local u = clamp01(tt / 0.5)
			for i = 0, 5 do
				local ang = (i / 6) * TAU + 0.3
				local d = (W * 0.4 + size * 0.6) * E.outCubic(u)
				local s = size * 0.18 * (1 - u)
				P:Rect(math.cos(ang) * d, math.sin(ang) * d * 0.6, s, s, 0, GLINT, 1 - u, Z_GLINT + 0.1)
			end
		end
		P:Pop()
	end,
}
