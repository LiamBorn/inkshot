--!nocheck
--[[
	Figma "Splatoon UI" › Gameplay HUD › "Group 317" (node 256:146, 1920×1080), the weapon shop
	→ WIP place: StarterGui.UI.WeaponShopScreen
	(build.lua is generated from build_template.lua by gen_build.py; edit those, not build.lua)

	Every Figma layer is its own Roblox object, so all of it can be edited at any time:
	  Screen.Backdrop        ImageLabel: a dark dim over the game (in Figma a mock-up screenshot). Its
	                         Image is empty: drop any picture in.
	  Screen.Tabs            PistolsBtn / AutomaticsBtn / ShotgunsBtn / MiscBtn: ImageButtons with a
	                         Drip picture, a Face frame (Shine, Title, Outline) and Hover / Pressed layers
	  Screen.NetWorthPanel   Drip1-3 + Trim pictures and the Panel frame: Splatter, Shine,
	                         OwnedHeader / ForSaleHeader / PremiumHeader, Slot1-9 (row by row; attribute
	                         "Group" = Owned / ForSale / Premium; each with an "Icon" ImageLabel for the
	                         weapon picture and a "?" Title on the locked ones), CollectTitle,
	                         CollectCounter and the Bar with its Fill
	  Screen.WeaponCard      Drip1-3 + Trim pictures and the Panel: Title, KillsChip, Stat1-6 (Label +
	                         Counter), Chart (Shot1-10: Bar, Gloss, Counter; Caption) and EquipBtn
	  Screen.Buttons         FavoriteBtn / ContractsBtn / CharmsBtn / SkinsBtn / KillFxBtn: Splat and
	                         Icon pictures, the Pill with its Title, Hover / Pressed pictures
	  Screen.CloseBtn        the layered close button (Drip, Face, Icon, Hover, Pressed)

	Texts: each is a frame holding a "Text" TextLabel and its drop-shadow copy "Shadow" (the Scaler
	keeps the Shadow's words the same as the Text's in game; in Studio edit both). TextScaled: to
	change a size, change the frame's height. Fonts: Figma Fredoka Bold → FredokaOne at 1.155 × the
	Figma size; Montserrat Black Italic → Montserrat Heavy Italic. The Figma size is the
	"FigmaFontSize" attribute.

	Scaling (mobile, console, PC): everything is in scale units of the 1920×1080 design; each section
	keeps its shape (UIAspectRatioConstraint, FitWithinMaxSize) and sits on its screen edge; corners are
	UICorner scale radii. The Scaler LocalScript sizes the pixel-based parts to the screen: outlines
	(UIStroke "BaseThickness") and shadows (UIShadow "BaseBlur" / "BaseOffset" / "BaseSpread"), and shows
	button Hover / Pressed layers (mouse, touch, gamepad selection). DX / DY / DW / DH attributes are
	each object's rect in design px.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local IMAGES = --[[IMAGES]]

--[[
	The screen, one element per Figma layer. Rects r = { x, y, w, h } are design px from the parent's
	top-left. c: F Frame, B ImageButton, I ImageLabel, T text, D backdrop. a = section anchor (pinned to
	that screen edge). bg = { r, g, b, alpha }; gr = vertical gradient stops { position, r, g, b, alpha };
	st = outline { r, g, b, alpha, px, O/I/C }; cr = corner px; sh = shadows { r, g, b, alpha, x, y, blur,
	spread }; img / it = picture / its transparency; texts: tx words, f font (F Fredoka / M Montserrat),
	fz Figma size, ax alignment, tc colour, op opacity, ts outline, tsh shadow { r, g, b, alpha, x, y }.
]]
local SCREEN = --[[SCREEN]]

local SCALER_SOURCE = [==[-- Keeps the WeaponShopScreen's pixel-based values in proportion to the screen. The layout is
-- scale-based (each section keeps its shape with a UIAspectRatioConstraint and sits on its screen edge;
-- UICorner scale radii), so it already fits PC, mobile, tablet and console; outlines and shadows are
-- pixels, so they are scaled here from the values authored at 1920x1080: UIStroke "BaseThickness",
-- UIShadow "BaseBlur", "BaseOffset" and "BaseSpread".
-- Also: buttons with "Hover" / "Pressed" layers show them while hovered (or selected with a gamepad) /
-- pressed, and every text's "Shadow" copy keeps the same words as its "Text".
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

-- UIShadow sizes are whole pixels: round, and keep a non-zero value at least 1 px on small screens.
local function px(value)
	if value == 0 then
		return 0
	end
	return math.sign(value) * math.max(1, math.round(math.abs(value)))
end

local function apply(item, f)
	if item:IsA("UIStroke") then
		local base = item:GetAttribute("BaseThickness")
		if type(base) == "number" then
			item.Thickness = math.max(base * f, base > 0 and 0.75 or 0)
		end
	elseif item:IsA("UIShadow") then
		local blur = item:GetAttribute("BaseBlur")
		if type(blur) == "number" then
			item.BlurRadius = UDim.new(0, px(blur * f))
		end
		local offset = item:GetAttribute("BaseOffset")
		if typeof(offset) == "Vector2" then
			item.Offset = UDim2.fromOffset(px(offset.X * f), px(offset.Y * f))
		end
		local spread = item:GetAttribute("BaseSpread")
		if type(spread) == "number" then
			item.Spread = UDim2.fromOffset(px(spread * f), px(spread * f))
		end
	end
end

local function applyAll()
	local f = factor()
	for _, item in ipairs(gui:GetDescendants()) do
		apply(item, f)
	end
end

local wired = {}

local function wireStates(button)
	if wired[button] or not button:IsA("GuiButton") then
		return
	end
	local hover = button:FindFirstChild("Hover")
	local pressed = button:FindFirstChild("Pressed")
	if hover == nil and pressed == nil then
		return
	end
	wired[button] = true
	local over, down, selected = false, false, false
	local function refresh()
		if hover then
			hover.Visible = (over or selected) and not down
		end
		if pressed then
			pressed.Visible = down
		end
	end
	button.MouseEnter:Connect(function()
		over = true
		refresh()
	end)
	button.MouseLeave:Connect(function()
		over, down = false, false
		refresh()
	end)
	button.MouseButton1Down:Connect(function()
		down = true
		refresh()
	end)
	button.MouseButton1Up:Connect(function()
		down = false
		refresh()
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			over, down = false, false -- a finger lifting leaves no pointer over the button
			refresh()
		end
	end)
	button.SelectionGained:Connect(function()
		selected = true
		refresh()
	end)
	button.SelectionLost:Connect(function()
		selected, down = false, false
		refresh()
	end)
end

local function linkShadow(block)
	local text = block:FindFirstChild("Text")
	local copy = block:FindFirstChild("Shadow")
	if not (text and copy and text:IsA("TextLabel") and copy:IsA("TextLabel")) then
		return
	end
	local function sync()
		copy.Text = text.Text
	end
	text:GetPropertyChangedSignal("Text"):Connect(sync)
	sync()
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyAll)
gui.DescendantAdded:Connect(function(item)
	apply(item, factor())
	if item:IsA("GuiButton") then
		task.defer(wireStates, item)
	elseif item.Name == "Shadow" and item:IsA("TextLabel") then
		task.defer(linkShadow, item.Parent)
	end
end)
applyAll()
for _, item in ipairs(gui:GetDescendants()) do
	wireStates(item)
	if item.Name == "Shadow" and item:IsA("TextLabel") then
		linkShadow(item.Parent)
	end
end
]==]

local FONTS = {
	F = Font.fromEnum(Enum.Font.FredokaOne),
	M = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic),
}
local ALIGN = { L = Enum.TextXAlignment.Left, C = Enum.TextXAlignment.Center, R = Enum.TextXAlignment.Right }
local STROKE_AT = { O = "Outer", I = "Inner", C = "Center" }

