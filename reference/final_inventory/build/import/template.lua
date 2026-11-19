--!nocheck
-- FinalInventory runtime template: StarterGui.UI.Drafts.InventoryScreen_Final (inv-import, 2026-11-04).
-- CONTRACT reference/final_inventory/build/CONTRACT.md §3: one ScreenGui holding the Frame `Final`; the lead moves `Final`
-- into the live StarterGui.UI.InventoryScreen at the swap. Built from the Figma frame FInalInventory 1606:1144 in design
-- px (the 1920 x 1080 board from its Base Color corner), converted to Scale; AnchorPoint 0.5, 0.5 on every GuiObject.
-- Pictures: the import's uploads (reference/final_inventory_figma_export/uploads.json) + the white template art made by
-- make_art.py (build/import/art/uploads.json) + reused game art (the shared white voter splat, InkSplat, CrateIcons).
-- Refuses to overwrite: rename an old copy first. Run in Studio Edit mode (staged ModuleScript + loadstring).

local DW, DH = 1920, 1080
local A = {
	Pattern = "rbxassetid://106587551658859", -- import R25: Base Color's Pattern (black shapes, alpha)
	Splat = "rbxassetid://130896131250780", -- the Map Voting voter splat c0c1118a, white, 384 px (FinalSettings' upload)
	Box = "rbxassetid://93649113031180", -- import R5: the pop-up Box #212121 + its 35 % shadow
	Back = "rbxassetid://136020789390784", -- import R78: BACK's rough shape, white
	CoinHolder = "rbxassetid://84243658160584", -- import R79 (white; #0E0E0E at 90 %)
	GemHolder = "rbxassetid://138792083254063", -- import R83
	CoinTile = "rbxassetid://99429369803652", -- import R80: the coin "+" tile (yellow)
	GemTile = "rbxassetid://98687008227841", -- import R84: the gem "+" tile (blue)
	PlusGlyph = "rbxassetid://113292739733879", -- import R81 (= R85): the "+" glyph, white (#1A1A1A)
	CoinIcon = "rbxassetid://93848657319439", -- import R82 (= LobbyHUDNewPolished's coin)
	GemIcon = "rbxassetid://136366662359174", -- import R86
	DescBg = "rbxassetid://134139734667547", -- import R9: the rough 159 x 50 shape, white, no shadow
	Plate = "rbxassetid://72761593329626", -- import R26: the card plate (notched 270 x 335), white
	Face = "rbxassetid://79226514636401", -- art/face_white.png: face 262 x 327 + its 0,2,r6 35 % shadow, white
	FaceFlat = "rbxassetid://132701100960200", -- art/face_flat.png: the face shape alone, white (Shade)
	B159 = "rbxassetid://87882435959916", -- art/b159_white.png: CONTENTS shape + 0,4,r6 shadow, white
	B75 = "rbxassetid://115144215140501", -- art/b75_white.png: amount shape + shadow, white
	TexFace = "rbxassetid://136000448795295", -- art/tex_face.png: bold halftone cut to the face's top-right corner
	TexB159 = "rbxassetid://105813064831343", -- art/tex_b159.png: bold halftone cut to CONTENTS' right end
	TexB75 = "rbxassetid://99881080723967", -- art/tex_b75.png: bold halftone cut to an amount's right end
	Lift = "rbxassetid://108576240100748", -- art/lift.png: the face's hover shadow (0,8,r12), black
	Spinner = "rbxassetid://139271807416787", -- art/spinner.png: the preview's ring (35 % ring + white quarter)
	Koi = "rbxassetid://84947905280829", -- InventoryModel.CrateIcons.KoiCrate (sample picture)
	Ink1 = "rbxassetid://100490368720940", -- Client.UI.InkSplat.Art.Splats[1]
	Ink2 = "rbxassetid://99892032649095", -- Client.UI.InkSplat.Art.Splats[2]
}
local C = {
	Bg = Color3.fromHex("FF5C5C"),
	Green = Color3.fromHex("49F365"),
	Blue = Color3.fromHex("5AB2FF"),
	Red = Color3.fromHex("FF3D5E"),
	X = Color3.fromHex("F34949"),
	Gold = Color3.fromHex("FCC604"),
	GemBlue = Color3.fromHex("2E95FA"),
	Sub = Color3.fromHex("CFCFCF"),
	Track = Color3.fromHex("2E2E2E"),
	Shade = Color3.fromHex("151515"),
	Holder = Color3.fromHex("0E0E0E"),
	Glyph = Color3.fromHex("1A1A1A"),
	White = Color3.new(1, 1, 1),
	KoiPlate = Color3.fromHex("C58C3C"),
	KoiFace = Color3.fromHex("F58F01"),
	EmptySub = Color3.fromHex("FFE3E3"),
}
-- the contents list's five colours (the user's five card colours, D20), best first
local TIERS = {
	{ "LEGENDARY", "F58F01", "2 skins · 0 owned", "6%", 6 / 35 },
	{ "EPIC", "BC01F5", "1 skin · 0 owned", "11%", 11 / 35 },
	{ "RARE", "0192F5", "2 skins · 1 owned", "18%", 18 / 35 },
	{ "UNCOMMON", "01F511", "3 skins · 1 owned", "30%", 30 / 35 },
	{ "COMMON", "E9E9E9", "4 skins · 2 owned", "35%", 1 },
}

local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI, "StarterGui.UI is missing")
local DRAFTS = UI:FindFirstChild("Drafts")
assert(DRAFTS, "StarterGui.UI.Drafts is missing")
assert(DRAFTS:FindFirstChild("InventoryScreen_Final") == nil, "Drafts.InventoryScreen_Final already exists (rename it first)")

-- a parent record: { inst, w, h, z }  (w, h = its design size; children are placed in it in design px)
local function rec(inst, w, h)
	return { inst = inst, w = w, h = h, z = 0 }
end

local function place(inst, parent, x, y, w, h, rot)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((x + w / 2) / parent.w, (y + h / 2) / parent.h)
	inst.Size = UDim2.fromScale(w / parent.w, h / parent.h)
	inst.Rotation = rot or 0
	parent.z += 1
	inst.ZIndex = parent.z
	inst.Parent = parent.inst
	return inst
end

local function frame(parent, name, x, y, w, h, props)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	for k, v in props or {} do
		f[k] = v
	end
	place(f, parent, x, y, w, h, props and props.Rotation)
	return f
end

local function image(parent, name, x, y, w, h, asset, props)
	local im = Instance.new("ImageLabel")
	im.Name = name
	im.BackgroundTransparency = 1
	im.BorderSizePixel = 0
	im.Image = asset or ""
	im.ScaleType = Enum.ScaleType.Stretch
	for k, v in props or {} do
		im[k] = v
	end
	place(im, parent, x, y, w, h, props and props.Rotation)
	return im
end

local function button(parent, name, x, y, w, h)
	local b = Instance.new("ImageButton")
	b.Name = name
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Image = ""
	b.AutoButtonColor = false
	place(b, parent, x, y, w, h)
	local pose = Instance.new("UIScale")
	pose.Name = "Pose"
	pose.Parent = b
	return b
end

-- one line of FredokaOne (TextScaled, FitLine: the box height is the text size, 1.155 x the Figma px)
local function text(parent, name, x, y, w, h, str, props)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	t.TextScaled = true
	t.Text = str
	t.TextColor3 = C.White
	t.TextXAlignment = Enum.TextXAlignment.Center
	t.TextYAlignment = Enum.TextYAlignment.Center
	t:SetAttribute("FitLine", true)
	for k, v in props or {} do
		t[k] = v
	end
	place(t, parent, x, y, w, h, props and props.Rotation)
	return t
end

-- the shared white voter splat (Figma FILLs a square image into its rect: ScaleType Crop)
local function splat(parent, name, cx, cy, w, h, figmaDeg, color, visible)
	return image(parent, name, cx - w / 2, cy - h / 2, w, h, A.Splat, {
		ImageColor3 = color,
		ScaleType = Enum.ScaleType.Crop,
		Rotation = -figmaDeg,
		Visible = visible,
	})
end

local function corner(inst, px)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = inst
	return c
end

local function aspect(inst)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = DW / DH
	a.AspectType = Enum.AspectType.FitWithinMaxSize
	a.DominantAxis = Enum.DominantAxis.Width
	a.Parent = inst
	return a
end

-- ------------------------------------------------------------------------------------------------ the ScreenGui
local gui = Instance.new("ScreenGui")
gui.Name = "InventoryScreen_Final"
gui.Enabled = false
gui.DisplayOrder = 0 -- as the live InventoryScreen (ScreenPolicy gives it 42 at run time)
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ClipToDeviceSafeArea = true
pcall(function()
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.FullscreenExtension
end)
gui:SetAttribute("DesignWidth", DW)
gui:SetAttribute("DesignHeight", DH)
gui:SetAttribute("Figma", "1606:1144 FInalInventory")
gui:SetAttribute("Version", "InventoryFinal")
gui:SetAttribute("Note", "Runtime template for the Final inventory look (inv-import 2026-11-04): reference/final_inventory/build/import/README.md. The lead moves `Final` into UI.InventoryScreen at the swap.")

local screenRec = { inst = gui, w = DW, h = DH, z = 0 }
local final = Instance.new("Frame")
final.Name = "Final"
final.BackgroundTransparency = 1
final.BorderSizePixel = 0
final.AnchorPoint = Vector2.new(0.5, 0.5)
final.Position = UDim2.fromScale(0.5, 0.5)
final.Size = UDim2.fromScale(1, 1)
final.Visible = false -- the binder shows it
final.ZIndex = 3
final:SetAttribute("Version", "InventoryFinal")
final:SetAttribute("Figma", "1606:1144 FInalInventory")
final:SetAttribute("DesignWidth", DW)
final:SetAttribute("DesignHeight", DH)
final.Parent = gui
local F = rec(final, DW, DH)

-- Background: Base Color + Pattern, the whole screen at any aspect (outside the Board too)
local bg = Instance.new("Frame")
bg.Name = "Background"
bg.BackgroundColor3 = C.Bg
bg.BackgroundTransparency = 0
bg.BorderSizePixel = 0
bg.AnchorPoint = Vector2.new(0.5, 0.5)
bg.Position = UDim2.fromScale(0.5, 0.5)
bg.Size = UDim2.fromScale(1, 1)
bg.ZIndex = 1
bg.Parent = final
local pattern = Instance.new("ImageLabel")
pattern.Name = "Pattern"
pattern.BackgroundTransparency = 1
pattern.BorderSizePixel = 0
pattern.Image = A.Pattern
pattern.ScaleType = Enum.ScaleType.Crop -- covers the screen like the Figma frame
pattern.AnchorPoint = Vector2.new(0.5, 0.5)
pattern.Position = UDim2.fromScale(0.5, 0.5)
pattern.Size = UDim2.fromScale(1, 1)
pattern.ZIndex = 1
pattern.Parent = bg

-- Board: the 1920 x 1080 frame, centred, aspect-locked (the --board scaling)
local boardInst = Instance.new("Frame")
boardInst.Name = "Board"
boardInst.BackgroundTransparency = 1
boardInst.BorderSizePixel = 0
boardInst.AnchorPoint = Vector2.new(0.5, 0.5)
boardInst.Position = UDim2.fromScale(0.5, 0.5)
boardInst.Size = UDim2.fromScale(1, 1)
boardInst.ZIndex = 2
aspect(boardInst)
boardInst.Parent = final
local B = rec(boardInst, DW, DH)

-- SplatsBehind: the three green corner splats (the full board, so the binder re-places them in board px)
local behind = frame(B, "SplatsBehind", 0, 0, DW, DH)
local SB = rec(behind, DW, DH)
splat(SB, "TopRight", 1700, 213, 120, 120, 12, C.Green, true)
splat(SB, "BottomRight", 820, 913, 159, 150, 10, C.Green, true)
splat(SB, "BottomLeft", 262, 896, 130, 130, -18, C.Green, true)

-- Grid: the cards' scrolling box (cards span x 260..1706, y 205..921; room for the count splats' stamp, hover, lift)
local grid = Instance.new("ScrollingFrame")
grid.Name = "Grid"
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.ScrollBarThickness = 0
grid.ScrollBarImageTransparency = 1
grid.ScrollingDirection = Enum.ScrollingDirection.Y
grid.CanvasSize = UDim2.fromScale(1540 / DW, 820 / DH) -- CanvasSize Scale is relative to the PARENT (the Board): canvas = the Grid box at rest
grid.AutomaticCanvasSize = Enum.AutomaticSize.None
grid.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
grid.Selectable = false
grid.ClipsDescendants = true
place(grid, B, 190, 135, 1540, 820)
grid:SetAttribute("SlotOrigin", Vector2.new(70, 70)) -- the first card's plate corner inside the Grid (design px)
grid:SetAttribute("SlotStep", Vector2.new(294, 381)) -- the Figma grid: 5 per row, 294 / 381 px apart

-- Left: BACK
local left = frame(B, "Left", 17, 970, 265.29, 83.47)
local L = rec(left, 265.29, 83.47)
local back = button(L, "BackBtn", 0, 0, 265.29, 83.47)
local BK = rec(back, 265.29, 83.47)
splat(BK, "Splat", 0.075 * 83.47, 83.47 / 2, 1.43 * 83.47, 1.43 * 83.47, 9, C.Red, false) -- I3: left end, under the art
image(BK, "Art", -1, -1, 268, 86, A.Back, { ImageColor3 = C.Red })
text(BK, "Label", 68.5, 19.1, 128.8, 46.2, "BACK")

-- Right: coins + gems
local right = frame(B, "Right", 1414, 24, 450, 61)
local R = rec(right, 450, 61)
local function currency(name, x, y, w, h, spec)
	local g = frame(R, name, x, y, w, h)
	local G = rec(g, w, h)
	image(G, "Holder", spec.hold[1], spec.hold[2], spec.hold[3], spec.hold[4], spec.holder, { ImageColor3 = C.Holder, ImageTransparency = 0.1 })
	image(G, "Icon", spec.icon[1], spec.icon[2], spec.icon[3], spec.icon[4], spec.iconAsset, { Rotation = spec.iconRot or 0 })
	text(G, "Amount", spec.num[1], spec.num[2], spec.num[3], spec.num[4], "999,999", { TextXAlignment = Enum.TextXAlignment.Right })
	local p = button(G, "PlusBtn", spec.plus[1], spec.plus[2], spec.plus[3], spec.plus[4])
	local P = rec(p, spec.plus[3], spec.plus[4])
	local s = 2.2 * 0.6 * spec.plus[3] -- the preview's centred press splat (size 2.2 at InkFx Size 0.6)
	splat(P, "Splat", spec.plus[3] / 2, spec.plus[4] / 2, s, s, 0, spec.ink, false)
	image(P, "Art", -1, -1, 37, 37, spec.tile)
	image(P, "Plus", 8.6, 8.7, 18, 18, A.PlusGlyph, { ImageColor3 = C.Glyph })
	text(G, "Gain", spec.gain[1], spec.gain[2], 160, 31.2, "+2,500", { TextXAlignment = Enum.TextXAlignment.Left, Visible = false })
	return g
end
-- Figma boxes (board px): coin hold 1439.6, 34.3, 192.4 x 42.9 (the white picture has a 1 px margin), plus 1593.3, 38.2,
-- 34.7; icon 1414, 31, 49.5; number right edge 1585.3 (centre y 55.7). Gem hold 1670.7, 33.1, 193.3 x 43.1, plus 1823.2,
-- 36.9, 34.4; icon 1640, 24, 61 (a 50 px square turned 15 deg); number right edge 1806.2 (centre y 54.1).
currency("Coins", 0, 7, 218, 49.6, {
	hold = { 24.6, 2.3, 195, 45 }, holder = A.CoinHolder,
	icon = { 0, 0, 49.6, 49.6 }, iconAsset = A.CoinIcon,
	num = { 46, 7.35, 125.27, 34.7 },
	plus = { 179.35, 7.25, 34.7, 34.7 }, tile = A.CoinTile, ink = C.Gold,
	gain = { 9.9, 52.2 },
})
currency("Gems", 226, 0, 224, 61, {
	hold = { 29.7, 8.1, 196, 46 }, holder = A.GemHolder,
	icon = { 5.6, 5.6, 49.8, 49.8 }, iconAsset = A.GemIcon, iconRot = 15,
	num = { 63, 12.75, 103.22, 34.7 },
	plus = { 183.2, 12.9, 34.4, 34.4 }, tile = A.GemTile, ink = C.GemBlue,
	gain = { 12.2, 58.2 },
})

-- a pop-up button: Pose, Art (white shape + shadow, tinted), Texture (halftone at its right end, transparent at rest),
-- Splat (the user's drawn spot, hidden until a click), Label, [Spinner]
local function popButton(parent, name, x, y, w, art, tex, texBox, color, sp, label, labelBox, spinner)
	local b = button(parent, name, x, y, w, 50)
	local Bt = rec(b, w, 50)
	image(Bt, "Art", -7, -3, w + 14, 64, art, { ImageColor3 = color })
	image(Bt, "Texture", texBox[1], texBox[2], texBox[3], texBox[4], tex, { ImageTransparency = 1 })
	splat(Bt, "Splat", sp[1], sp[2], sp[3], sp[4], sp[5], color, false)
	text(Bt, "Label", labelBox[1], labelBox[2], labelBox[3], labelBox[4], label)
	if spinner then
		image(Bt, "Spinner", w / 2 - 12, 13, 24, 24, A.Spinner, { Visible = false })
	end
	return b
end

-- Popup: the CrateOpening group's box (656, 327, 704 x 376.16); its Box (the dark panel) sits at (0, 68) inside it
local popup = frame(B, "Popup", 656, 327, 704, 376.16, { Visible = false })
local PU = rec(popup, 704, 376.16)
local pose = Instance.new("UIScale")
pose.Name = "Pose"
pose.Parent = popup
local flash = frame(PU, "Flash", 0, 68, 635.52, 308.16)
local FL = rec(flash, 635.52, 308.16)
-- I1: two splats under the Box, 1 + 0.6 * Size by 1 + 0.8 * Size of it (InkFx Size 0.6); the binder tints and lands them
image(FL, "Ink1", 635.52 * -0.18, 308.16 * -0.24, 635.52 * 1.36, 308.16 * 1.48, A.Ink1, { Visible = false })
image(FL, "Ink2", 635.52 * -0.18, 308.16 * -0.24, 635.52 * 1.36, 308.16 * 1.48, A.Ink2, { Visible = false })
local box = image(PU, "Box", -12.5, 59.32, 661, 334, A.Box)
box:SetAttribute("Panel", Rect.new(12.5, 8.68, 648.02, 316.84)) -- the panel inside the picture (design px; the rest is shadow)
-- the X: a 120 x 120 hit box centred on the red splat (the Box's top-right corner, Figma centre 1292.5, 394.5)
local close = button(PU, "CloseBtn", 576.5, 7.5, 120, 120)
local CL = rec(close, 120, 120)
splat(CL, "Splat", 60, 60, 117.682, 115.359, 10.407, C.X, true)
text(CL, "X", 40.65, 39.55, 40, 40.4, "X")
text(PU, "Title", 77.5, 83.9, 500, 46.2, "Koi Crate")
image(PU, "Art", 253, 141, 147.84, 144.96, A.Koi, { ScaleType = Enum.ScaleType.Fit })
text(PU, "Owned", 267.5, 238.8, 120, 40.4, "x7", { TextColor3 = C.Sub })
-- Desc: the consumable state (1643:43), where CONTENTS is
local desc = frame(PU, "Desc", 56, 297.48, 159, 50, { Visible = false })
local DS = rec(desc, 159, 50)
image(DS, "Bg", -1, -1, 161, 52, A.DescBg, { ImageColor3 = C.Track })
text(DS, "Line1", 4, 7.25, 151, 18.5, "Doubles coins", { TextColor3 = C.Sub })
text(DS, "Line2", 4, 24.25, 151, 18.5, "30 min each use", { TextColor3 = C.Sub })
-- List: CONTENTS' view in the pop-up's style (the preview's buildPop: rows at Box (44, 72 + 29.5 j), 548 x 26)
local list = frame(PU, "List", 44, 140, 548, 144, { Visible = false })
local LI = rec(list, 548, 144)
for j, t in TIERS do
	local row = frame(LI, "Row" .. j, 0, (j - 1) * 29.5, 548, 26)
	local RW = rec(row, 548, 26)
	local col = Color3.fromHex(t[2])
	local bar = frame(RW, "Bar", 0, 2, 7, 22, { BackgroundTransparency = 0, BackgroundColor3 = col })
	corner(bar, 3)
	text(RW, "Tier", 18, 13 - 11.55, 150, 23.1, t[1], { TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left })
	text(RW, "Skins", 172, 13.5 - 9.25, 190, 18.5, t[3], { TextColor3 = C.Sub, TextXAlignment = Enum.TextXAlignment.Left })
	local track = frame(RW, "Track", 362, 8, 118, 10, { BackgroundTransparency = 0, BackgroundColor3 = C.Track, ClipsDescendants = true })
	corner(track, 6)
	local TR = rec(track, 118, 10)
	local fill = frame(TR, "Fill", 0, 0, 118 * t[5], 10, { BackgroundTransparency = 0, BackgroundColor3 = col })
	corner(fill, 6)
	fill:SetAttribute("Share", t[5])
	text(RW, "Chance", 486, 13 - 11.55, 62, 23.1, t[4], { TextXAlignment = Enum.TextXAlignment.Right })
end
-- the buttons: CONTENTS, then the amounts (64 px after CONTENTS, 24 px between amounts, the row centred on board x 960)
-- splat spots measured in the user's selected states: CONTENTS centre (-6.2, 30.5), 60.31 x 57.18 at 29 deg relative to the
-- button (31 deg once the button is turned 2 deg); amounts centre (-9.16, 27.84), 81.33 x 79.73 at 30.5 (32.5 turned)
popButton(PU, "ContentsBtn", 56, 297.48, 159, A.B159, A.TexB159, { 103.5, 0, 55.5, 50 }, C.Blue,
	{ -6.205, 30.544, 60.312, 57.177, 28.992 }, "CONTENTS", { 9.15, 10.55, 139.7, 28.9 }, false)
for j, x in { 279, 378, 477 } do
	popButton(PU, "Open" .. j, x, 297.48, 75, A.B75, A.TexB75, { 19.5, 0, 55.5, 50 }, C.Green,
		{ -9.161, 27.839, 81.333, 79.727, 30.503 }, ({ "x1", "x5", "x10" })[j], { 5.5, 10.55, 64, 28.9 }, true)
end
text(PU, "Notice", 40, 350.5, 555.52, 20.8, "", { TextColor3 = C.Sub, Visible = false })

-- Empty: the hidden "Empty (state)" 1643:49 (789.5, 424, 387 x 182.5)
local empty = frame(B, "Empty", 789.5, 424, 387, 182.5, { Visible = false })
local EM = rec(empty, 387, 182.5)
text(EM, "TitleShadow", 0, 5.25, 387, 53.1, "No crates yet", { TextColor3 = Color3.new(0, 0, 0), TextTransparency = 0.75 })
text(EM, "Title", 0, 1.25, 387, 53.1, "No crates yet")
text(EM, "Sub", -13.6, 68.15, 414.2, 27.7, "They'll be in the Shop when it opens", { TextColor3 = C.EmptySub })
local shop = button(EM, "ShopBtn", 94.13, 120, 198.75, 62.5)
local SH = rec(shop, 198.75, 62.5)
splat(SH, "Splat", 0.075 * 62.5, 31.25, 1.43 * 62.5, 1.43 * 62.5, 9, C.Green, false)
image(SH, "Art", -8.75, -3.75, 216.25, 80, A.B159, { ImageColor3 = C.Green }) -- CONTENTS' shape at 1.25 (Figma 1643:46)
text(SH, "Label", 24.4, 13.1, 150, 35.8, "SHOP")

-- FlyLayer: ink droplets and flying splats, above everything; FocusRing: the pad ring (FinalSettings' pattern)
frame(B, "FlyLayer", 0, 0, DW, DH)
local ring = frame(B, "FocusRing", 252, 197, 286, 351, { Visible = false })
local glow = Instance.new("Frame")
glow.Name = "Glow"
glow.BackgroundTransparency = 1
glow.BorderSizePixel = 0
glow.AnchorPoint = Vector2.new(0.5, 0.5)
glow.Position = UDim2.fromScale(0.5, 0.5)
glow.Size = UDim2.fromScale(1, 1)
glow.ZIndex = 1
glow.Parent = ring
local glowStroke = Instance.new("UIStroke")
glowStroke.Color = C.Green
glowStroke.Thickness = 10
glowStroke.Transparency = 0.55
glowStroke:SetAttribute("BaseThickness", 10)
glowStroke.Parent = glow
corner(glow, 14)
local ringStroke = Instance.new("UIStroke")
ringStroke.Color = C.White
ringStroke.Thickness = 4
ringStroke:SetAttribute("BaseThickness", 4)
ringStroke.Parent = ring
corner(ring, 12)

-- ------------------------------------------------------------------------------------------------ Templates.Card
local templates = Instance.new("Frame")
templates.Name = "Templates"
templates.BackgroundTransparency = 1
templates.BorderSizePixel = 0
templates.AnchorPoint = Vector2.new(0.5, 0.5)
templates.Position = UDim2.fromScale(0.5, 0.5)
templates.Size = UDim2.fromScale(1, 1)
templates.Visible = false
templates.ZIndex = 4
aspect(templates)
templates.Parent = final
local T = rec(templates, DW, DH)
-- the card = the plate box 270 x 335 (Figma card 2 at 554, 205: the Koi Crate, orange)
local card = button(T, "Card", 554, 205, 270, 335)
local CD = rec(card, 270, 335)
image(CD, "Lift", -14, -6, 298, 361, A.Lift, { ImageTransparency = 1 }) -- M2: the deeper hover shadow (0,8,r12), 50 % = 0.5
image(CD, "Plate", -1, -1, 272, 337, A.Plate, { ImageColor3 = C.KoiPlate })
image(CD, "Face", -3, -1, 276, 341, A.Face, { ImageColor3 = C.KoiFace }) -- face at (4, 4), its shadow baked
local shade = image(CD, "Shade", 4, 4, 262, 327, A.FaceFlat, { ImageColor3 = C.Shade })
local grad = Instance.new("UIGradient")
grad.Rotation = 90
grad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.022, 1),
	NumberSequenceKeypoint.new(0.174, 0.85),
	NumberSequenceKeypoint.new(0.419, 0.571),
	NumberSequenceKeypoint.new(0.618, 0.33),
	NumberSequenceKeypoint.new(0.843, 0.01),
	NumberSequenceKeypoint.new(0.867, 0),
	NumberSequenceKeypoint.new(1, 0),
})
grad.Parent = shade
image(CD, "Texture", 123, 4, 143, 144.5, A.TexFace, { ImageTransparency = 1 })
image(CD, "Art", 61, 96, 147.84, 144.96, A.Koi, { ScaleType = Enum.ScaleType.Fit })
text(CD, "ItemName", 10, 253.6, 250, 23.8, "Koi Crate")
text(CD, "Subtitle", 10, 278.3, 250, 17.4, "Weapon Skin Crate", { TextColor3 = C.Sub })
local count = frame(CD, "Count", -46, -46, 100, 100) -- centred on the plate's top-left corner (4, 4)
local CT = rec(count, 100, 100)
splat(CT, "Splat", 50, 50, 87.172, 85.451, 10.407, C.Green, true)
text(CT, "Label", 15.5, 35.55, 70, 28.9, "x7")

-- ------------------------------------------------------------------------------------------------ place + checks
local CHS = game:GetService("ChangeHistoryService")
local recording = CHS:TryBeginRecording("FinalInventory template")
local placed, why = pcall(function()
	gui.Parent = DRAFTS
end)
if recording then
	CHS:FinishRecording(recording, if placed then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not placed then
	gui:Destroy()
	error("template not placed: " .. tostring(why))
end
local counts, off, named = {}, {}, {}
for _, d in gui:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(off, d:GetFullName())
	end
	if d.Name == "Name" or d.Name == "Parent" or d.Name == "Size" then
		table.insert(named, d:GetFullName())
	end
end
local summary = {}
for class, n in counts do
	table.insert(summary, class .. "=" .. n)
end
table.sort(summary)
return gui:GetFullName() .. " built: " .. table.concat(summary, ", ") .. " | anchors not 0.5,0.5: " .. #off
	.. (if #off > 0 then " (" .. table.concat(off, ", ", 1, math.min(#off, 5)) .. ")" else "")
	.. " | property-named children: " .. #named
