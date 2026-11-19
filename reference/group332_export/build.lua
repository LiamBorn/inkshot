--[[
	Figma "Splatoon UI" › Gameplay HUD › "Group 332" (node 269:6277, 1920×1080), the "Loadout 1" editor
	→ WIP place: StarterGui.UI.LoadoutEditScreen

	Every piece is a real Roblox object, so it can be edited at any time:
	  Screen.Backdrop                 ImageLabel: a dark dim over the game (in Figma a blurred screenshot
	                                  mock-up). Its Image is empty: drop any picture in.
	  Screen.Header                   "Loadout 1" (Shadow + Text TextLabels)
	  Screen.Slots.Primary / Secondary / Utility
	                                  ImageButton cards: grey face, outline, Rim, Shine, drop shadow + lime
	                                  glow; a "WeaponName" TextLabel ("Corrupted AK-47") and an empty
	                                  "Icon" ImageLabel for the weapon picture
	  Screen.Slots.Abilities          the square card, with an empty "Icon"
	  Screen.Slots.PrimaryLabel ...   the "Primary" / "Secondary" / "Utility" / "Abilities" titles
	  Screen.Buttons.FavoriteBtn, ContractsBtn, CharmsBtn, SkinsBtn, KillFxBtn
	                                  ImageButtons: "Splat" (the jelly blob) and "Icon" (the picture)
	                                  images, a "Pill" frame with its label text, and the Hover / Pressed
	                                  states (shown by the Scaler script)
	  Screen.EquipBtn                 ImageButton, empty as in Figma (a 420×77 placeholder)
	  Screen.CloseBtn                 the same layered close button as LoadoutScreen

	Scaling (mobile, console, PC): every size and position is in scale units of the 1920×1080 design;
	each section keeps its shape with a UIAspectRatioConstraint (FitWithinMaxSize) and sits on its
	screen edge; corners are UICorner scale radii. The Scaler LocalScript sizes the pixel-based parts
	to the screen: outlines (UIStroke "BaseThickness") and shadows (UIShadow "BaseBlur" /
	"BaseOffset"), and shows button Hover / Pressed layers.
	Fonts: Figma Fredoka Bold → FredokaOne at 1.155 × the Figma size (same cap height, see
	group317_export/README.md); Montserrat Black Italic → Roblox's Montserrat, Heavy, Italic.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local IMAGES = {
	Shine = "rbxassetid://98182048205516",
	CloseFace = "rbxassetid://133392463993120",
	CloseDrip = "rbxassetid://118685870774429",
	CloseIcon = "rbxassetid://123233248501590",
	CloseHover = "rbxassetid://90960534573788",
	ClosePressed = "rbxassetid://135836666309972",
}
local BUTTONS = {
	{ "FavoriteBtn", "FAVORITE", 575, { 1.712, 3.424, 130.967, 111.279 }, { 1.712, 3.424, 131.432, 111.32 },
		"rbxassetid://82438574386562", "rbxassetid://112529595885948", "rbxassetid://118570579805449", "rbxassetid://91350276230621" },
	{ "ContractsBtn", "CONTRACTS", 734, { 1.712, 5.136, 130.967, 108.711 }, { 1.712, 5.136, 131.432, 108.752 },
		"rbxassetid://121465882230292", "rbxassetid://137943160366699", "rbxassetid://81955276886938", "rbxassetid://81195936468993" },
	{ "CharmsBtn", "CHARMS", 893, { 1.712, 3.424, 130.967, 110.423 }, { 1.712, 3.424, 131.432, 110.464 },
		"rbxassetid://78786501317069", "rbxassetid://99864681543850", "rbxassetid://103490282480894", "rbxassetid://97357496629636" },
	{ "SkinsBtn", "SKINS", 1052, { 1.712, 4.28, 130.967, 109.567 }, { 1.712, 4.28, 131.432, 109.608 },
		"rbxassetid://136532073997608", "rbxassetid://109051010189903", "rbxassetid://137041398710163", "rbxassetid://87389862472136" },
	{ "KillFxBtn", "KILL FX", 1211, { 1.712, 5.136, 130.967, 108.711 }, { 1.712, 5.136, 131.432, 108.752 },
		"rbxassetid://99851917415384", "rbxassetid://121498880649976", "rbxassetid://133081162559795", "rbxassetid://76858327734368" },
}

local FACE = Color3.fromRGB(82, 82, 82)
local OUTLINE = Color3.fromRGB(10, 7, 18)
local RIM = Color3.fromRGB(204, 204, 204)
local PILL_RIM = Color3.fromRGB(216, 215, 212)
local GLOW = Color3.fromRGB(174, 238, 34)
local TITLE = Color3.fromRGB(222, 222, 222)
local BACKDROP = Color3.fromRGB(32, 32, 32)
local OUTLINE_W, RIM_W = 2.568, 2.14
local RIM_INSET, RIM_SHRINK = 2.1, 4.3
local FACE_RADIUS, RIM_RADIUS = 15.4, 13.3
local SHINE_ALPHA = 0.06
local FREDOKA = Font.fromEnum(Enum.Font.FredokaOne)
local MONTSERRAT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local FREDOKA_LINE = 1.155 -- FredokaOne line height per Figma Fredoka Bold px
local FREDOKA_NUDGE = 1.15 / 65 -- FredokaOne capitals sit this much higher per px: move the line down

local folder = StarterGui:FindFirstChild("UI")
assert(folder ~= nil, "StarterGui.UI is missing")
assert(folder:FindFirstChild("LoadoutEditScreen") == nil, "StarterGui.UI.LoadoutEditScreen already exists")
local loadoutScreen = folder:FindFirstChild("LoadoutScreen")
local scalerSource = loadoutScreen and loadoutScreen:FindFirstChild("Scaler")
assert(scalerSource ~= nil, "StarterGui.UI.LoadoutScreen.Scaler (copied as this screen's Scaler) is missing")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Group 332 (LoadoutEditScreen)")

local function designAttributes(instance: Instance, x: number, y: number, w: number, h: number)
	instance:SetAttribute("DX", x)
	instance:SetAttribute("DY", y)
	instance:SetAttribute("DW", w)
	instance:SetAttribute("DH", h)
end

local function place(item: GuiObject, x: number, y: number, w: number, h: number, pw: number, ph: number)
	item.Position = UDim2.fromScale(x / pw, y / ph)
	item.Size = UDim2.fromScale(w / pw, h / ph)
end

local function corner(parent: Instance, radius: number, w: number, h: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(math.min(radius / math.min(w, h), 0.5), 0)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, width: number, transparency: number?, contextual: boolean?): UIStroke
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
	return s
end

--[[
	A Figma drop shadow. A UIShadow is cast by the frame alone, but Figma's includes the outline, so
	`outline` (the outer UIStroke width) grows it: Spread is the total growth, half on each side.
	Several shadows on one frame: the first one created draws on top, so pass `z` (Figma's last
	effect is the top one: -1, the one below it -2, ...). UDim offsets are whole pixels: rounded.
]]
local function shadow(parent: Instance, name: string, color: Color3, transparency: number, blur: number, offset: Vector2, outline: number?, z: number?)
	local spread = 2 * (outline or 0)
	local s = Instance.new("UIShadow")
	s.Name = name
	s.Color = color
	s.Transparency = transparency
	s.BlurRadius = UDim.new(0, math.round(blur))
	s.Offset = UDim2.fromOffset(math.round(offset.X), math.round(offset.Y))
	s.Spread = UDim2.fromOffset(math.round(spread), math.round(spread))
	if z then
		s.ZIndex = z
	end
	s:SetAttribute("BaseBlur", blur)
	s:SetAttribute("BaseOffset", offset)
	s:SetAttribute("BaseSpread", spread)
	s.Parent = parent
end

local function aspect(parent: Instance, ratio: number)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.AspectType = Enum.AspectType.FitWithinMaxSize
	a.DominantAxis = Enum.DominantAxis.Width
	a.Parent = parent
end

local function shine(parent: Instance, alpha: number, radius: number, w: number, h: number)
	local image = Instance.new("ImageLabel")
	image.Name = "Shine"
	image.BackgroundTransparency = 1
	image.Image = IMAGES.Shine
	image.ImageTransparency = 1 - alpha
	image.ScaleType = Enum.ScaleType.Stretch
	image.Size = UDim2.fromScale(1, 1)
	image.ZIndex = 1
	corner(image, radius, w, h)
	image.Parent = parent
end

local function rim(parent: Instance, color: Color3, transparency: number, inset: number, radius: number, w: number, h: number)
	local frame = Instance.new("Frame")
	frame.Name = "Rim"
	frame.BackgroundTransparency = 1
	frame.ZIndex = 2
	place(frame, inset, inset, w - 2 * inset, h - 2 * inset, w, h)
	corner(frame, radius, w - 2 * inset, h - 2 * inset)
	stroke(frame, color, RIM_W, transparency)
	frame.Parent = parent
end

-- The Figma "Face" card: grey, rounded, dark outline outside, Shine at 6 %, light Rim, drop shadow + lime glow.
local function card(name: string, parent: Instance, x: number, y: number, w: number, h: number, pw: number, ph: number, z: number): ImageButton
	local item = Instance.new("ImageButton")
	item.Name = name
	item.BackgroundColor3 = FACE
	item.BackgroundTransparency = 0
	item.BorderSizePixel = 0
	item.AutoButtonColor = false
	item.Image = ""
	item.ZIndex = z
	place(item, x, y, w, h, pw, ph)
	designAttributes(item, x, y, w, h)
	corner(item, FACE_RADIUS, w, h)
	stroke(item, OUTLINE, OUTLINE_W)
	shadow(item, "DropShadow", Color3.new(0, 0, 0), 0.5, 0, Vector2.new(0, 4.28), OUTLINE_W, -2)
	shadow(item, "Glow", GLOW, 0.65, 15.41, Vector2.zero, OUTLINE_W, -1) -- on top, as in Figma
	shine(item, SHINE_ALPHA, FACE_RADIUS, w, h)
	rim(item, RIM, 0.1, RIM_INSET, RIM_RADIUS, w, h)
	item.Parent = parent
	return item
end

-- An empty picture holder: set its Image to show an item (aspect-fit). Rect in the parent's design px.
local function icon(parent: Instance, x: number, y: number, w: number, h: number, pw: number, ph: number)
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.BackgroundTransparency = 1
	image.Image = ""
	image.ScaleType = Enum.ScaleType.Fit
	image.ZIndex = 3
	place(image, x, y, w, h, pw, ph)
	image.Parent = parent
end

--[[
	A text block: a "Shadow" and a "Text" TextLabel in a container `name` whose rect (design px in a
	pw × ph parent) is one line of `lineHeight`; TextScaled keeps the size, `align` the side it grows to.
]]
local function textBlock(parent: Instance, name: string, text: string, font: Font, color: Color3, lineHeight: number, x: number, y: number, w: number, pw: number, ph: number, strokeWidth: number, shadowY: number, align: Enum.TextXAlignment, z: number)
	local block = Instance.new("Frame")
	block.Name = name
	block.BackgroundTransparency = 1
	block.ZIndex = z
	place(block, x, y, w, lineHeight, pw, ph)
	designAttributes(block, x, y, w, lineHeight)
	block.Parent = parent
	for _, spec in { { "Shadow", OUTLINE, shadowY, z }, { "Text", color, 0, z + 1 } } do
		local label = Instance.new("TextLabel")
		label.Name = spec[1]
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, spec[3] / lineHeight)
		label.Size = UDim2.fromScale(1, 1)
		label.FontFace = font
		label.Text = text
		label.TextColor3 = spec[2]
		label.TextXAlignment = align
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.TextScaled = true -- (turns TextWrapped on; never set TextWrapped = false after it)
		label.ZIndex = spec[4]
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 100
		cap.Parent = label
		stroke(label, OUTLINE, strokeWidth, 0, true)
		label.Parent = block
	end
	return block