local folder = StarterGui:FindFirstChild("UI")
assert(folder ~= nil, "StarterGui.UI is missing")
assert(folder:FindFirstChild("WeaponShopScreen") == nil, "StarterGui.UI.WeaponShopScreen already exists")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Group 317 (WeaponShopScreen)")

local function rgb(c)
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Corners as a scale radius (of the shorter side), so they scale with the screen.
local function corner(item, radius, w, h)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(math.min(radius / math.min(w, h), 0.5), 0)
	c.Parent = item
end

-- s = { r, g, b, alpha, px, align }; text outlines are Contextual, frame outlines sit on the Figma side.
local function stroke(item, s, alpha)
	local k = Instance.new("UIStroke")
	k.Color = rgb(s)
	k.Transparency = 1 - s[4] * alpha
	k.Thickness = s[5]
	k.LineJoinMode = Enum.LineJoinMode.Round
	if item:IsA("TextLabel") then
		k.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		k.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pcall(function()
			k.BorderStrokePosition = Enum.BorderStrokePosition[STROKE_AT[s[6] or "O"]]
		end)
	end
	k:SetAttribute("BaseThickness", s[5])
	k.Parent = item
	return k
end

-- s = { r, g, b, alpha, x, y, blur, spread }. Figma casts a shadow from the layer with its outline,
-- a UIShadow from the frame alone: `outline` px (outside the edge) are added to the spread, which in
-- Roblox is the shadow's total growth (half on each side).
local function shadow(item, s, name, outline, zIndex)
	local u = Instance.new("UIShadow")
	u.Name = name
	u.ZIndex = zIndex -- behind the frame, later Figma shadows on top of earlier ones
	u.Color = rgb(s)
	u.Transparency = 1 - s[4]
	u.BlurRadius = UDim.new(0, math.round(s[7])) -- (UIShadow sizes are whole pixels)
	u.Offset = UDim2.fromOffset(math.round(s[5]), math.round(s[6]))
	u:SetAttribute("BaseBlur", s[7])
	u:SetAttribute("BaseOffset", Vector2.new(s[5], s[6]))
	local spread = 2 * (s[8] + outline)
	if spread ~= 0 then
		u.Spread = UDim2.fromOffset(math.round(spread), math.round(spread))
		u:SetAttribute("BaseSpread", spread)
	end
	u.Parent = item
