--!strict
--[[
	HighRoller — "High Roller" (Legendary, Set 2 showcase). Titles build, helper C2, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js HighRoller: Oswald Bold name at 1.06x, gold-to-red fill with a pale-gold outline, a dark-red rim
	and a red bloom; red casino smoke behind; playing cards (diamonds / hearts, CardBack when flipped) fly out of the
	name's ends, arc down, spin and flip (25 % pass in front); red sparks. Equip: a deck of 12 cards bursts open while
	the name slams in (1.5x to 1, back-out 2); idle: a "jackpot" spring pulse (+7 %, 3 Hz) every 2.2 s.
	Row: red glow + 1 card flicking through the row, no deck.
	The preview's smoke was additive ("lighter"); UI blends normally, so the puff colours are lightened instead.
	Bloom: Roblox caps a text UIStroke at ~0.14 x TextSize, so the 0.3 em red bloom (glow 2) stops at ~0.22 em; the
	rest is drawn as one rounded rect per letter behind the name (ink box + 0.3 em, like engine.js's per-letter
	strokes, which overlap the same way), from Oswald metrics measured at Size 78.4.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E
local TAU = TitleMath.TAU

local FILL = { Stops = { { 0, hex("#ffe680") }, { 0.4, hex("#ff9a1a") }, { 1, hex("#e8261a") } }, Rotation = 90 }
-- Additive smoke -> normal blending: each tint is what the colour adds onto the stills' grey-blue backdrop.
local BACKDROP = Color3.fromRGB(160, 170, 186)
local function lift(c: Color3, k: number): Color3
	local l = Color3.new(math.min(1, BACKDROP.R + c.R * k), math.min(1, BACKDROP.G + c.G * k), math.min(1, BACKDROP.B + c.B * k))
	return l:Lerp(c, 0.3) -- keep some of the red's saturation
end
local CLOUD = { lift(hex("#c0120a"), 0.5), lift(hex("#ff2a12"), 0.5), lift(hex("#7a0806"), 0.5), lift(hex("#ff5a1a"), 0.5) }
local CLOUD_CORE = lift(hex("#ff2a12"), 0.55) -- where the added puffs pile up behind the name
local BLOOM = hex("#ff2a12")
local SPARK_GLOW = hex("#ff4a2a")
local SPARK = hex("#fff0e0")

local Z_CLOUD, Z_CARDS_BACK, Z_DECK, Z_BLOOM, Z_CARDS_FRONT, Z_SPARK = 2, 3, 3.5, 9, 12, 14

-- Oswald Bold at TextScale 1.06, in title px per size (y = 0 is the canvas middle): cap top, x-height top, baseline,
-- descender bottom; the ink is ~90 % of a letter's advance.
local CAP_TOP, X_TOP, BASE, DESC = -0.46, -0.29, 0.32, 0.5
local TALL = { b = true, d = true, f = true, h = true, i = true, k = true, l = true, t = true }
local DESCENDS = { g = true, j = true, p = true, q = true, y = true }

-- One rounded box per visible letter: { cx, cy, w, h } in title px at name scale 1.
local function bloomBoxes(N, size: number): { { number } }
	local boxes = {}
	local pad = size * 0.3
	for i, ch in N.Chars do
		if string.find(ch, "^%s$") or ch == "." or ch == "," or ch == "_" or ch == "-" then
			continue
		end
		local tall = TALL[ch] or string.find(ch, "^[%u%d]$") ~= nil or #ch > 1
		local top = if tall then CAP_TOP else X_TOP
		local bottom = if DESCENDS[ch] then DESC else BASE
		local w = N:LetterW(i) * 0.9 + pad * 2
		local h = (bottom - top) * size + pad * 2
		table.insert(boxes, { N:LetterX(i), (top + bottom) / 2 * size, w, h })
	end
	return boxes
end

-- Cards out of the name's ends: front = the 25 % that pass in front of the name.
local function cards(ctx, t: number, W: number, k: number, front: boolean, z: number)
	local P, Sh, size, row = ctx.P, ctx.Sh, ctx.S.size, ctx.S.row
	TitleMath.eachEvent(t, 1302, if row then 0.9 else 0.2, 1.5, 0.8, function(kk, u, age)
		if (hash(1303, kk) < 0.25) ~= front then
			return
		end
		local side = if hash(1304, kk) < 0.5 then -1 else 1
		local x0 = side * (W * 0.35 + hash(1305, kk) * size * 0.4)
		local y0 = (hash(1315, kk) - 0.5) * size * 0.5
		local vx = side * (0.4 + hash(1306, kk)) * size * 1.8 * k
		local vy = -(0.4 + hash(1307, kk)) * size * 1.5 * k
		local x = x0 + vx * age
		local y = y0 + vy * age + size * 1.4 * age * age * k
		local rot = (hash(1308, kk) - 0.5) * 1.4 + age * (hash(1309, kk) - 0.5) * 5
		local flip = math.cos(age * (3 + hash(1310, kk) * 5))
		local a = if u < 0.12 then u / 0.12 else 1 - E.inQuad((u - 0.12) / 0.88)
		Sh.card(P, x, y, size * (0.3 + 0.12 * hash(1311, kk)) * k, rot, flip, kk % 2, a, z)
	end, 0.4)
end

return {
	Id = "HighRoller",
	Font = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
	SizeClass = "Showcase",
	TextScale = 1.06,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, S = ctx.Name, ctx.S
		local size = S.size
		local k = if S.row then 0.55 else 1
		N:SetFill(FILL)
		N:SetStroke(size * 0.065, hex("#ffe38a"))
		N:SetGlow({ { size * 0.16, hex("#5a0000"), 0.85 }, { size * 0.3, hex("#ff2a12"), 0.16 } })
		N:SetShadow(0, size * 0.07, hex("#2a0000"), 0.6)
		ctx.State.bloom = bloomBoxes(N, size)
		ctx.State.puff = {
			seed = 1301,
			n = if S.row then 5 else 9,
			rx = N.Width * 0.5 + size * 0.55 * k,
			ry = size * 0.75 * k,
			size = { size * 0.9 * k, size * 1.7 * k },
			colors = CLOUD,
			alpha = 1, -- the Smoke art peaks at 0.42 opacity: full alpha to match the additive brightening
			spin = 0.2,
			grow = 0,
		}
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local k = if row then 0.55 else 1

		local puff = State.puff
		puff.grow = E.outCubic(clamp01(t / 0.5))
		P:Image("SoftDot", 0, 0, (W + size * 1.4 * k) * puff.grow, size * 1.6 * k * puff.grow, 0, CLOUD_CORE, 0.6, Z_CLOUD - 0.1)
		Sh.puffCloud(P, t, puff, Z_CLOUD)

		cards(ctx, t, W, k, false, Z_CARDS_BACK)

		-- the deck bursts open on equip
		if t < 1.1 and not row then
			local u = clamp01((t - 0.05) / 1.0)
			local d = (W * 0.45 + size * 0.9) * E.outCubic(u)
			for i = 0, 11 do
				local a = (i / 12) * TAU + 0.2
				Sh.card(P, math.cos(a) * d, math.sin(a) * d * 0.55, size * 0.36, a + u * 3, math.cos(u * 9 + i), i % 2, 1 - E.inQuad(u), Z_DECK)
			end
		end

		-- slam in, then a jackpot pulse every 2.2 s
		local slam = if t < 0.4 then lerp(1.5, 1, E.outBack(t / 0.4, 2)) else 1
		local jack = if t > 1 then 1 + 0.07 * TitleMath.springKick((t - 1) % 2.2, 3, 6) else 1
		local sc, na = slam * jack, TitleMath.fadeIn(t, 0.08)
		N:SetTransform(0, 0, sc, 0, na)

		-- the outer part of the 0.3 em red bloom (see the header)
		P:Push(0, 0, sc, sc, 0, na)
		local corner = size * 0.3
		for _, b in State.bloom do
			P:Rect(b[1], b[2], b[3], b[4], 0, BLOOM, 0.16, Z_BLOOM, corner)
		end
		P:Pop()

		cards(ctx, t, W, k, true, Z_CARDS_FRONT)

		-- red sparks
		TitleMath.eachEvent(t, 1312, if row then 0.5 else 0.12, 0.7, 1, function(kk, u)
			local x = (hash(1313, kk) - 0.5) * (W + size * 1.6 * k)
			local y = (hash(1314, kk) - 0.5) * size * 1.4 * k
			Sh.softDot(P, x, y, size * 0.08, SPARK_GLOW, (1 - u) * 0.8, Z_SPARK)
			Sh.dot(P, x, y, size * 0.025, SPARK, 1 - u, Z_SPARK + 0.1)
		end)
	end,
}
