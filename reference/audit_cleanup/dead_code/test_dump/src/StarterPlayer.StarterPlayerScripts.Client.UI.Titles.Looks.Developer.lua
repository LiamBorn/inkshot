--!strict
--[[
	Developer — "Developer" (Developer, dev-only, Standard). Titles build, helper C2, 2026-10-12; CONTRACT §3 look.
	Port of tags.js Developer: a "</> DEV" pill badge before a white Builder Sans ExtraBold name whose outline and
	bloom cycle through the eight team inks (1.6 s per ink); ink splats burst behind the letters (one every 1.7 s +-60 %)
	and fling 3 droplets each. Equip: the badge slams in from the left (back-out 1.6, 0.35 s), a big splat bursts
	behind the name at 0.3 s and the letters pop out of it one by one (back-out 2.2). The badge's outline is a
	three-ink gradient that cycles too, and a shine crosses the badge every 3 s. Row: the same badge + cycling outline,
	smaller splats every 3.2 s, no droplets.
	The badge (dark pill, gradient outline, clipped shine, two labels) needs UIGradients the Painter can't draw, so this
	look owns a small badge (2 Frames + 2 TextLabels) under the render root, made once in Build and updated in Draw; it
	stays visible at Lite LOD (it is part of the name plate; splats/drops are Painter calls and drop out at Lite).
	Root:Destroy() cleans it up.
]]

local Titles = script.Parent.Parent
local TitleMath = require(Titles.TitleMath)
local TitleText = require(Titles.TitleText)

local hex, mix = TitleMath.hex, TitleMath.mix
local hash, lerp, clamp01 = TitleMath.hash, TitleMath.lerp, TitleMath.clamp01
local E = TitleMath.E
local INKS = TitleMath.INKS
local WHITE = Color3.new(1, 1, 1)

local UNIT = 100 -- TitlePainter.UNIT: the render root is UNIT px, positions are Scale of it

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local MONO = Font.new("rbxasset://fonts/families/BuilderMono.json", Enum.FontWeight.Bold)
local FILL = { Stops = { { 0, hex("#ffffff") }, { 1, hex("#e4e8ff") } }, Rotation = 90 }
local BADGE_DARK = Color3.fromRGB(20, 18, 31)
local BADGE_SHINE = mix(BADGE_DARK, WHITE, 0.55)

local Z_SPLAT, Z_DROP, Z_BADGE = 4, 4.5, 12

