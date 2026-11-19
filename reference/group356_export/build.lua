--[[
	Figma "Splatoon UI" › Gameplay HUD › "Group 356" (node 377:1386, 1920×1080), the "FIRST TO 200!"
	splat HUD → WIP place: StarterGui.UI.Drafts.GameplayHUDScreen_Group356 (a draft: the game and the
	UI specs only use the ScreenGuis directly in StarterGui.UI)

	Every GuiObject has AnchorPoint (0.5, 0.5): its Position is its centre, so it scales and tweens
	around its middle.

	  Screen.Top.TopBar          GoalLabel "FIRST TO 200!", LimeScore / Timer / MagentaScore (splat
	                             picture, droplets, the number as text), ModeLabel "TEAM DEATHMATCH"
	  Screen.Top.Roster          Player1-9 (attribute Team = Lime / Magenta): Splat picture, Well with
	                             a round Mask (CanvasGroup) holding the Avatar picture, Rank, Score
	  Screen.Killstreak          Bar > Fill > Gloss (fills from the bottom) and "Ready (F)"
	  Screen.Crosshair           Reticle, InkTank > Fill > Gloss, Points "+2p" (yellow gradient)
	  Screen.Weapons             Controls (Emote / Settings / Slide / Inspect key hints) and
	                             Weapon1Btn-Weapon3Btn (Weapon picture + Keycap 1-3)
	  Screen.Shortcuts           ScoreboardKey (TAB), QuickMeleeKey (F)
	  Screen.HealthBar           Fill > Gloss (fills from the left)

	Only the painted art is pictures: the splats, droplets, avatar, reticle and weapon icon (exported
	from Figma at 2× on a transparent background). Keycaps, wells, the three bars and every text are
	native (UIGradient, UIStroke, UICorner, UIShadow, TextLabels).

	Scaling (mobile, console, PC): sizes and positions are scale units of the 1920×1080 design; each
	section keeps its shape with a UIAspectRatioConstraint (FitWithinMaxSize) and stays centred on
	its design position; the ScreenGui uses DeviceSafeInsets. The Scaler LocalScript scales outlines
	(UIStroke "BaseThickness") and shadows (UIShadow "BaseBlur" / "BaseOffset" / "BaseSpread") with
	the screen. Figma Fredoka Bold → FredokaOne at 1.155 × the Figma size.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local LAYERS = { -- name = { asset, x, y, w, h } on the 1920×1080 design (exported at 2×, transparent)
	LimeSplat = { "rbxassetid://87540966568325", 521, 11.001, 266.5, 179.5 },
	TimerSplat = { "rbxassetid://76834700374594", 798, 11.001, 321, 179 },
	MagentaSplat = { "rbxassetid://107006448958992", 1130, 10.001, 266.5, 179.5 },
	LimeDropletA = { "rbxassetid://121532882351973", 616, 159, 16, 15.5 },
	LimeDropletB = { "rbxassetid://121532882351973", 696, 159, 16, 15.5 },
	LimeDropletC = { "rbxassetid://121532882351973", 719, 32, 16, 15.5 },
	LimeDropletD = { "rbxassetid://121532882351973", 531, 124, 16, 15.5 },
	MagentaDropletA = { "rbxassetid://92584881107762", 1142.001, 129, 16, 15.5 },
	MagentaDropletB = { "rbxassetid://92584881107762", 1232.001, 157, 16, 15.5 },
	MagentaDropletC = { "rbxassetid://92584881107762", 1296.001, 158, 16, 15.5 },
	MagentaDropletD = { "rbxassetid://92584881107762", 1331.001, 32, 16, 15.5 },
	Player1Splat = { "rbxassetid://91280700462983", 344, 187, 150, 150 },
	Player2Splat = { "rbxassetid://91280700462983", 476, 188, 150, 150 },
	Player3Splat = { "rbxassetid://84219606657491", 612, 188, 150, 150 },
	Player4Splat = { "rbxassetid://84219606657491", 755, 187, 150, 150 },
	Player5Splat = { "rbxassetid://91280700462983", 883, 187, 150, 150 },
	Player6Splat = { "rbxassetid://91280700462983", 1012, 187, 150, 150 },
	Player7Splat = { "rbxassetid://91280700462983", 1141, 187, 150, 150 },
	Player8Splat = { "rbxassetid://84219606657491", 1282, 188, 150, 150 },
	Player9Splat = { "rbxassetid://84219606657491", 1427, 187, 150, 150 },
	Player1Avatar = { "rbxassetid://106606941741937", 391, 237, 56, 56 },
	Player2Avatar = { "rbxassetid://106606941741937", 523, 238, 56, 56 },
	Player3Avatar = { "rbxassetid://106606941741937", 659, 238, 56, 56 },
	Player4Avatar = { "rbxassetid://106606941741937", 802, 237, 56, 56 },
	Player5Avatar = { "rbxassetid://106606941741937", 930, 237, 56, 56 },
	Player6Avatar = { "rbxassetid://106606941741937", 1059, 237, 56, 56 },
	Player7Avatar = { "rbxassetid://106606941741937", 1188, 237, 56, 56 },
	Player8Avatar = { "rbxassetid://106606941741937", 1329, 238, 56, 56 },
	Player9Avatar = { "rbxassetid://106606941741937", 1474, 237, 56, 56 },
	Reticle = { "rbxassetid://139561836166974", 910, 490, 100, 100 },
	Weapon1 = { "rbxassetid://93883784854261", 1724, 587, 104, 104 },
	Weapon2 = { "rbxassetid://93883784854261", 1724, 713, 104, 104 },
	Weapon3 = { "rbxassetid://93883784854261", 1725, 839, 104, 104 },
}

local OUTLINE = Color3.fromRGB(10, 7, 18)
local WHITE = Color3.new(1, 1, 1)
local KEY_TEXT = Color3.fromRGB(28, 23, 51)
local DARK = { { 0, Color3.fromRGB(13, 10, 24) }, { 1, Color3.fromRGB(27, 22, 49) } }
local LIME_FILL = { { 0, Color3.fromRGB(200, 251, 74) }, { 0.45, Color3.fromRGB(174, 238, 34) }, { 1, Color3.fromRGB(111, 191, 10) } }
local ORANGE_FILL = { { 0, Color3.fromRGB(255, 174, 82) }, { 0.45, Color3.fromRGB(255, 138, 31) }, { 1, Color3.fromRGB(221, 86, 11) } }
local KEYCAP_FILL = { { 0, WHITE }, { 1, Color3.fromRGB(222, 218, 240) } }
local CENTER = Vector2.new(0.5, 0.5)
local FREDOKA = { face = Font.fromEnum(Enum.Font.FredokaOne), line = 1.155, nudge = 1.15 / 65 }

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
assert(drafts:FindFirstChild("GameplayHUDScreen_Group356") == nil, "Drafts.GameplayHUDScreen_Group356 already exists")
local loadoutScreen = ui:FindFirstChild("LoadoutScreen")
local scalerSource = loadoutScreen and loadoutScreen:FindFirstChild("Scaler")
assert(scalerSource ~= nil, "StarterGui.UI.LoadoutScreen.Scaler (copied as this screen's Scaler) is missing")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Group 356 (Drafts.GameplayHUDScreen_Group356)")
local usedLayers = {}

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

-- Places `item` by its design rect `r` (1920×1080 px) inside a parent whose design rect is `p`.
-- AnchorPoint is the centre, so Position is the centre of the rect.
local function place(item: GuiObject, r: Rect, p: Rect)
	item.AnchorPoint = CENTER
	item.Position = UDim2.fromScale((r.x + r.w / 2 - p.x) / p.w, (r.y + r.h / 2 - p.y) / p.h)
	item.Size = UDim2.fromScale(r.w / p.w, r.h / p.h)
	designAttributes(item, r)
end

-- Fills its parent (centre-anchored).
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

local function stroke(parent: Instance, color: Color3, width: number, transparency: number?, contextual: boolean?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = width
	s.Transparency = transparency or 0
	s.LineJoinMode = Enum.LineJoinMode.Round
	if contextual then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pcall(function()
			(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Outer -- Figma strokes are "outside"
		end)
	end
	s:SetAttribute("BaseThickness", width)
	s.Parent = parent
end

--[[
	A Figma drop shadow. A UIShadow is cast by the frame alone, but Figma's includes the outline, so
	`outline` (the outer UIStroke width) grows it: Spread is the total growth, half on each side.
	UDim offsets are whole pixels: rounded.
]]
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

-- A top-to-bottom gradient (Figma's linear fills here all run downwards).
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

local function aspect(parent: Instance, ratio: number)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.AspectType = Enum.AspectType.FitWithinMaxSize
	a.DominantAxis = Enum.DominantAxis.Width
	a.Parent = parent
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

-- A native bar / panel: white background tinted by a gradient, rounded, optional outline.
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

local function gloss(parent: Instance, r: Rect, p: Rect, transparency: number, radius: number)
	local g = Instance.new("Frame")
	g.Name = "Gloss"
	g.BackgroundColor3 = WHITE
	g.BackgroundTransparency = transparency
	g.BorderSizePixel = 0
	g.ZIndex = 1
	place(g, r, p)
	corner(g, radius, r.w, r.h)
	g.Parent = parent
end

-- An exported Figma layer as an ImageLabel, at its exact design rect.
local function image(name: string, parent: Instance, layer: string, p: Rect, z: number, props: { [string]: any }?): ImageLabel
	local l = LAYERS[layer]
	assert(l ~= nil, "unknown layer " .. layer)
	usedLayers[layer] = true
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.BackgroundTransparency = 1
	img.Image = l[1]
	img.ScaleType = Enum.ScaleType.Stretch
	img.ZIndex = z
	place(img, rect(l[2], l[3], l[4], l[5]), p)
	img:SetAttribute("FigmaLayer", layer)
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
	gradient: { { any } }?,
	stroke: number?,
	shadowY: number?,
	align: Enum.TextXAlignment?,
	room: number?, -- extra width (design px) on the side(s) the text grows to, so longer text keeps its size
	z: number?,
	single: boolean?, -- one TextLabel named `name` (no outline / shadow pair)
}

--[[
	One line of Fredoka text over the Figma text box `box` (Figma size `size`). By default a Frame
	`name` (the line box) holds a "Shadow" and a "Text" TextLabel; TextScaled keeps the size.
]]
local function text(parent: Instance, name: string, value: string, size: number, box: Rect, p: Rect, o: TextOptions): GuiObject
	local font = FREDOKA
	local line = size * font.line
	local align = o.align or Enum.TextXAlignment.Center
	local width = box.w + (o.room or 0)
	local x = box.x
	if align == Enum.TextXAlignment.Center then
		x = box.x + box.w / 2 - width / 2
	elseif align == Enum.TextXAlignment.Right then
		x = box.x + box.w - width
	end
	local r = rect(x, box.y + box.h / 2 + size * font.nudge - line / 2, width, line)
	local z = o.z or 1

	local function label(labelName: string, color: Color3, labelZ: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = labelName
		t.BackgroundTransparency = 1
		t.FontFace = font.face
		t.Text = value
		t.TextColor3 = color
		t.TextXAlignment = align
		t.TextYAlignment = Enum.TextYAlignment.Center
		t.TextScaled = true -- (turns TextWrapped on; never set TextWrapped = false after it)
		t.ZIndex = labelZ
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 100
		cap.Parent = t
		if o.stroke then
			stroke(t, OUTLINE, o.stroke, 0, true)
		end
		return t
	end

	if o.single then
		local t = label(name, o.color or WHITE, z)
		place(t, r, p)
		t.Parent = parent
		return t
	end
	local block = Instance.new("Frame")
	block.Name = name
	block.BackgroundTransparency = 1
	block.ZIndex = z
	place(block, r, p)
	block.Parent = parent
	if o.shadowY then
		local s = label("Shadow", OUTLINE, 1)
		fill(s)
		s.Position = UDim2.fromScale(0.5, 0.5 + o.shadowY / line)
		s.Parent = block
	end
	local t = label("Text", o.gradient and WHITE or (o.color or WHITE), 2)
	fill(t)
	if o.gradient then
		gradient(t, o.gradient)
	end
	t.Parent = block
	return block
end

-- A key hint cap: white → lilac, dark outline, lilac drop shadow, the key letter centred.
local function keycap(parent: Instance, key: string, r: Rect, p: Rect, z: number, radius: number, keySize: number)
	local f = panel("Keycap", parent, r, p, z, KEYCAP_FILL, radius, 3)
	shadow(f, Color3.fromRGB(93, 86, 126), 0, 3, 3)
	text(f, "Key", key, keySize, rect(r.x + 3, r.y, r.w - 6, r.h), r, { single = true, color = KEY_TEXT, z = 1 })
	return f
end

-- A key hint row: the label right-aligned against its keycap (longer labels grow to the left).
local function keyRow(parent: Instance, p: Rect, name: string, label: string, key: string, row: Rect, labelBox: Rect, cap: Rect)
	local f = frame(name, parent, row, p, 1)
	text(f, "Label", label, 30, labelBox, row, { stroke = 3.3, shadowY = 2, align = Enum.TextXAlignment.Right, room = 120, z = 1 })
	keycap(f, key, cap, row, 2, 10, 26)
	return f
end

------------------------------------------------------------------------------------------------
-- Screen
------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "GameplayHUDScreen_Group356"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 356 (377:1386)")

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui
local sourceText = scalerSource.Source
	:gsub("LoadoutScreen", "GameplayHUDScreen_Group356", 1)
	:gsub("%(CloseBtn%)", "(none in this HUD yet)", 1)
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

-- A section: aspect-locked, centred on its design position.
local function section(name: string, r: Rect, z: number?): Frame
	local f = frame(name, screen, r, SCREEN, z)
	aspect(f, r.w / r.h)
	return f
end

-- Top: TopBar (goal, scores, timer, mode) and Roster, kept together so they stay lined up --------
do
	local R = rect(214, 0, 1492, 380)
	local s = section("Top", R, 2)

	local BAR = rect(360, 23, 1200, 190)
	local bar = frame("TopBar", s, BAR, R, 2) -- above the Roster, as in Figma
	-- the goal grows to the left, the mode to the right, away from the splats
	text(bar, "GoalLabel", "FIRST TO 200!", 32, rect(305, 71, 202, 39), BAR, { stroke = 3.6, shadowY = 2, align = Enum.TextXAlignment.Right, room = 120, z = 4 })
	text(bar, "ModeLabel", "TEAM DEATHMATCH", 32, rect(1410, 71, 296, 39), BAR, { stroke = 3.6, shadowY = 2, align = Enum.TextXAlignment.Left, room = 120, z = 4 })
	for _, spec in {
		-- name, splat layer, droplet prefix, score box, z (Figma: magenta under lime under timer)
		{ "MagentaScore", "MagentaSplat", "MagentaDroplet", rect(1239.57, 68.69, 46, 61), 1 },
		{ "LimeScore", "LimeSplat", "LimeDroplet", rect(630.57, 69.69, 46, 61), 2 },
	} do
		local l = LAYERS[spec[2]]
		local r = rect(l[2], l[3], l[4], l[5])
		local score = frame(spec[1], bar, r, BAR, spec[5])
		image("Splat", score, spec[2], r, 1)
		for index, letter in { "A", "B", "C", "D" } do
			image("Droplet" .. index, score, spec[3] .. letter, r, 2)
		end
		text(score, "Score", "19", 50, spec[4], r, { stroke = 5.6, shadowY = 4, room = 60, z = 3 })
	end
	do
		local l = LAYERS.TimerSplat
		local r = rect(l[2], l[3], l[4], l[5])
		local timer = frame("Timer", bar, r, BAR, 3)
		image("Splat", timer, "TimerSplat", r, 1)
		text(timer, "Time", "3:05", 55, rect(907, 65, 102, 67), r, { stroke = 5.6, shadowY = 4, room = 80, z = 2 })
	end

	local ROSTER = rect(340, 187, 1240, 184)
	local roster = frame("Roster", s, ROSTER, R, 1)
	for index, spec in {
		-- cell x, cell y, team, rank (Figma's placeholder ranks)
		{ 344, 187, "Lime", "#1" },
		{ 476, 188, "Lime", "#2" },
		{ 612, 188, "Magenta", "#2" },
		{ 755, 187, "Magenta", "#2" },
		{ 883, 187, "Lime", "#2" },
		{ 1012, 187, "Lime", "#2" },
		{ 1141, 187, "Lime", "#2" },
		{ 1282, 188, "Magenta", "#2" },
		{ 1427, 187, "Magenta", "#2" },
	} do
		local x, y = spec[1], spec[2]
		local r = rect(x, y, 150, 150)
		local cell = frame("Player" .. index, roster, r, ROSTER, 1)
		cell.LayoutOrder = index
		cell:SetAttribute("Team", spec[3])
		image("Splat", cell, "Player" .. index .. "Splat", r, 1)
		-- the dark socket; its round Mask clips any avatar picture to the circle
		local WELL = rect(x + 50, y + 50, 50, 50)
		local well = panel("Well", cell, WELL, r, 2, { { 0, Color3.fromRGB(11, 8, 22) }, { 1, Color3.fromRGB(25, 20, 48) } }, 25, 3)
		local mask = Instance.new("CanvasGroup")
		mask.Name = "Mask"
		mask.BackgroundTransparency = 1
		mask.ZIndex = 1
		fill(mask)
		corner(mask, 25, 50, 50)
		mask.Parent = well
		image("Avatar", mask, "Player" .. index .. "Avatar", WELL, 1)
		text(cell, "Rank", spec[4], 24, rect(x + (index == 1 and 20 or 18), y + 4, index == 1 and 26 or 31, 29), r, { stroke = 2.7, shadowY = 2, room = 20, z = 3 })
		text(cell, "Score", "31", 32, rect(x + 63, y + 144, 31, 39), r, { stroke = 3.6, shadowY = 2, room = 30, z = 3 })
	end
end

-- Killstreak (left): the bar fills from the bottom, "Ready (F)" under it -------------------------
do
	local R = rect(35, 340, 150, 560)
	local s = section("Killstreak", R, 1)
	local BAR = rect(95, 370, 30, 450)
	local bar = panel("Bar", s, BAR, R, 1, DARK, 15, 4)
	shadow(bar, Color3.new(0, 0, 0), 0.5, 4, 4)
	local FILL = rect(95, 668, 30, 152)
	local f = panel("Fill", bar, FILL, BAR, 1, ORANGE_FILL, 15)
	gloss(f, rect(102, 680, 6, 128), FILL, 0.45, 3)
	text(s, "Label", "Ready (F)", 35, rect(34, 831, 153, 42), R, { color = Color3.fromRGB(255, 138, 31), stroke = 2.7, shadowY = 2, room = 40, z = 2 })
end

-- Crosshair (centre): reticle, ink tank, "+2p" -----------------------------------------------------
do
	local R = rect(880, 440, 160, 200) -- centred on the screen centre, like the reticle
	local s = section("Crosshair", R, 1)
	image("Reticle", s, "Reticle", R, 1, { ScaleType = Enum.ScaleType.Fit })
	local TANK = rect(1016, 457, 26, 124)
	local tank = panel("InkTank", s, TANK, R, 1, DARK, 13, 3)
	local FILL = rect(1016, 494, 26, 87)
	local f = panel("Fill", tank, FILL, TANK, 1, LIME_FILL, 13)
	gloss(f, rect(1022, 502, 5, 71), FILL, 0.6, 2.5)
	local POINTS = rect(978, 579, 55, 41)
	local points = frame("Points", s, POINTS, R, 2)
	text(points, "Label", "+2p", 34, POINTS, POINTS, {
		gradient = { { 0, Color3.fromRGB(255, 232, 119) }, { 0.45, Color3.fromRGB(255, 210, 58) }, { 1, Color3.fromRGB(240, 165, 22) } },
		stroke = 3.8,
		shadowY = 2,
		room = 40,
	})
end

-- Weapons (right): key hints above the three weapon slots ---------------------------------------
do
	local R = rect(1594, 298, 300, 679)
	local s = section("Weapons", R, 1)
	local CONTROLS = rect(1718, 298, 168, 226)
	local controls = frame("Controls", s, CONTROLS, R, 1)
	keyRow(controls, CONTROLS, "EmoteKey", "Emote", "B", rect(1740, 298, 146, 46), rect(1740, 303, 88, 36), rect(1840, 298, 46, 46))
	keyRow(controls, CONTROLS, "SettingsKey", "Settings", "K", rect(1718, 358, 168, 46), rect(1718, 363, 110, 36), rect(1840, 358, 46, 46))
	keyRow(controls, CONTROLS, "SlideKey", "Slide", "C", rect(1762, 418, 124, 46), rect(1762, 423, 66, 36), rect(1840, 418, 46, 46))
	keyRow(controls, CONTROLS, "InspectKey", "Inspect", "V", rect(1730, 478, 156, 46), rect(1730, 483, 98, 36), rect(1840, 478, 46, 46))
	for index, y in { 577, 703, 829 } do
		local r = rect(1594, y, 300, 130)
		local btn = Instance.new("ImageButton")
		btn.Name = "Weapon" .. index .. "Btn"
		btn.BackgroundTransparency = 1
		btn.Image = ""
		btn.AutoButtonColor = false
		btn.LayoutOrder = index
		btn.ZIndex = 1
		place(btn, r, R)
		btn.Parent = s
		image("Weapon", btn, "Weapon" .. index, r, 1, { ScaleType = Enum.ScaleType.Fit })
		keycap(btn, tostring(index), rect(1838, y + 38, 48, 48), r, 2, 11, 27)
	end
end

-- Shortcuts (bottom right) ------------------------------------------------------------------------
do
	local R = rect(1399, 997, 495, 46)
	local s = section("Shortcuts", R, 1)
	keyRow(s, R, "ScoreboardKey", "Scoreboard", "TAB", rect(1399, 997, 240, 46), rect(1399, 1002, 155, 36), rect(1566, 997, 73, 46))
	keyRow(s, R, "QuickMeleeKey", "Quick Melee", "F", rect(1669, 997, 225, 46), rect(1669, 1002, 167, 36), rect(1848, 997, 46, 46))
end

-- HealthBar (bottom left): the section is the bar itself; its Fill grows from the left -------------
do
	local R = rect(30, 1018, 551, 29)
	local bar = panel("HealthBar", screen, R, SCREEN, 1, DARK, 14.4, 2.88)
	aspect(bar, R.w / R.h)
	shadow(bar, Color3.new(0, 0, 0), 0.5, 3.6, 2.88)
	local FILL = rect(30, 1018, 165.3, 29)
	local f = panel("Fill", bar, FILL, R, 1, LIME_FILL, 14.4)
	gloss(f, rect(42.96, 1023.04, 139.08, 4.32), FILL, 0.4, 2.16)
end

gui.Parent = drafts

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local unused, offAnchor, count = {}, 0, 0
for key in LAYERS do
	if not usedLayers[key] then
		table.insert(unused, key)
	end
end
table.sort(unused)
for _, d in gui:GetDescendants() do
	count += 1
	if d:IsA("GuiObject") and d.AnchorPoint ~= CENTER then
		offAnchor += 1
	end
end
return string.format("built %s (%d objects); GuiObjects not anchored at 0.5,0.5: %d; unused layers: %s",
	gui:GetFullName(), count, offAnchor, #unused == 0 and "none" or table.concat(unused, ", "))
