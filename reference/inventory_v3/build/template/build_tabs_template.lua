-- build_tabs_template.lua: the runtime template of the user's Figma INVENTORY frame (Splatoon UI > NewInkShot 2214:918 >
-- GROUP "Teleporting" 2214:1093, 1920 x 1080, with the ★ picks of 2026-11-17) as StarterGui.UI.Drafts.InventoryScreen_Tabs
-- (a ScreenGui holding one Frame "Tabs"; the swap moves Tabs into the live UI.InventoryScreen and sets Look = "Tabs").
-- INVENTORY tabs build, 2026-11-17 (reference/inventory_v3/PLAN.md §3 tree, §7). Board px = the Figma frame's; every
-- GuiObject AnchorPoint 0.5, 0.5; art = the frame's own layers (exported 2x, reference/inventory_tabs_figma_export/final,
-- uploads.json); text, tiles, pills, shades, the odds panel and the wallet pills are native. The cards are runtime clones of
-- Templates.Card (rest look + the selected look in one box). Run once in Edit (execute_luau); it refuses to overwrite.
local A = {
	tab = "rbxassetid://106364507022382", outline = "rbxassetid://122355958024276",
	outlineCommon = "rbxassetid://105994717439501", outlineUncommon = "rbxassetid://114856898092696",
	outlineRare = "rbxassetid://88779981902436", outlineEpic = "rbxassetid://117764539461720",
	face = "rbxassetid://71320026721010", faceWhite = "rbxassetid://85760297599571", badge = "rbxassetid://111848659835034",
	strip = "rbxassetid://120695770491038", underline = "rbxassetid://121736145311966",
	closeRim = "rbxassetid://111216915177060", closePlate = "rbxassetid://91072027300634",
	divTop = "rbxassetid://121580534944725", divBottom = "rbxassetid://140596039579792",
	btnRim = "rbxassetid://101508389564085", btnPlate = "rbxassetid://129555720912000",
	emote = "rbxassetid://117460852156299",
	-- reused live pictures (the Pages look's): the Map Voting count splat, the coin / gem icons and their "+" art
	splat = "rbxassetid://130896131250780", coin = "rbxassetid://93848657319439", gem = "rbxassetid://136366662359174",
	coinPlus = "rbxassetid://99429369803652", gemPlus = "rbxassetid://98687008227841", plus = "rbxassetid://113292739733879",
}
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:WaitForChild("Drafts")
local NAME = "InventoryScreen_Tabs"
if drafts:FindFirstChild(NAME) then
	return "refused: Drafts." .. NAME .. " exists (rename it _old first)"
end
local live = UI:FindFirstChild("InventoryScreen")
local LG = Font.fromEnum(Enum.Font.LuckiestGuy)
local SANS = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local SANS_MED = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
local WHITE = Color3.new(1, 1, 1)
local count = {}

local function mk(class: string, name: string, parent: Instance?, props: { [string]: any }?): any
	local i = Instance.new(class)
	i.Name = name
	if i:IsA("GuiObject") then
		i.AnchorPoint = Vector2.new(0.5, 0.5)
		i.BackgroundTransparency = 1
		i.BorderSizePixel = 0
	end
	if i:IsA("GuiButton") then
		(i :: any).AutoButtonColor = false
	end
	for k, v in props or {} do
		i[k] = v
	end
	count[class] = (count[class] or 0) + 1
	i.Parent = parent
	return i
end
-- a box from its top-left (x, y) and size, in the parent's px
local function box(x: number, y: number, w: number, h: number): { [string]: any }
	return { Position = UDim2.fromOffset(x + w / 2, y + h / 2), Size = UDim2.fromOffset(w, h) }
end
local function with(t: { [string]: any }, extra: { [string]: any }): { [string]: any }
	for k, v in extra do
		t[k] = v
	end
	return t
end
local function img(name: string, parent: Instance, image: string, x: number, y: number, w: number, h: number, extra: { [string]: any }?)
	return mk("ImageLabel", name, parent, with(box(x, y, w, h), with({ Image = image, ScaleType = Enum.ScaleType.Stretch }, extra or {})))
end
local function label(name: string, parent: Instance, words: string, size: number, color: Color3, x: number, y: number, w: number, h: number, extra: { [string]: any }?): TextLabel
	return mk("TextLabel", name, parent, with(box(x, y, w, h), with({ FontFace = LG, Text = words, TextSize = size,
		TextColor3 = color, TextWrapped = false, TextScaled = false, TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center }, extra or {})))
end
-- a one-line label that shrinks to its box (TextScaled capped at its design size, the import's FitLine rule)
local function fitLabel(name: string, parent: Instance, words: string, size: number, color: Color3, x: number, y: number, w: number, h: number, extra: { [string]: any }?): TextLabel
	local l = label(name, parent, words, size, color, x, y, w, h, with({ TextScaled = true }, extra or {}))
	mk("UITextSizeConstraint", "Fit", l, { MaxTextSize = size, MinTextSize = 8 })
	l:SetAttribute("FitLine", true)
	return l
end
local function shadowed(name: string, parent: Instance, words: string, size: number, x: number, y: number, w: number, h: number, sx: number, sy: number, shadow: Color3, shadowAlpha: number, extra: { [string]: any }?): Frame
	local f = mk("Frame", name, parent, box(x, y, w, h))
	label("Shadow", f, words, size, shadow, sx, sy, w, h, with({ TextTransparency = 1 - shadowAlpha, ZIndex = 1 }, extra or {}))
	label("Text", f, words, size, WHITE, 0, 0, w, h, with({ ZIndex = 2 }, extra or {}))
	return f
end
local function scale(parent: Instance, name: string?, value: number?): UIScale
	return mk("UIScale", name or "Pose", parent, { Scale = value or 1 })
end
local function corner(parent: Instance, r: number)
	mk("UICorner", "Corner", parent, { CornerRadius = UDim.new(0, r) })
end
local function stroke(parent: Instance, thick: number, color: Color3, alpha: number?, mode: Enum.ApplyStrokeMode?)
	return mk("UIStroke", "Stroke", parent, { Thickness = thick, Color = color, Transparency = alpha or 0,
		ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Round })
end
-- a board-sized group (the phone layout moves and scales each one: InventoryTabsLayout)
local function group(name: string, parent: Instance, z: number): Frame
	local g = mk("Frame", name, parent, { Size = UDim2.fromOffset(1920, 1080), Position = UDim2.fromOffset(960, 540), ZIndex = z })
	scale(g, "Place", 1)
	return g
end
-- a pill button (CONTENTS, INSPECT): the hard drop under it, the face, its bottom shade, the label with its drop
local function pill(name: string, parent: Instance, x: number, y: number, w: number, h: number, words: string, size: number): ImageButton
	local b = mk("ImageButton", name, parent, with(box(x, y, w, h), { Image = "", Visible = false, Selectable = true, ZIndex = 4 }))
	scale(b)
	local under = mk("Frame", "Under", b, with(box(0, 3, w, h), { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.65, ZIndex = 1 }))
	corner(under, 12)
	local face = mk("Frame", "Face", b, with(box(0, 0, w, h), { BackgroundColor3 = Color3.fromHex("#5AB2FF"), BackgroundTransparency = 0, ZIndex = 2 }))
	corner(face, 12)
	local shade = mk("Frame", "Shade", face, with(box(0, h - 10, w, 10), { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.82, ZIndex = 3 }))
	corner(shade, 12)
	label("LabelShadow", b, words, size, Color3.fromHex("#0B1E4A"), 2, 4, w, h, { TextTransparency = 0.3, ZIndex = 4 })
	label("Label", b, words, size, WHITE, 0, 2, w, h, { ZIndex = 5 })
	return b
end

-- the ScreenGui: the live InventoryScreen's properties (the swap moves only the Tabs frame into it)
local gui = Instance.new("ScreenGui")
gui.Name = NAME
gui.Enabled = false
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
if live ~= nil and live:IsA("ScreenGui") then
	gui.DisplayOrder = live.DisplayOrder
end

local root = mk("Frame", "Tabs", gui, { Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5), Visible = false })
local attrs = {
	Version = "InventoryTabs", Design = "Tabs", Figma = "2214:1093 INVENTORY (Teleporting, NewInkShot), ★ picks 11-17",
	DesignWidth = 1920, DesignHeight = 1080,
	-- the plan's switches (PLAN §5): the binder reads them at bind
	SelectPop = true, OutlineByRarity = false, AvatarStage = true, CountOnAll = true, Shine = true, Contents = true,
	Pages = false, InkFx = false,
	Built = "INVENTORY tabs build 2026-11-17 (reference/inventory_v3/build)",
}
for k, v in attrs do
	root:SetAttribute(k, v)
end

-- the world behind: a navy scrim over the blurred lobby (the binder owns Lighting.InventoryBlur); 2 x 2 covers the insets
mk("Frame", "Scrim", root, { Size = UDim2.fromScale(2, 2), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = Color3.fromHex("#06061A"), BackgroundTransparency = 0.78, ZIndex = 1, Active = false })

-- the Board: 1920 x 1080 board px, centred, fitted by its UIScale (the binder: min(W / 1920, H / 1080), x 0.92 on a TV)
local board = mk("Frame", "Board", root, { Size = UDim2.fromOffset(1920, 1080), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
mk("UIScale", "Fit", board, { Scale = 1 })

------------------------------------------------------------------------------------------------------------------------
-- Stage: your character in a ViewportFrame (the binder adds the WorldModel + display puppet), the item picture, the skin
-- view, the title over the head, the effect burst, and the CONTENTS odds panel over it all
------------------------------------------------------------------------------------------------------------------------
local stage = group("Stage", board, 2)
mk("ViewportFrame", "View", stage, with(box(685, 430, 600, 620), { BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 170, 185),
	LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.4, -1, -0.6), ZIndex = 1 }))
local picture = img("Picture", stage, "", 775, 542, 420, 420, { ScaleType = Enum.ScaleType.Fit, Visible = false, ZIndex = 2 })
scale(picture)
local skinView = mk("Frame", "SkinView", stage, with(box(665, 592, 640, 360), { Visible = false, ZIndex = 2 }))
scale(skinView)
local tag = mk("Frame", "Tag", stage, with(box(785, 440, 400, 72), { Visible = false, ZIndex = 3 }))
scale(tag)
local burst = img("Burst", stage, A.splat, 815, 602, 340, 340, { ImageColor3 = Color3.fromHex("#9BE22D"), Visible = false, ZIndex = 4 })
scale(burst)
-- the odds (CONTENTS, D24): Figma "Odds Panel (CONTENTS · D24)" 2259:52 at (685, 412) 600 x 400
local odds = mk("Frame", "Odds", stage, with(box(685, 412, 600, 400), { Visible = false, ZIndex = 5 }))
scale(odds)
local panel = mk("Frame", "Panel", odds, with(box(0, 0, 600, 400), { BackgroundColor3 = Color3.fromHex("#06061A"), BackgroundTransparency = 0.12, ZIndex = 5 }))
corner(panel, 16)
stroke(panel, 3, WHITE)
label("Title", odds, "KOI CRATE · ODDS", 34, WHITE, 10, 22, 580, 34, { ZIndex = 6 })
for j = 1, 5 do
	local ry = 80 + 62 * (j - 1)
	local row = mk("Frame", "Row" .. j, odds, with(box(26, ry, 548, 54), { ZIndex = 6 }))
	label("Rarity", row, "LEGENDARY", 26, WHITE, 0, 4, 220, 26, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
	label("Skins", row, "2 skins · 1 owned", 17, Color3.fromHex("#C9CBE0"), 0, 31, 220, 20,
		{ FontFace = SANS_MED, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
	label("Chance", row, "6%", 30, WHITE, 428, 8, 120, 30, { TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
	local track = mk("Frame", "Track", row, with(box(200, 18, 250, 16), { BackgroundColor3 = WHITE, BackgroundTransparency = 0.86, ZIndex = 6 }))
	corner(track, 8)
	-- centre-anchored like every part: the binder keeps Position.X = Size.X / 2 so the bar grows from the left end
	local fill = mk("Frame", "Fill", track, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.25, 0.5),
		Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.fromHex("#F58F01"), BackgroundTransparency = 0, ZIndex = 7 })
	corner(fill, 8)
end

------------------------------------------------------------------------------------------------------------------------
-- Header: INVENTORY + its underline; Close: the X top-right (Figma Header 2214:1096)
------------------------------------------------------------------------------------------------------------------------
local header = group("Header", board, 6)
local title = shadowed("Title", header, "INVENTORY", 69, 663.9, 65.9, 600, 70, 3, 4, Color3.fromHex("#2A0C1A"), 0.85)
title.ZIndex = 2
scale(title)
local under = img("Underline", header, A.underline, 663.3, 128.6, 595.28, 23.12, { ImageTransparency = 0.7, ZIndex = 1 })
scale(under)

local closeGroup = group("Close", board, 9)
local close = mk("ImageButton", "CloseBtn", closeGroup, with(box(1785.1, 41.2, 88.88, 82.16), { Image = "", Selectable = true, ZIndex = 2 }))
scale(close)
img("Rim", close, A.closeRim, 0, 0, 88.88, 82.16, { ImageColor3 = Color3.fromHex("#F61C51"), ZIndex = 2 })
img("Plate", close, A.closePlate, 7.1, 7.3, 74.63, 67.69, { ImageColor3 = Color3.fromHex("#C01340"), ZIndex = 3 })
label("X", close, "X", 47, WHITE, 0, 22.2, 88.88, 47, { ZIndex = 4 })

------------------------------------------------------------------------------------------------------------------------
-- TabBar: ALL · CRATES · EFFECTS · EMOTES · NAME TAG (Figma Category Tabs 2214:1103); each tab has the dark plate (#0A0514 at
-- 42 %) and the white one (the selected look), cross-faded by the binder; the selected label is #080B4A with no drop
------------------------------------------------------------------------------------------------------------------------
local tabBar = group("TabBar", board, 7)
local TABS = { { "ALL", 448.3 }, { "CRATES", 654.7 }, { "EFFECTS", 860.2 }, { "EMOTES", 1065.6 }, { "NAME TAG", 1272.0 } }
for i, t in TABS do
	local b = mk("ImageButton", "Tab" .. i, tabBar, with(box(t[2] - 1, 164.1, 204.56, 49.04), { Image = "", Selectable = true, ZIndex = 2 }))
	b:SetAttribute("Label", t[1])
	scale(b)
	img("Dark", b, A.tab, 0, 0, 204.56, 49.04, { ImageColor3 = Color3.fromHex("#0A0514"), ImageTransparency = 0.58, ZIndex = 2 })
	img("White", b, A.tab, 0, 0, 204.56, 49.04, { ImageTransparency = 1, ZIndex = 3 })
	label("LabelShadow", b, t[1], 30, Color3.fromHex("#1B0B16"), 2, 17.9, 204.56, 30, { TextTransparency = 0.2, ZIndex = 4 })
	label("Label", b, t[1], 30, WHITE, 0, 15.9, 204.56, 30, { ZIndex = 5 })
	-- the touch hit frame (44 pt on tablets / phones; the binder sizes and enables it)
	mk("TextButton", "Hit", b, with(box(-6, -16, 216.56, 81.04), { Text = "", Visible = false, ZIndex = 6, Selectable = false }))
end
local glyphLB = mk("Frame", "GlyphLB", tabBar, with(box(380, 171, 54, 36), { BackgroundColor3 = Color3.fromHex("#2B2D36"), BackgroundTransparency = 0, Visible = false, ZIndex = 3 }))
corner(glyphLB, 8)
label("Text", glyphLB, "LB", 18, WHITE, 0, 0, 54, 36, { FontFace = SANS, ZIndex = 4 })
local glyphRB = glyphLB:Clone()
glyphRB.Name = "GlyphRB"
glyphRB.Position = UDim2.fromOffset(1486 + 27, 171 + 18)
glyphRB.Text.Text = "RB"
glyphRB.Parent = tabBar

------------------------------------------------------------------------------------------------------------------------
-- Grid: the 3-column cards in a ScrollingFrame (the clip window (0, 312) 600 x 436; phone 478 tall), the scroll bar drawn
-- by us (Figma Scroll Bar 2214:1182). Cards = Templates.Card clones at canvas (55 / 227 / 399, 60 + 188 * row)
------------------------------------------------------------------------------------------------------------------------
local grid = group("Grid", board, 4)
local scroller = mk("ScrollingFrame", "Scroller", grid, with(box(0, 312, 600, 436), { CanvasSize = UDim2.fromOffset(600, 436),
	ScrollBarThickness = 0, ScrollBarImageTransparency = 1, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
	ScrollingEnabled = true, BorderSizePixel = 0, Selectable = false, ZIndex = 2, ClipsDescendants = true,
	VerticalScrollBarInset = Enum.ScrollBarInset.None }))
local track = mk("Frame", "Track", grid, with(box(584.3, 362.2, 8.6, 367.7), { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.82, ZIndex = 3 }))
corner(track, 4)
-- centre-anchored like every part: the binder keeps Position.Y = top + height / 2
local thumb = mk("Frame", "Thumb", track, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 120.95),
	Size = UDim2.new(1, 0, 0, 241.9), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.8, ZIndex = 4 })
corner(thumb, 4)
local _ = scroller

------------------------------------------------------------------------------------------------------------------------
-- Info: the item's name (rolls), its line, the dividers (Figma Item Info 2214:1185) + the CONTENTS pill (crates, D24)
------------------------------------------------------------------------------------------------------------------------
local info = group("Info", board, 5)
local divTop = img("DividerTop", info, A.divTop, 1376.6, 748.3, 483.92, 19.28, { ImageTransparency = 0.7, ZIndex = 2 })
scale(divTop)
local divBottom = img("DividerBottom", info, A.divBottom, 1376.6, 890.4, 483.92, 19.28, { ImageTransparency = 0.7, ZIndex = 2 })
scale(divBottom)
local nameClip = mk("Frame", "NameClip", info, with(box(1379.8, 780.2, 480, 70), { ClipsDescendants = true, ZIndex = 3 }))
fitLabel("NameA", nameClip, "DANCE", 56, WHITE, 10, 8, 470, 57, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
fitLabel("NameB", nameClip, "", 56, WHITE, 10, 78, 470, 57, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
label("Description", info, "the classic", 23, WHITE, 1390.7, 850.4, 305, 27, { FontFace = SANS,
	TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
pill("ContentsBtn", info, 1706, 844, 152, 42, "CONTENTS", 22)

------------------------------------------------------------------------------------------------------------------------
-- Action: one teal button for EQUIP · UNEQUIP · OPEN · USE (Figma Unequip Button 2214:1190, D10); its label rolls
------------------------------------------------------------------------------------------------------------------------
local action = group("Action", board, 8)
local btn = mk("ImageButton", "ActionBtn", action, with(box(1524.4, 936.9, 315.44, 96.56), { Image = "", Selectable = true, ZIndex = 2 }))
scale(btn)
img("Rim", btn, A.btnRim, 0, 0, 315.44, 96.56, { ZIndex = 2 })
img("Plate", btn, A.btnPlate, 11.8, 9.6, 292.18, 77.36, { ZIndex = 3 })
local bClip = mk("Frame", "Clip", btn, with(box(30, 14, 260, 70), { ClipsDescendants = true, ZIndex = 4 }))
for _, n in { "LabelA", "LabelB" } do
	local l = fitLabel(n, bClip, if n == "LabelA" then "UNEQUIP" else "", 39, WHITE, 0, if n == "LabelA" then 16 else 86, 260, 40, { ZIndex = 4 })
	stroke(l, 4.5, Color3.fromHex("#058A62"), 0, Enum.ApplyStrokeMode.Contextual)
end
local glyphX = mk("Frame", "GlyphX", btn, with(box(288, 6, 44, 44), { BackgroundColor3 = Color3.fromHex("#2F7CF6"), BackgroundTransparency = 0, Visible = false, ZIndex = 6 }))
corner(glyphX, 22)
label("Text", glyphX, "X", 18, WHITE, 0, 0, 44, 44, { FontFace = SANS, ZIndex = 7 })

------------------------------------------------------------------------------------------------------------------------
-- Amounts: the usable amounts beside OPEN / USE (D25, x1 chosen) and INSPECT (skins, D26) in the same spot
------------------------------------------------------------------------------------------------------------------------
local amounts = group("Amounts", board, 8)
for k = 1, 3 do
	local x = ({ 1233, 1327, 1421 })[k]
	local chip = mk("ImageButton", "Chip" .. k, amounts, with(box(x, 958, 84, 54), { Image = "", Visible = false, Selectable = true, ZIndex = 3 }))
	scale(chip)
	local face = mk("Frame", "Face", chip, with(box(0, 0, 84, 54), { BackgroundColor3 = Color3.fromHex("#06061A"), BackgroundTransparency = 0.38, ZIndex = 3 }))
	corner(face, 12)
	stroke(face, 3, WHITE, 0.45)
	label("LabelShadow", chip, "x" .. k, 27, Color3.fromHex("#0B1E4A"), 2, 4, 84, 54, { TextTransparency = 0.3, ZIndex = 4 })
	label("Label", chip, "x" .. k, 27, WHITE, 0, 2, 84, 54, { ZIndex = 5 })
end
local inspect = pill("InspectBtn", amounts, 1325, 958, 180, 54, "INSPECT", 28)
local glyphY = glyphX:Clone()
glyphY.Name = "GlyphY"
glyphY.BackgroundColor3 = Color3.fromHex("#E5B80B")
glyphY.Position = UDim2.fromOffset(160 + 22, -16 + 22)
glyphY.Text.Text = "Y"
glyphY.Parent = inspect
local info2 = info:FindFirstChild("ContentsBtn")
local glyphY2 = glyphY:Clone()
glyphY2.Position = UDim2.fromOffset(132 + 22, -18 + 22)
glyphY2.Parent = info2
local glyphB = glyphX:Clone()
glyphB.Name = "GlyphB"
glyphB.BackgroundColor3 = Color3.fromHex("#E2434B")
glyphB.Position = UDim2.fromOffset(66 + 22, -14 + 22)
glyphB.Text.Text = "B"
glyphB.Parent = close

------------------------------------------------------------------------------------------------------------------------
-- Wallet: the lobby's coin + gem pills, "+" -> the Shop's packs (D23; Figma Wallet 2259:16)
------------------------------------------------------------------------------------------------------------------------
local wallet = group("Wallet", board, 6)
for k, spec in { { "Coins", A.coin, A.coinPlus, "143,879", 948 }, { "Gems", A.gem, A.gemPlus, "0", 1010 } } do
	local y = spec[5]
	local holder = mk("Frame", spec[1], wallet, with(box(18, y, 236, 52), { ZIndex = 2 }))
	scale(holder)
	local p = mk("Frame", "Pill", holder, with(box(0, 0, 236, 52), { BackgroundColor3 = Color3.fromHex("#0E0E12"), BackgroundTransparency = 0.1, ZIndex = 2 }))
	corner(p, 12)
	img("Icon", holder, spec[2], 6, 3, 46, 46, { ScaleType = Enum.ScaleType.Fit, ZIndex = 3 })
	label("Amount", holder, spec[4], 32, WHITE, 60.5, 5.5, 132, 32, { TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	local plusBtn = mk("ImageButton", "PlusBtn", holder, with(box(194, 8, 36, 36), { Image = "", Selectable = true, ZIndex = 4 }))
	scale(plusBtn)
	img("Art", plusBtn, spec[3], 0, 0, 36, 36, { ZIndex = 4 })
	img("Plus", plusBtn, A.plus, 8, 8, 20, 20, { ZIndex = 5 })
	local _ = k
end

------------------------------------------------------------------------------------------------------------------------
-- Fx: the toast (USE / notices) and the gamepad focus ring
------------------------------------------------------------------------------------------------------------------------
local fx = group("Fx", board, 12)
local toast = mk("Frame", "Toast", fx, with(box(770, 846, 380, 66), { BackgroundColor3 = Color3.fromHex("#06061A"), BackgroundTransparency = 0.12, Visible = false, ZIndex = 20 }))
corner(toast, 33)
stroke(toast, 3, WHITE, 0.2)
scale(toast)
label("Text", toast, "2× XP · 30 MIN", 30, WHITE, 0, 2, 380, 66, { ZIndex = 21 })
local ring = mk("Frame", "FocusRing", fx, with(box(0, 0, 100, 100), { Visible = false, ZIndex = 19 }))
corner(ring, 12)
stroke(ring, 4, WHITE)
local glow = mk("UIStroke", "Glow", ring, { Thickness = 10, Color = Color3.fromHex("#49F365"), Transparency = 0.7, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
local _ = glow

------------------------------------------------------------------------------------------------------------------------
-- Templates: one card (the rest look 160 x 176 and the selected look 204.5 x 222.4 riding one growing box), the badge,
-- the count splat. Card box = the slot (the binder places it); everything inside is in card px (slot top-left = 0, 0)
------------------------------------------------------------------------------------------------------------------------
local templates = mk("Frame", "Templates", root, { Size = UDim2.fromScale(0, 0), Position = UDim2.fromScale(0.5, 0.5), Visible = false })
local card = mk("ImageButton", "Card", templates, with(box(0, 0, 160, 176), { Image = "", Selectable = true, ZIndex = 1 }))
scale(card)
-- rest look (Figma Card 2 / the 11-16 tile look): Tile (gradient), Clip > Art + Shine, Strip, ItemName, Count, Shade
local rest = mk("Frame", "RestLook", card, with(box(0, 0, 160, 176), { ZIndex = 1 }))
scale(rest, "Grow", 1)
local tile = mk("Frame", "Tile", rest, with(box(0, 0, 160, 176), { BackgroundColor3 = WHITE, BackgroundTransparency = 0, ZIndex = 1 }))
mk("UIGradient", "Shade", tile, { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#FCFCFC"), Color3.fromHex("#C8C8CB")) })
local rclip = mk("Frame", "Clip", rest, with(box(0, 0, 160, 176), { ClipsDescendants = true, ZIndex = 2 }))
img("Art", rclip, "", 22.4, 8.76, 115.2, 119.7, { ScaleType = Enum.ScaleType.Fit, ZIndex = 2 })
mk("Frame", "Holder", rclip, with(box(0, 0, 160, 146), { ZIndex = 3 })) -- a skin's ViewportFrame / a title's TitleRender
local rshine = mk("Frame", "Shine", rclip, with(box(0, 0, 160, 176), { BackgroundColor3 = WHITE, BackgroundTransparency = 0.1, Visible = false, ZIndex = 4 }))
local _ = rshine
img("Strip", rest, A.strip, -1, 145, 162, 32, { ZIndex = 5 })
fitLabel("ItemName", rest, "DANCE", 23, Color3.fromHex("#2B3352"), 8, 153.5, 144, 24, { ZIndex = 6 })
local rcount = mk("Frame", "Count", rest, with(box(-14, -16, 72, 62), { Rotation = -10, Visible = false, ZIndex = 8 }))
img("Splat", rcount, A.splat, 0, 0, 72, 62, { ImageColor3 = Color3.fromHex("#49F365"), ScaleType = Enum.ScaleType.Crop, ZIndex = 8 })
local rcl = label("Label", rcount, "x7", 25, WHITE, 0, 0, 72, 62, { ZIndex = 9 })
stroke(rcl, 2.5, Color3.fromHex("#0B2A10"), 0, Enum.ApplyStrokeMode.Contextual)
mk("Frame", "Shade", rest, with(box(0, 0, 160, 176), { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.28, Visible = false, ZIndex = 7 }))

-- selected look "SelLook" (never a child named "Selected": GuiButton.Selected is a property) (Figma Card 1 2214:1135): your outline (gold = Legendary plate; the four other rarities are kept for
-- OutlineByRarity), the picture (tile + strip clipped to the card's chamfer), the art, the name, the locked shade, the count
local sel = mk("Frame", "SelLook", card, with(box(-40.6, -49.4, 204.5, 222.4), { ZIndex = 2 }))
scale(sel, "Grow", 1)
local outline = img("Outline", sel, A.outline, -4.1, -4.1, 212.7, 230.6, { ZIndex = 1 })
outline:SetAttribute("Legendary", A.outline)
outline:SetAttribute("Common", A.outlineCommon)
outline:SetAttribute("Uncommon", A.outlineUncommon)
outline:SetAttribute("Rare", A.outlineRare)
outline:SetAttribute("Epic", A.outlineEpic)
img("Face", sel, A.face, 2.3, 2.3, 200.5, 218.5, { ZIndex = 2 })
img("Art", sel, "", 31.0, 14.2, 142.6, 149.2, { ScaleType = Enum.ScaleType.Fit, ZIndex = 3 })
mk("Frame", "Holder", sel, with(box(3.3, 3.3, 198, 182), { ZIndex = 4 }))
img("Shine", sel, A.faceWhite, 2.3, 2.3, 200.5, 218.5, { ImageTransparency = 0.1, Visible = false, ZIndex = 5 })
fitLabel("ItemName", sel, "DANCE", 26, Color3.fromHex("#2B3352"), 14.25, 194.4, 176, 27, { ZIndex = 6 })
img("Shade", sel, A.faceWhite, 2.3, 2.3, 200.5, 218.5, { ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.5, Visible = false, ZIndex = 7 })
local scount = mk("Frame", "Count", sel, with(box(-16, -2, 82.8, 71.3), { Rotation = -10, Visible = false, ZIndex = 9 }))
img("Splat", scount, A.splat, 0, 0, 82.8, 71.3, { ImageColor3 = Color3.fromHex("#49F365"), ScaleType = Enum.ScaleType.Crop, ZIndex = 9 })
local scl = label("Label", scount, "x7", 29, WHITE, 0, 0, 82.8, 71.3, { ZIndex = 10 })
stroke(scl, 2.9, Color3.fromHex("#0B2A10"), 0, Enum.ApplyStrokeMode.Contextual)

-- the equipped check (Figma Equipped Badge 2214:1148): rest = the tile's top-right, selected = the frame's spot
local badge = img("Badge", card, A.badge, 108.8, 7.0, 44.24, 42.26, { Visible = false, ZIndex = 10 })
scale(badge)
card:SetAttribute("Emote", A.emote)

local function total(): number
	local n = 0
	for _, v in count do
		n += v
	end
	return n
end
gui.Parent = drafts
local parts = {}
for k, v in count do
	table.insert(parts, k .. "=" .. v)
end
table.sort(parts)
local bad = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		bad += 1
	end
end
return "built Drafts." .. NAME .. ": " .. total() .. " instances (" .. table.concat(parts, ", ") .. ") | anchors not 0.5,0.5: " .. bad
