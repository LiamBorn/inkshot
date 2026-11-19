-- GamemodesScreen_Selector builder (gs-import, 2026-11-13). Edit mode, pasted into execute_luau.
-- Builds StarterGui.UI.Drafts.GamemodesScreen_Selector = CONTRACT §4 (reference/gamemode_selector/build/CONTRACT.md)
-- from Figma GamemodeSelector 1761:1111 (Splatoon UI › InkShot), Figma's own geometry (cards top 454, squares 100 px).
-- Board coordinates = the Figma frame's (1920 × 1080). Positions are Scale of the parent (exact), sizes Offset design px.
-- Texts: FredokaOne / Montserrat Black sized so each string is as wide as Figma's text box (measured at build time).
local A = __ASSETS__
local NAME = "GamemodesScreen_Selector"
local TS = game:GetService("TextService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
local Drafts = UI and UI:FindFirstChild("Drafts")
assert(Drafts, "StarterGui.UI.Drafts is missing")
if Drafts:FindFirstChild(NAME) then
	return NAME .. " already exists: rename it " .. NAME .. "_old first"
end
local live = UI:FindFirstChild("GamemodesScreen")

local function C(h: string): Color3
	return Color3.fromHex(h)
end
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local FRED = Font.fromEnum(Enum.Font.FredokaOne)
local MONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Normal)

-- ---------------------------------------------------------------- helpers
local zs = {}
local function new(class: string, name: string, parent: Instance, props: { [string]: any }?): any
	local i = Instance.new(class)
	i.Name = name
	if i:IsA("GuiObject") then
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.BorderSizePixel = 0
		local n = (zs[parent] or 0) + 1
		zs[parent] = n
		i.ZIndex = n
		if i:IsA("Frame") or i:IsA("CanvasGroup") or i:IsA("ImageLabel") or i:IsA("ImageButton") or i:IsA("TextLabel") then
			i.BackgroundTransparency = 1
		end
	end
	for k, v in props or {} do
		i[k] = v
	end
	i.Parent = parent
	return i
end
-- centre (cx, cy) inside a parent of pw × ph design px -> Scale position
local function at(cx: number, cy: number, pw: number, ph: number): UDim2
	return UDim2.fromScale(cx / pw, cy / ph)
end
local function O(w: number, h: number): UDim2
	return UDim2.fromOffset(math.round(w), math.round(h))
