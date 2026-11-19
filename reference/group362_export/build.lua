--[[
	Figma "Splatoon UI" › Gameplay HUD › "Group 362" (node 398:4163, 1920×1080), the "LOADOUT 2" loadout editor
	→ WIP place: StarterGui.UI.Drafts.LoadoutEditScreen_Group362 (a draft: the game and the UI specs only use the
	ScreenGuis directly in StarterGui.UI; the live LoadoutEditScreen is untouched)

	  Screen.Header      TitleSplat (picture), Title "LOADOUT 2" (tilted 6.6°, as designed)
	  Screen.Currency    Gems / Coins: Bar > Outline, Counter, Icon (picture), AddBtn > Shine, Outline, Icon
	                     (+ picture); the gems + has StateHovered / StatePressed layers, as in Figma
	  Screen.Preview     Render: the big weapon picture (tilted 6°)
	  Screen.Slots       PrimaryBtn / SecondaryBtn / MeleeBtn cards: Splatter, Shine, Icon (the weapon picture),
	                     Outline, WeaponName; PrimaryLabel / SecondaryLabel / MeleeLabel
	  Screen.Abilities   Ability1Btn-Ability3Btn: Shine, Icon (picture), Outline; AbilitiesLabel
	  Screen.Passives    PassivesLabel "PASSIVE ABILITIES!", Passive1Btn / Passive2Btn (empty-slot glyph)
	  Screen.Kill        KillEffectLabel, KillEffectBtn (empty-slot glyph), KillIconLabel, KillIconBtn (picture)
	  Screen.Footer      BackBtn: Blob (the red jelly, picture), Label "BACK"

	Only the painted art is pictures: the title splat, the BACK jelly, the empty-slot glyph (exported from Figma),
	and the weapon / ability / kill icons and the cards' splatter texture (Figma's own source images, 512×512).
	The gem, coin and + reuse Group 367's uploads; the shine is the loadout screens' gloss texture. Cards, buttons,
	bars, rims, labels and every text are native. Every GuiObject has AnchorPoint (0.5, 0.5).
	Scaling: scale units of the 1920×1080 design; each section keeps its shape with a UIAspectRatioConstraint
	(FitWithinMaxSize) and stays centred on its design spot; DeviceSafeInsets. Outlines / shadows carry
	BaseThickness / BaseOffset / BaseSpread. The Scaler is a copy of ResultsScreen's: it also keeps one-line
	labels taller than Roblox's 100 px text limit at their size ("FitLine": the 90 px title). Fredoka Bold →
	FredokaOne at 1.155 × the Figma size.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local A = {
	TitleSplat = "rbxassetid://140468119162363",
	BackBlob = "rbxassetid://110947884487114",
	EmptyGlyph = "rbxassetid://78639802613795",
	MP5 = "rbxassetid://75771490876681",
	Pistol = "rbxassetid://133949615351011",
	Knife = "rbxassetid://137385309217446",
	Ability1 = "rbxassetid://99361237968966",
	Ability2 = "rbxassetid://129119888062121",
	Ability3 = "rbxassetid://96070814007741",
	KillIcon = "rbxassetid://132251030758664",
	Splatter = "rbxassetid://71021807497918",
	GemIcon = "rbxassetid://126468346242813", -- Group 367's
	CoinIcon = "rbxassetid://70980319228237", -- Group 367's
	Plus = "rbxassetid://77330310926614", -- Group 367's
	Shine = "rbxassetid://98182048205516", -- the gloss texture shared with the loadout screens
}

local OUTLINE = Color3.fromRGB(10, 7, 18)
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local BLUE_RIM = Color3.fromRGB(31, 147, 255)
local DARK = { { 0, Color3.fromRGB(11, 8, 22) }, { 1, Color3.fromRGB(25, 20, 48) } }
local DARK_EMPTY = { { 0, Color3.fromRGB(13, 10, 24) }, { 1, Color3.fromRGB(27, 22, 49) } }
local CARD = { { 0, Color3.fromRGB(42, 34, 70) }, { 1, Color3.fromRGB(21, 16, 41) } }
local CENTER = Vector2.new(0.5, 0.5)
local FREDOKA = { face = Font.fromEnum(Enum.Font.FredokaOne), line = 1.155, nudge = 1.15 / 65 }

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
assert(drafts:FindFirstChild("LoadoutEditScreen_Group362") == nil, "Drafts.LoadoutEditScreen_Group362 already exists")
local scalerSource = ui:FindFirstChild("ResultsScreen") and ui.ResultsScreen:FindFirstChild("Scaler")
assert(scalerSource ~= nil, "StarterGui.UI.ResultsScreen.Scaler (copied as this screen's Scaler) is missing")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Group 362 (Drafts.LoadoutEditScreen_Group362)")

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

-- A tilted item: its unrotated w × h box centred on (cx, cy), turned `degrees` clockwise (Roblox's sense).
local function placeTilted(item: GuiObject, cx: number, cy: number, w: number, h: number, degrees: number, p: Rect)
	place(item, rect(cx - w / 2, cy - h / 2, w, h), p)
	item.Rotation = degrees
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

-- A native rounded panel: white background tinted by a gradient (alpha = background transparency), outline.
local function panel(name: string, parent: Instance, r: Rect, p: Rect, z: number, keypoints, radius: number, outline: number?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = WHITE
	f.BackgroundTransparency = transparency or 0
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

-- The same as a button: an ImageButton (no image of its own) that is the panel.
local function panelButton(name: string, parent: Instance, r: Rect, p: Rect, z: number, keypoints, radius: number, outline: number, transparency: number?): ImageButton
	local b = Instance.new("ImageButton")
	b.Name = name
	b.Image = ""
	b.AutoButtonColor = false
	b.BackgroundColor3 = WHITE
	b.BackgroundTransparency = transparency or 0
	b.BorderSizePixel = 0
	b.ZIndex = z
	place(b, r, p)
	corner(b, radius, r.w, r.h)
	gradient(b, keypoints)
	stroke(b, OUTLINE, outline)
	b.Parent = parent
	return b
end

-- An inner rim: a transparent frame with a light outline.
local function rim(parent: Instance, r: Rect, p: Rect, color: Color3, transparency: number, width: number, radius: number, z: number?)
	local f = frame("Outline", parent, r, p, z or 2)
	corner(f, radius, r.w, r.h)
	stroke(f, color, width, transparency)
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

-- A hidden state layer (Figma's StateHovered / StatePressed): a rounded tint over the whole button.
local function stateLayer(name: string, parent: Instance, r: Rect, color: Color3, transparency: number, radius: number, z: number)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Visible = false
	fill(f)
	designAttributes(f, r)
	corner(f, radius, r.w, r.h)
	f.Parent = parent
	return f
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
		stroke(t, o.strokeColor or OUTLINE, o.stroke, 0, true)
	end
	return t
end

-- One line of Fredoka text over the Figma box `box`: a Frame `name` { Shadow, Text }, or one TextLabel.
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
	local r = rect(x, box.y + box.h / 2 + size * FREDOKA.nudge - line / 2, width, line)
	local z = o.z or 1
	if o.single then
		local t = label(name, value, o.color or WHITE, align, z, o)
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
gui.Name = "LoadoutEditScreen_Group362"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 362 (398:4163)")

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

-- The section labels ("PRIMARY", "KILL EFFECT"…): Fredoka 34, outline 3.8, a 2 px drop shadow.
local function sectionLabel(parent: Instance, name: string, value: string, box: Rect, p: Rect)
	return text(parent, name, value, 34, box, p, { stroke = 3.8, shadowY = 2, room = 40, z = 3 })
end

-- A square slot button (abilities, passives, kill effect / icon): dark panel, outline 4, shadow, shine, rim.
local function slotButton(parent: Instance, name: string, x: number, y: number, p: Rect, keypoints, rimColor: Color3, rimTransparency: number): ImageButton
	local r = rect(x, y, 124, 124)
	local b = panelButton(name, parent, r, p, 1, keypoints, 22, 4)
	shadow(b, BLACK, 0.5, 5, 4)
	local shine = image("Shine", b, A.Shine, r, r, 1, { ImageTransparency = 0.95, ScaleType = Enum.ScaleType.Crop })
	corner(shine, 22, 124, 124)
	rim(b, rect(x + 2, y + 2, 120, 120), r, rimColor, rimTransparency, 2, 20, 3)
	return b
end

-- Header (top left): the blue title splat and "LOADOUT 2", tilted ---------------------------------------
do
	local R = rect(54.5, 12, 500.15, 173)
	local s = section("Header", R, 2)
	image("TitleSplat", s, A.TitleSplat, rect(54.5, 12, 449.5, 173), R, 1)
	-- Figma: a 490 px wide auto-width text turned -6.6° (Figma counts anticlockwise), centred on (305.0, 95.45)
	local size, angle = 90, 6.607
	local line = size * FREDOKA.line
	local nudge = size * FREDOKA.nudge -- down in the text's own (tilted) frame
	local rad = math.rad(angle)
	local cx, cy = 305.0 - nudge * math.sin(rad), 95.45 + nudge * math.cos(rad)
	local block = Instance.new("Frame")
	block.Name = "Title"
	block.BackgroundTransparency = 1
	block.ZIndex = 2
	placeTilted(block, cx, cy, 490 + 60, line, angle, R)
	block.Parent = s
	local o: TextOptions = { stroke = 7 }
	local shadowLabel = label("Shadow", "LOADOUT 2", OUTLINE, Enum.TextXAlignment.Center, 1, o)
	fill(shadowLabel)
	shadowLabel.Position = UDim2.fromScale(0.5, 0.5 + 4 / line)
	shadowLabel.Parent = block
	local textLabel = label("Text", "LOADOUT 2", WHITE, Enum.TextXAlignment.Center, 2, o)
	fill(textLabel)
	textLabel.Parent = block
end

-- Currency (top right): gems and coins, as in Group 367 (same art, same uploads) -------------------------
do
	local R = rect(1560, 26, 330, 148)
	local s = section("Currency", R, 2)
	for index, spec in {
		{ "Gems", 26, "21,966", A.GemIcon, Color3.fromRGB(47, 212, 245),
			{ { 0, Color3.fromRGB(125, 243, 255) }, { 0.45, Color3.fromRGB(47, 212, 245) }, { 1, Color3.fromRGB(15, 155, 208) } },
			Color3.fromRGB(4, 63, 87), Color3.fromRGB(201, 251, 255), true },
		{ "Coins", 104, "2,228,879", A.CoinIcon, Color3.fromRGB(255, 210, 58),
			{ { 0, Color3.fromRGB(255, 232, 119) }, { 0.45, Color3.fromRGB(255, 210, 58) }, { 1, Color3.fromRGB(240, 165, 22) } },
			Color3.fromRGB(106, 66, 0), Color3.fromRGB(255, 246, 196), false },
	} do
		local y = spec[2]
		local r = rect(1560, y, 330, 70)
		local row = frame(spec[1], s, r, R, 1)
		row.LayoutOrder = index
		local BAR = rect(1620, y + 8, 266, 54)
		local bar = panel("Bar", row, BAR, r, 1, DARK, 27, 3)
		shadow(bar, BLACK, 0.5, 4, 3)
		rim(bar, rect(1622, y + 10, 262, 50), BAR, spec[5], 0.3, 2, 25)
		text(row, "Counter", spec[3], 30, rect(1682, y + 17, 190, 36), r, { stroke = 3.3, shadowY = 2, align = Enum.TextXAlignment.Left, z = 2 })
		image("Icon", row, spec[4], rect(1612, y + 2, 66, 66), r, 3, { ScaleType = Enum.ScaleType.Fit })
		local ADD = rect(1560, y + 12, 46, 46)
		local add = panelButton("AddBtn", row, ADD, r, 4, spec[6], 12, 3)
		shadow(add, spec[7], 0, 3, 3)
		local shine = image("Shine", add, A.Shine, ADD, ADD, 1, { ImageTransparency = 0.88, ScaleType = Enum.ScaleType.Crop })
		corner(shine, 12, 46, 46)
		rim(add, rect(1562, y + 14, 42, 42), ADD, spec[8], 0.15, 2, 10)
		image("Icon", add, A.Plus, rect(1568, y + 20, 30, 30), ADD, 3, { ScaleType = Enum.ScaleType.Fit })
		if spec[9] then
			stateLayer("StateHovered", add, ADD, WHITE, 0.84, 12, 5)
			stateLayer("StatePressed", add, ADD, BLACK, 0.76, 12, 5)
		end
	end
end

-- Preview (centre): the big weapon picture, tilted 6° ---------------------------------------------------
do
	-- the section is the picture's own 600 × 600 square (the tilt's transparent corners reach a little past it);
	-- Figma's 659 px tilted box would touch the ABILITIES label
	local R = rect(732.72, 199.7, 600, 600)
	local s = section("Preview", R, 1)
	local render = Instance.new("ImageLabel")
	render.Name = "Render"
	render.BackgroundTransparency = 1
	render.Image = A.MP5
	render.ScaleType = Enum.ScaleType.Fit
	render.ZIndex = 1
	placeTilted(render, 1032.72, 499.7, 600, 600, 6, R) -- Figma: 600 × 600 turned -6°
	render.Parent = s
end

-- Slots (left): the Primary / Secondary / Melee cards and their labels ----------------------------------
do
	local R = rect(109, 254, 544, 502)
	local s = section("Slots", R, 2)
	for index, spec in {
		{ "PrimaryBtn", 258, "MP5", A.MP5, "PrimaryLabel", "PRIMARY", 142 },
		{ "SecondaryBtn", 430, "PISTOL", A.Pistol, "SecondaryLabel", "SECONDARY", 194 },
		{ "MeleeBtn", 602, "KNIFE", A.Knife, "MeleeLabel", "MELEE", 123 },
	} do
		local y = spec[2]
		local r = rect(113, y, 320, 150)
		local card = panelButton(spec[1], s, r, R, 1, CARD, 22, 4, 0.05)
		card.LayoutOrder = index
		shadow(card, BLACK, 0.45, 6, 4)
		local splatter = image("Splatter", card, A.Splatter, r, r, 1, {
			ImageTransparency = 0.96,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromScale(256 / 320, 256 / 150), -- Figma: 512 px tiles at 50 %
		})
		corner(splatter, 22, 320, 150)
		local shine = image("Shine", card, A.Shine, r, r, 2, { ImageTransparency = 0.95, ScaleType = Enum.ScaleType.Crop })
		corner(shine, 22, 320, 150)
		if spec[1] == "MeleeBtn" then
			-- Figma: 150 × 150 turned -42°, centred on (287, 687)
			local icon = Instance.new("ImageLabel")
			icon.Name = "Icon"
			icon.BackgroundTransparency = 1
			icon.Image = spec[4]
			icon.ScaleType = Enum.ScaleType.Fit
			icon.ZIndex = 3
			placeTilted(icon, 287, 687, 150, 150, 42, r)
			icon.Parent = card
		else
			image("Icon", card, spec[4], rect(207, y + 19, 132, 132), r, 3, { ScaleType = Enum.ScaleType.Fit })
		end
		rim(card, rect(115, y + 2, 316, 146), r, WHITE, 0.86, 2, 20, 4)
		text(card, "WeaponName", spec[3], 24, rect(131, y + 10, 200, 29), r, { stroke = 2.7, shadowY = 2, align = Enum.TextXAlignment.Left, z = 5 })
		sectionLabel(s, spec[5], spec[6], rect(459, y + 50, spec[7], 41), R)
	end
end

-- Abilities (bottom left): three ability buttons and their label ----------------------------------------
do
	local R = rect(109, 778, 600, 132)
	local s = section("Abilities", R, 2)
	for index, spec in { { 113, A.Ability1 }, { 257, A.Ability2 }, { 401, A.Ability3 } } do
		local x = spec[1]
		local b = slotButton(s, "Ability" .. index .. "Btn", x, 782, R, DARK, BLUE_RIM, 0.2)
		b.LayoutOrder = index
		image("Icon", b, spec[2], rect(x + 14, 796, 96, 96), rect(x, 782, 124, 124), 2, { ScaleType = Enum.ScaleType.Fit })
	end
	sectionLabel(s, "AbilitiesLabel", "ABILITIES", rect(559, 822, 150, 41), R)
end

-- Passives (bottom centre): "PASSIVE ABILITIES!" and two empty slots -------------------------------------
do
	local R = rect(814, 876, 297, 182)
	local s = section("Passives", R, 2)
	sectionLabel(s, "PassivesLabel", "PASSIVE ABILITIES!", rect(814, 876, 292, 41), R)
	for index, x in { 819, 983 } do
		local b = slotButton(s, "Passive" .. index .. "Btn", x, 930, R, DARK_EMPTY, WHITE, 0.88)
		b.LayoutOrder = index
		image("Icon", b, A.EmptyGlyph, rect(x + 25, 955, 74, 74), rect(x, 930, 124, 124), 2, { ImageTransparency = 0.45, ScaleType = Enum.ScaleType.Fit })
	end
end

-- Kill (right): kill effect (empty) and kill icon, with their labels ------------------------------------
do
	local R = rect(1440, 614, 381, 292)
	local s = section("Kill", R, 2)
	sectionLabel(s, "KillEffectLabel", "KILL EFFECT", rect(1440, 658, 202, 41), R)
	local effect = slotButton(s, "KillEffectBtn", 1693, 618, R, DARK_EMPTY, WHITE, 0.88)
	image("Icon", effect, A.EmptyGlyph, rect(1718, 643, 74, 74), rect(1693, 618, 124, 124), 2, { ImageTransparency = 0.45, ScaleType = Enum.ScaleType.Fit })
	sectionLabel(s, "KillIconLabel", "KILL ICON", rect(1484, 818, 153, 41), R)
	local icon = slotButton(s, "KillIconBtn", 1693, 778, R, DARK, BLUE_RIM, 0.2)
	image("Icon", icon, A.KillIcon, rect(1707, 792, 96, 96), rect(1693, 778, 124, 124), 2, { ScaleType = Enum.ScaleType.Fit })
end

-- Footer (bottom left): the red BACK jelly ---------------------------------------------------------------
do
	local R = rect(78.5, 962.5, 312, 97)
	local s = section("Footer", R, 2)
	local back = Instance.new("ImageButton")
	back.Name = "BackBtn"
	back.Image = ""
	back.AutoButtonColor = false
	back.BackgroundTransparency = 1
	back.ZIndex = 1
	place(back, R, R)
	back.Parent = s
	image("Blob", back, A.BackBlob, R, R, 1)
	text(back, "Label", "BACK", 45, rect(178, 984, 114, 54), R, { stroke = 3.3, shadowY = 2, room = 60, z = 2 })
end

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
