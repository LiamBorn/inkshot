-- wf-range (2026-11-04): builds StarterGui.UI.GunPreviewScreen.Range, the Test Range HUD (PLAN §5f HUD, preview/range.js).
-- Run inline in Edit. Re-running replaces the frame. ART: picture ids from wf-import (FinalWeapons pieces); an empty id =
-- a plain shape in the same colour (rounded frame), so the HUD works before the art arrives. Board = 1920 x 1080 design px.
local ART = {
	Panel = "", -- Panel Right (the dark jagged stat panel), WHITE silhouette tinted #151515
	Ribbon = "", -- the red ribbon, WHITE silhouette tinted #EF4A6B
	Back = "", -- the red BACK shape (EXIT), WHITE silhouette tinted #FF3D5E
	NameTag = "", -- the cyan name tag with its arrow, WHITE silhouette tinted #3ADCD8
	Tab = "", -- the tab shape (the rarity chip), WHITE silhouette tinted by the rarity
	Test = "", -- the TEST shape (BUY), WHITE silhouette tinted #49F365
	Coin = "rbxassetid://93848657319439", -- the lobby's coin icon
	Splat = "rbxassetid://100490368720940", -- a white splat (InkSplatterScreen Splat1): the click splats
}
local C = {
	Red = Color3.fromHex("FF3D5E"),
	Ribbon = Color3.fromHex("EF4A6B"),
	Panel = Color3.fromHex("151515"),
	Name = Color3.fromHex("3ADCD8"),
	Green = Color3.fromHex("49F365"),
	White = Color3.new(1, 1, 1),
	Dark = Color3.fromHex("151515"),
	Ink = Color3.fromHex("34D3EE"),
}
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Regular)
local BUILDER = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local K = 1.155 -- Figma px -> Roblox TextSize (the importer's FredokaOne factor)

local gui = game.StarterGui.UI.GunPreviewScreen
local old = gui:FindFirstChild("Range")
if old then old:Destroy() end

local function frame(name, parent, x, y, w, h, props)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	for k, v in props or {} do f[k] = v end
	f.Parent = parent
	return f
end
local function text(name, parent, value, x, y, w, h, size, color, align, props)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	t.Size = UDim2.fromOffset(w, h)
	t.BackgroundTransparency = 1
	t.FontFace = FONT
	t.Text = value
	t.TextSize = size
	t.TextColor3 = color or C.White
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	t.TextYAlignment = Enum.TextYAlignment.Center
	for k, v in props or {} do t[k] = v end
	t.Parent = parent
	return t
end
-- a shadowed label: a dark copy under it (the preview's text-shadow 0 Npx 0 rgba(0,0,0,a))
local function shadowed(name, parent, value, x, y, w, h, size, align, drop, alpha)
	local s = text(name .. "Shadow", parent, value, x, y + drop, w, h, size, Color3.new(0, 0, 0), align, { TextTransparency = 1 - alpha })
	local t = text(name, parent, value, x, y, w, h, size, C.White, align)
	t.ZIndex = s.ZIndex + 1
	return t, s
end
-- a shape: the art (a white silhouette tinted) or a plain rounded frame of the same colour
local function shape(name, parent, art, color, x, y, w, h, corner)
	local piece
	if art ~= nil and art ~= "" then
		piece = Instance.new("ImageLabel")
		piece.Image = art
		piece.ImageColor3 = color
		piece.ScaleType = Enum.ScaleType.Stretch
		piece.BackgroundTransparency = 1
	else
		piece = Instance.new("Frame")
		piece.BackgroundColor3 = color
		piece.BackgroundTransparency = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, corner or 10)
		c.Parent = piece
	end
	piece.Name = name
	piece.BorderSizePixel = 0
	piece.AnchorPoint = Vector2.new(0.5, 0.5)
	piece.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	piece.Size = UDim2.fromOffset(w, h)
	piece:SetAttribute("Shape", true)
	piece.Parent = parent
	return piece
end
local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = r or UDim.new(0.5, 0)
	c.Parent = parent
	return c
end
local function stroke(parent, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local root = Instance.new("Frame")
root.Name = "Range"
root.Size = UDim2.fromScale(1, 1)
root.Position = UDim2.fromScale(0.5, 0.5)
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.BackgroundTransparency = 1
root.Visible = false
root.ZIndex = 1
root:SetAttribute("Version", "Range1")
root:SetAttribute("Note", "Test Range HUD (FinalWeapons PLAN §5f, wf-range 2026-11-04): bound by LobbyController.Showroom.Range.Hud; built by reference/final_weapons/build/range/hud_build.lua")
root.Parent = gui

-- the scope view (under everything): a dark ring around a clear circle (a huge stroke round a round hole)
local scope = Instance.new("Frame")
scope.Name = "Scope"
scope.Size = UDim2.fromScale(1, 1)
scope.Position = UDim2.fromScale(0.5, 0.5)
scope.AnchorPoint = Vector2.new(0.5, 0.5)
scope.BackgroundTransparency = 1
scope.Visible = false
scope.Parent = root
local hole = Instance.new("Frame")
hole.Name = "Hole"
hole.AnchorPoint = Vector2.new(0.5, 0.5)
hole.Position = UDim2.fromScale(0.5, 0.5)
hole.Size = UDim2.fromScale(0.667, 0.667)
hole.BackgroundTransparency = 1
hole.Parent = scope
local holeAspect = Instance.new("UIAspectRatioConstraint")
holeAspect.AspectRatio = 1
holeAspect.DominantAxis = Enum.DominantAxis.Height
holeAspect.Parent = hole
corner(hole)
local vignette = stroke(hole, Color3.fromRGB(10, 12, 18), 2400, 0.08)
vignette.Name = "Vignette"
local rim = Instance.new("Frame")
rim.Name = "Rim"
rim.AnchorPoint = Vector2.new(0.5, 0.5)
rim.Position = UDim2.fromScale(0.5, 0.5)
rim.Size = UDim2.fromScale(1, 1)
rim.BackgroundTransparency = 1
rim.Parent = hole
corner(rim)
stroke(rim, Color3.fromRGB(10, 12, 18), 6, 0)
for _, spec in { { "LineH", UDim2.fromScale(0.94, 0), UDim2.new(0.94, 0, 0, 2) }, { "LineV", UDim2.fromScale(0, 0.94), UDim2.new(0, 2, 0.94, 0) } } do
	local line = Instance.new("Frame")
	line.Name = spec[1]
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.Size = spec[3]
	line.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	line.BackgroundTransparency = 0.25
	line.BorderSizePixel = 0
	line.Parent = hole
end

-- the board: 1920 x 1080 design px, centred, scaled by the binder (min(W / 1920, H / 1080))
local board = frame("Board", root, 0, 0, 1920, 1080)
board.Position = UDim2.fromScale(0.5, 0.5)
local scale = Instance.new("UIScale")
scale.Name = "Scale"
scale.Parent = board

-- TEST RANGE (like CUSTOMIZATION), the rarity chip, your cyan name tag, the status line
shadowed("Title", board, "TEST RANGE", 51, 46, 600, 62, math.floor(50.9 * K + 0.5), Enum.TextXAlignment.Left, 4, 0.25)
local chip = frame("Chip", board, 51, 118, 150, 46)
shape("Fill", chip, ART.Tab, Color3.fromHex("BC01F5"), 0, 0, 150, 46, 8)
shadowed("Label", chip, "EPIC", 0, 0, 150, 46, math.floor(20 * K + 0.5), Enum.TextXAlignment.Center, 2, 0.35)
local tag = frame("NameTag", board, 211, 104, 230, 76.7)
local tagShape = shape("Shape", tag, ART.NameTag, C.Name, 0, 0, 230, 76.7, 12)
if not tagShape:IsA("ImageLabel") then
	stroke(tagShape, C.White, 3)
end
text("Label", tag, "Ink Sniper", 12, 23, 200, 35, math.floor(28 * K + 0.5), C.Dark, Enum.TextXAlignment.Center, { TextScaled = false })
shadowed("Status", board, "TRY BEFORE YOU BUY", 51, 176, 700, 30, math.floor(22 * K + 0.5), Enum.TextXAlignment.Left, 2, 0.35)

-- the DPS meter: your Panel Right with three ribbons (top-right)
local meter = frame("Meter", board, 1676, 34, 230, 304)
local panel = shape("Panel", meter, ART.Panel, C.Panel, 0, 0, 230, 304, 14)
panel.BackgroundTransparency = if panel:IsA("Frame") then 0.06 else 1
for j, label in { "DAMAGE PER SECOND", "TOTAL DAMAGE", "HEADSHOTS" } do
	local y = 12 + (j - 1) * 96
	local row = frame("Row" .. j, meter, 0, y, 230, 100)
	shadowed("Value", row, "0", -5, 8, 240, 52, math.floor(44 * K + 0.5), Enum.TextXAlignment.Center, 3, 0.3)
	local ribbon = frame("Ribbon", row, 22, 58, 197, 40, { Rotation = -2.5 })
	local ribbonShape = shape("Shape", ribbon, ART.Ribbon, C.Ribbon, 0, 0, 197, 40, 4)
	if not ribbonShape:IsA("ImageLabel") then
		stroke(ribbonShape, C.White, 2.4)
	end
	text("Label", ribbon, label, 0, 0, 197, 40, math.floor(14 * K + 0.5), C.White, Enum.TextXAlignment.Center)
end

-- the key bar (bottom centre): filled by the binder per device (a template chip kept hidden)
local keys = frame("Keys", board, 360, 1080 - 64, 1200, 44)
local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Horizontal
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.Padding = UDim.new(0, 26)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = keys
local template = Instance.new("Frame")
template.Name = "KeyTemplate"
template.BackgroundTransparency = 1
template.AutomaticSize = Enum.AutomaticSize.X
template.Size = UDim2.fromOffset(0, 40)
template.Visible = false
template.Parent = keys
local tlist = Instance.new("UIListLayout")
tlist.FillDirection = Enum.FillDirection.Horizontal
tlist.VerticalAlignment = Enum.VerticalAlignment.Center
tlist.Padding = UDim.new(0, 10)
tlist.SortOrder = Enum.SortOrder.LayoutOrder
tlist.Parent = template
local keyBox = Instance.new("TextLabel")
keyBox.Name = "Key"
keyBox.LayoutOrder = 1
keyBox.AutomaticSize = Enum.AutomaticSize.X
keyBox.Size = UDim2.fromOffset(34, 34)
keyBox.BackgroundColor3 = C.Dark
keyBox.FontFace = BUILDER
keyBox.TextSize = 17
keyBox.TextColor3 = C.White
keyBox.Text = "LMB"
keyBox.Parent = template
corner(keyBox, UDim.new(0, 6))
stroke(keyBox, C.White, 2)
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 8)
pad.PaddingRight = UDim.new(0, 8)
pad.Parent = keyBox
local keyLabel = Instance.new("TextLabel")
keyLabel.Name = "Label"
keyLabel.LayoutOrder = 2
keyLabel.AutomaticSize = Enum.AutomaticSize.X
keyLabel.Size = UDim2.fromOffset(0, 34)
keyLabel.BackgroundTransparency = 1
keyLabel.FontFace = FONT
keyLabel.TextSize = 24
keyLabel.TextColor3 = C.White
keyLabel.Text = "Fire"
keyLabel.Parent = template
local keyShadow = Instance.new("UIStroke")
keyShadow.Color = Color3.new(0, 0, 0)
keyShadow.Thickness = 1.5
keyShadow.Transparency = 0.55
keyShadow.Parent = keyLabel

-- EXIT (your red BACK shape, bottom-left) and BUY (bottom-right, a locked item)
local function button(name, x, y, w, h, art, color, label, size)
	local b = Instance.new("ImageButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	b.Size = UDim2.fromOffset(w, h)
	b.BackgroundTransparency = 1
	b.Image = ""
	b.AutoButtonColor = false
	b.Parent = board
	local splat = Instance.new("ImageLabel")
	splat.Name = "Splat"
	splat.AnchorPoint = Vector2.new(0.5, 0.5)
	splat.Position = UDim2.fromOffset(0.075 * h, h / 2)
	splat.Size = UDim2.fromOffset(1.43 * h, 1.43 * h)
	splat.Rotation = 9
	splat.BackgroundTransparency = 1
	splat.Image = ART.Splat
	splat.ImageColor3 = color
	splat.ImageTransparency = 1
	splat.ZIndex = 0
	splat.Parent = b
	shape("Shape", b, art, color, 0, 0, w, h, 12)
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = b
	local t = text("Label", b, label, 0, 0, w, h, size, C.White, Enum.TextXAlignment.Center)
	t.ZIndex = 3
	return b
end
button("Exit", 17, 1080 - 110, 265.29, 83.47, ART.Back, C.Red, "EXIT", math.floor(40 * K + 0.5))
local buy = button("Buy", 1920 - 300, 1080 - 116, 260, 84, ART.Test, C.Green, "3,000", math.floor(38 * K + 0.5))
buy.Label.Position = UDim2.fromOffset(130 + 24, 42)
local coin = Instance.new("ImageLabel")
coin.Name = "Coin"
coin.AnchorPoint = Vector2.new(0.5, 0.5)
coin.Position = UDim2.fromOffset(60, 42)
coin.Size = UDim2.fromOffset(40, 40)
coin.BackgroundTransparency = 1
coin.Image = ART.Coin
coin.ZIndex = 3
coin.Parent = buy
buy.Visible = false
-- a short line over BUY (Not enough coins / BUYING... / OWNED!)
shadowed("Notice", board, "", 1920 - 520, 1080 - 160, 480, 34, math.floor(22 * K + 0.5), Enum.TextXAlignment.Right, 2, 0.35)

-- the crosshair (screen centre): a dark ring, the charge dots (the sniper's charge ring), four ticks, a dot
local cross = Instance.new("Frame")
cross.Name = "Crosshair"
cross.AnchorPoint = Vector2.new(0.5, 0.5)
cross.Position = UDim2.fromScale(0.5, 0.5)
cross.Size = UDim2.fromOffset(120, 120)
cross.BackgroundTransparency = 1
cross.Parent = root
local crossScale = Instance.new("UIScale")
crossScale.Name = "Scale"
crossScale.Parent = cross
local ring = Instance.new("Frame")
ring.Name = "Ring"
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.fromScale(0.5, 0.5)
ring.Size = UDim2.fromOffset(68, 68)
ring.BackgroundTransparency = 1
ring.Parent = cross
corner(ring)
stroke(ring, Color3.new(0, 0, 0), 7, 0.65)
local dots = Instance.new("Frame")
dots.Name = "Charge"
dots.AnchorPoint = Vector2.new(0.5, 0.5)
dots.Position = UDim2.fromScale(0.5, 0.5)
dots.Size = UDim2.fromOffset(120, 120)
dots.BackgroundTransparency = 1
dots.Visible = false
dots.Parent = cross
for i = 1, 24 do
	local a = (i - 1) / 24 * math.pi * 2
	local d = Instance.new("Frame")
	d.Name = string.format("Dot%02d", i)
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.fromOffset(60 + 34 * math.sin(a), 60 - 34 * math.cos(a))
	d.Size = UDim2.fromOffset(7, 7)
	d.BackgroundColor3 = C.Ink
	d.BackgroundTransparency = 1
	d.BorderSizePixel = 0
	d.Parent = dots
	corner(d)
end
for _, t in { { "TickN", 60, 20 }, { "TickS", 60, 100 }, { "TickW", 20, 60 }, { "TickE", 100, 60 } } do
	local vertical = t[1] == "TickN" or t[1] == "TickS"
	local tick = Instance.new("Frame")
	tick.Name = t[1]
	tick.AnchorPoint = Vector2.new(0.5, 0.5)
	tick.Position = UDim2.fromOffset(t[2], t[3])
	tick.Size = if vertical then UDim2.fromOffset(4, 12) else UDim2.fromOffset(12, 4)
	tick.BackgroundColor3 = C.White
	tick.BorderSizePixel = 0
	tick.Parent = cross
	corner(tick)
	stroke(tick, Color3.new(0, 0, 0), 1, 0.5)
end
local dot = Instance.new("Frame")
dot.Name = "Dot"
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(7, 7)
dot.BackgroundColor3 = C.White
dot.BorderSizePixel = 0
dot.Parent = cross
corner(dot)
stroke(dot, Color3.new(0, 0, 0), 1, 0.5)

-- touch: a move stick (left) and the buttons (right); shown on touch devices only
local touch = Instance.new("Frame")
touch.Name = "Touch"
touch.Size = UDim2.fromScale(1, 1)
touch.Position = UDim2.fromScale(0.5, 0.5)
touch.AnchorPoint = Vector2.new(0.5, 0.5)
touch.BackgroundTransparency = 1
touch.Visible = false
touch.Parent = root
local stick = Instance.new("Frame")
stick.Name = "Stick"
stick.AnchorPoint = Vector2.new(0.5, 0.5)
stick.Position = UDim2.fromOffset(170, 600)
stick.Size = UDim2.fromOffset(170, 170)
stick.BackgroundColor3 = C.Dark
stick.BackgroundTransparency = 0.55
stick.Visible = false
stick.Parent = touch
corner(stick)
stroke(stick, C.White, 3, 0.35)
local knob = Instance.new("Frame")
knob.Name = "Knob"
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Position = UDim2.fromScale(0.5, 0.5)
knob.Size = UDim2.fromOffset(70, 70)
knob.BackgroundColor3 = C.White
knob.BackgroundTransparency = 0.15
knob.Parent = stick
corner(knob)
local function touchButton(name, label, xFromRight, yFromBottom, size, color)
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(1, -xFromRight, 1, -yFromBottom)
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = color or C.Dark
	b.BackgroundTransparency = 0.25
	b.FontFace = FONT
	b.Text = label
	b.TextSize = math.floor(size * 0.3)
	b.TextColor3 = C.White
	b.AutoButtonColor = false
	b.Parent = touch
	corner(b)
	stroke(b, C.White, 3, 0.2)
	return b
end
touchButton("FireBtn", "FIRE", 130, 150, 120, C.Red)
touchButton("ZoomBtn", "ZOOM", 255, 230, 76)
touchButton("JumpBtn", "JUMP", 120, 290, 86)
touchButton("GrenadeBtn", "G", 255, 120, 70)
touchButton("AbilityBtn", "X", 330, 175, 70)
touchButton("ReloadBtn", "R", 350, 85, 62)
touchButton("ResetBtn", "T", 60, 400, 56)

-- a short full-screen tint (the purchase moment, in the rarity colour)
local flash = Instance.new("Frame")
flash.Name = "Flash"
flash.Size = UDim2.fromScale(1, 1)
flash.Position = UDim2.fromScale(0.5, 0.5)
flash.AnchorPoint = Vector2.new(0.5, 0.5)
flash.BackgroundColor3 = C.White
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.ZIndex = 10
flash.Parent = root

local n = 0
for _ in root:GetDescendants() do n += 1 end
return "Range HUD built: " .. n .. " instances"
