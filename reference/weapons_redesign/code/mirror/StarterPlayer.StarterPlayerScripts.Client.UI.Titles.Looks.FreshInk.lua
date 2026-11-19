--!strict
--[[
	FreshInk — "Fresh Ink" (Common). Titles build, helper B1, 2026-10-12; CONTRACT §3 look module.
	Port of tags.js FreshInk: white FredokaOne name outlined in the wearer's team ink (S.ink, follows SetInk); a drip
	forms under a solid letter every 2.6 s (+-25 %), stretches and falls; 6-drop splash on equip; stamp in
	(1.45x to 1x, back-out 2.4, 0.45 s), slow 3 s bob. Row: the same outline, one drip every 4 s.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01, inv = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01, TitleMath.inv
local E = TitleMath.E
local TAU = TitleMath.TAU

local Z_SPLASH, Z_DRIP = 4, 5

return {
	Id = "FreshInk",
	Font = Font.new("rbxasset://fonts/families/FredokaOne.json"),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, size = ctx.Name, ctx.S.size
		N:SetFill(Color3.new(1, 1, 1))
		N:SetStroke(size * 0.1, ctx.S.ink)
		N:SetShadow(0, size * 0.08, hex("#0b0a18"), 0.45)
		ctx.State.ink = ctx.S.ink
		ctx.State.letters = TitleMath.solidLetters(N.Chars)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size = S.size
		local W = N.Width
		local ink = S.ink
		if State.ink ~= ink then
			State.ink = ink
			N:SetStroke(size * 0.1, ink)
		end
		local e = clamp01(t / 0.45)
		local sc = if t < 0.45 then lerp(1.45, 1, E.outBack(e, 2.4)) else 1
		local bob = math.sin(t * TAU / 3) * size * 0.035
		local alpha = TitleMath.fadeIn(t, 0.1)
		P:Push(0, bob, sc, sc, 0, alpha)

		-- equip splash
		if t < 0.6 then
			local u = inv(0.05, 0.55, t)
			for i = 0, 5 do
				local a = (i / 6) * TAU + 0.4
				local d = (W * 0.35 + size * 0.6) * E.outCubic(u)
				Sh.drop(P, math.cos(a) * d, math.sin(a) * d * 0.55, size * 0.07 * (1 - u * 0.6), 1.2, ink, 1 - u, Z_SPLASH)
			end
		end

		-- drips (behind the name: their tops hide under the letters)
		local letters = State.letters
		TitleMath.eachEvent(t, 11, if S.row then 4 else 2.6, 1.3, 0.25, function(k, _u, age)
			local li = letters[math.floor(hash(13, k) * #letters) + 1]
			local x = N:LetterX(li) + (hash(17, k) - 0.5) * N:LetterW(li) * 0.4
			local y = size * 0.3
			local r = size * 0.085
			if age < 0.35 then
				Sh.drip(P, x, y, r * 0.2, r * E.outBack(age / 0.35), ink, 1, Z_DRIP)
			elseif age < 0.85 then
				Sh.drip(P, x, y, size * 0.42 * E.inOutSine((age - 0.35) / 0.5), r, ink, 1, Z_DRIP)
			else
				local v = (age - 0.85) / 0.45
				Sh.drip(P, x, y, size * 0.42 * (1 - E.outCubic(v)), r * (1 - v * 0.5), ink, 1 - v, Z_DRIP)
				Sh.drop(P, x, y + size * 0.42 + size * 1.1 * E.inQuad(v), r * 0.9, 1.3, ink, 1 - v, Z_DRIP)
			end
		end, 0.5)

		N:SetTransform(0, bob, sc, 0, alpha)
		P:Pop()
	end,
}
