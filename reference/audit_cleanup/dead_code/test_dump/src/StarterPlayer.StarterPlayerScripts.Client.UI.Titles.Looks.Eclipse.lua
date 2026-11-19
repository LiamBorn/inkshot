--!strict
--[[
	Eclipse — "Eclipse" (Mythic, Set 2). Titles build, helper C3, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js Eclipse: a black disc slides across a bright sun (in-out cubic 0.5 s); the corona (Corona art,
	turning 0.15 rad/s, ray length flickering) glows around it, a long lens-flare streak (SoftLine) flashes at 0.45 s
	and then breathes; a diamond-ring sparkle flashes on the rim every 3 s; dark smoke behind. Fire-gradient Arimo Bold
	name with a black outline fades in at 0.35 s. Row: a smaller eclipse (0.55x) and a shorter flare along the row.
	The preview's "lighter" corona/flare are drawn with normal blending in paler tints (no additive UI blending).
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E

local FILL = { Stops = { { 0, hex("#ffd04a") }, { 0.5, hex("#ff6a1a") }, { 1, hex("#d0161c") } }, Rotation = 90 }
local SMOKE = { hex("#140608"), hex("#22090c") }
local CORONA_OUT = hex("#ffb072") -- outer halo + ray tips (preview: #ff9a1a / #ffb42a, added)
local CORONA_IN = hex("#fffbe6") -- hot ring at the rim + ray bases (preview: #fff0a0 / #ffe27a, added)
local FLARE = hex("#fff6d0")
local WHITE = Color3.new(1, 1, 1)
local FLARE_HALO = hex("#ff9a1a")
local DISC = hex("#050405")
local RIM = hex("#ffd27a")
local BLACK = Color3.new(0, 0, 0)

local Z_SMOKE, Z_CORONA, Z_FLARE, Z_DISC, Z_SPARK = 1, 2, 3, 4, 6

-- Corona art: rays + glow drawn for r = 46 of 256 (glow 0.9 r .. 2.7 r, rays 1.7-2.5 r). The outer copy puts the
-- rays where the preview's were (1.5-2.2 r); the inner copy (0.8 r) is the near-white ring just outside the disc.
local CORONA_OUTER = 256 / 46 * 0.92
local CORONA_INNER = 256 / 46 * 0.8

return {
	Id = "Eclipse",
	Font = Font.new("rbxasset://fonts/families/Arimo.json", Enum.FontWeight.Bold),
	SizeClass = "Showcase",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S = ctx.Name, ctx.S
		local size = S.size
		local k = if S.row then 0.55 else 1
		N:SetFill(FILL)
		N:SetStroke(size * 0.09, BLACK)
		ctx.State.puff = {
			seed = 1801,
			n = if S.row then 3 else 7,
			rx = N.Width * 0.45 + size * 0.3 * k,
			ry = size * 0.6 * k,
			size = { size * 0.8 * k, size * 1.4 * k },
			colors = SMOKE,
			alpha = 0.75,
			spin = 0.1,
			grow = 0,
		}
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local k = if row then 0.55 else 1
		local r = size * 0.62 * k

		-- dark smoke behind everything
		local puff = State.puff
		puff.grow = E.outCubic(clamp01(t / 0.5))
		Sh.puffCloud(P, t, puff, Z_SMOKE)

		-- corona: the sun's glow and 18 turning rays (two copies of the art: orange halo, pale hot ring)
		local ca = clamp01(t / 0.25)
		if ca > 0.003 then
			local rot = t * 0.15
			local so = r * CORONA_OUTER * (1 + 0.05 * math.sin(t * 6))
			local si = r * CORONA_INNER * (1 + 0.06 * math.sin(t * 6 + 2.1))
			P:Image("Corona", 0, 0, so, so, rot, CORONA_OUT, 0.9 * ca, Z_CORONA)
			P:Image("Corona", 0, 0, si, si, rot, CORONA_IN, ca, Z_CORONA + 0.1)
		end

		-- lens flare: flashes at 0.45 s, then breathes
		local fl = (0.65 + 0.35 * math.sin(t * 2.2)) * clamp01((t - 0.45) / 0.15)
			+ (if t > 0.45 and t < 0.8 then 1 - (t - 0.45) / 0.35 else 0)
		-- the preview added the streak onto the scene (white at alpha ~0.45): normal blending needs ~1.8x the alpha
		local fa = math.min(1, fl)
		local fc = math.min(1, fl * 1.8)
		if fa > 0.003 then
			local fw = W * (if row then 0.9 else 1.7) + size
			P:Image("SoftDot", 0, 0, fw * 1.6, fw * 0.128, 0, FLARE_HALO, 0.4 * fa, Z_FLARE)
			P:Image("SoftLine", 0, 0, fw * 2, size * 0.12, 0, FLARE, fc, Z_FLARE + 0.1)
			P:Image("SoftLine", 0, 0, fw * 1.6, size * 0.05, 0, WHITE, fc, Z_FLARE + 0.1)
		end

		-- the disc slides in from the right, with a thin gold rim
		local dx = lerp(r * 2.4, 0, E.inOutCubic(clamp01((t - 0.05) / 0.5)))
		P:Circle(dx, 0, r, DISC, 1, Z_DISC)
		P:Ring(dx, 0, r, math.max(1, r * 0.06), RIM, 0.9 * ca, Z_DISC + 0.1)

		-- diamond-ring sparkle on the top rim every 3 s
		TitleMath.eachEvent(t, 1803, 3, 0.5, 0.3, function(kk, u)
			local a = -0.6 + hash(1804, kk) * 1.2 - math.pi / 2
			Sh.star4(P, math.cos(a) * r, math.sin(a) * r, r * 0.7 * math.sin(math.pi * u), 0, RIM, 1, Z_SPARK)
		end, 0.8)

		N:SetTransform(0, 0, 1, 0, clamp01((t - 0.35) / 0.3))
	end,
}
