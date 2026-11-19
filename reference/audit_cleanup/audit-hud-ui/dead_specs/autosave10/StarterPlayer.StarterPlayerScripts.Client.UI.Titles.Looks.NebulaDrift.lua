--!strict
--[[
	NebulaDrift — "Nebula Drift" (Epic, Set 2 showcase). Titles build, helper C2, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js NebulaDrift: icy-blue Montserrat Black name with a navy outline and a blue bloom; a blue nebula
	cloud (10 turning, breathing smoke puffs) blooms open behind it over 0.7 s; star dust drifts up; white five-point
	stars pop in and out in front. Equip: the name rises 30 % of its height into place and fades in (0.4-0.5 s).
	Row: a small cloud (5 puffs) inside the row, sparse dust, 1 star at a time.
	The preview's cloud was additive ("lighter"); UI blends normally, so the puff colours are lightened instead.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex, mix = TitleMath.hex, TitleMath.mix
local hash, clamp01 = TitleMath.hash, TitleMath.clamp01
local E = TitleMath.E
local WHITE = Color3.new(1, 1, 1)

local FILL = { Stops = { { 0, hex("#f4fbff") }, { 0.45, hex("#a8d6ff") }, { 1, hex("#5b9dff") } }, Rotation = 90 }
local ADD = 0.6 -- additive cloud -> normal blending: lift the colours toward white (measured vs the still)
local CLOUD = {
	mix(hex("#1f5fe0"), WHITE, ADD),
	mix(hex("#3c8cff"), WHITE, ADD),
	mix(hex("#0e2f8a"), WHITE, ADD),
	mix(hex("#5fa8ff"), WHITE, ADD),
}
local CLOUD_CORE = hex("#a0cdff") -- where the added puffs pile up behind the name
local DUST = hex("#cfe8ff")
local STAR = hex("#7fb8ff")

local Z_CLOUD, Z_DUST, Z_STAR = 2, 3, 15

return {
	Id = "NebulaDrift",
	Font = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy),
	SizeClass = "Showcase",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S = ctx.Name, ctx.S
		local size = S.size
		local k = if S.row then 0.55 else 1
		N:SetFill(FILL)
		N:SetStroke(size * 0.05, hex("#0b2a66"))
		N:SetGlow({ { size * 0.24, hex("#3c8cff"), 0.14 } })
		N:SetShadow(0, size * 0.06, hex("#020a24"), 0.6)
		ctx.State.puff = {
			seed = 1201,
			n = if S.row then 5 else 10,
			rx = N.Width * 0.5 + size * 0.5 * k,
			ry = size * 0.72 * k,
			size = { size * 0.95 * k, size * 1.8 * k },
			colors = CLOUD,
			alpha = 1, -- the Smoke art peaks at 0.42 opacity: full alpha to match the additive brightening
			spin = 0.18,
			grow = 0,
		}
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local k = if row then 0.55 else 1

		-- nebula cloud (behind)
		local puff = State.puff
		puff.grow = E.outCubic(clamp01(t / 0.7))
		P:Image("SoftDot", 0, 0, (W + size * 1.2 * k) * puff.grow, size * 1.5 * k * puff.grow, 0, CLOUD_CORE, 0.55, Z_CLOUD - 0.1)
		Sh.puffCloud(P, t, puff, Z_CLOUD)

		-- star dust drifting up
		TitleMath.eachEvent(t, 1202, if row then 0.3 else 0.07, 1.6, 1, function(kk, u)
			local x = (hash(1204, kk) - 0.5) * (W + size * 2 * k)
			local y = (hash(1205, kk) - 0.5) * size * 1.5 * k - u * size * 0.3
			Sh.dot(P, x, y, size * 0.025, DUST, math.sin(math.pi * u) * 0.9, Z_DUST)
		end)

		-- the name rises 30 % of its height into place
		N:SetTransform(0, (1 - E.outCubic(clamp01(t / 0.5))) * size * 0.3, 1, 0, clamp01(t / 0.4))

		-- five-point stars (in front)
		TitleMath.eachEvent(t, 1203, if row then 0.8 else 0.22, 0.9, 0.9, function(kk, u, age)
			local x = (hash(1206, kk) - 0.5) * (W + size * 1.6 * k)
			local y = (hash(1207, kk) - 0.5) * size * 1.4 * k
			local s = if u < 0.3 then E.outBack(u / 0.3) else 1 - E.inQuad((u - 0.3) / 0.7)
			Sh.star5(P, x, y, size * (0.12 + 0.14 * hash(1208, kk)) * k * s, age * 0.8, STAR, 1, Z_STAR)
		end, 0.2)
	end,
}
