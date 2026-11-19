--!strict
--[[
	TidalWave — "Tidal Wave" (Epic). Titles build, helper C1, 2026-10-12; CONTRACT §3 look module.
	Port of tags.js TidalWave: FredokaOne name with a horizontal, periodic water gradient that scrolls one period every
	2.4 s (each letter gets its share, so the water stays continuous), navy outline, blue glow. Letters roll in like a
	wave (rise 0.9 em, back-out, 0.05 s stagger), then ride a travelling sine wave (1.5 s) with a tilt. A foam line
	(blue under-stroke + white core + 7 riding flecks) waves under the name; spray flicks off the letter at the crest;
	a 10-drop splash on equip.
	Foam line: the preview sampled it every 0.08 em; here the white core uses ~0.3 em segments (6-12) and the wide blue
	under-stroke every other point. The gradient scroll is stepped at 15 Hz (each step rebuilds every letter's share).
	Row: half the wave amplitude and tilt, spray every 0.4 s.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, clamp01 = TitleMath.hash, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU

local STOPS = {
	{ 0, hex("#0a3fd6") },
	{ 0.25, hex("#1aa6f0") },
	{ 0.5, hex("#9af7ff") },
	{ 0.75, hex("#1aa6f0") },
	{ 1, hex("#0a3fd6") },
}
local BLUE = hex("#1aa6f0")
local WHITE = Color3.new(1, 1, 1)
local SPRAY = hex("#9af7ff")
local SPLASH = hex("#bff8ff")
local FOAM = hex("#e6f1f8")

local Z_FOAM, Z_SPRAY = 4, 15
local SPAN = math.floor(TAU / 0.6 + 0.5) -- letters per wave crest cycle (10)
local RATE = 15 -- Hz of the gradient scroll

return {
	Id = "TidalWave",
	Font = Font.new("rbxasset://fonts/families/FredokaOne.json"),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = true,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size = S.size
		State.fill = { Stops = STOPS, Rotation = 0, Periodic = true, Shift = 0 }
		N:SetFill(State.fill)
		N:SetStroke(size * 0.09, hex("#04205a"))
		N:SetGlow({ { size * 0.22, BLUE, 0.14 } })
		N:SetShadow(0, size * 0.08, hex("#021030"), 0.5)
		State.pts = {}
		State.half = {}
		local ls = table.create(N.Count)
		for i = 1, N.Count do
			ls[i] = {}
		end
		N:SetLetters(function(i: number)
			local t, row = S.t, S.row
			local j = i - 1
			local amp = size * (if row then 0.07 else 0.14)
			local u = clamp01((t - 0.05 * j) / 0.45)
			local enterDy = (1 - E.outBack(u, 2)) * size * 0.9
			local k = clamp01((t - 0.4) / 0.6)
			local ph = TAU * t / 1.5 - j * 0.6
			local st = ls[i]
			st.dy = enterDy - amp * math.sin(ph) * k
			st.r = 0.09 * math.cos(ph) * k * (if row then 0.5 else 1)
			st.a = clamp01(u * 3)
			return st
		end)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local n = N.Count
		local amp = size * (if row then 0.07 else 0.14)

		-- foam line under the name
		local fa = clamp01((t - 0.3) / 0.4)
		if fa > 0 then
			local function wave(x: number): number
				return size * 0.62 + math.sin(x * (0.35 / size) * 10 - t * 4) * size * 0.06
			end
			local x0 = -W / 2 - size * 0.3
			local span = W + size * 0.6
			local segs = 2 * math.clamp(math.ceil(span / (size * 0.6)), 3, 6) -- even: the blue layer takes every other point
			local pts, half = State.pts, State.half
			table.clear(pts)
			table.clear(half)
			for j = 0, segs do
				local x = x0 + span * j / segs
				local p = Vector2.new(x, wave(x))
				pts[j + 1] = p
				if j % 2 == 0 then
					table.insert(half, p)
				end
			end
			P:Push(0, 0, 1, 1, 0, fa)
			Sh.strokePath(P, half, size * 0.16, BLUE, 0.35, Z_FOAM)
			-- core: opaque (white at 0.8 over the blue band) so the overlapping round caps don't bead at the joints
			Sh.strokePath(P, pts, size * 0.06, FOAM, 1, Z_FOAM + 0.1)
			for j = 0, 6 do
				local x = -W / 2 + ((j / 7 + t * 0.12) % 1) * W
				Sh.dot(P, x, wave(x) - size * 0.06, size * 0.035, WHITE, 0.9, Z_FOAM + 0.2)
			end
			P:Pop()
		end

		-- the water scrolls one period per 2.4 s; stepped at 15 Hz (every new shift rebuilds each letter's gradient)
		State.fill.Shift = math.floor(t * RATE) / RATE / 2.4
		N:SetFill(State.fill)

		-- spray off the letter at the wave crest
		if t > 0.6 then
			TitleMath.eachEvent(t, 41, if row then 0.4 else 0.12, 0.65, 0.6, function(k, u, age)
				local t0 = t - age
				local ci = math.floor(((TAU * t0) / 1.5 - math.pi / 2) / 0.6 + 0.5) % SPAN
				if ci >= n then
					return
				end
				local vx = (hash(42, k) - 0.5) * size * 2.2
				local vy = -size * (2.2 + hash(43, k) * 1.4)
				local x = N:LetterX(ci + 1) + vx * age
				local y = -size * 0.45 - amp + vy * age + size * 7 * age * age
				Sh.dot(P, x, y, size * (0.04 + 0.03 * hash(44, k)), if hash(45, k) < 0.5 then WHITE else SPRAY, 1 - u, Z_SPRAY)
			end, 0.6)
		end

		-- equip splash
		if t > 0.35 and t < 1.2 then
			local age = t - 0.4
			for i = 0, 9 do
				local vx = (hash(46, i) - 0.5) * size * 4
				local vy = -size * (2.5 + hash(47, i) * 2)
				Sh.dot(
					P,
					(hash(48, i) - 0.5) * W + vx * age,
					size * 0.3 + vy * age + size * 9 * age * age,
					size * 0.05,
					SPLASH,
					1 - clamp01(age / 0.8),
					Z_SPRAY
				)
			end
		end
	end,
}
