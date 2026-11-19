--!strict
--[[
	BloodMoon — "Blood Moon" (Legendary, Set 2 showcase). Titles build, helper C2, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js BloodMoon: a gothic Grenze Gotisch name at 1.1x (red fill, near-black outline, black glow and
	under-shadow); a cratered red moon (Moon art: shading, craters and rim baked, R = 120 of 256) sits behind the first
	letters inside dark haze (8 smoke puffs, normal blending like the preview), its surface turns at 0.08 rad/s and its
	red glow pulses every 3 s; red embers drift up. Equip: the moon rises 1.2 em (out-cubic 0.8 s) while the haze grows
	and the name fades in (0.3-0.7 s). Row: a small moon behind the first letters + dark haze, sparse embers.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, clamp01 = TitleMath.hash, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU
local WHITE = Color3.new(1, 1, 1)

local FILL = { Stops = { { 0, hex("#ff6a5a") }, { 1, hex("#a00c0c") } }, Rotation = 90 }
local HAZE = { hex("#1a0508"), hex("#2a0a12"), hex("#120206") }
local MOON_GLOW = hex("#ff1a1a")
local EMBER = hex("#ff2a1a")

local Z_HAZE, Z_GLOW, Z_MOON, Z_EMBER = 1, 2, 3, 15

return {
	Id = "BloodMoon",
	Font = Font.new("rbxasset://fonts/families/GrenzeGotisch.json", Enum.FontWeight.Bold),
	SizeClass = "Showcase",
	TextScale = 1.1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S = ctx.Name, ctx.S
		local size = S.size
		local k = if S.row then 0.5 else 1
		N:SetFill(FILL)
		N:SetStroke(size * 0.07, hex("#0d0000"))
		N:SetGlow({ { size * 0.22, hex("#000000"), 0.4 } })
		N:SetShadow(0, size * 0.07, hex("#000000"), 0.6)
		ctx.State.puff = {
			seed = 1701,
			n = if S.row then 4 else 8,
			rx = N.Width * 0.55 + size * 0.4 * k,
			ry = size * 0.75 * k,
			size = { size * 0.9 * k, size * 1.6 * k },
			colors = HAZE,
			alpha = 0.85,
			spin = 0.12,
			grow = 0,
		}
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local k = if row then 0.5 else 1

		-- dark haze
		local puff = State.puff
		puff.grow = E.outCubic(clamp01(t / 0.6))
		Sh.puffCloud(P, t, puff, Z_HAZE)

		-- the moon rises behind the first letters; its glow pulses every 3 s
		local R = size * 0.95 * k
		local mx = -W * 0.28
		local my = -size * 0.05 * k + (1 - E.outCubic(clamp01(t / 0.8))) * size * 1.2
		local ma = clamp01(t / 0.5)
		local pulse = 0.8 + 0.2 * math.sin(t * TAU / 3)
		Sh.softDot(P, mx, my, R * 1.9, MOON_GLOW, 0.36 * ma * pulse, Z_GLOW)
		local d = 256 * R / 120
		P:Image("Moon", mx, my, d, d, t * 0.08, WHITE, ma, Z_MOON)

		N:SetTransform(0, 0, 1, 0, clamp01((t - 0.3) / 0.4))

		-- red embers
		TitleMath.eachEvent(t, 1705, if row then 0.6 else 0.16, 1.5, 1, function(kk, u, age)
			local x = (hash(1706, kk) - 0.5) * (W + size * 1.6 * k)
			local y = (hash(1707, kk) - 0.3) * size * k - age * size * 0.5
			Sh.softDot(P, x, y, size * 0.06, EMBER, math.sin(math.pi * u) * 0.8, Z_EMBER)
		end, 0.5)
	end,
}