-- The ink outline colour at time tt: the eight team inks, 1.6 s each, smoothstepped.
local function cyc(tt: number): Color3
	local f = tt / 1.6
	local i = math.floor(f)
	return mix(INKS[i % #INKS + 1], INKS[(i + 1) % #INKS + 1], E.smooth(f - i))
end

-- Badge geometry at this size (engine.js pill(S)).
local function pill(size: number): (number, number, number)
	return size * 2.25, size * 0.95, size * 0.3
end

local function badgeLabel(parent: GuiObject, text: string, font: Font, em: number, dx: number, dy: number, pw: number, ph: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "BadgeText"
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.AutoLocalize = false
	l.RichText = false
	l.TextWrapped = false
	l.Active = false
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.FontFace = font
	l.Text = text
	l.TextSize = math.clamp(math.floor(em * TitleText.EmFactor(font) + 0.5), 1, 100)
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	-- canvas textBaseline "middle" sits higher than Roblox's centred line box (TitleText.BaselineShift)
	local y = dy - TitleText.BaselineShift(font) * em
	l.Position = UDim2.fromScale(0.5 + dx / pw, 0.5 + y / ph)
	l.Size = UDim2.fromScale(em * 3 / pw, em * 1.6 / ph)
	l.Parent = parent
	return l
end

local function makeBadge(ctx)
	local size, State = ctx.S.size, ctx.State
	local root: GuiObject = ctx.P.Root
	local bw, bh = pill(size)
	local lw = math.max(1.5, size * 0.07)
	local pw, ph = bw - lw, bh - lw -- UIStroke (Border) draws outside: the canvas stroke straddled the path

	local shadow = Instance.new("Frame")
	shadow.Name = "FxBadgeShadow"
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.BorderSizePixel = 0
	shadow.BackgroundColor3 = Color3.new(0, 0, 0)
	shadow.Active = false
	shadow.Size = UDim2.fromScale(bw / UNIT, bh / UNIT)
	shadow.ZIndex = math.floor((Z_BADGE - 0.1) * 10 + 0.5)
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0.5, 0)
	sc.Parent = shadow

	local badge = Instance.new("Frame")
	badge.Name = "FxBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.BorderSizePixel = 0
	badge.BackgroundColor3 = WHITE -- the colour lives in the UIGradient (dark fill + the shine band)
	badge.Active = false
	badge.Size = UDim2.fromScale(pw / UNIT, ph / UNIT)
	badge.ZIndex = math.floor(Z_BADGE * 10 + 0.5)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = badge
	local fill = Instance.new("UIGradient")
	local hw = math.min(0.45, 0.6 * bh / pw) -- engine.js shine band: x +- 0.6 bh
	fill.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, BADGE_DARK),
		ColorSequenceKeypoint.new(0.5 - hw, BADGE_DARK),
		ColorSequenceKeypoint.new(0.5, BADGE_SHINE),
		ColorSequenceKeypoint.new(0.5 + hw, BADGE_DARK),
		ColorSequenceKeypoint.new(1, BADGE_DARK),
	})
	fill.Offset = Vector2.new(2, 0)
	fill.Parent = badge
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = WHITE
	stroke.Thickness = lw
	stroke.Parent = badge
	local strokeGrad = Instance.new("UIGradient")
	strokeGrad.Parent = stroke

	State.badgeCode = badgeLabel(badge, "</>", MONO, size * 0.42, -bw * 0.22, size * 0.02, pw, ph)
	State.badgeDev = badgeLabel(badge, "DEV", FONT, size * 0.5, bw * 0.17, size * 0.03, pw, ph)
	State.badgeDev.TextColor3 = WHITE

	shadow.Parent = root
	badge.Parent = root
	State.badge, State.badgeShadow, State.badgeFill, State.badgeStroke, State.badgeStrokeGrad =
		badge, shadow, fill, stroke, strokeGrad
	State.pw = pw
	State.bx, State.br, State.ba, State.shine = nil, nil, nil, nil
end

-- Moves / fades the badge (writes only on change).
local function updateBadge(ctx, t: number, pillX: number, ink: Color3)
	local size, State = ctx.S.size, ctx.State
	local bw = pill(size)
	local pu = clamp01(t / 0.35)
	local bx = pillX + lerp(-size * 2.2, 0, E.outBack(pu, 1.6))
	local rot = math.deg(lerp(-0.35, 0, E.outBack(pu)))
	local ba = clamp01(pu * 3)
	local badge: Frame, shadow: Frame = State.badge, State.badgeShadow
	if State.bx ~= bx or State.br ~= rot then
		State.bx, State.br = bx, rot
		badge.Position = UDim2.fromScale(0.5 + bx / UNIT, 0.5)
		badge.Rotation = rot
		-- canvas shadows ignore the transform: straight down
		shadow.Position = UDim2.fromScale(0.5 + bx / UNIT, 0.5 + size * 0.07 / UNIT)
		shadow.Rotation = rot
	end
	if State.ba ~= ba then
		State.ba = ba
		local vis = ba > 0.003
		badge.Visible = vis
		shadow.Visible = vis
		badge.BackgroundTransparency = 1 - 0.95 * ba
		shadow.BackgroundTransparency = 1 - 0.45 * 0.95 * ba
		State.badgeStroke.Transparency = 1 - ba
		State.badgeCode.TextTransparency = 1 - ba
		State.badgeDev.TextTransparency = 1 - ba
	end
	-- the outline: three inks along the badge, cycling
	State.badgeStrokeGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, ink),
		ColorSequenceKeypoint.new(0.5, cyc(t + 0.8)),
		ColorSequenceKeypoint.new(1, cyc(t + 1.6)),
	})
	State.badgeCode.TextColor3 = ink
	-- shine every 3 s from 0.6 s (a band in the fill gradient: clipped to the pill by construction)
	local sx = 2
	local sp = (t - 0.6) % 3
	if t > 0.6 and sp < 0.6 then
		sx = lerp(-bw * 0.8, bw * 0.8, sp / 0.6) / State.pw
	end
	if State.shine ~= sx then
		State.shine = sx
		State.badgeFill.Offset = Vector2.new(sx, 0)
	end
