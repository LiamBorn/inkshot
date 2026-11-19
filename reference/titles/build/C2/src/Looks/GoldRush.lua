--!strict
--[[
	GoldRush — "Gold Rush" (Legendary, Set 2 showcase). Titles build, helper C2, 2026-10-12; CONTRACT §3 look module.
	Port of tags2.js GoldRush: a glowing molten-gold band behind a bevelled gold Titillium Web name (dark-brown outline,
	under-shadow); 16 gold / white bars streak left through the band at different speeds, clipped to it; sparks fly off
	both ends. Equip: the band wipes open from the centre (out-cubic 0.4 s), then the name fades in (0.15-0.4 s); a
	shine crosses the letters every 2.6 s (from 0.6 s). Row: a thin band with 8 streaks (fits the row as-is).
	The band's horizontal fade is a UIGradient, which the Painter can't draw, so this look owns one Frame (+ UICorner +
	UIGradient) under the render root, made once in Build and hidden at Lite LOD; Root:Destroy() cleans it up. The
	preview drew the band additively ("lighter"): its colours are lifted toward cream instead.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)

local hex = TitleMath.hex
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E

local UNIT = 100 -- TitlePainter.UNIT: the render root is UNIT px, positions are Scale of it

local FILL = {
	Stops = { { 0, hex("#fff7c8") }, { 0.4, hex("#ffd23a") }, { 0.75, hex("#f0a21a") }, { 1, hex("#c27410") } },
	Rotation = 90,
}
-- engine.js band: rgba(255,170,30,0) | (255,190,50,.55) | (255,226,122,.7) | (255,190,50,.55) | (255,170,30,0), added
-- onto the scene; normal blending needs lighter colours and a little more opacity to read the same.
local BAND_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, hex("#ffd27a")),
	ColorSequenceKeypoint.new(0.1, hex("#fff0c8")),
	ColorSequenceKeypoint.new(0.22, hex("#fffbea")),
	ColorSequenceKeypoint.new(0.5, hex("#ffffff")),
	ColorSequenceKeypoint.new(0.78, hex("#fffbea")),
	ColorSequenceKeypoint.new(0.9, hex("#fff0c8")),
	ColorSequenceKeypoint.new(1, hex("#ffd27a")),
})
-- (added gold saturates to cream-white over the scene: near-opaque from ~10 % in, fading only at the very ends)
local BAND_ALPHA = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.04, 0.6),
	NumberSequenceKeypoint.new(0.1, 0.28),
	NumberSequenceKeypoint.new(0.2, 0.06),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.8, 0.06),
	NumberSequenceKeypoint.new(0.9, 0.28),
	NumberSequenceKeypoint.new(0.96, 0.6),
	NumberSequenceKeypoint.new(1, 1),
})
local GLOW = hex("#ff9a1a")
local STREAK_WHITE = hex("#ffffff")
local STREAK_GOLD = hex("#fff6cc") -- #fff1a8 added onto the band saturates toward white
local SPARK = hex("#ffe27a")

local Z_GLOW, Z_BAND, Z_STREAK, Z_SPARK = 2, 3, 4, 5

local function makeBand(root: GuiObject): Frame
	local band = Instance.new("Frame")
	band.Name = "FxBand"
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.5)
	band.BorderSizePixel = 0
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.Active = false
	band.Visible = false
	band.ZIndex = math.floor(Z_BAND * 10 + 0.5)
	local corner = Instance.new("UICorner")
	corner.Parent = band
	local gradient = Instance.new("UIGradient")
	gradient.Color = BAND_COLOR
	gradient.Transparency = BAND_ALPHA
	gradient.Parent = band
	band.Parent = root
	return band
end

