--[[
	Figma "Splatoon UI" › Gameplay HUD › "Group 326" (node 269:5897, 1920×1080) together with the four
	slot rows laid over it, "Group 328" – "Group 331" (269:6189, 269:6190, 269:6219, 269:6248)
	→ WIP place: StarterGui.UI.LoadoutScreen

	Every piece is a real Roblox object, so it can be edited at any time:
	  Screen.Backdrop              ImageLabel: a dark dim over the game (in Figma a blurred screenshot
	                               mock-up). Its Image is empty: drop any picture in.
	  Screen.Loadouts.Loadout1-4   one row each:
	    Panel                      the card: (82,82,82), 2.6 px dark outline, light inner Rim, Shine
	                               gloss, black drop shadow + lime glow (UIShadow)
	      WideSlot1-2, Slot1-5     ImageButtons in the same style, each with an empty "Icon" ImageLabel
	                               (aspect-fit, 80 % of the slot) for an item picture
	    EditBtn                    ImageButton with the "EDIT" label (Shadow + Text TextLabels)
	  Screen.EquipBtn              ImageButton, empty as in Figma (a 420×77 placeholder)
	  Screen.CloseBtn              ImageButton built from layered images: Drip, Face, Icon, and the
	                               Hover / Pressed states (shown by the Scaler script)

	Scaling (mobile, console, PC): every size and position is in scale units of the 1920×1080 design;
	each section keeps its shape with a UIAspectRatioConstraint (FitWithinMaxSize) and sits on its
	screen edge; corners are UICorner scale radii. The Scaler LocalScript sizes the pixel-based parts
	to the screen: outlines (UIStroke "BaseThickness") and shadows (UIShadow "BaseBlur" /
	"BaseOffset").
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

local FACE = Color3.fromRGB(82, 82, 82)
local OUTLINE = Color3.fromRGB(10, 7, 18)
local RIM = Color3.fromRGB(204, 204, 204)
local GLOW = Color3.fromRGB(174, 238, 34)
local BACKDROP = Color3.fromRGB(32, 32, 32) -- the Figma backdrop's median colour
local OUTLINE_W, RIM_W = 2.568, 2.14
local RIM_INSET, RIM_SHRINK = 2.1, 4.3
local FACE_RADIUS, RIM_RADIUS = 15.4, 13.3
local SHINE_ALPHA = 0.06
-- Figma Fredoka Bold 35 px ≈ a FredokaOne line of 1.155 × 35 (same cap height; see group317_export/README.md)
local EDIT_LINE = 35 * 1.155
local EDIT_SHADOW = 0.856 -- the label's drop shadow, design px down

local SCALER_SOURCE = [==[-- Keeps the LoadoutScreen's pixel-based values in proportion to the screen. The layout is scale-based
-- (a UIAspectRatioConstraint per section, UICorner scale radii), so it already fits PC, mobile, tablet
-- and console; outlines and shadows are pixels, so they are scaled here from the values authored at
-- 1920x1080: UIStroke "BaseThickness", UIShadow "BaseBlur", "BaseOffset" and "BaseSpread".
-- Buttons with Hover / Pressed layers (CloseBtn) show them while hovered / pressed.
local gui = script.Parent
local DW = gui:GetAttribute("DesignWidth") or 1920
local DH = gui:GetAttribute("DesignHeight") or 1080

local function factor()
	local size = gui.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	return math.min(size.X / DW, size.Y / DH)
end

local function apply(item, f)
	if item:IsA("UIStroke") then
		local base = item:GetAttribute("BaseThickness")
		if type(base) == "number" then
			item.Thickness = math.max(base * f, base > 0 and 0.75 or 0)
		end
	elseif item:IsA("UIShadow") then
		-- UDim offsets are whole pixels (Roblox truncates), so round them
		local blur = item:GetAttribute("BaseBlur")
		if type(blur) == "number" then
			item.BlurRadius = UDim.new(0, math.round(blur * f))
		end
		local offset = item:GetAttribute("BaseOffset")
		if typeof(offset) == "Vector2" then
			item.Offset = UDim2.fromOffset(math.round(offset.X * f), math.round(offset.Y * f))
		end
		local spread = item:GetAttribute("BaseSpread")
		if type(spread) == "number" then
			item.Spread = UDim2.fromOffset(math.round(spread * f), math.round(spread * f))
		end
	end
end

local function applyAll()
	local f = factor()
	for _, item in ipairs(gui:GetDescendants()) do
		apply(item, f)
	end
end

local function wireStates(button)
	if not button:IsA("GuiButton") then
		return
	end
	local hover = button:FindFirstChild("Hover")
	local pressed = button:FindFirstChild("Pressed")
	if hover == nil and pressed == nil then
		return
	end
	local function show(isHover, isPressed)
		if hover then
			hover.Visible = isHover and not isPressed
		end
		if pressed then
			pressed.Visible = isPressed
		end
	end
	button.MouseEnter:Connect(function()
		show(true, false)
	end)
	button.MouseLeave:Connect(function()
		show(false, false)
	end)
	button.MouseButton1Down:Connect(function()
		show(true, true)
	end)
	button.MouseButton1Up:Connect(function()
		show(true, false)
	end)
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyAll)
gui.DescendantAdded:Connect(function(item)
	apply(item, factor())
end)
applyAll()
for _, item in ipairs(gui:GetDescendants()) do
	wireStates(item)
end
]==]

local folder = StarterGui:FindFirstChild("UI")
assert(folder ~= nil, "StarterGui.UI is missing")
assert(folder:FindFirstChild("LoadoutScreen") == nil, "StarterGui.UI.LoadoutScreen already exists")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Group 326 (LoadoutScreen)")

local function designAttributes(instance: Instance, x: number, y: number, w: number, h: number)
	instance:SetAttribute("DX", x)
	instance:SetAttribute("DY", y)
	instance:SetAttribute("DW", w)
	instance:SetAttribute("DH", h)
end

-- A child rect (design px, from the parent's top-left) in scale units of a pw × ph parent.
local function place(item: GuiObject, x: number, y: number, w: number, h: number, pw: number, ph: number)
	item.Position = UDim2.fromScale(x / pw, y / ph)
	item.Size = UDim2.fromScale(w / pw, h / ph)
end

-- Corners as a scale radius (of the shorter side), so they scale with the screen.
local function corner(parent: Instance, radius: number, w: number, h: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radius / math.min(w, h), 0)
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

--[[
	The Figma "Face" style shared by the card, the slots and the EDIT button: grey fill, rounded, dark
	outline outside, a Shine gloss image at 6 %, and a light Rim stroke 2.1 px in from the edge.
	(x, y, w, h) is its rect in the parent's design px (pw × ph).
]]
local function face(className: string, name: string, parent: Instance, x: number, y: number, w: number, h: number, pw: number, ph: number, z: number): GuiObject
	local item = Instance.new(className) :: GuiObject
	item.Name = name
	item.BackgroundColor3 = FACE
	item.BackgroundTransparency = 0
	item.BorderSizePixel = 0
	item.ZIndex = z
	if item:IsA("GuiButton") then
		item.AutoButtonColor = false
	end
	if item:IsA("ImageButton") then
		item.Image = ""
	end
	place(item, x, y, w, h, pw, ph)
	designAttributes(item, x, y, w, h)
	corner(item, FACE_RADIUS, w, h)
	stroke(item, OUTLINE, OUTLINE_W)

	local shine = Instance.new("ImageLabel")
	shine.Name = "Shine"
	shine.BackgroundTransparency = 1
	shine.Image = IMAGES.Shine
	shine.ImageTransparency = 1 - SHINE_ALPHA
	shine.ScaleType = Enum.ScaleType.Stretch
	shine.Size = UDim2.fromScale(1, 1)
	shine.ZIndex = 1
	corner(shine, FACE_RADIUS, w, h)
	shine.Parent = item

	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.BackgroundTransparency = 1
	rim.ZIndex = 2
	place(rim, RIM_INSET, RIM_INSET, w - RIM_SHRINK, h - RIM_SHRINK, w, h)
	corner(rim, RIM_RADIUS, w - RIM_SHRINK, h - RIM_SHRINK)
	stroke(rim, RIM, RIM_W, 0.1)
	rim.Parent = item

	item.Parent = parent
	return item
end

-- An empty picture holder in a slot: set its Image to show an item (aspect-fit, 80 % of the slot).
local function icon(slot: Instance)
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.BackgroundTransparency = 1
	image.Image = ""
	image.ScaleType = Enum.ScaleType.Fit
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(0.8, 0.8)
	image.ZIndex = 3
	image.Parent = slot
end

local function editLabel(button: GuiObject, h: number)
	local label = Instance.new("Frame")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, EDIT_LINE / h)
	label.ZIndex = 3
	label.Parent = button
	for _, spec in { { "Shadow", OUTLINE, EDIT_SHADOW, 3 }, { "Text", Color3.new(1, 1, 1), 0, 4 } } do
		local text = Instance.new("TextLabel")
		text.Name = spec[1]
		text.BackgroundTransparency = 1
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Position = UDim2.fromScale(0.5, 0.5 + spec[3] / EDIT_LINE)
		text.Size = UDim2.fromScale(1, 1)
		text.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		text.Text = "EDIT"
		text.TextColor3 = spec[2]
		text.TextScaled = true -- (turns TextWrapped on; never set TextWrapped = false after it)
		text.ZIndex = spec[4]
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 100
		cap.Parent = text
		stroke(text, OUTLINE, 2, 0, true)
		text.Parent = label
	end
end

------------------------------------------------------------------------------------------------
-- Screen
------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "LoadoutScreen"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 326 (269:5897) + Groups 328-331")

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui
ScriptEditorService:UpdateSourceAsync(scaler, function()
	return SCALER_SOURCE
end)

local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
screen.Size = UDim2.fromScale(1, 1)
designAttributes(screen, 0, 0, DW, DH)
screen.Parent = gui

-- Backdrop: covers the whole screen (past the device insets) and dims the game behind.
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

-- The four slot rows (Figma Groups 328-331), one section on the left edge.
local LIST = { x = 66, y = 123, w = 481, h = 833 }
local loadouts = Instance.new("Frame")
loadouts.Name = "Loadouts"
loadouts.BackgroundTransparency = 1
loadouts.AnchorPoint = Vector2.new(0, 0.5)
loadouts.Position = UDim2.fromScale(LIST.x / DW, (LIST.y + LIST.h / 2) / DH)
loadouts.Size = UDim2.fromScale(LIST.w / DW, LIST.h / DH)
loadouts.ZIndex = 2
designAttributes(loadouts, LIST.x, LIST.y, LIST.w, LIST.h)
aspect(loadouts, LIST.w / LIST.h)
loadouts.Parent = screen

local ROW_W, ROW_H = 481, 160
local PANEL_W, PANEL_H = 325, 160
for index, rowY in { 123, 342, 569, 796 } do
	local row = Instance.new("Frame")
	row.Name = "Loadout" .. index
	row.BackgroundTransparency = 1
	row.LayoutOrder = index
	place(row, 0, rowY - LIST.y, ROW_W, ROW_H, LIST.w, LIST.h)
	designAttributes(row, LIST.x, rowY, ROW_W, ROW_H)
	row.Parent = loadouts

	local panel = face("Frame", "Panel", row, 0, 0, PANEL_W, PANEL_H, ROW_W, ROW_H, 1)
	shadow(panel, "DropShadow", Color3.new(0, 0, 0), 0.5, 0, Vector2.new(0, 4.28), OUTLINE_W, -2)
	shadow(panel, "Glow", GLOW, 0.65, 15.41, Vector2.zero, OUTLINE_W, -1) -- on top, as in Figma
	for slot = 1, 2 do
		local wide = face("ImageButton", "WideSlot" .. slot, panel, 17 + 150 * (slot - 1), 13, 140, 62, PANEL_W, PANEL_H, 3)
		icon(wide)
	end
	for slot = 1, 5 do
		local small = face("ImageButton", "Slot" .. slot, panel, 17 + 60 * (slot - 1), 93, 50, 50, PANEL_W, PANEL_H, 3)
		icon(small)
	end

	local edit = face("ImageButton", "EditBtn", row, 341, 49, 140, 62, ROW_W, ROW_H, 2)
	editLabel(edit, 62)
end

-- CloseBtn (top right): the Figma button as layered images, placed from the export bounds.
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