end

local function gradient(item, stops)
	local colors, alphas = {}, {}
	for _, s in stops do
		table.insert(colors, ColorSequenceKeypoint.new(s[1], Color3.fromRGB(s[2], s[3], s[4])))
		table.insert(alphas, NumberSequenceKeypoint.new(s[1], 1 - s[5]))
	end
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(colors)
	g.Transparency = NumberSequence.new(alphas)
	g.Rotation = 90 -- Figma: top to bottom
	g.Parent = item
end

local function textLabel(name, el, color, alpha, z)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = FONTS[el.f]
	label.Text = el.tx
	label.TextColor3 = rgb(color)
	label.TextTransparency = 1 - color[4] * alpha
	label.TextXAlignment = ALIGN[el.ax]
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextScaled = true -- (turns TextWrapped on; never set TextWrapped = false after it)
	label.ZIndex = z
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 100
	cap.Parent = label
	if el.ts then
		stroke(label, el.ts, alpha)
	end
	return label
end

local count = 0

local function build(el, parent, pw, ph, ox, oy)
	local x, y, w, h = el.r[1], el.r[2], el.r[3], el.r[4]
	local item
	if el.c == "T" then
		local alpha = el.op or 1
		if el.tsh then
			item = Instance.new("Frame")
			item.BackgroundTransparency = 1
			local copy = textLabel("Shadow", el, el.tsh, alpha, 1)
			copy.Position = UDim2.fromScale(el.tsh[5] / w, el.tsh[6] / h)
			local outline = copy:FindFirstChildOfClass("UIStroke")
			if outline then
				outline.Color = rgb(el.tsh) -- in Figma the shadow is cast by the outlined text
			end
			copy.Parent = item
			textLabel("Text", el, el.tc, alpha, 2).Parent = item
			count += 2
		else
			item = textLabel(el.n, el, el.tc, alpha, el.z)
		end
		item:SetAttribute("FigmaFontSize", el.fz)
	elseif el.c == "I" or el.c == "D" then
		item = Instance.new("ImageLabel")
		item.Image = el.img and IMAGES[el.img] or ""
		item.ImageTransparency = el.it or 0
		item.ScaleType = if el.c == "D" then Enum.ScaleType.Crop elseif el.fit then Enum.ScaleType.Fit else Enum.ScaleType.Stretch
	elseif el.c == "B" then
		item = Instance.new("ImageButton")
		item.Image = ""
		item.AutoButtonColor = false
	else
		item = Instance.new("Frame")
	end
	item.Name = el.n
	item.BorderSizePixel = 0
	if el.bg then
		item.BackgroundColor3 = rgb(el.bg)
		item.BackgroundTransparency = 1 - el.bg[4]
	elseif el.gr then
		item.BackgroundColor3 = Color3.new(1, 1, 1)
		item.BackgroundTransparency = 0
		gradient(item, el.gr)
	else
		item.BackgroundTransparency = 1
	end

	if el.c == "D" then
		-- covers the whole screen (past the device insets) and dims the game behind
		item.AnchorPoint = Vector2.new(0.5, 0.5)
		item.Position = UDim2.fromScale(0.5, 0.5)
		item.Size = UDim2.new(1, 240, 1, 240)
		item.BackgroundColor3 = Color3.fromRGB(32, 32, 32) -- the Figma backdrop's median colour
		item.BackgroundTransparency = 0.3
	elseif el.a then
		item.AnchorPoint = Vector2.new(el.a[1], el.a[2])
		item.Position = UDim2.fromScale((x + el.a[1] * w) / DW, (y + el.a[2] * h) / DH)
		item.Size = UDim2.fromScale(w / DW, h / DH)
		local lock = Instance.new("UIAspectRatioConstraint")
		lock.AspectRatio = w / h
		lock.AspectType = Enum.AspectType.FitWithinMaxSize
		lock.DominantAxis = Enum.DominantAxis.Width
		lock.Parent = item
	else
		item.Position = UDim2.fromScale(x / pw, y / ph)
		item.Size = UDim2.fromScale(w / pw, h / ph)
	end
	item.ZIndex = el.z
	if el.hid then
		item.Visible = false
	end
	item:SetAttribute("DX", ox + x)
	item:SetAttribute("DY", oy + y)
	item:SetAttribute("DW", w)
	item:SetAttribute("DH", h)
	if el.at then
		for key, value in el.at do
			item:SetAttribute(key, value)
		end
	end
	if el.cr then
		corner(item, el.cr, w, h)
	end
	if el.st then
		stroke(item, el.st, 1)
	end
	if el.sh then
		local outline = 0
		if el.st then
			outline = if el.st[6] == "O" then el.st[5] elseif el.st[6] == "C" then el.st[5] / 2 else 0
		end
		local used = {}
		for index, s in el.sh do
			local name = if s[5] == 0 and s[6] == 0 then "Glow" else "DropShadow"
			used[name] = (used[name] or 0) + 1
			shadow(item, s, if used[name] > 1 then name .. used[name] else name, outline, index - #el.sh - 1)
		end
	end
	count += 1
	if el.k then
		for _, child in el.k do
			build(child, item, w, h, ox + x, oy + y)
		end
	end
	item.Parent = parent
	return item
end

local gui = Instance.new("ScreenGui")
gui.Name = "WeaponShopScreen"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 317 (256:146)")

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui

local screen = Instance.new("Frame")
screen.Name = "Screen"
screen.BackgroundTransparency = 1
screen.BorderSizePixel = 0
screen.Size = UDim2.fromScale(1, 1)
screen:SetAttribute("DX", 0)
screen:SetAttribute("DY", 0)
screen:SetAttribute("DW", DW)
screen:SetAttribute("DH", DH)
screen.Parent = gui

for _, el in SCREEN do
	build(el, screen, DW, DH, 0, 0)
end
assert(count == --[[COUNT]], string.format("built %d objects, expected --[[COUNT]]", count))

gui.Parent = folder
ScriptEditorService:UpdateSourceAsync(scaler, function()
	return SCALER_SOURCE
end)

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

local objects = 0
for _ in gui:GetDescendants() do
	objects += 1
end
return string.format("built %s: %d layers, %d objects", gui:GetFullName(), count, objects)