end
local FULL = UDim2.fromScale(1, 1)
local MID = UDim2.fromScale(0.5, 0.5)
local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end
local function stroke(p: Instance, color: Color3, th: number, tr: number, border: boolean?, pos: string?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = th
	s.Transparency = tr
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = if border then Enum.ApplyStrokeMode.Border else Enum.ApplyStrokeMode.Contextual
	if border then
		s.BorderStrokePosition = Enum.BorderStrokePosition[pos or "Outer"]
	end
	-- no "BaseThickness" here: inside the Board its UIScale "Fit" already scales strokes, and UiScreens' UiScale.Attach
	-- would scale a BaseThickness stroke a second time (f²). Only parts outside the Board get it (CloseX, below).
	s.Parent = p
	return s
end
local function cseq(keys: { any }): ColorSequence
	local t = {}
	for _, k in keys do
		table.insert(t, ColorSequenceKeypoint.new(k[1], C(k[2])))
	end
	return ColorSequence.new(t)
end
local function nseq(keys: { any }): NumberSequence
	local t = {}
	for _, k in keys do
		table.insert(t, NumberSequenceKeypoint.new(k[1], k[2]))
	end
	return NumberSequence.new(t)
end
local function gradient(p: Instance, color: ColorSequence?, trans: NumberSequence?, rot: number): UIGradient
	local g = Instance.new("UIGradient")
	if color then g.Color = color end
	if trans then g.Transparency = trans end
	g.Rotation = rot
	g.Parent = p
	return g
end
local function uiscale(p: Instance, name: string, v: number)
	local u = Instance.new("UIScale")
	u.Name = name
	u.Scale = v
	u.Parent = p
end
local function shade(p: Instance, ox: number, oy: number, blur: number, color: Color3, tr: number, inset: boolean?)
	local s = Instance.new("UIShadow")
	s.Offset = UDim2.fromOffset(ox, oy)
	s.BlurRadius = UDim.new(0, blur)
	s.Color = color
	s.Transparency = tr
	s.Inset = inset == true
	-- "BaseOffset" / "BaseBlur" only outside the Board (see stroke): a UIScale scales UIShadow offset and blur too
	-- (tested 2026-11-13, checks/uishadow_under_uiscale_test.jpg)
	s.Parent = p
	return s
end
local function img(name: string, parent: Instance, image: string, pos: UDim2, size: UDim2, props: { [string]: any }?): ImageLabel
	local i = new("ImageLabel", name, parent, { Position = pos, Size = size, Image = image })
	for k, v in props or {} do
		i[k] = v
	end
	return i
end

-- TextSize that makes `text` as wide as `target` design px (Figma's text box width)
local function widthAt(font: Font, size: number, text: string): number
	local p = Instance.new("GetTextBoundsParams")
	p.Font = font
	p.Size = size
	p.Text = text
	p.Width = 100000
	return TS:GetTextBoundsAsync(p).X
end
local function sizeFor(font: Font, pairs: { any }): number -- { {text, targetWidth}, ... } share one size
	local s = 20
	for _ = 1, 3 do
		local got, want = 0, 0
		for _, q in pairs do
			got += widthAt(font, s, q[1])
			want += q[2]
		end
		s = s * want / got
	end
	return math.round(s) -- TextSize keeps whole numbers (36.8 was stored as 36)
end

-- a { Shadow, Text } pair in a Frame (the shape the game's screens read)
local function textPair(name: string, parent: Instance, pos: UDim2, w: number, h: number, text: string, font: Font, size: number,
	color: Color3, st: number?, stColor: Color3?, stTr: number?, dy: number, shTr: number): Frame
	local f = new("Frame", name, parent, { Position = pos, Size = O(w, h) })
	local function label(n: string, c: Color3, tr: number, off: number, sc: Color3?, str: number?): TextLabel
		local l = new("TextLabel", n, f, {
			Position = UDim2.fromScale(0.5, 0.5 + off / h), Size = FULL, FontFace = font, TextSize = size, Text = text,
			TextColor3 = c, TextTransparency = tr, TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center, TextScaled = false, TextWrapped = false,
		})
		if st then stroke(l, sc :: Color3, st, str :: number) end
		return l
	end
	label("Shadow", BLACK, shTr, dy, BLACK, shTr)
	label("Text", color, 0, 0, stColor, stTr)
	return f
end

-- ---------------------------------------------------------------- text sizes (Figma widths)
local SZ = {
	TitleCTF = sizeFor(FRED, { { "Capture the Flag", 307 } }),
	Title = sizeFor(FRED, { { "Team Deathmatch", 271 }, { "Free For All", 175 } }),
	Subtitle = sizeFor(FRED, { { "Steal the enemy flag to score!", 217 }, { "The team with the most points wins!", 260 }, { "The player with the most points wins!", 270 } }),
	Header = sizeFor(MONT, { { "CLASSIC GAMEMODES", 253 } }),
	Chip = sizeFor(MONT, { { "ARCADE", 60 } }),
}

-- ---------------------------------------------------------------- the ScreenGui
local gui = Instance.new("ScreenGui")
gui.Name = NAME
gui.Enabled = false
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
if live and live:IsA("ScreenGui") then -- = today's GamemodesScreen (CONTRACT §4)
	gui.DisplayOrder = live.DisplayOrder
	gui.SafeAreaCompatibility = live.SafeAreaCompatibility
	gui.ScreenInsets = live.ScreenInsets
	gui.IgnoreGuiInset = live.IgnoreGuiInset
	gui.ResetOnSpawn = live.ResetOnSpawn
	gui.ZIndexBehavior = live.ZIndexBehavior
end
gui.ClipToDeviceSafeArea = false -- the 2 × 2 Backdrop must cover the insets (D2)
for k, v in {
	Version = "GamemodeSelector", Design = "GamemodeSelector", Figma = "1761:1111 GamemodeSelector",
	DesignWidth = 1920, DesignHeight = 1080, Matchmaking = true, ShowsSearch = true, UiScaleSelf = true,
	Backdrop = "Purple", HoverStyle = "Outline", OpenShine = true, ClickSplat = true, FlyIn = true, SearchChip = true,
	CloseX = "Touch", Copy = "Fixed", Built = "__BUILT__",
} do
	gui:SetAttribute(k, v)
end

-- ---------------------------------------------------------------- Backdrop (D1 Purple, E1, E2)
local bd = new("Frame", "Backdrop", gui, {
	Size = UDim2.fromScale(2, 2), Position = MID, Active = false, Selectable = false,
	BackgroundColor3 = C("#251A4B"), BackgroundTransparency = 0,
})
-- the frame is 2 × 2 of the gui (it covers the insets): the design's gradient spans the middle half (0.25 .. 0.75)
gradient(bd, cseq({ { 0, "#382970" }, { 0.25, "#382970" }, { 0.51, "#251A4B" }, { 0.75, "#140F2D" }, { 1, "#140F2D" } }), nil, 90)
local fill = new("Frame", "Fill", bd, { Size = UDim2.fromScale(0.5, 0.5), Position = MID })
img("Glow", fill, A.Glow, UDim2.fromScale(0.5, 0.54), UDim2.fromScale(1, 1.1), { ImageColor3 = C("#43253C") })
local sbl = img("SplatBL", fill, A.InkSplat1, UDim2.new(0, 115, 1, -95), O(470, 470), { ImageColor3 = C("#372F52"), Rotation = -18 })
uiscale(sbl, "Scale", 1)
local sbr = img("SplatBR", fill, A.InkSplat4, UDim2.new(1, -230, 1, -140), O(660, 660), { ImageColor3 = C("#372F52"), Rotation = 12 })
uiscale(sbr, "Scale", 1)
local fb = new("Frame", "FigmaBackdrop", bd, { Size = UDim2.fromScale(0.5, 0.5), Position = MID, Visible = false })
img("Picture", fb, A.Baseplate, MID, FULL, { ScaleType = Enum.ScaleType.Crop })
new("Frame", "Dim", fb, { Size = FULL, Position = MID, BackgroundColor3 = BLACK, BackgroundTransparency = 0.2 })

-- ---------------------------------------------------------------- Screen › Board › Content
local screen = new("Frame", "Screen", gui, { Size = FULL, Position = MID })
local board = new("Frame", "Board", screen, { Size = O(1920, 1080), Position = MID })
uiscale(board, "Fit", 1)
local CX0, CY0, CW, CH = 354, 417.5, 1212, 536 -- Content's top-left on the board and its size
local content = new("Frame", "Content", board, { Size = O(CW, CH), Position = at(960, 685.5, 1920, 1080) })
uiscale(content, "Scale", 1)
local function inContent(bx: number, by: number): UDim2
	return at(bx - CX0, by - CY0, CW, CH)
end

-- Header (Figma "Classic Header" 1761:1441: board 354..1566 × 416..444)
local HX, HY, HW, HH = 354, 416, 1212, 28
local header = new("Frame", "Header", content, { Size = O(HW, HH), Position = inContent(960, 430) })
local function inHeader(bx: number, by: number): UDim2
	return at(bx - HX, by - HY, HW, HH)
end
local ll = new("Frame", "LineLeft", header, { Size = O(439, 2), Position = inHeader(573.5, 430), BackgroundColor3 = WHITE, BackgroundTransparency = 0 })
gradient(ll, nil, nseq({ { 0, 0.15 }, { 1, 0.88 } }), 0)
local sl = img("StarLeft", header, A.Star, inHeader(814.1, 431), O(22, 24))
uiscale(sl, "Scale", 1)
local hl = textPair("Label", header, inHeader(960.3, 429.8), 400, 30, "CLASSIC GAMEMODES", MONT, SZ.Header, WHITE, 1.5, BLACK, 0.4, 2, 0.55)
local sr = img("StarRight", header, A.Star, inHeader(1107, 431), O(22, 24))
uiscale(sr, "Scale", 1)
local lr = new("Frame", "LineRight", header, { Size = O(438, 2), Position = inHeader(1347, 429), BackgroundColor3 = WHITE, BackgroundTransparency = 0 })
gradient(lr, nil, nseq({ { 0, 0.88 }, { 1, 0.15 } }), 0)
local _ = hl

new("Frame", "ClickInk", content, { Size = O(CW, CH), Position = MID })
local cards = new("Frame", "Cards", content, { Size = O(CW, CH), Position = MID })

-- ---------------------------------------------------------------- the cards
local CARDS = {
	{ Name = "CaptureTheFlagCard", X = 354, W = 393, Mode = "CaptureTheFlag", Queue = "QuickCaptureTheFlag", Ink = "#AEB4C2", Order = 1,
		Face = { "#F2F4F8", "#AEB4C2", "#4A5262" }, Sel = A.SelCTF, Title = "Capture the Flag", TitleSize = SZ.TitleCTF, TitleStroke = 3.2,
		TitleAt = { 196.5, 71 }, Sub = "Steal the enemy flag to score!", SubAt = { 196.2, 107.5 }, Chip = 339, Rays = { 196.5, 94.5, 668 },
		Clouds = A.Clouds, Grain = A.Grain, Halftone = { 333, 60 } },
	{ Name = "TeamDeathmatchCard", X = 763, W = 394, Mode = "TeamDeathmatch", Queue = "QuickTeamDeathmatch", Ink = "#3A3AC8", Order = 2,
		Face = { "#6A7AF2", "#3A3AC8", "#14146A" }, Sel = A.SelTDM, Title = "Team Deathmatch", TitleSize = SZ.Title, TitleStroke = 2.7,
		TitleAt = { 198.2, 78.5 }, Sub = "The team with the most points wins!", SubAt = { 197.9, 107.5 }, Chip = 340, Rays = { 197, 94.5, 670 },
		Clouds = A.CloudsTDM, Grain = A.GrainTDM, Halftone = { 334, 60 } },
	{ Name = "FreeForAllCard", X = 1173, W = 393, Mode = "FreeForAll", Queue = "QuickFreeForAll", Ink = "#2E6AD8", Order = 3,
		Face = { "#7ACCFF", "#2E6AD8", "#0E1A5A" }, Sel = A.SelFFA, Title = "Free For All", TitleSize = SZ.Title, TitleStroke = 2.7,
		TitleAt = { 198.2, 78.5 }, Sub = "The player with the most points wins!", SubAt = { 198.4, 107.5 }, Chip = 339, Rays = { 196.5, 94.5, 668 },
		Clouds = A.Clouds, Grain = A.Grain, Halftone = { 333, 60 } },
}
local CY, CHT = 454, 210 -- cards' top on the board, their height

local function chip(name: string, parent: Instance, w: number, cxRight: number, cw: number, color: Color3, gradientOn: boolean, visible: boolean): Frame
	local f = new("Frame", name, parent, {
		Size = O(cw, 22), Position = at(cxRight - cw / 2, 23, w, CHT), BackgroundColor3 = color, BackgroundTransparency = 0, Visible = visible,
	})
	if gradientOn then gradient(f, cseq({ { 0, "#FFFFFF" }, { 1, "#DCDCDC" } }), nil, 90) end
	corner(f, 4)
	stroke(f, BLACK, 1.5, 0.5, true, "Inner")
	shade(f, 0, 2, 0, BLACK, 0.55)
	uiscale(f, "Scale", 1)
	return f
end
local function chipText(name: string, parent: Instance, pos: UDim2, size: UDim2, text: string, color: Color3, align: Enum.TextXAlignment): TextLabel
	return new("TextLabel", name, parent, {
		Position = pos, Size = size, FontFace = MONT, TextSize = SZ.Chip, Text = text, TextColor3 = color,
		TextXAlignment = align, TextYAlignment = Enum.TextYAlignment.Center, TextScaled = false, TextWrapped = false,
	})
end

local chipW = {} -- SEARCHING / 0:00 widths at the chip size (for the 7 px gap)
chipW.S = widthAt(MONT, SZ.Chip, "SEARCHING")
chipW.C = 0 -- the widest m:ss the clock shows (the pair is centred for it; 23:14Z, the lead's chip padding ask)
for _, c in { "0:00", "0:12", "0:59", "9:59" } do
	chipW.C = math.max(chipW.C, widthAt(MONT, SZ.Chip, c))
end

for _, d in CARDS do
	local w = d.W
	local card = new("ImageButton", d.Name, cards, {
		Size = O(w, CHT), Position = inContent(d.X + w / 2, CY + CHT / 2), Image = "", AutoButtonColor = false, Selectable = true, Active = true,
	})
	card:SetAttribute("ModeId", d.Mode)
	card:SetAttribute("QueueId", d.Queue)
	card:SetAttribute("InkColor", C(d.Ink))
	card:SetAttribute("Order", d.Order)
	uiscale(card, "Scale", 1)
	local function inCard(x: number, y: number): UDim2
		return at(x, y, w, CHT)
	end

	-- Shadow: Figma's drop shadow (0, 6, blur 10, black 55 %) as a 9-slice, 15 px pad a side
	img("Shadow", card, A.Shadow, inCard(w / 2, CHT / 2 + 6), O(w + 30, CHT + 30), {
		ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(60, 60, 128, 128), SliceScale = 0.5,
	})

	-- Body: the flat card (CanvasGroup, rounded 8)
	local body = new("CanvasGroup", "Body", card, { Size = FULL, Position = MID, GroupTransparency = 0 })
	corner(body, 8)
	local face = new("Frame", "Face", body, { Size = FULL, Position = MID, BackgroundColor3 = WHITE, BackgroundTransparency = 0 })
	gradient(face, cseq({ { 0, d.Face[1] }, { 0.55, d.Face[2] }, { 1, d.Face[3] } }), nil, 90)
	corner(face, 8)
	shade(face, 0, 2, 0, WHITE, 0.75, true) -- Figma inner shadows: a 2 px light top, a 3 px dark bottom
	shade(face, 0, -3, 0, BLACK, 0.6, true)
	local art = new("Frame", "Art", body, { Size = FULL, Position = MID })
	local rays = img("Rays", art, A.Rays, inCard(d.Rays[1], d.Rays[2]), O(d.Rays[3], d.Rays[3]), { ImageTransparency = 0.78 })
	uiscale(rays, "Scale", 1)
	img("Clouds", art, d.Clouds, MID, FULL, { ImageTransparency = 0.88 })
	if d.Name == "CaptureTheFlagCard" then
		for _, g in { { "LongGun", A.LongGun, 206.3, 73.5, 370, 97 }, { "Pistol", A.Pistol, 286.5, 133.55, 109, 69 }, { "Pistol2", A.Pistol2, 66.5, 145.5, 89, 57 } } do
			uiscale(img(g[1], art, g[2], inCard(g[3], g[4]), O(g[5], g[6])), "Scale", 1)
		end
	elseif d.Name == "TeamDeathmatchCard" then
		for _, s in { { "SplatYellow", 72, 93, "#E8E83A" }, { "SplatPurple", 332, 103, "#B020D8" } } do
			uiscale(img(s[1], art, A.Splat, inCard(s[2], s[3]), O(192, 192), { ImageColor3 = C(s[4]), ImageTransparency = 0.05 }), "Scale", 1)
		end
		for i, p in { { 65.2, A.TdmYellow }, { 107.2, A.TdmYellow }, { 287.2, A.TdmPurple }, { 329.2, A.TdmPurple } } do
			uiscale(img("Player" .. i, art, p[2], inCard(p[1], 170.8), O(69, 82)), "Scale", 1)
		end
	else
		-- Figma frames 70 / 60 / 80 / 60 px; the white splat picture has 1 px margin per 190 px (192 box)
		for i, s in { { 52, 53, 70, "#FF3A3A" }, { 157, 88, 60, "#FF8A1E" }, { 307, 58, 80, "#FF3A3A" }, { 377, 128, 60, "#FF4AC8" } } do
			local box = s[3] * 192 / 190
			uiscale(img("Splat" .. i, art, A.Splat, inCard(s[1], s[2]), O(box, box), { ImageColor3 = C(s[4]), ImageTransparency = 0.15 }), "Scale", 1)
		end
		for i, p in { { 33.2, A.Ffa1 }, { 89.2, A.Ffa2 }, { 305.2, A.Ffa3 }, { 361.2, A.Ffa4 } } do
			uiscale(img("Player" .. i, art, p[2], inCard(p[1], 172), O(67, 80)), "Scale", 1)
		end
	end
	img("Grain", art, d.Grain, MID, FULL, { ImageTransparency = 0.94 })
	local bs = new("Frame", "BottomShade", art, { Size = UDim2.new(1, 0, 126 / CHT, 0), Position = inCard(w / 2, 147), BackgroundColor3 = BLACK, BackgroundTransparency = 0 })
	gradient(bs, nil, nseq({ { 0, 1 }, { 1, 0.38 } }), 90)
	img("Halftone", art, A.Halftone, inCard(d.Halftone[1], d.Halftone[2]), O(120, 120), { ImageTransparency = 0.88 })
	local gl = new("Frame", "Gloss", art, { Size = UDim2.new(1, 0, 73.5 / CHT, 0), Position = inCard(w / 2, 36.75), BackgroundColor3 = WHITE, BackgroundTransparency = 0 })
	gradient(gl, nil, nseq({ { 0, 0.84 }, { 1, 1 } }), 90)
	-- E4 shine: a white band, skewed in the preview (rotated 18° here), parked left of the card
	local shine = new("Frame", "Shine", body, { Size = O(110, 300), Position = inCard(-115, 110), BackgroundColor3 = WHITE, BackgroundTransparency = 0, Rotation = 18, Visible = false })
	gradient(shine, nil, nseq({ { 0, 1 }, { 0.5, 0.58 }, { 1, 1 } }), 0)
	local border = new("Frame", "Border", body, { Size = FULL, Position = MID })
	corner(border, 8)
	stroke(border, BLACK, 3, 0.15, true, "Inner")

	-- Selected (D23): the leaning card + white outline picture, card + 16 px a side
	local sel = img("Selected", card, d.Sel, MID, O(w + 32, CHT + 32), { ImageTransparency = 1 })
	uiscale(sel, "Scale", 0.85)

	-- Text: upright and crisp on top
	local text = new("Frame", "Text", card, { Size = FULL, Position = MID })
	textPair("Title", text, inCard(d.TitleAt[1], d.TitleAt[2]), w, 60, d.Title, FRED, d.TitleSize, WHITE, d.TitleStroke, C("#0A0A14"), 0.05, d.TitleStroke, 0.45)
	textPair("Subtitle", text, inCard(d.SubAt[1], d.SubAt[2]), w, 30, d.Sub, FRED, SZ.Subtitle, WHITE, 1.5, BLACK, 0.25, 1.5, 0.45)
	local right = w - 12
	local ac = chip("ArcadeChip", text, w, right, 84, WHITE, true, true)
	chipText("Label", ac, MID, FULL, "ARCADE", C("#1A1A1A"), Enum.TextXAlignment.Center)
	local sc = chip("SearchChip", text, w, right, 140, C("#B2F02C"), false, false)
	local total = chipW.S + 7 + chipW.C
	local x0 = (140 - total) / 2
	chipText("Label", sc, at((x0 + chipW.S) / 2, 11, 140, 22), O(x0 + chipW.S, 22), "SEARCHING", C("#141418"), Enum.TextXAlignment.Right)
	local cl = x0 + chipW.S + 7
	chipText("Clock", sc, at((cl + 140) / 2, 11, 140, 22), O(140 - cl, 22), "0:00", C("#141418"), Enum.TextXAlignment.Left)
	-- 126 = "MATCH FOUND!" (114 px at TextSize 16) + 6 px a side; it grows left from the same right edge
	local fc = chip("FoundChip", text, w, right, 126, C("#B2F02C"), false, false)
	chipText("Label", fc, MID, FULL, "MATCH FOUND!", C("#141418"), Enum.TextXAlignment.Center)

	-- SearchGlow (E9): a 3 px lime ring 6 px out + a soft lime glow
	local sg = new("Frame", "SearchGlow", card, { Size = O(w + 12, CHT + 12), Position = MID, Visible = false })
	corner(sg, 13)
	stroke(sg, C("#B2F02C"), 3, 0, true, "Outer")
	img("Glow", sg, A.GlowRing, MID, O(w + 12 + 60, CHT + 12 + 60), {
		ImageColor3 = C("#B2F02C"), ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(146, 146, 214, 214), SliceScale = 0.5,
	})
end

-- ---------------------------------------------------------------- Party (the lobby's squares: PartyRow reads X Scale)
local party = new("Frame", "Party", content, { Size = O(208, 100), Position = inContent(960, 904) })
local function square(class: string, name: string, x: number): any
	local sq = new(class, name, party, { Size = O(100, 100), Position = at(x, 50, 208, 100), BackgroundColor3 = C("#1A1A1A"), BackgroundTransparency = 0 })
	if class == "ImageButton" then
		sq.Image = ""
		sq.AutoButtonColor = false
		sq.Selectable = true
	end
	corner(sq, 5)
	local s = stroke(sq, C("#666666"), 4, 0, true, "Inner")
	gradient(s, nil, nseq({ { 0, 1 }, { 1, 0 } }), 90) -- the edge fades in from the top (Figma's stroke gradient)
	shade(sq, 0, 7, 5, BLACK, 0.65)
	uiscale(sq, "Scale", 1)
	local sel = img("Selected", sq, A.SelSquare, MID, O(120, 120), { ImageTransparency = 1 })
	uiscale(sel, "Scale", 0.85)
	return sq
end
local me = square("Frame", "Me", 50)
local shot = img("Headshot", me, A.Sample, at(50, 48, 100, 100), O(92, 92))
shot:SetAttribute("SampleImage", A.Sample)
local inv = square("ImageButton", "InviteBtn", 158)
img("Plus", inv, A.Plus, at(49.15, 49.15, 100, 100), O(27, 27), { ImageColor3 = C("#6A6A6A") })

-- ---------------------------------------------------------------- CloseX (D3: touch only; the binder shows it)
local cx = new("ImageButton", "CloseX", screen, {
	AnchorPoint = Vector2.new(1, 0), Size = O(64, 64), Position = UDim2.new(1, -24, 0, 24), Image = "", AutoButtonColor = false,
	Selectable = true, BackgroundColor3 = C("#1A1A1A"), BackgroundTransparency = 0, Visible = false,
})
corner(cx, 5)
local cxs = stroke(cx, C("#666666"), 4, 0, true, "Inner")
cxs:SetAttribute("BaseThickness", 4) -- outside the Board: UiScale.Attach scales it with the screen
gradient(cxs, nil, nseq({ { 0, 1 }, { 1, 0 } }), 90)
local cxsh = shade(cx, 0, 7, 5, BLACK, 0.65)
cxsh:SetAttribute("BaseOffset", Vector2.new(0, 7))
cxsh:SetAttribute("BaseBlur", 5)
uiscale(cx, "Scale", 1)
for i, r in { 45, -45 } do -- the preview's ✕: 2.6-unit strokes on a 24-unit icon = 6.9 px at 64 px, round caps
	-- Scale-sized so the ✕ follows the button when the binder sizes it (Layout.fit CloseX: 46 pt on phones …)
	local line = new("Frame", "X" .. i, cx, { Size = UDim2.fromScale(37 / 64, 7 / 64), Position = MID, BackgroundColor3 = WHITE, BackgroundTransparency = 0, Rotation = r })
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = line
end

-- ---------------------------------------------------------------- park it in Drafts
local count, anchors = { Frame = 0, CanvasGroup = 0, ImageButton = 0, ImageLabel = 0, TextLabel = 0 }, 0
for _, d in gui:GetDescendants() do
	if count[d.ClassName] then count[d.ClassName] += 1 end
	if d:IsA("GuiObject") and d ~= cx and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then anchors += 1 end
end
gui.Parent = Drafts
return string.format("%s built: Frame=%d CanvasGroup=%d ImageButton=%d ImageLabel=%d TextLabel=%d | anchors not 0.5,0.5 (besides CloseX): %d | sizes %s",
	NAME, count.Frame, count.CanvasGroup, count.ImageButton, count.ImageLabel, count.TextLabel, anchors,
	game:GetService("HttpService"):JSONEncode(SZ))