end

return {
	Id = "Developer",
	Font = FONT,
	SizeClass = "Standard",
	TextScale = 1,
	Tracking = 0,
	PerLetter = true,
	-- (coordinator 2026-10-12) the badge + gap sit left of the name; rows add them to Width so the badge isn't clipped
	ExtraWidth = function(size: number): number
		local bw, _, gap = pill(size)
		return bw + gap
	end,

	Build = function(ctx)
		local N, S, State = ctx.Name, ctx.S, ctx.State
		local size = S.size
		N:SetFill(FILL)
		N:SetShadow(0, size * 0.08, hex("#08070f"), 0.55)
		State.glow = { { size * 0.22, INKS[1], 0.16 } }
		State.letter = {}
		-- letters pop out of the splat one by one (engine.js letters(i), i 0-based)
		N:SetLetters(function(i: number)
			local u = clamp01((S.t - (0.32 + (i - 1) * 0.03)) / 0.3)
			if u >= 1 then
				return nil
			end
			local st = State.letter[i]
			if st == nil then
				st = {}
				State.letter[i] = st
			end
			st.s = E.outBack(u, 2.2)
			st.a = clamp01(u * 3)
			return st
		end)
		makeBadge(ctx)
	end,

	Draw = function(ctx, t: number)
		local P, N, S, Sh, State = ctx.P, ctx.Name, ctx.S, ctx.Sh, ctx.State
		local size, row = S.size, S.row
		local W = N.Width
		local bw, _, gap = pill(size)
		local total = bw + gap + W
		local nameX = -total / 2 + bw + gap + W / 2
		local pillX = -total / 2 + bw / 2
		local ink = cyc(t)

		-- splats behind the name: the big one at 0.3 s, then one behind a letter every 1.7 s
		local firstSplat = 0.3
		if t > firstSplat and t < firstSplat + 0.9 then
			local u = (t - firstSplat) / 0.9
			Sh.splat(P, nameX, 0, W * 0.42 * E.outBack(clamp01(u * 4)), 141, cyc(firstSplat), (1 - E.inQuad(u)) * 0.9, Z_SPLAT)
		end
		local count = math.max(1, N.Count)
		TitleMath.eachEvent(t, 142, if row then 3.2 else 1.7, 1.1, 0.6, function(k, u, age)
			local li = math.floor(hash(143, k) * count) + 1
			local cx = nameX + N:LetterX(li)
			local col = cyc(t - age)
			local r = size * (if row then 0.25 else 0.38)
			local g = E.outBack(clamp01(age / 0.18), 2.5)
			Sh.splat(P, cx, size * 0.05, r * g, 144 + k, col, if u < 0.7 then 0.85 else 0.85 * (1 - (u - 0.7) / 0.3), Z_SPLAT)
			if not row then
				for j = 0, 2 do
					local a = -math.pi / 2 + (hash(145, k, j) - 0.5) * 2.6
					local v = size * (2.4 + 1.6 * hash(146, k, j))
					local x = cx + math.cos(a) * v * age
					local y = size * 0.05 + math.sin(a) * v * age + size * 8 * age * age
					Sh.drop(P, x, y, size * 0.06, 1.1, col, 1 - u, Z_DROP)
				end
			end
		end, 1.2)

		-- the name: ink-cycling outline + bloom
		N:SetStroke(size * 0.1, ink)
		local glow = State.glow
		glow[1][2] = ink
		N:SetGlow(glow)
		N:SetTransform(nameX, 0, 1, 0, 1)

		updateBadge(ctx, t, pillX, ink)
	end,
}