end

-- A Figma Fredoka Bold text, centred on (cx, cy) of its Figma box, `w` wide.
local function fredokaCentred(parent: Instance, name: string, text: string, size: number, cx: number, cy: number, w: number, pw: number, ph: number, z: number)
	local line = size * FREDOKA_LINE
	return textBlock(parent, name, text, FREDOKA, TITLE, line, cx - w / 2, cy + size * FREDOKA_NUDGE - line / 2, w, pw, ph, 2.65, 1.7, Enum.TextXAlignment.Center, z)
end

------------------------------------------------------------------------------------------------
-- Screen
------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "LoadoutEditScreen"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 332 (269:6277)")

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui
local sourceText = scalerSource.Source
	:gsub("LoadoutScreen", "LoadoutEditScreen", 1)
	:gsub("%(CloseBtn%)", "(CloseBtn and the five bottom buttons)", 1)
ScriptEditorService:UpdateSourceAsync(scaler, function()
	return sourceText
end)

local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
screen.Size = UDim2.fromScale(1, 1)
designAttributes(screen, 0, 0, DW, DH)
screen.Parent = gui

local backdrop = Instance.new("ImageLabel")
backdrop.Name = "Backdrop"
backdrop.AnchorPoint = Vector2.new(0.5, 0.5)
backdrop.Position = UDim2.fromScale(0.5, 0.5)
backdrop.Size = UDim2.new(1, 240, 1, 240)
backdrop.BackgroundColor3 = BACKDROP
backdrop.BackgroundTransparency = 0.3
backdrop.BorderSizePixel = 0
backdrop.Image = ""
backdrop.ScaleType = Enum.ScaleType.Crop
backdrop.ZIndex = 0
designAttributes(backdrop, 0, 0, DW, DH)
backdrop.Parent = screen

