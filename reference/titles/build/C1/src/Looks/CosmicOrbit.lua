--!strict
--[[
	CosmicOrbit — "Cosmic Orbit" (Mythic). Titles build, helper C1, 2026-10-12; CONTRACT §3 look module.
	Port of tags.js CosmicOrbit: Builder Extended Bold name, white to violet, pink / cyan outline gradient spinning
	60 deg/s, purple glow pulsing every 2.5 s, dark shadow. Three bodies (a white star, a pink and a cyan orb) orbit
	the name on a tilted ellipse (name/2 + 0.55 em by 0.42 em, -0.12 rad, 1.5 rad/s) with 7 trail ghosts each; on
	the far half they draw behind the name at 62 % size and 55 % alpha. A breathing two-colour nebula sits behind;
	twinkles pop around. Warps in: a star streaks in from the left (0.25 s), a shockwave ring expands (0.6 s), the
	name pops 0 -> 1 (back-out 2.2, 0.45 s) and the orbiters fade in.
	Streak: the preview's gradient stroke is 6 round-capped segments fading from violet to white.
	Row: one orbiter on a flatter ellipse, twinkles every 0.7 s, the spinning outline.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01, mix = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01, TitleMath.mix
local E = TitleMath.E
local TAU = TitleMath.TAU
local WHITE = Color3.new(1, 1, 1)

local FILL = { Stops = { { 0, WHITE }, { 0.45, hex("#e0ceff") }, { 1, hex("#8a6bff") } }, Rotation = 90 }
local EDGE = { { 0, hex("#ff4fd8") }, { 0.5, hex("#4fd8ff") }, { 1, hex("#ff4fd8") } }
local VIOLET = hex("#c79bff")
local STREAK_FROM = hex("#a078ff")
local RING = hex("#d9c4ff")
local NEB_A = hex("#7a3cff")
local NEB_B = hex("#1fd3e0")
local TWINKLE = hex("#bfa6ff")
local BODY = { WHITE, hex("#ff7ae0"), hex("#7ae8ff") }

local Z_NEBULA, Z_RING, Z_BACK, Z_FRONT, Z_TWINKLE = 1, 3, 5, 15, 16
local TILT = -0.12
local COS_T, SIN_T = math.cos(TILT), math.sin(TILT)

-- One body's head + 7 trail ghosts, only the samples on the asked half (front = sin(theta) > 0).
local function body(P: any, Sh: any, t: number, b: number, front: boolean, rx: number, ry: number, size: number, orbA: number, z: number)
	local th0 = t * 1.5 + b * TAU / 3
	for j = 7, 0, -1 do
		local th = th0 - j * 0.07
		local isFront = math.sin(th) > 0
		if isFront ~= front then
			continue
		end
		local depth = if isFront then 1 else 0.62
		local ex, ey = rx * math.cos(th), ry * math.sin(th)
		local x, y = ex * COS_T - ey * SIN_T, ex * SIN_T + ey * COS_T
		local fade = (1 - j / 8) * orbA * (if isFront then 1 else 0.55)
		if j == 0 then
			if b == 0 then
				Sh.star4(P, x, y, size * 0.26 * depth, t * 2, VIOLET, fade, z + 0.2)
			else
				Sh.softDot(P, x, y, size * 0.22 * depth, BODY[b + 1], 0.6 * fade, z + 0.2)
				Sh.dot(P, x, y, size * 0.07 * depth, WHITE, fade, z + 0.3)
			end
		else
			Sh.softDot(P, x, y, size * 0.1 * depth * (1 - j / 9), BODY[b + 1], 0.5 * fade, z)
		end
	end
end

return {
	Id = "CosmicOrbit",
	Font = Font.new("rbxasset://fonts/families/BuilderExtended.json", Enum.FontWeight.Bold),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size = S.size
		State.edge = { Stops = EDGE, Rotation = 0 }
		State.glow = { { size * 0.3, hex("#9a5cff"), 0.1 }, { size * 0.16, hex("#c07bff"), 0.18 } }
		N:SetFill(FILL)
		N:SetStroke(size * 0.075, State.edge)
		N:SetGlow(State.glow)
		N:SetShadow(0, size * 0.07, hex("#0b0420"), 0.6)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width

		-- warp streak from the left
		if t < 0.32 then
			local u = clamp01(t / 0.25)
			local x = lerp(-W * 1.6, 0, E.inCubic(u))
			for j = 0, 5 do
				local q = (j + 0.5) / 6
				P:Line(x - W + W * j / 6, 0, x - W + W * (j + 1) / 6, 0, size * 0.08, mix(STREAK_FROM, WHITE, q), 0.95 * q, Z_FRONT)
			end
			Sh.star4(P, x, 0, size * 0.35, 0, VIOLET, 1, Z_FRONT + 0.2)
		end
		local tt = t - 0.25
		if tt < 0 then
			N:SetTransform(0, 0, 1, 0, 0)
			return
		end
		if tt < 0.6 then
			Sh.ring(P, 0, 0, W * 0.85 * E.outCubic(tt / 0.6), size * 0.08 * (1 - tt / 0.6), RING, 1 - tt / 0.6, Z_RING)
		end

		-- breathing nebula (squashed to 0.45 tall)
		local neb = clamp01(tt / 0.5)
		local br = 0.8 + 0.2 * math.sin(t * 1.6)
		P:Push(0, 0, 1, 0.45)
		Sh.softDot(P, -W * 0.18 + math.sin(t * 0.7) * size * 0.2, 0, W * 0.55, NEB_A, 0.32 * neb * br, Z_NEBULA)
		Sh.softDot(P, W * 0.22 + math.cos(t * 0.6) * size * 0.2, 0, W * 0.45, NEB_B, 0.22 * neb * (1.6 - br), Z_NEBULA + 0.1)
		P:Pop()

		-- orbiters: the far half behind the name, the near half in front
		local rx = W / 2 + size * (if row then 0.25 else 0.55)
		local ry = size * (if row then 0.22 else 0.42)
		local orbA = clamp01((tt - 0.3) / 0.5)
		local bodies = if row then 1 else 3
		for b = 0, bodies - 1 do
			body(P, Sh, t, b, false, rx, ry, size, orbA, Z_BACK)
		end

		-- the name: pop in, spinning outline, glow pulse
		local pop = if tt < 0.45 then math.max(0, E.outBack(tt / 0.45, 2.2)) else 1
		local pulse = 1 + 0.4 * math.sin(t * TAU / 2.5)
		State.edge.Rotation = (t * 60) % 360
		N:SetStroke(size * 0.075, State.edge)
		State.glow[1][3] = 0.1 * pulse
		N:SetGlow(State.glow)
		N:SetTransform(0, 0, pop, 0, 1)

		for b = 0, bodies - 1 do
			body(P, Sh, t, b, true, rx, ry, size, orbA, Z_FRONT)
		end

		-- twinkles
		TitleMath.eachEvent(t, 131, if row then 0.7 else 0.28, 0.9, 1, function(k, u, age)
			local x = (hash(132, k) - 0.5) * (W + size * 1.6)
			local y = (hash(133, k) - 0.5) * size * 1.6
			Sh.star4(P, x, y, size * (0.07 + 0.08 * hash(134, k)) * math.sin(math.pi * u), age, TWINKLE, 0.9, Z_TWINKLE, false)
		end, 0.5)
	end,
}
