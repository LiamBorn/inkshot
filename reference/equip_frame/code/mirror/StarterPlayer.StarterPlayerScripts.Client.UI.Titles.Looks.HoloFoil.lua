--!strict
--[[
	HoloFoil — "Holo Foil" (Legendary). Titles build, helper C1, 2026-10-12; CONTRACT §3 look module.
	Port of tags.js HoloFoil: Builder Sans ExtraBold name in a 30-degree periodic pastel foil whose shift follows the
	viewer's camera turn (S.cam, from TitleController's SetCam: shift = 0.6 x cam + 0.05 x t) like a holo card; a white
	to lavender outline foil shifting the other way, lavender glow, plum shadow. Prism diamond glints pop around it and
	light motes drift up. Foil reveal on equip (0.5x to 1x back-out with a -0.3 rad twist and a white sweep), then a
	rainbow sheen (30-degree band) sweeps every 3.5 s.
	Row: the foil drifts with time (and the cam), motes every 0.8 s, 1 glint every 1.1 s, the sheen.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E
local HSV = TitleMath.HSV

local FOIL = {
	{ 0, hex("#ff9ae8") },
	{ 0.2, hex("#b9a8ff") },
	{ 0.4, hex("#7ce8ff") },
	{ 0.6, hex("#8dffc8") },
	{ 0.8, hex("#fff3a0") },
	{ 1, hex("#ff9ae8") },
}
local WHITE = Color3.new(1, 1, 1)
local EDGE = { { 0, WHITE }, { 0.5, hex("#e6dcff") }, { 1, WHITE } }

local Z_MOTE, Z_GLINT = 5, 15
local SHEEN_W = 0.14

return {
	Id = "HoloFoil",
	Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size = S.size
		State.fill = { Stops = FOIL, Rotation = 30, Periodic = true, Shift = 0 }
		State.edge = { Stops = EDGE, Rotation = 30, Periodic = true, Shift = 0 }
		N:SetFill(State.fill)
		N:SetStroke(size * 0.07, State.edge)
		N:SetGlow({ { size * 0.22, hex("#c7b8ff"), 0.14 } })
		N:SetShadow(0, size * 0.07, hex("#1a1030"), 0.5)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local e = clamp01(t / 0.55)
		local alpha = TitleMath.fadeIn(t, 0.1)
		local rot = lerp(-0.3, 0, E.outBack(e))
		local sc = lerp(0.5, 1, E.outBack(e, 2))
		P:Push(0, 0, sc, sc, rot, alpha)

		-- light motes drifting up (behind)
		TitleMath.eachEvent(t, 121, if row then 0.8 else 0.3, 2.2, 1, function(k, u)
			local x = (hash(122, k) - 0.5) * (W + size * 1.2)
			local y = size * 0.4 - u * size * 1.3
			Sh.softDot(P, x, y, size * 0.07, HSV(hash(123, k), 0.35, 1), math.sin(math.pi * u) * 0.9, Z_MOTE)
		end)

		-- the foil follows the camera turn
		-- (rounded to 1/400 of a period: the slow time drift then rebuilds the two gradients ~20x/s, not every step)
		local shift = math.floor(((S.cam or 0) * 0.6 + t * 0.05) * 400 + 0.5) / 400
		State.fill.Shift = shift
		State.edge.Shift = -shift
		N:SetFill(State.fill)
		N:SetStroke(size * 0.07, State.edge)

		-- white sweep on equip, then the sheen every 3.5 s (a band whose centre is still left of the name shows its
		-- right half: start it at 0 with the alpha it has there)
		local sheen = -1
		if t < 0.7 then
			sheen = lerp(-0.2, 1.2, clamp01(t / 0.6))
		else
			local sp = (t - 0.7) % 3.5
			if sp < 0.8 then
				sheen = lerp(-0.2, 1.2, E.inOutSine(sp / 0.8))
			end
		end
		local sheenA = if t < 0.7 then 1 else 0.75
		if sheen < 0 and sheen > -SHEEN_W then
			sheenA *= 1 + sheen / SHEEN_W
			sheen = 0
		end
		N:SetShine(sheen, sheenA, SHEEN_W, 30)
		N:SetTransform(0, 0, sc, rot, alpha)

		-- prism diamond glints (in front)
		TitleMath.eachEvent(t, 124, if row then 1.1 else 0.38, 0.6, 0.9, function(k, u)
			local x = (hash(125, k) - 0.5) * (W + size * 0.3)
			local y = (hash(126, k) - 0.5) * size * 1.0
			local r = size * (0.14 + 0.12 * hash(127, k)) * math.sin(math.pi * u)
			Sh.diamond(P, x, y, r, 0, HSV(hash(128, k), 0.45, 1), 1, Z_GLINT)
			-- engine.js diamond()'s white core (0.22 r x 0.6 r): the tinted art can't keep it white
			P:Image("Diamond", x, y, r * 3.37 * 0.4, r * 3.37 * 0.6, 0, WHITE, 0.85, Z_GLINT + 0.2)
		end, 0.3)
		P:Pop()
	end,
}