-- Header: "Loadout 1" (Fredoka Bold 65), top centre.
do
	local size, w = 65, 700
	local line = size * FREDOKA_LINE
	local cy = 35 + 79 / 2 + size * FREDOKA_NUDGE
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.AnchorPoint = Vector2.new(0.5, 0)
	header.Position = UDim2.fromScale(960.5 / DW, (cy - line / 2) / DH)
	header.Size = UDim2.fromScale(w / DW, line / DH)
	header.ZIndex = 2
	designAttributes(header, 960.5 - w / 2, cy - line / 2, w, line)
	aspect(header, w / line)
	header.Parent = screen
	local title = textBlock(header, "Title", "Loadout 1", FREDOKA, TITLE, line, 0, 0, w, w, line, 2.65, 1.7, Enum.TextXAlignment.Center, 1)
	title.Size = UDim2.fromScale(1, 1)
	title.Position = UDim2.fromScale(0, 0)
end

-- Slots: the weapon cards, the abilities card and their titles, on the left edge.
local SLOTS = { x = 27, y = 183, w = 657, h = 752 }
local slots = Instance.new("Frame")
slots.Name = "Slots"
slots.BackgroundTransparency = 1
slots.AnchorPoint = Vector2.new(0, 0.5)
slots.Position = UDim2.fromScale(SLOTS.x / DW, (SLOTS.y + SLOTS.h / 2) / DH)
slots.Size = UDim2.fromScale(SLOTS.w / DW, SLOTS.h / DH)
slots.ZIndex = 2
designAttributes(slots, SLOTS.x, SLOTS.y, SLOTS.w, SLOTS.h)
aspect(slots, SLOTS.w / SLOTS.h)
slots.Parent = screen

