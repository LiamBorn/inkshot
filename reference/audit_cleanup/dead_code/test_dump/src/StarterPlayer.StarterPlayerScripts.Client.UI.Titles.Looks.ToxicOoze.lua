--!strict
--[[
	ToxicOoze — "Toxic Ooze" (Epic). Titles build, helper C1, 2026-10-12; CONTRACT §3 look module.
	Port of tags.js ToxicOoze: acid-lime-to-green Luckiest Guy name, dark green outline, two green glows pulsing at
	3.2 rad/s. Three goo drips (staggered 1.3 s) run the lobby's 3.9 s Ooze cycle: rest, ooze down, hang with a jiggle,
	pinch off a blob that falls, snap back, recover. Toxic bubbles pop on top. Letters plop down one by one on equip
	(1.1 em, quad-in 0.35 s, 0.06 s stagger, +18 % spring kick on landing); then the whole title wobbles (+-0.03 rad,
	2.4 s).
	Row: one shorter drip (1.8x stretch) + bubbles every 1.4 s + the glow pulse.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU

local FILL = { Stops = { { 0, hex("#efff5a") }, { 0.45, hex("#82f21e") }, { 1, hex("#25a82c") } }, Rotation = 90 }
local GOO = hex("#29b22e")
local BUBBLE = hex("#7cff3a")
local POP = hex("#caff7a")

local WHITE = Color3.new(1, 1, 1)

local Z_DRIP, Z_BUBBLE = 5, 15

return {
	Id = "ToxicOoze",
	Font = Font.new("rbxasset://fonts/families/LuckiestGuy.json"),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = true,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size = S.size
		N:SetFill(FILL)
		N:SetStroke(size * 0.1, hex("#0a3a10"))
		State.glow = { { size * 0.3, hex("#6cff2a"), 0.12 }, { size * 0.17, hex("#9dff3a"), 0.2 } }
		N:SetGlow(State.glow)
		N:SetShadow(0, size * 0.08, hex("#04200a"), 0.5)
		State.letters = TitleMath.solidLetters(N.Chars)
		local ls = table.create(N.Count)
		for i = 1, N.Count do
			ls[i] = {}
		end
		-- plop: drop from -1.1 em (quad-in 0.35 s), spring kick on landing; nil once settled
		N:SetLetters(function(i: number)
			local t = S.t
			local st0 = 0.06 * (i - 1)
			local u = clamp01((t - st0) / 0.35)
			local s = 1 + 0.18 * TitleMath.springKick(t - st0 - 0.35, 2.6, 6)
			if u >= 1 and math.abs(s - 1) < 5e-4 then
				return nil
			end
			local st = ls[i]
			st.dy = -(1 - E.inQuad(u)) * size * 1.1
			st.a = clamp01(u * 4)
			st.s = s
			return st
		end)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local alpha = TitleMath.fadeIn(t, 0.08)
		local settle = clamp01((t - 0.6) / 0.6)
		local rot = 0.03 * math.sin(t * TAU / 2.4) * settle
		P:Push(0, 0, 1, 1, rot, alpha)

		-- goo drips on the Ooze cycle
		local letters = State.letters
		local count = if row then 1 else math.min(3, #letters)
		local L0 = size * 0.16
		local long = L0 * (if row then 1.8 else 2.8)
		for d = 0, count - 1 do
			local tt = t - 0.6 - d * 1.3
			if tt < -0.6 then
				continue
			end
			local li = letters[math.floor(((d + 0.5) / count) * #letters) + 1]
			local x = N:LetterX(li) + (hash(51, d) - 0.5) * N:LetterW(li) * 0.3
			local cyc = tt % 3.9
			local len
			if tt < 0 then
				len = L0 * clamp01((tt + 0.6) / 0.6)
			elseif cyc < 0.8 then
				len = L0
			elseif cyc < 2.0 then
				len = lerp(L0, long, E.inOutSine((cyc - 0.8) / 1.2))
			elseif cyc < 2.6 then
				len = long + math.sin((cyc - 2) * 18) * size * 0.015
			elseif cyc < 3.0 then
				len = lerp(long, L0 * 0.7, E.outBack((cyc - 2.6) / 0.4))
			else
				len = lerp(L0 * 0.7, L0, E.inOutSine((cyc - 3) / 0.9))
			end
			Sh.drip(P, x, size * 0.3, len, size * 0.08, GOO, 1, Z_DRIP)
			if tt >= 0 and cyc >= 2.6 and cyc < 3.4 then
				local blob = (cyc - 2.6) / 0.8
				Sh.drop(P, x, size * 0.3 + L0 * 2.8 + size * 1.6 * E.inQuad(blob), size * 0.08, 1.4, GOO, 1 - blob, Z_DRIP)
			end
		end

		-- pulsing toxic glow
		local pulse = 0.75 + 0.25 * math.sin(t * 3.2)
		local glow = State.glow
		glow[1][3] = 0.12 * pulse
		glow[2][3] = 0.2 * pulse
		N:SetGlow(glow)
		N:SetTransform(0, 0, 1, rot, alpha)

		-- toxic bubbles on top
		TitleMath.eachEvent(t, 53, if row then 1.4 else 0.55, 0.9, 0.8, function(k, u)
			local x = (hash(54, k) - 0.5) * W * 0.9
			local y = -size * 0.42 - u * size * 0.45
			local r = size * (0.05 + 0.05 * hash(55, k))
			if u < 0.85 then
				local rr = r * E.outBack(clamp01(u * 4))
				if rr > 0.1 then -- the Bubble art + its white rim (a tinted image can't keep the rim white)
					Sh.bubble(P, x, y, rr, BUBBLE, 1, Z_BUBBLE)
					Sh.ring(P, x, y, rr, math.max(0.8, rr * 0.14), WHITE, 0.75, Z_BUBBLE + 0.1)
				end
			else
				Sh.ring(P, x, y, r * (1 + (u - 0.85) * 10), size * 0.03, POP, 1 - (u - 0.85) / 0.15, Z_BUBBLE + 0.2)
			end
		end, 0.8)
		P:Pop()
	end,
}
