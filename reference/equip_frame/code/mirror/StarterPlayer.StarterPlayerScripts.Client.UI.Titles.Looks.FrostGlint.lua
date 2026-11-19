--!strict
--[[
	FrostGlint — "Frost Glint" (Rare). Titles build, helper B1, 2026-10-12; CONTRACT §3 look module.
	Port of tags.js FrostGlint: cyan-to-white Montserrat name with a cyan bloom; 4-point twinkles (1-3 alive,
	0.75 s each) on and around the name; falling frost dust; frost-in (0.86x to 1x + white sweep), then a shine band
	every 4.5 s. Row: fewer dust specks, 1 twinkle at a time, smaller.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01, inv = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01, TitleMath.inv
local E = TitleMath.E

local FILL = { Stops = { { 0, hex("#00b8ff") }, { 0.4, hex("#1fcbff") }, { 0.66, hex("#a8eeff") }, { 1, hex("#ffffff") } }, Rotation = 90 }
local DUST = hex("#bdf2ff")
local TWINKLE = hex("#7fe3ff")

local Z_DUST, Z_TWINKLE = 5, 15

return {
	Id = "FrostGlint",
	Font = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, size = ctx.Name, ctx.S.size
		N:SetFill(FILL)
		N:SetStroke(size * 0.03, hex("#0a4a78"))
		N:SetGlow({ { size * 0.26, hex("#1ec8ff"), 0.1 }, { size * 0.14, hex("#5fd8ff"), 0.18 } })
		N:SetShadow(0, size * 0.06, hex("#041422"), 0.5)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh = ctx.P, ctx.Name, ctx.S, ctx.Sh
		local size, row = S.size, S.row
		local W = N.Width
		local e = clamp01(t / 0.45)
		local alpha = clamp01(t / 0.3)
		local sc = lerp(0.86, 1, E.outCubic(e))
		P:Push(0, 0, sc, sc, 0, alpha)

		-- frost dust (behind)
		TitleMath.eachEvent(t, 31, if row then 1.2 else 0.5, 2.6, 0.9, function(k, u)
			local x = (hash(32, k) - 0.5) * (W + size)
			local y = -size * 0.7 + u * size * 1.4
			Sh.softDot(P, x + math.sin(u * 6 + k) * size * 0.1, y, size * 0.05, DUST, math.sin(math.pi * u) * 0.8, Z_DUST)
		end)

		-- the white sweep on equip, then a shine band every 4.5 s
		local shinePos, shineA = -1, 0
		if t < 0.8 then
			shinePos, shineA = lerp(-0.2, 1.2, inv(0.1, 0.8, t)), 0.95
		else
			local p = ((t - 0.8) % 4.5) / 0.7
			if p < 1 then
				shinePos, shineA = lerp(-0.2, 1.2, E.inOutSine(p)), 0.85
			end
		end
		N:SetShine(shinePos, shineA, 0.16, 20)
		N:SetTransform(0, 0, sc, 0, alpha)

		-- twinkles (in front)
		TitleMath.eachEvent(t, 33, if row then 0.9 else 0.42, 0.75, 0.8, function(k, u, age)
			local x = (hash(34, k) - 0.5) * (W + size * 0.5)
			local y = (hash(35, k) - 0.55) * size * 1.15
			local r = size * (0.16 + 0.17 * hash(36, k)) * (if row then 0.75 else 1)
			local s = if u < 0.33 then E.outBack(u / 0.33) else 1 - E.inQuad((u - 0.33) / 0.67)
			Sh.star4(P, x, y, r * s, age * 1.2, TWINKLE, 1, Z_TWINKLE)
		end, 0.15)
		if t < 0.9 then
			for i = 0, 4 do
				local u = inv(0.05 + i * 0.08, 0.6 + i * 0.08, t)
				if u > 0 and u < 1 then
					Sh.star4(P, (hash(37, i) - 0.5) * W, (hash(38, i) - 0.5) * size, size * 0.3 * math.sin(math.pi * u), u * 2, TWINKLE, 1, Z_TWINKLE)
				end
			end
		end
		P:Pop()
	end,
}
