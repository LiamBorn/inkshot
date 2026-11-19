--!strict
--[[
	BubblegumPop — "Bubblegum Pop" (Rare). Titles build, helper C1, 2026-10-12; CONTRACT §3 look module.
	Port of tags.js BubblegumPop: pink-to-lilac FredokaOne name, white outline, two pink glows, plum shadow. Soap
	bubbles rise from behind the letters (35 % in front) and pop with a ring; an 8-bubble burst on equip. Elastic
	inflate (0.7 s); from t = 1 every 3 s the letters hop in a wave (0.32 s each, 0.06 s stagger).
	Row: one bubble every 0.9 s (smaller, shorter rise) + the letter hop.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, clamp01, inv = TitleMath.hash, TitleMath.clamp01, TitleMath.inv
local E = TitleMath.E
local TAU = TitleMath.TAU

local FILL = { Stops = { { 0, hex("#ffa6ea") }, { 0.5, hex("#ff5fc8") }, { 1, hex("#b07bff") } }, Rotation = 90 }
local GLOW = hex("#ff6ad5")
local TINT = hex("#ff7ad9")
local POP = hex("#ffd6f4")

local WHITE = Color3.new(1, 1, 1)

local Z_BACK, Z_BURST, Z_FRONT = 5, 6, 15

-- engine.js bubble(): the Bubble art tinted, plus its white rim (a tinted image can't keep the rim white).
local function bubble(P: any, Sh: any, x: number, y: number, r: number, alpha: number, z: number)
	if r <= 0.1 then
		return
	end
	Sh.bubble(P, x, y, r, TINT, alpha, z)
	Sh.ring(P, x, y, r, math.max(0.8, r * 0.14), WHITE, 0.75 * alpha, z + 0.1)
end

-- engine.js bub(front): seed 21 = the front bubbles, 22 = the back ones; hash(23, k) < 0.35 picks the front.
local function bubbles(ctx: any, t: number, front: boolean, z: number)
	local P, Sh, S = ctx.P, ctx.Sh, ctx.S
	local size, row = S.size, S.row
	local W = ctx.Name.Width
	TitleMath.eachEvent(t, if front then 21 else 22, if row then 0.9 else 0.42, 2.0, 0.9, function(k, u, age)
		if (hash(23, k) < 0.35) ~= front then
			return
		end
		local x0 = (hash(24, k) - 0.5) * (W + size * 0.6)
		local y = size * 0.15 - E.outQuad(u) * size * (if row then 0.7 else 1.5)
		local x = x0 + math.sin(age * 5 + k) * size * 0.08
		local r = size * (0.06 + 0.07 * hash(25, k)) * (if row then 0.8 else 1)
		if u < 0.92 then
			bubble(P, Sh, x, y, r * E.outBack(clamp01(u * 6)), if front then 0.85 else 1, z)
		else
			Sh.ring(P, x, y, r * (1 + (u - 0.92) * 14), size * 0.03, POP, 1 - (u - 0.92) / 0.08, z + 0.2)
		end
	end, 0.2)
end

return {
	Id = "BubblegumPop",
	Font = Font.new("rbxasset://fonts/families/FredokaOne.json"),
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = true,

	Build = function(ctx)
		local N, S = ctx.Name, ctx.S
		local size = S.size
		N:SetFill(FILL)
		N:SetStroke(size * 0.085, WHITE)
		N:SetGlow({ { size * 0.24, GLOW, 0.16 }, { size * 0.15, GLOW, 0.2 } })
		N:SetShadow(0, size * 0.08, hex("#3a0f3a"), 0.5)
		local ls = table.create(N.Count)
		for i = 1, N.Count do
			ls[i] = {}
		end
		-- the hop wave: every 3 s from t = 1, letter i hops 0.18 em and swells 10 %
		N:SetLetters(function(i: number)
			local t = S.t
			if t < 1 then
				return nil
			end
			local u = ((t - 1) % 3 - (i - 1) * 0.06) / 0.32
			if u <= 0 or u >= 1 then
				return nil
			end
			local k = math.sin(math.pi * u)
			local st = ls[i]
			st.dy = -size * 0.18 * k
			st.s = 1 + 0.1 * k
			return st
		end)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh = ctx.P, ctx.Name, ctx.S, ctx.Sh
		local size = S.size
		local W = N.Width
		local sc = if t < 0.7 then math.max(0, E.outElastic(t / 0.7)) else 1
		local alpha = TitleMath.fadeIn(t, 0.08)
		P:Push(0, 0, 1, 1, 0, alpha)

		bubbles(ctx, t, false, Z_BACK)

		-- equip burst: 8 bubbles fly out and pop
		if t < 0.9 then
			local u = inv(0.1, 0.85, t)
			local d = (W * 0.45 + size * 0.5) * E.outCubic(u)
			local r = size * 0.1
			for i = 0, 7 do
				local a = (i / 8) * TAU
				local x, y = math.cos(a) * d, math.sin(a) * d * 0.6
				if u < 0.9 then
					bubble(P, Sh, x, y, r, 1, Z_BURST)
				else
					Sh.ring(P, x, y, r * (1 + (u - 0.9) * 10), size * 0.03, POP, 1 - (u - 0.9) / 0.1, Z_BURST + 0.2)
				end
			end
		end

		N:SetTransform(0, 0, sc, 0, alpha)

		bubbles(ctx, t, true, Z_FRONT)
		P:Pop()
	end,
}
