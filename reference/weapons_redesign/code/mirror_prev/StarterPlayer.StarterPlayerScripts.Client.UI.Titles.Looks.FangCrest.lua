--!strict
--[[
	FangCrest — "Fang Crest" (Mythic, Set 2 showcase). Titles build, helper C2, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js FangCrest: a pink Denk One name in the jaws of a one-eyed purple crest. Behind it: a purple glow,
	two flaming bat wings (WingL / WingR art, purple to pink to orange tips) that unfold (-1.1 rad to 0, back-out 1.4,
	0.6 s) then flap, a crown of 3 purple flames (FlameWhite tinted), the crest face (CrestFace art) and its eye, which
	opens at 0.6 s, blinks every 4 s and looks around; fang rows (Fang art) bite down above and below the name
	(back-out 2, 0.25-0.55 s); orange embers rise. Row: fangs + glow only (the wings don't fit a row).
	Art anchors (build/art/png): Wing* 256x160, root at (8 | 248, 80), tip 236 px out, s = 64 px; CrestFace 256x200,
	ellipse (128, 100) r (120, 92); Fang 64x96, top edge y 4 (52 px wide), tip y 92. Additive flames / glow are drawn
	with normal blending in lighter tints.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local lerp, clamp01, hash = TitleMath.lerp, TitleMath.clamp01, TitleMath.hash
local E = TitleMath.E
local WHITE = Color3.new(1, 1, 1)

local FILL = { Stops = { { 0, hex("#ff9ad0") }, { 1, hex("#e0287a") } }, Rotation = 90 }
local GLOW = hex("#9a2cff")
-- PURPLE_FIRE = #5a12b0 / #a03cff / #e0a6ff / #f6e0ff, added onto the scene: an outer lick + a pale core lick
local FIRE_OUTER = { hex("#ffd2ff"), hex("#ffe8ff") }
local CROWN_GLOW = hex("#f4c8ff")
local FIRE_CORE = { hex("#ffffff"), hex("#ffffff") }
local EYE_GLOW = hex("#ff7ae0")
local EYE = hex("#ffe6fb")
local PUPIL = hex("#5a0a6a")
local FANG = hex("#ffe0f6")
local EMBER = hex("#ff9a2a")

local Z_GLOW, Z_WING, Z_FIRE, Z_FACE, Z_EYE, Z_FANG, Z_EMBER = 1, 2, 3, 4, 5, 6, 15

-- A row of n fangs from y (dir 1 = pointing down, -1 = up), spread over `span`.
local function fangRow(P, s: number, span: number, y: number, dir: number, n: number, shrink: number, alpha: number)
	local fw = s * 0.2 -- tooth width at the gum (engine.js: x +- 0.1 s)
	for i = 0, n - 1 do
		local x = lerp(-span / 2, span / 2, if n == 1 then 0.5 else i / (n - 1))
		local len = s * (if i == 0 or i == n - 1 then 0.36 else 0.22) * shrink
		-- Fang art: 52 px wide at the top edge (y 4), 88 px long; the image centre is half a tooth below the gum
		P:Image("Fang", x, y + dir * len * 0.5, 64 * fw / 52, 96 * len / 88, if dir < 0 then math.pi else 0, FANG, alpha, Z_FANG)
	end
end

return {
	Id = "FangCrest",
	Font = Font.new("rbxasset://fonts/families/DenkOne.json"),
	SizeClass = "Showcase",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, size = ctx.Name, ctx.S.size
		N:SetFill(FILL)
		N:SetStroke(size * 0.06, hex("#2a0420"))
		N:SetGlow({ { size * 0.24, hex("#c03cff"), 0.18 } })
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh = ctx.P, ctx.Name, ctx.S, ctx.Sh
		local s, row = S.size, S.row
		local W = N.Width
		local fa = clamp01(t / 0.3)

		-- purple glow (an ellipse: engine.js scales the softDot to 0.8 / 0.5 of its height)
		local sy = if row then 0.5 else 0.8
		local gr = (W * 0.55 + s * 0.6) * (if row then 0.8 else 1)
		P:Image("SoftDot", 0, -s * 0.1 * sy, gr * 2, gr * 2 * sy, 0, GLOW, 0.5 * fa * (0.9 + 0.1 * math.sin(t * 5)), Z_GLOW)

		if not row then
			-- wings: unfold, then flap
			local unfold = E.outBack(clamp01(t / 0.6), 1.4)
			local flap = 0.06 * math.sin(t * 3) * clamp01(t - 0.6)
			local span = W * 0.5 + s * 1.2 -- root to tip (engine.js tipX)
			local hs, vs = span / 236, s / 64 -- art px -> title px
			for sd = -1, 1, 2 do
				P:Push(sd * s * 0.55, -s * 0.15, 1, 1, sd * (lerp(-1.1, 0, unfold) + flap))
				P:Image(if sd > 0 then "WingR" else "WingL", sd * 120 * hs, 0, 256 * hs, 160 * vs, 0, WHITE, 1, Z_WING)
				P:Pop()
			end

			-- crown of purple fire (added onto the scene in engine.js: a pale glow behind it lifts the licks)
			P:Image("SoftDot", 0, -s * 1.3, s * 1.8, s * 1.6, 0, CROWN_GLOW, 0.8 * fa, Z_FIRE - 0.1)
			for i = 0, 2 do
				local fx = (i - 1) * s * 0.35
				local h = s * (0.9 + (if i == 1 then 0.3 else 0)) * (0.75 + 0.25 * math.sin(t * 11 + i * 2)) * fa
				local sway = math.sin(t * 6 + i) * 0.3
				Sh.flameC(P, fx, -s * 0.85, h, s * 0.5, sway, 1, FIRE_OUTER, Z_FIRE)
				Sh.flameC(P, fx, -s * 0.85, h * 0.62, s * 0.3, sway * 0.6, 0.9, FIRE_CORE, Z_FIRE + 0.1)
			end

			-- the crest face
			local rx, ry = W * 0.42 + s * 0.35, s * 0.9
			P:Image("CrestFace", 0, -s * 0.15, 256 * rx / 120, 200 * ry / 92, 0, WHITE, fa, Z_FACE)

			-- the eye: opens at 0.6 s, blinks every 4 s, looks around
			local blinkT = (t - 0.6) % 4
			local open = if t < 0.6
				then 0
				else clamp01((t - 0.6) / 0.15) * (if blinkT > 3.85 then math.abs(blinkT - 3.925) / 0.075 else 1)
			P:Push(0, -s * 0.78, 1, math.max(0.05, open))
			P:Image("SoftDot", 0, 0, s * 0.7, s * 0.7, 0, EYE_GLOW, 0.6, Z_EYE)
			P:Rect(0, 0, s * 0.4, s * 0.34, 0, EYE, 1, Z_EYE + 0.1, s * 0.17)
			P:Rect(math.sin(t * 0.8) * s * 0.05, 0, s * 0.14, s * 0.22, 0, PUPIL, 1, Z_EYE + 0.2, s * 0.07)
			P:Pop()
		end

		-- fangs bite in around the name
		local bite = E.outBack(clamp01((t - 0.25) / 0.3), 2)
		local fspan = W * 0.55
		local shrink = if row then 0.6 else 1
		local ba = clamp01(bite)
		if ba > 0.003 then
			fangRow(P, s, fspan, lerp(-s * 0.95, -s * 0.42, bite), 1, 5, shrink, ba)
			fangRow(P, s, fspan, lerp(s * 1.0, s * 0.48, bite), -1, 5, shrink, ba)
		end

		N:SetTransform(0, 0, 1, 0, clamp01((t - 0.15) / 0.3))

		-- embers rise
		TitleMath.eachEvent(t, 1601, if row then 0.6 else 0.15, 1.4, 1, function(kk, u, age)
			local x = (hash(1602, kk) - 0.5) * (W + s * 2) * (if row then 0.6 else 1)
			local y = -s * 0.2 - age * s * 0.9 + math.sin(age * 5 + kk) * s * 0.1
			Sh.softDot(P, x, y, s * 0.07, EMBER, (1 - u) * 0.8, Z_EMBER)
		end, 0.6)
	end,
}