for index, spec in {
	{ "Primary", 183, 575, 263 },
	{ "Secondary", 385, 575, 463 },
	{ "Utility", 583, 575.5, 663 },
} do
	local cardY = spec[2] - SLOTS.y
	local weapon = card(spec[1], slots, 0, cardY, 420, 160, SLOTS.w, SLOTS.h, 1)
	weapon.LayoutOrder = index
	-- "Corrupted AK-47": Fredoka Bold 24 at the card's top left (left-aligned so longer names fit)
	local nameSize = 23.968
	local nameLine = nameSize * FREDOKA_LINE
	textBlock(weapon, "WeaponName", "Corrupted AK-47", FREDOKA, TITLE, nameLine, 14, 9 + 14.5 + nameSize * FREDOKA_NUDGE - nameLine / 2, 392, 420, 160, 2.65, 1.7, Enum.TextXAlignment.Left, 3)
	icon(weapon, 14, 40, 392, 110, 420, 160)
	fredokaCentred(slots, spec[1] .. "Label", spec[1], 45, spec[3] - SLOTS.x, spec[4] - SLOTS.y, 240, SLOTS.w, SLOTS.h, 2)
end
do
	local abilities = card("Abilities", slots, 0, 785 - SLOTS.y, 150, 150, SLOTS.w, SLOTS.h, 1)
	abilities.LayoutOrder = 4
	icon(abilities, 15, 15, 120, 120, 150, 150)
	fredokaCentred(slots, "AbilitiesLabel", "Abilities", 45, 311.5 - SLOTS.x, 860 - SLOTS.y, 240, SLOTS.w, SLOTS.h, 2)
