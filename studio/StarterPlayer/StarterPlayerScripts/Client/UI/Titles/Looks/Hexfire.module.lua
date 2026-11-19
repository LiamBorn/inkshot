--!strict
--[[
	Hexfire — "Hexfire" (Epic, Set 2). Titles build, helper C3, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js Hexfire: green witch-fire (FlameWhite art tinted mint, doubled, a white core copy inside) at both
	ends and over the top of a hand-drawn lime Permanent Marker name; three dotted green wisps orbit it; green embers
	rise. Equip: a green ring flash (0.5 s) while the flames grow (0.4 s). Row: two short flames at the ends + embers.
	The preview's "lighter" flames/wisps are drawn with normal blending in paler tints (no additive UI blending).
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, clamp01 = TitleMath.hash, TitleMath.clamp01
local E = TitleMath.E

local FILL = { Stops = { { 0, hex("#eaff7a") }, { 0.5, hex("#7cf21e") }, { 1, hex("#18b02a") } }, Rotation = 90 }
local STROKE = hex("#062a05")
local GLOW = hex("#3aff2a")
local RING = hex("#9dff5a")
-- GREEN_FIRE (#0fa82a / #5cff3a / #d4ff7a / #f0ffd0) added onto the scene reads pale mint: the body and core tints
local FLAME_PAL = { hex("#cdffd2"), hex("#cdffd2") }
local CORE_PAL = { Color3.new(1, 1, 1), Color3.new(1, 1, 1) }
local WISP = hex("#d2ffb8") -- #8aff4a, added
local EMBER = hex("#7cff3a")

-- { x (x W), y (x size), height (x size) } per flame lick
local SPOTS = {
	{ -0.62, 0.35, 1.5 },
	{ 0.62, 0.35, 1.4 },
	{ -0.25, -0.15, 0.9 },
	{ 0.1, -0.2, 1.0 },
	{ 0.38, -0.12, 0.8 },
	{ -0.45, -0.05, 0.7 },
}
local SPOTS_ROW = { { -0.55, 0.2, 0.9 }, { 0.55, 0.2, 0.9 } }

local Z_RING, Z_FLAME, Z_WISP, Z_EMBER = 2, 4, 6, 15

return {
	Id = "Hexfire",
	Font = Font.new("rbxasset://fonts/families/PermanentMarker.json"),
	SizeClass = "Showcase",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, size = ctx.Name, ctx.S.size
		N:SetFill(FILL)
		N:SetStroke(size * 0.07, STROKE)
		-- engine.js stroked the glow letter by letter, so neighbours overlapped (~1.5x); one word label gets it at once
		N:SetGlow({ { size * 0.26, GLOW, 0.21 } })
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh = ctx.P, ctx.Name, ctx.S, ctx.Sh
		local size, row = S.size, S.row
		local W = N.Width
		local k = if row then 0.5 else 1
		local grow = E.outCubic(clamp01((t - 0.1) / 0.4))

		-- equip ring flash
		if t < 0.5 then
			local u = t / 0.5
			Sh.ring(P, 0, 0, (W * 0.6 + size * 0.5) * E.outCubic(u), size * 0.08 * (1 - u), RING, 1 - u, Z_RING)
		end

		-- flame licks, each at its own rate
		if grow > 0.003 then
			for i, sp in (if row then SPOTS_ROW else SPOTS) do
				local i0 = i - 1
				local h = size * sp[3] * k * grow * (0.75 + 0.15 * math.sin(t * 10 + i0 * 2.1) + 0.1 * math.sin(t * 17 + i0))
				local w = size * 0.55 * k
				local sway = math.sin(t * 5 + i0 * 1.3) * 0.4
				local x, y = sp[1] * W, sp[2] * size
				-- the body twice (the preview added it onto the scene: painted once it reads grey), then a white core
				Sh.flameC(P, x, y, h, w, sway, 1, FLAME_PAL, Z_FLAME)
				Sh.flameC(P, x, y, h, w, sway, 0.7, FLAME_PAL, Z_FLAME)
				Sh.flameC(P, x, y, h * 0.72, w * 0.55, sway * 0.7, 0.9, CORE_PAL, Z_FLAME + 0.1)
			end
		end

		-- three dotted wisps orbiting the name (behind it)
		if not row and grow > 0.003 then
			for j = 0, 2 do
				local th0 = t * (1.2 + j * 0.3) + j * 2.1
				local rx, ry = W * 0.5 + size * (0.35 + 0.2 * j), size * (0.45 + 0.1 * j)
				for s = 0, 13 do
					local f = 1 - s / 14
					local th = th0 - s * 0.08
					Sh.dot(P, math.cos(th) * rx, math.sin(th) * ry - size * 0.1, size * 0.045 * f, WISP, 0.7 * f * grow, Z_WISP)
				end
			end
		end

		N:SetTransform(0, 0, 1, 0, clamp01(t / 0.25))

		-- embers rising (in front)
		TitleMath.eachEvent(t, 1901, if row then 0.4 else 0.1, 1.2, 1, function(kk, u, age)
			local x = (hash(1902, kk) - 0.5) * (W + size * k)
			local y = -size * 0.2 - age * size * 1.3 * k
			Sh.softDot(P, x + math.sin(age * 6 + kk) * size * 0.1, y, size * 0.07, EMBER, (1 - u) * 0.85, Z_EMBER)
		end, 0.3)
	end,
}
