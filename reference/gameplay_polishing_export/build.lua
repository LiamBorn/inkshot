--[[
	Figma "Splatoon UI" › Gameplay HUD › "Gameplay Polishing" (node 475:3263, 1920×1080), the HUD's extra pieces,
	together with the call-out laid over it on the page: Group 382 (486:470, "1 Minute Left!")
	→ WIP place: StarterGui.UI.Drafts.GameplayPolishingScreen (a draft: the game and the UI specs only use the
	ScreenGuis directly in StarterGui.UI; no live screen is touched)

	  Screen.KillBanner      Slash (the green jelly, picture), Title "Double Splat" (tilted 4.5°, as designed)
	  Screen.Countdown       Ring (the soft glowing ring, picture), Number "10"
	  Screen.Callout         Pill > Rim, Label "1 Minute Left!"
	  Screen.SpecialPrompt   Pill > Outline, Label "Special Ability! Press F"
	  Screen.EnemyHealthbar  Bar > Fill > Gloss (30 % full, as designed)
	  Screen.Minimap         Card (bezel + rim, picture), MapScreen (picture: put the map image here), Gloss
	                         (picture), Pill > Outline, Label "MAP", Keycap > Key "TAB"
	  Screen.IncomingShot    Indicator (the pink arrow, picture)
	  Screen.Weapons         an empty area (300 × 400), as in Figma

	Only the painted art is pictures (jelly slash, ring, the minimap card's three layers, the arrow); pills, bars,
	the keycap and every text are native. Every GuiObject has AnchorPoint (0.5, 0.5). Scaling: scale units of
	the 1920×1080 design; each section keeps its shape with a UIAspectRatioConstraint (FitWithinMaxSize) and
	stays centred on its design spot; DeviceSafeInsets. Outlines / shadows carry BaseThickness / BaseOffset /
	BaseSpread. The Scaler is a copy of ResultsScreen's: it also keeps one-line labels taller than Roblox's 100 px
	text limit at their size ("FitLine": the 100 px countdown). Fredoka Bold → FredokaOne at 1.155 × the size.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local A = {
	Slash = "rbxassetid://85428065472457",
	Ring = "rbxassetid://80835639268544",
	Card = "rbxassetid://72938457026636",
	MapScreen = "rbxassetid://94389287912557",
	Gloss = "rbxassetid://111363948882729",
	Indicator = "rbxassetid://115836260806403",
}

local OUTLINE = Color3.fromRGB(10, 7, 18)
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local DARK = { { 0, Color3.fromRGB(11, 8, 22) }, { 1, Color3.fromRGB(25, 20, 48) } }
local DARK_BAR = { { 0, Color3.fromRGB(13, 10, 24) }, { 1, Color3.fromRGB(27, 22, 49) } }
local LIME = { { 0, Color3.fromRGB(200, 251, 74) }, { 0.45, Color3.fromRGB(174, 238, 34) }, { 1, Color3.fromRGB(111, 191, 10) } }
local KEYCAP = { { 0, Color3.fromRGB(255, 255, 255) }, { 1, Color3.fromRGB(222, 218, 240) } }
local CENTER = Vector2.new(0.5, 0.5)
local FREDOKA = { face = Font.fromEnum(Enum.Font.FredokaOne), line = 1.155, nudge = 1.15 / 65 }

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
assert(drafts:FindFirstChild("GameplayPolishingScreen") == nil, "Drafts.GameplayPolishingScreen already exists")
local scalerSource = ui:FindFirstChild("ResultsScreen") and ui.ResultsScreen:FindFirstChild("Scaler")
assert(scalerSource ~= nil, "StarterGui.UI.ResultsScreen.Scaler (copied as this screen's Scaler) is missing")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Gameplay Polishing (Drafts.GameplayPolishingScreen)")

type Rect = { x: number, y: number, w: number, h: number }
local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

local function designAttributes(instance: Instance, r: Rect)
	instance:SetAttribute("DX", r.x)
	instance:SetAttribute("DY", r.y)
	instance:SetAttribute("DW", r.w)
	instance:SetAttribute("DH", r.h)
end

-- Centre-anchored placement of design rect `r` inside a parent whose design rect is `p`.
local function place(item: GuiObject, r: Rect, p: Rect)
	item.AnchorPoint = CENTER
	item.Position = UDim2.fromScale((r.x + r.w / 2 - p.x) / p.w, (r.y + r.h / 2 - p.y) / p.h)
	item.Size = UDim2.fromScale(r.w / p.w, r.h / p.h)
	designAttributes(item, r)
end

local function fill(item: GuiObject)
	item.AnchorPoint = CENTER
	item.Position = UDim2.fromScale(0.5, 0.5)
	item.Size = UDim2.fromScale(1, 1)
end

local function corner(parent: Instance, radius: number, w: number, h: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(math.min(radius / math.min(w, h), 0.5), 0)
	c.Parent = parent
end

-- `position`: "outer" (Figma OUTSIDE, the default), "inner" (INSIDE) or "contextual" (text outlines)
local function stroke(parent: Instance, color: Color3, width: number, transparency: number?, position: string?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = width
	s.Transparency = transparency or 0
	s.LineJoinMode = Enum.LineJoinMode.Round
	if position == "contextual" then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pcall(function()
			(s :: any).BorderStrokePosition = if position == "inner" then Enum.BorderStrokePosition.Inner else Enum.BorderStrokePosition.Outer
		end)
	end
	s:SetAttribute("BaseThickness", width)
	s.Parent = parent
end

-- A Figma drop shadow; Spread = 2 × the outer outline (a UIShadow ignores the UIStroke, Figma's does not).
local function shadow(parent: Instance, color: Color3, transparency: number, offsetY: number, outline: number)
	local spread = 2 * outline
	local s = Instance.new("UIShadow")
	s.Name = "DropShadow"
	s.Color = color
	s.Transparency = transparency
	s.BlurRadius = UDim.new(0, 0)
	s.Offset = UDim2.fromOffset(0, math.round(offsetY))
	s.Spread = UDim2.fromOffset(math.round(spread), math.round(spread))
	s:SetAttribute("BaseBlur", 0)
	s:SetAttribute("BaseOffset", Vector2.new(0, offsetY))
	s:SetAttribute("BaseSpread", spread)
	s.Parent = parent
end

local function gradient(parent: Instance, keypoints: { { any } })
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	local points = {}
	for _, k in keypoints do
		table.insert(points, ColorSequenceKeypoint.new(k[1], k[2]))
	end
	g.Color = ColorSequence.new(points)
	g.Parent = parent
end

local function frame(name: string, parent: Instance, r: Rect, p: Rect, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.ZIndex = z or 1
	place(f, r, p)
	f.Parent = parent
	return f
end

-- A native rounded panel: white background tinted by a gradient, outline outside.
local function panel(name: string, parent: Instance, r: Rect, p: Rect, z: number, keypoints, radius: number, outline: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = WHITE
	f.BorderSizePixel = 0
	f.ZIndex = z
	place(f, r, p)
	corner(f, radius, r.w, r.h)
	gradient(f, keypoints)
	if outline then
		stroke(f, OUTLINE, outline)
	end
	f.Parent = parent
	return f
end

-- An inner rim: a transparent frame with a light outline.
local function rim(name: string, parent: Instance, r: Rect, p: Rect, color: Color3, transparency: number, width: number, radius: number, position: string?, z: number?)
	local f = frame(name, parent, r, p, z or 2)
	corner(f, radius, r.w, r.h)
	stroke(f, color, width, transparency, position)
	return f
end

local function image(name: string, parent: Instance, asset: string, r: Rect, p: Rect, z: number, props: { [string]: any }?): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.BackgroundTransparency = 1
	img.Image = asset
	img.ScaleType = Enum.ScaleType.Stretch
	img.ZIndex = z
	place(img, r, p)
	if props then
		for key, value in props do
			(img :: any)[key] = value
		end
	end
	img.Parent = parent
	return img
end

type TextOptions = {
	color: Color3?,
	stroke: number?,
	strokeColor: Color3?,
	shadowY: number?,
	align: Enum.TextXAlignment?,
	room: number?,
	z: number?,
	single: boolean?,
	rotation: number?, -- degrees, Roblox's sense (clockwise); the block turns about its centre
}

local function label(name: string, value: string, color: Color3, align: Enum.TextXAlignment, z: number, o: TextOptions): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = FREDOKA.face
	t.Text = value
	t.TextColor3 = color
	t.TextXAlignment = align
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.TextScaled = true
	t.ZIndex = z
	t:SetAttribute("FitLine", true)
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 100
	cap.Parent = t
	if o.stroke then
		stroke(t, o.strokeColor or OUTLINE, o.stroke, 0, "contextual")
	end
	return t
end

--[[
	One line of Fredoka text over the Figma box `box` (for a tilted text: its unrotated box, centred where Figma
	centres it): a Frame `name` { Shadow, Text }, or one TextLabel.
]]
local function text(parent: Instance, name: string, value: string, size: number, box: Rect, p: Rect, o: TextOptions): GuiObject
	local line = size * FREDOKA.line
	local align = o.align or Enum.TextXAlignment.Center
	local width = box.w + (o.room or 0)
	local x = box.x
	if align == Enum.TextXAlignment.Center then
		x = box.x + box.w / 2 - width / 2
	elseif align == Enum.TextXAlignment.Right then
		x = box.x + box.w - width
	end
	local nudge = size * FREDOKA.nudge
	local rad = math.rad(o.rotation or 0)
	-- the nudge is "down" in the text's own (tilted) frame
	local cx = x + width / 2 - nudge * math.sin(rad)
	local cy = box.y + box.h / 2 + nudge * math.cos(rad)
	local r = rect(cx - width / 2, cy - line / 2, width, line)
	local z = o.z or 1
	if o.single then
		local t = label(name, value, o.color or WHITE, align, z, o)
		place(t, r, p)
		t.Rotation = o.rotation or 0
		t.Parent = parent
		return t
	end
	local block = Instance.new("Frame")
	block.Name = name
	block.BackgroundTransparency = 1
	block.ZIndex = z
	place(block, r, p)
	block.Rotation = o.rotation or 0
	block.Parent = parent
	if o.shadowY then
		local s = label("Shadow", value, OUTLINE, align, 1, o)
		fill(s)
		s.Position = UDim2.fromScale(0.5, 0.5 + o.shadowY / line)
		s.Parent = block
	end
	local t = label("Text", value, o.color or WHITE, align, 2, o)
	fill(t)
	t.Parent = block
	return block
end

------------------------------------------------------------------------------------------------
-- Screen
------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "GameplayPolishingScreen"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Gameplay Polishing (475:3263) + Group 382 (486:470)")

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui
local sourceText = scalerSource.Source
ScriptEditorService:UpdateSourceAsync(scaler, function()
	return sourceText
end)

local SCREEN = rect(0, 0, DW, DH)
local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
fill(screen)
designAttributes(screen, SCREEN)
screen.Parent = gui

local function section(name: string, r: Rect, z: number?): Frame
	local f = frame(name, screen, r, SCREEN, z)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = r.w / r.h
	a.AspectType = Enum.AspectType.FitWithinMaxSize
	a.DominantAxis = Enum.DominantAxis.Width
	a.Parent = f
	return f
end

-- the dark key-hint pill ("Special Ability! Press F", "MAP"): gradient, outline 2.57, a faint inner rim
local function pill(parent: Instance, p: Rect, r: Rect, z: number): Frame
	local f = panel("Pill", parent, r, p, z, DARK, 26, 2.568)
	rim("Outline", f, rect(r.x + 1.28, r.y + 1.28, r.w - 2.57, r.h - 2.57), r, WHITE, 0.9, 1.284, 71)
	return f
end

-- KillBanner (top centre): the green jelly slash and its tilted title ------------------------------------
do
	local R = rect(664.5, 111, 591, 197) -- the slash's own rect is 199 tall: 2 px of soft edge hang below
	local s = section("KillBanner", R, 2)
	image("Slash", s, A.Slash, rect(664.5, 111, 591, 199), R, 1)
	-- Figma: a 319 × 67 auto-width text turned 4.47° anticlockwise, centred on (965.63, 228.83)
	text(s, "Title", "Double Splat", 55, rect(965.63 - 159.5, 228.83 - 33.5, 319, 67), R,
		{ stroke = 4, shadowY = 4, room = 60, z = 2, rotation = -4.47 })
end

-- Countdown (centre): the glowing ring and the seconds ---------------------------------------------------
do
	local R = rect(838, 318, 220, 220) -- the ring with its stroke; its soft glow (the picture) reaches 10 px out
	local s = section("Countdown", R, 2)
	image("Ring", s, A.Ring, rect(828, 308, 240, 240), R, 1)
	text(s, "Number", "10", 100, rect(900.73, 367.39, 95, 121), R, { stroke = 8, shadowY = 4, room = 60, z = 2 })
end

-- Callout (right of the countdown): the "1 Minute Left!" pill (Figma Group 382, laid over the frame) --------
do
	local R = rect(1092, 325, 586, 119) -- the pill with its outline
	local s = section("Callout", R, 2)
	local PILL = rect(1095, 328, 580, 113)
	local p = panel("Pill", s, PILL, R, 1, DARK_BAR, 80, 2.88)
	rim("Rim", p, PILL, PILL, WHITE, 0.5, 2.5, 80, "inner")
	text(s, "Label", "1 Minute Left!", 75, rect(1156, 339, 459, 91), R, { stroke = 8, shadowY = 4, room = 80, z = 2 })
end

-- SpecialPrompt (bottom centre) --------------------------------------------------------------------------
do
	local R = rect(745, 972, 431, 56)
	local s = section("SpecialPrompt", R, 2)
	local PILL = rect(748, 975, 425, 50)
	pill(s, R, PILL, 1)
	text(s, "Label", "Special Ability! Press F", 35, rect(780, 979, 360.98, 42), R,
		{ single = true, stroke = 4, strokeColor = BLACK, room = 30, z = 3 })
end

-- EnemyHealthbar (bottom left): the bar, 30 % full as designed ----------------------------------------------
do
	local R = rect(27, 1015, 460, 39)
	local s = section("EnemyHealthbar", R, 2)
	local BAR = rect(30, 1018, 454, 29)
	local bar = panel("Bar", s, BAR, R, 1, DARK_BAR, 14.4, 2.88)
	shadow(bar, BLACK, 0.5, 3.6, 2.88)
	-- the fill keeps its left edge: Size.X = fraction, Position.X = fraction / 2 (centre anchor)
	local FILL = rect(30, 1018, 136.2, 29)
	local f = panel("Fill", bar, FILL, BAR, 1, LIME, 14.4)
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.BackgroundColor3 = WHITE
	gloss.BackgroundTransparency = 0.4
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 2
	place(gloss, rect(42.96, 1023.04, 110.08, 4.32), FILL)
	corner(gloss, 2.16, 110.08, 4.32)
	gloss.Parent = f
end

-- Minimap (bottom left): the glass card, its screen (for the map), the MAP pill and the TAB keycap -----------
do
	local R = rect(22, 665, 256, 339)
	local s = section("Minimap", R, 2)
	image("Card", s, A.Card, rect(51, 688, 198, 305.5), R, 1)
	image("MapScreen", s, A.MapScreen, rect(61.741, 698.772, 177, 284.5), R, 2)
	image("Gloss", s, A.Gloss, rect(62.56, 699.433, 32.5, 74.5), R, 3)
	local PILL = rect(88, 668, 187, 50)
	local p = pill(s, R, PILL, 4)
	text(p, "Label", "MAP", 35, rect(181, 672, 73, 42), PILL, { single = true, stroke = 4, strokeColor = BLACK, room = 30, z = 3 })
	local KEY = rect(86, 668, 73, 50)
	local key = panel("Keycap", s, KEY, R, 5, KEYCAP, 10, 3)
	shadow(key, Color3.fromRGB(93, 86, 126), 0, 3, 3)
	text(key, "Key", "TAB", 26, rect(99, 677.5, 47, 31), KEY, { single = true, color = Color3.fromRGB(28, 23, 51), room = 16, z = 2 })
end

-- IncomingShot (centre, under the crosshair): the pink arrow -----------------------------------------------
do
	local R = rect(843, 580, 218.5, 72)
	local s = section("IncomingShot", R, 2)
	image("Indicator", s, A.Indicator, R, R, 1)
end

-- Weapons (right): an empty area in Figma (300 × 400), kept for the weapon list ------------------------------
section("Weapons", rect(1594, 577, 300, 400), 1)

gui.Parent = drafts

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local count, offAnchor = 0, 0
for _, d in gui:GetDescendants() do
	count += 1
	if d:IsA("GuiObject") and d.AnchorPoint ~= CENTER then
		offAnchor += 1
	end
end
return string.format("built %s (%d objects); GuiObjects not anchored at 0.5,0.5: %d", gui:GetFullName(), count, offAnchor)
