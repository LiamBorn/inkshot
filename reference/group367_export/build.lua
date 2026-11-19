--[[
	Figma "Splatoon UI" › Gameplay HUD › "Group 367" (node 418:2113, 1920×1080), the lobby HUD redesign, together
	with the three layers laid over it on the page: Group 369 (418:2897, GAMEMODES), Group 370 (418:2933, PASS)
	and Group 372 (432:3085, SPAWN's "Press F")
	→ WIP place: StarterGui.UI.Drafts.LobbyScreen_Group367 (a draft: the game and the UI specs only use the
	ScreenGuis directly in StarterGui.UI; the live LobbyScreen is untouched)

	Part names follow the live LobbyScreen where it has the same parts (SideButtons.LoadoutBtn / ShopBtn /
	InventoryBtn, BottomPlates.Orange / Lime / PurplePlate > Plate, Pill > PressF), so the draft is easy to
	promote later. Every GuiObject has AnchorPoint (0.5, 0.5).

	  Screen.SideButtons     LoadoutBtn / ShopBtn / InventoryBtn: Blob (jelly picture), Icon (picture), Pill >
	                         Outline + Title
	  Screen.Currency        Gems / Coins: Bar > Outline, Counter, Icon (picture), AddBtn > Shine, Outline, Icon
	  Screen.BottomPlates    OrangePlate "GAMEMODES" / LimePlate "SPAWN" / PurplePlate "PASS": Plate (jelly
	                         picture), Title, Pill > Outline + PressF "Press F"

	Only the painted art is pictures (the six jelly buttons, the three side icons, the gem, the coin, the plus);
	pills, bars, rims, the + buttons and every text are native. Scaling: scale units of the 1920×1080 design;
	each section keeps its shape with a UIAspectRatioConstraint (FitWithinMaxSize) and stays centred on its
	design spot; DeviceSafeInsets. Outlines / shadows carry BaseThickness / BaseOffset / BaseSpread (UiScale in
	game, the Scaler in Studio). Fredoka Bold → FredokaOne at 1.155 × the Figma size.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local A = {
	LoadoutBlob = "rbxassetid://122610729129220",
	ShopBlob = "rbxassetid://117479064374742",
	InventoryBlob = "rbxassetid://96922494633956",
	LoadoutIcon = "rbxassetid://132656243706515",
	ShopIcon = "rbxassetid://130039031875159",
	InventoryIcon = "rbxassetid://134998324996186",
	GamemodesBlob = "rbxassetid://132291729845612",
	SpawnBlob = "rbxassetid://120166179812716",
	PassBlob = "rbxassetid://85691217590469",
	GemIcon = "rbxassetid://126468346242813",
	CoinIcon = "rbxassetid://70980319228237",
	Plus = "rbxassetid://77330310926614",
	Shine = "rbxassetid://98182048205516", -- the gloss texture shared with the loadout screens
}

local OUTLINE = Color3.fromRGB(10, 7, 18)
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local DARK = { { 0, Color3.fromRGB(11, 8, 22) }, { 1, Color3.fromRGB(25, 20, 48) } }
local CENTER = Vector2.new(0.5, 0.5)
local FREDOKA = { face = Font.fromEnum(Enum.Font.FredokaOne), line = 1.155, nudge = 1.15 / 65 }

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "StarterGui.UI is missing")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "StarterGui.UI.Drafts is missing")
assert(drafts:FindFirstChild("LobbyScreen_Group367") == nil, "Drafts.LobbyScreen_Group367 already exists")
local scalerSource = ui:FindFirstChild("LoadoutScreen") and ui.LoadoutScreen:FindFirstChild("Scaler")
assert(scalerSource ~= nil, "StarterGui.UI.LoadoutScreen.Scaler (copied as this screen's Scaler) is missing")

local recording = ChangeHistoryService:TryBeginRecording("Import Figma Group 367 (Drafts.LobbyScreen_Group367)")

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

local function button(name: string, parent: Instance, r: Rect, p: Rect, z: number?): ImageButton
	local b = Instance.new("ImageButton")
	b.Name = name
	b.BackgroundTransparency = 1
	b.Image = ""
	b.AutoButtonColor = false
	b.ZIndex = z or 1
	place(b, r, p)
	b.Parent = parent
	return b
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
local function rim(parent: Instance, r: Rect, p: Rect, color: Color3, transparency: number, width: number, radius: number)
	local f = frame("Outline", parent, r, p, 2)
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

-- One line of Fredoka text over the Figma box `box`: a Frame `name` { Shadow, Text }, or one TextLabel.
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
		t.TextScaled = true
		t.ZIndex = labelZ
		t:SetAttribute("FitLine", true)
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 100
		cap.Parent = t
		if o.stroke then
			stroke(t, o.strokeColor or OUTLINE, o.stroke, 0, true)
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
	local t = label("Text", o.color or WHITE, 2)
	fill(t)
	t.Parent = block
	return block
end

-- The dark label pill under a jelly button ("Loadout", "Press F"): gradient, outline, faint inner rim.
local function pill(parent: Instance, p: Rect, x: number, y: number, labelName: string, label: string, labelBox: Rect, z: number)
	local r = rect(x, y, 140, 24.82)
	local f = panel("Pill", parent, r, p, z, DARK, 12.41, 2.57)
	rim(f, rect(x + 1.28, y + 1.28, 137.43, 22.43), r, WHITE, 0.9, 1.28, 11.13)
	text(f, labelName, label, 20, labelBox, r, { single = true, stroke = 2, strokeColor = BLACK, room = 50, z = 3 })
	return f
end

------------------------------------------------------------------------------------------------
-- Screen
------------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "LobbyScreen_Group367"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 367 (418:2113) + 418:2897 / 418:2933 / 432:3085")

local scaler = Instance.new("LocalScript")
scaler.Name = "Scaler"
scaler.Parent = gui
local sourceText = scalerSource.Source:gsub("LoadoutScreen", "LobbyScreen_Group367", 1):gsub("%(CloseBtn%)", "(none in this screen)", 1)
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

-- SideButtons (left edge): Loadout / Shop / Inventory jelly buttons --------------------------------------
do
	local R = rect(25, 266, 185, 547.648)
	local s = section("SideButtons", R, 1)
	for index, spec in {
		{ "LoadoutBtn", "Loadout", 266, A.LoadoutBlob, A.LoadoutIcon, rect(58, 299, 120, 110), 411, rect(80, 411, 76, 24) },
		{ "ShopBtn", "Shop", 454.824, A.ShopBlob, A.ShopIcon, rect(45, 483, 125, 114), 599.82, rect(96.01, 599.82, 45, 24) },
		{ "InventoryBtn", "Inventory", 643.648, A.InventoryBlob, A.InventoryIcon, rect(51, 677, 120, 110), 788.65, rect(74, 788.65, 88.99, 24) },
	} do
		local r = rect(25, spec[3], 185, 170)
		local btn = button(spec[1], s, r, R, 1)
		btn.LayoutOrder = index
		image("Blob", btn, spec[4], r, r, 1)
		pill(btn, r, 48, spec[7], "Title", spec[2], spec[8], 2)
		image("Icon", btn, spec[5], spec[6], r, 3, { ScaleType = Enum.ScaleType.Fit })
	end
end

-- Currency (bottom left): gems and coins, each a dark bar with a coloured rim, the count, its icon and a +
do
	local R = rect(26, 874, 330, 148)
	local s = section("Currency", R, 2)
	for index, spec in {
		{ "Gems", 874, "21,966", A.GemIcon, Color3.fromRGB(47, 212, 245),
			{ { 0, Color3.fromRGB(125, 243, 255) }, { 0.45, Color3.fromRGB(47, 212, 245) }, { 1, Color3.fromRGB(15, 155, 208) } },
			Color3.fromRGB(4, 63, 87), Color3.fromRGB(201, 251, 255) },
		{ "Coins", 952, "2,229,879", A.CoinIcon, Color3.fromRGB(255, 210, 58),
			{ { 0, Color3.fromRGB(255, 232, 119) }, { 0.45, Color3.fromRGB(255, 210, 58) }, { 1, Color3.fromRGB(240, 165, 22) } },
			Color3.fromRGB(106, 66, 0), Color3.fromRGB(255, 246, 196) },
	} do
		local y = spec[2]
		local r = rect(26, y, 330, 70)
		local row = frame(spec[1], s, r, R, 1)
		row.LayoutOrder = index
		-- the bar: dark, outlined, dropped shadow, a coloured rim inside
		local BAR = rect(86, y + 8, 266, 54)
		local bar = panel("Bar", row, BAR, r, 1, DARK, 27, 3)
		shadow(bar, BLACK, 0.5, 4, 3)
		rim(bar, rect(88, y + 10, 262, 50), BAR, spec[5], 0.3, 2, 25)
		-- the count, left-aligned after the icon (longer numbers grow to the right)
		text(row, "Counter", spec[3], 30, rect(148, y + 17, 190, 36), r, { stroke = 3.3, shadowY = 2, align = Enum.TextXAlignment.Left, z = 2 })
		image("Icon", row, spec[4], rect(78, y + 2, 66, 66), r, 3, { ScaleType = Enum.ScaleType.Fit })
		-- the + button
		local ADD = rect(26, y + 12, 46, 46)
		local add = button("AddBtn", row, ADD, r, 4)
		add.BackgroundTransparency = 0
		add.BackgroundColor3 = WHITE
		add.BorderSizePixel = 0
		corner(add, 12, 46, 46)
		gradient(add, spec[6])
		stroke(add, OUTLINE, 3)
		shadow(add, spec[7], 0, 3, 3)
		local shine = image("Shine", add, A.Shine, ADD, ADD, 1, { ImageTransparency = 0.88, ScaleType = Enum.ScaleType.Crop })
		corner(shine, 12, 46, 46)
		rim(add, rect(28, y + 14, 42, 42), ADD, spec[8], 0.15, 2, 10)
		image("Icon", add, A.Plus, rect(34, y + 20, 30, 30), ADD, 3, { ScaleType = Enum.ScaleType.Fit })
	end
end

-- BottomPlates (bottom centre): GAMEMODES / SPAWN / PASS, each with its "Press F" pill ----------------------
do
	local R = rect(396, 862, 1125, 185.5)
	local s = section("BottomPlates", R, 2)
	for index, spec in {
		{ "OrangePlate", rect(396, 872, 355, 174), A.GamemodesBlob, "GAMEMODES", 40, rect(442, 935, 246, 48), 4, 497, rect(534, 1014, 66, 24) },
		{ "LimePlate", rect(757, 862, 401, 185.5), A.SpawnBlob, "SPAWN", 50, rect(876, 918.75, 163, 60.71), 4, 879, rect(916, 1014, 66, 24) },
		{ "PurplePlate", rect(1169, 885, 352, 161), A.PassBlob, "PASS", 40, rect(1293, 935, 93, 48), 4, 1275, rect(1312, 1014, 66, 24) },
	} do
		local r = spec[2]
		local plate = button(spec[1], s, r, R, 1)
		plate.LayoutOrder = index
		image("Plate", plate, spec[3], r, r, 1)
		text(plate, "Title", spec[4], spec[5], spec[6], r, { stroke = spec[7], shadowY = 2, room = 80, z = 2 })
		pill(plate, r, spec[8], 1014, "PressF", "Press F", spec[9], 3)
	end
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