return {
	Id = "GoldRush",
	Font = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold),
	SizeClass = "Showcase",
	TextScale = 1,
	Tracking = 0,
	PerLetter = false,

	Build = function(ctx)
		local N, size, State = ctx.Name, ctx.S.size, ctx.State
		N:SetFill(FILL)
		N:SetStroke(size * 0.06, hex("#4a2a00"))
		N:SetShadow(0, size * 0.07, hex("#1a0e00"), 0.6)
		State.band = makeBand(ctx.P.Root)
		State.bandCorner = State.band:FindFirstChildOfClass("UICorner")
		State.bw, State.bh, State.vis = -1, -1, false
		-- the streaks' hashed constants (engine.js re-hashed them every frame): len, speed, phase, y, height, colour
		local streaks = {}
		for i = 0, (if ctx.S.row then 8 else 16) - 1 do
			streaks[i + 1] = {
				size * (0.3 + 1.3 * hash(1501, i)),
				size * (1.4 + 2.8 * hash(1502, i)),
				hash(1503, i),
				hash(1504, i) - 0.5,
				size * (0.05 + 0.12 * hash(1505, i)),
				if hash(1506, i) < 0.3 then STREAK_WHITE else STREAK_GOLD,
			}
		end
		State.streaks = streaks
	end,

	Draw = function(ctx, t: number)
		local P, N, S, State = ctx.P, ctx.Name, ctx.S, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local grow = E.outCubic(clamp01(t / 0.4))
		local bw = (W + size * (if row then 1.2 else 2.6)) * grow
		local bh = size * (if row then 0.75 else 0.95)

		-- the band (own Frame: a UIGradient fade the Painter can't draw); Lite = name only
		local band: Frame = State.band
		local show = bw > 1 and not ctx.Lite
		if show ~= State.vis then
			State.vis = show
			band.Visible = show
		end
		if show then
			if State.bw ~= bw or State.bh ~= bh then
				State.bw, State.bh = bw, bh
				band.Size = UDim2.fromScale(bw / UNIT, bh / UNIT)
				State.bandCorner.CornerRadius = UDim.new(0, math.floor(bh * 0.3 + 0.5))
			end
			-- warm glow under it (engine.js: a softDot squashed to the band's aspect)
			P:Image("SoftDot", 0, 0, bw * 1.24, bh * 1.24, 0, GLOW, 0.45 * (0.92 + 0.08 * math.sin(t * 13)), Z_GLOW)
			-- streaks, clipped to the band (rounded ends included)
			local hx, hy, cr = bw / 2, bh / 2, bh * 0.3
			for _, st in State.streaks do
				local len, sp = st[1], st[2]
				local Lw = bw + len
				local x0 = (st[3] * Lw - t * sp) % Lw - Lw / 2
				local y = st[4] * bh * 0.85
				local h = st[5]
				local y0, y1 = math.max(y - h / 2, -hy), math.min(y + h / 2, hy)
				if y1 - y0 > 0.05 then
					-- the band's half-width at this streak's outer edge (rounded corners)
					local ey = math.max(math.abs(y0), math.abs(y1)) - (hy - cr)
					local lim = if ey > 0 then hx - cr + math.sqrt(math.max(0, cr * cr - ey * ey)) else hx
					local a, b = math.max(x0, -lim), math.min(x0 + len, lim)
					if b - a > 0.1 then
						P:Rect((a + b) / 2, (y0 + y1) / 2, b - a, y1 - y0, 0, st[6], 0.8, Z_STREAK)
					end
				end
			end
		end

		-- sparks fly off both ends
		TitleMath.eachEvent(t, 1507, if row then 0.25 else 0.08, 0.6, 1, function(kk, u, age)
			local side = if hash(1508, kk) < 0.5 then -1 else 1
			local x = side * (bw / 2 - size * 0.2) + side * age * size * (1.5 + hash(1509, kk) * 2)
			local y = (hash(1510, kk) - 0.5) * bh - age * size * 0.6
			local s = size * 0.06
			P:Rect(x + s / 2, y + s / 2, s, s, 0, SPARK, 1 - u, Z_SPARK)
		end, 0.3)

		-- shine every 2.6 s from 0.6 s
		local shine = -1
		local sp = (t - 0.6) % 2.6
		if t > 0.6 and sp < 0.6 then
			shine = lerp(-0.2, 1.2, E.inOutSine(sp / 0.6))
		end
		N:SetShine(shine, 0.85, 0.14, 15)
		N:SetTransform(0, 0, 1, 0, clamp01((t - 0.15) / 0.25))
	end,
}