end

-- Buttons: Favorite, Contracts, Charms, Skins, Kill FX along the bottom centre.
local ROW = { x = 575, y = 895, w = 769.535, h = 136.959 }
local BTN_W, BTN_H = 133.535, 136.959
local PILL = { x = 6.848, y = 99.295, w = 119.839, h = 32.528 }
local buttons = Instance.new("Frame")
buttons.Name = "Buttons"
buttons.BackgroundTransparency = 1
buttons.AnchorPoint = Vector2.new(0.5, 1)
buttons.Position = UDim2.fromScale((ROW.x + ROW.w / 2) / DW, (ROW.y + ROW.h) / DH)
buttons.Size = UDim2.fromScale(ROW.w / DW, ROW.h / DH)
buttons.ZIndex = 2
designAttributes(buttons, ROW.x, ROW.y, ROW.w, ROW.h)
aspect(buttons, ROW.w / ROW.h)
buttons.Parent = screen

for index, spec in BUTTONS do
	local button = Instance.new("ImageButton")
	button.Name = spec[1]
	button.BackgroundTransparency = 1
	button.Image = ""
	button.AutoButtonColor = false
	button.LayoutOrder = index
	button.ZIndex = 1
	place(button, spec[3] - ROW.x, 0, BTN_W, BTN_H, ROW.w, ROW.h)
	designAttributes(button, spec[3], ROW.y, BTN_W, BTN_H)
	button.Parent = buttons

	local function layer(name: string, image: string, rect: { number }, z: number, visible: boolean)
		local label = Instance.new("ImageLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Image = image
		label.ScaleType = Enum.ScaleType.Stretch
		label.ZIndex = z
		label.Visible = visible
		place(label, rect[1], rect[2], rect[3], rect[4], BTN_W, BTN_H)
		label.Parent = button
	end
	layer("Splat", spec[6], spec[4], 1, true)
	layer("Icon", spec[7], { 22.256, 3.424, 89.023, 89.023 }, 2, true)

	-- Pill: dark purple gradient, outline, Shine at 5 %, light rim, the label in Montserrat Black Italic.
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	pill.BackgroundTransparency = 0.05
	pill.BorderSizePixel = 0
	pill.ZIndex = 3
	place(pill, PILL.x, PILL.y, PILL.w, PILL.h, BTN_W, BTN_H)
	corner(pill, 16.3, PILL.w, PILL.h)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Color3.fromRGB(42, 34, 70), Color3.fromRGB(21, 16, 41))
	gradient.Parent = pill
	stroke(pill, OUTLINE, OUTLINE_W)
	shadow(pill, "DropShadow", Color3.new(0, 0, 0), 0.5, 0, Vector2.new(0, 3.42), OUTLINE_W)
	shine(pill, 0.05, 16.3, PILL.w, PILL.h)
	rim(pill, PILL_RIM, 0, 2.14, 14.1, PILL.w, PILL.h)
	textBlock(pill, "Label", spec[2], MONTSERRAT, Color3.new(1, 1, 1), 17.74, 0, 6.704 + 9 - 17.74 / 2, PILL.w, PILL.w, PILL.h, 1.63, 0.9, Enum.TextXAlignment.Center, 3)
	pill.Parent = button

	layer("Hover", spec[8], spec[5], 4, false)
	layer("Pressed", spec[9], spec[5], 5, false)
