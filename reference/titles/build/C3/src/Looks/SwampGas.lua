--!strict
--[[
	SwampGas — "Swamp Gas" (Rare, Set 2). Titles build, helper C3, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js SwampGas: a rolling green mist (Smoke art) seeps up from below (0.7 s) and sways side to side;
	bubbles rise out of it every 0.35 s and pop into rings; 5 dark specks buzz around; a lime Builder Sans Bold name
	(1.04x) fades in through the mist. Row: a low mist inside the row + 2 bubbles, 2 specks.
	The preview's additive mist is drawn with normal blending in paler greens (it read as pale mint on the scene).
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, clamp01 = TitleMath.hash, TitleMath.clamp01
local E = TitleMath.E

local TEXT_SCALE = 1.04
local FILL = { Stops = { { 0, hex("#eeff9a") }, { 1, hex("#6ad81a") } }, Rotation = 90 }
local STROKE = hex("#0e2a06")
local GLOW = hex("#4ac82a")
local SHADOW = hex("#041202")
-- #2a8a1a / #4ac82a / #1a5a10 / #6ae04a, added onto the scene -> paler tints for normal blending
local MIST = { hex("#8fe08a"), hex("#b4f5a0"), hex("#78c870"), hex("#c8ffb4") }
local MIST_ALPHA = 0.75 -- 0.45 added ~ 0.75 painted over
local BUBBLE = hex("#8aff5a")
local POP = hex("#caff9a")
local SPECK = hex("#0a1405")

local Z_MIST, Z_BUBBLE, Z_SPECK = 1, 4, 15

return {
	Id = "SwampGas",
	Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	SizeClass = "Showcase",
	TextScale = TEXT_SCALE,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S = ctx.Name, ctx.S
		local size = S.size
		local k = if S.row then 0.5 else 1
		local W = N.Width / TEXT_SCALE -- the preview measures W at S.size
		N:SetFill(FILL)
		N:SetStroke(size * 0.06, STROKE)
		-- engine.js stroked the glow letter by letter, so neighbours overlapped (~1.5x); one word label gets it at once
		N:SetGlow({ { size * 0.25, GLOW, 0.24 } })
		N:SetShadow(0, size * 0.06, SHADOW, 0.6)
		ctx.State.mist = {
			seed = 2201,
			n = if S.row then 5 else 10,
			rx = W * 0.55 + size * 0.55 * k,
			ry = size * 0.6 * k,
			cx = 0,
			cy = 0,
			size = { size * 0.9 * k, size * 1.6 * k },
			colors = MIST,
			alpha = MIST_ALPHA,
			spin = 0.12,
			grow = 0,
		}
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh = ctx.P, ctx.Name, ctx.S, ctx.Sh
		local size, row = S.size, S.row
		local W = N.Width / TEXT_SCALE
		local k = if row then 0.5 else 1
		local rise = E.outCubic(clamp01(t / 0.7))

		-- mist: seeps up from below, rolls side to side
		local mist = ctx.State.mist
		mist.cx = math.sin(t * 0.6) * size * 0.25 * k
		mist.cy = (1 - rise) * size * 1.2
		mist.grow = rise
		Sh.puffCloud(P, t, mist, Z_MIST)

		-- bubbles rise out of the mist and pop
		TitleMath.eachEvent(t, 2202, if row then 0.9 else 0.35, 1.6, 0.9, function(kk, u, age)
			local x = (hash(2203, kk) - 0.5) * (W + size * k) + math.sin(age * 4 + kk) * size * 0.08
			local y = size * 0.3 * k - E.outQuad(u) * size * 1.2 * k
			local r = size * (0.06 + 0.07 * hash(2204, kk)) * k
			if u < 0.9 then
				Sh.bubble(P, x, y, r * E.outBack(clamp01(u * 5)), BUBBLE, 1, Z_BUBBLE)
			else
				Sh.ring(P, x, y, r * (1 + (u - 0.9) * 12), size * 0.025, POP, 1 - (u - 0.9) / 0.1, Z_BUBBLE + 0.1)
			end
		end, 0.4)

		N:SetTransform(0, 0, 1, 0, clamp01((t - 0.2) / 0.4))

		-- dark specks buzzing around (in front)
		local sa = 0.85 * clamp01(t - 0.6)
		if sa > 0.003 then
			for i = 0, (if row then 2 else 5) - 1 do
				local bx = (hash(2205, i) - 0.5) * (W + size * 1.4 * k)
					+ math.sin(t * 9 + i * 3) * size * 0.15
					+ math.sin(t * 23 + i) * size * 0.05
				local by = (hash(2206, i) - 0.5) * size * 1.2 * k + math.cos(t * 7 + i * 2) * size * 0.12
				Sh.dot(P, bx, by, size * 0.035, SPECK, sa, Z_SPECK)
			end
		end
	end,
}