end

-- EquipBtn: an empty 420×77 frame in Figma, kept as a transparent button placeholder.
local equip = Instance.new("ImageButton")
equip.Name = "EquipBtn"
equip.BackgroundTransparency = 1
equip.Image = ""
equip.AutoButtonColor = false
equip.Position = UDim2.fromScale(17 / DW, 463 / DH)
equip.Size = UDim2.fromScale(420 / DW, 77 / DH)
equip.ZIndex = 1
designAttributes(equip, 17, 463, 420, 77)
aspect(equip, 420 / 77)
equip.Parent = screen

-- CloseBtn (top right): the same layered button as LoadoutScreen's.
local CLOSE = { x = 1734, y = 47, w = 106.143, h = 109.567 }
local close = Instance.new("ImageButton")
close.Name = "CloseBtn"
close.BackgroundTransparency = 1
close.Image = ""
close.AutoButtonColor = false
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.fromScale((CLOSE.x + CLOSE.w) / DW, CLOSE.y / DH)
close.Size = UDim2.fromScale(CLOSE.w / DW, CLOSE.h / DH)
close.ZIndex = 3
designAttributes(close, CLOSE.x, CLOSE.y, CLOSE.w, CLOSE.h)
aspect(close, CLOSE.w / CLOSE.h)
close.Parent = screen
for _, layer in {
	{ "Drip", IMAGES.CloseDrip, 33.735, 53.928, 70.191, 77.039, 1, true },
	{ "Face", IMAGES.CloseFace, -23.112, -21.4, 151.511, 157.503, 2, true },
	{ "Icon", IMAGES.CloseIcon, 27.392, 26.536, 47.936, 47.936, 3, true },
	{ "Hover", IMAGES.CloseHover, -23.112, -15.408, 151.511, 157.936, 4, false },
	{ "Pressed", IMAGES.ClosePressed, -23.112, -15.408, 151.511, 157.936, 5, false },
} do
	local image = Instance.new("ImageLabel")
	image.Name = layer[1]
	image.BackgroundTransparency = 1
	image.Image = layer[2]
	image.ScaleType = Enum.ScaleType.Stretch
	image.ZIndex = layer[7]
	image.Visible = layer[8]
	place(image, layer[3], layer[4], layer[5], layer[6], CLOSE.w, CLOSE.h)
	designAttributes(image, CLOSE.x + layer[3], CLOSE.y + layer[4], layer[5], layer[6])
	image.Parent = close
end

gui.Parent = folder

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local count = 0
for _ in gui:GetDescendants() do
	count += 1
end
return "built " .. gui:GetFullName() .. " (" .. count .. " objects)"
