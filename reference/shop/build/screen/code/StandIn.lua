--!strict
--[[
	ShopFinal.StandIn — the CONTRACT §3 template (StarterGui.UI.Drafts.WeaponShopScreen_Final) built in code, so specs and
	previews of the Shop build run before shop-import's template exists (Shop build, 2026-11-04; the user: "Look at the
	entire plan and implement it into Studio ... Make sure all the features that are from the plan are working with
	Studio"). Names and nesting are reference/shop/build/CONTRACT.md §3; boxes are the preview's BOARD
	(reference/shop/preview/shop.js lines 82-119: Figma FinalShop 1598:738 px from its Base Color corner). Every GuiObject
	is anchored 0.5, 0.5 in Scale units (the 3,600's strike: 0, 0.5, it draws across from the left), every animated part
	has a `Pose` UIScale as its FIRST UIScale (a button's UiFxScale comes after it, so the Pose is the one Roblox applies),
	pictures are blank placeholders (Image ""), texts are the frame's own copy.
	  StandIn.build(): ScreenGui         a fresh, non-Archivable tree (gui attribute StandIn = true)
	  StandIn.template(): ScreenGui?     the real draft when it exists (never edit it: clone it)
	  StandIn.clone(): ScreenGui         a non-Archivable copy of the real draft, else StandIn.build()
	Pure: no connections, nothing runs at require.
	Owner: Shop build, session "Shop build: screen binder + motion" (reference/shop/build/screen/CHANGES.md).
]]

local StarterGui = game:GetService("StarterGui")

local StandIn = {}

StandIn.Name = "WeaponShopScreen_Final"
StandIn.DesignWidth = 1920
StandIn.DesignHeight = 1080

local W, H = 1920, 1080
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local OLD_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy) -- Montserrat Black (900)
local function hex(value: string): Color3
	return Color3.fromHex(value)
end
local COL = {
	Purple = hex("c05cff"),
	Yellow = hex("ffc25a"),
	Pink = hex("f3496e"),
	Legend = hex("ffc12a"),
	Header = hex("191919"),
	HeaderLabel = hex("ffc24a"),
	Refresh = hex("e2ccff"),
	Sub = hex("cfcfcf"),
	Includes = hex("b4b4b4"),
	Gold = hex("f2b24a"),
	Old = hex("8a8a8a"),
	Epic = hex("e81ad8"),
	TagYellow = hex("ffc24a"),
	Owned = hex("1b1b1b"),
	Red = hex("ff3d5e"),
	Green = hex("49f365"),
	Shade = hex("151515"),
	Pill = hex("1b1b1b"),
	White = Color3.new(1, 1, 1),
	Black = Color3.new(0, 0, 0),
	Plates = { hex("44be5a"), hex("4467be"), hex("7844be") },
	Faces = { hex("01f511"), hex("0192f5"), hex("bc01f5") },
}

-- the four card tags of the frame: label, size (Figma px), shape colour, label colour
local TAGS = {
	EPIC = { W = 105, H = 31, Fill = COL.Epic, Text = COL.White },
	NEW = { W = 105, H = 31, Fill = COL.TagYellow, Text = COL.Black },
	POPULAR = { W = 105, H = 32, Fill = COL.Pink, Text = COL.White },
	["BEST VALUE"] = { W = 119, H = 31, Fill = COL.TagYellow, Text = COL.Black },
}

----------------------------------------------------------------------------------------------------------- builders
-- box = { x, y, w, h } in the parent's design px (top-left corner); pw, ph = the parent's design size
local function place(object: GuiObject, box: { number }?, pw: number, ph: number)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	if box == nil then
		object.Position = UDim2.fromScale(0.5, 0.5)
		object.Size = UDim2.fromScale(1, 1)
		return
	end
	local x, y, w, h = box[1], box[2], box[3], box[4]
	object.Position = UDim2.fromScale((x + w / 2) / pw, (y + h / 2) / ph)
	object.Size = UDim2.fromScale(w / pw, h / ph)
end

local function new(className: string, name: string, parent: Instance, box: { number }?, pw: number?, ph: number?, z: number?): any
	local object = Instance.new(className) :: any
	object.Name = name
	if object:IsA("GuiObject") then
		object.BackgroundTransparency = 1
		object.BorderSizePixel = 0
		object.ZIndex = z or 1
		place(object, box, pw or W, ph or H)
	end
	if object:IsA("ImageLabel") or object:IsA("ImageButton") then
		object.Image = ""
		object.ScaleType = Enum.ScaleType.Stretch
	end
	object.Parent = parent
	return object
end

local function pose(parent: Instance): UIScale
	local scale = Instance.new("UIScale")
	scale.Name = "Pose"
	scale.Scale = 1
	scale.Parent = parent
	return scale
end

local function text(name: string, parent: Instance, box: { number }?, pw: number, ph: number, value: string, color: Color3, z: number?): TextLabel
	local label = new("TextLabel", name, parent, box, pw, ph, z) :: TextLabel
	label.FontFace = FONT
	label.Text = value
	label.TextColor3 = color
	label.TextScaled = true
	return label
end

local function image(name: string, parent: Instance, box: { number }?, pw: number, ph: number, color: Color3?, z: number?): ImageLabel
	local picture = new("ImageLabel", name, parent, box, pw, ph, z) :: ImageLabel
	if color ~= nil then
		picture.ImageColor3 = color
	end
	return picture
end

-- a tag / header: Frame { Shape ImageLabel, Label TextLabel } (+ Pose)
local function tag(name: string, parent: Instance, box: { number }, pw: number, ph: number, label: string, fill: Color3, ink: Color3, z: number?): Frame
	local frame = new("Frame", name, parent, box, pw, ph, z) :: Frame
	pose(frame)
	image("Shape", frame, nil, box[3], box[4], fill, 1)
	text("Label", frame, nil, box[3], box[4], label, ink, 2)
	return frame
end

-- a price button (CONTRACT §3): the transparent hit area with Face, SelectedFace, OwnedFace, Splat (under Label), Label, Pose
local function buyButton(parent: Instance, box: { number }, pw: number, ph: number, splat: { number }, label: string, z: number?): ImageButton
	local button = new("ImageButton", "BuyBtn", parent, box, pw, ph, z) :: ImageButton
	button.ImageTransparency = 1
	button.AutoButtonColor = false
	button.Selectable = true
	pose(button) -- first: UiFx's UiFxScale is added after it
	local w, h = box[3], box[4]
	image("Face", button, nil, w, h, COL.Yellow, 1)
	local selected = image("SelectedFace", button, nil, w, h, COL.Yellow, 2)
	selected.ImageTransparency = 1
	local owned = image("OwnedFace", button, nil, w, h, COL.Owned, 3)
	owned.Visible = false
	local cx, cy, sw, sh, turn = splat[1], splat[2], splat[3], splat[4], splat[5]
	local splatImage = image("Splat", button, { cx - sw / 2, cy - sh / 2, sw, sh }, w, h, COL.Yellow, 4)
	splatImage.Rotation = -turn -- Figma + (anticlockwise) = Roblox -
	splatImage.ImageTransparency = 1
	text("Label", button, nil, w, h, label, COL.Black, 5)
	return button
end

local CARD_W, CARD_H = 258.39, 345.12
local FACE_BOX = { 3.8, 4.1, 250.73, 336.88 }
local ITEM_BOX = { 58.4 - 3.8, 98.9 - 4.1, 141.48, 149.34 } -- relative to the face
local CARD_BUY = { 44.9, 266, 191.4, 51.5 }
local CARD_SPLAT = { -6.87, 25.05, 70, 73.02, 33.57 }

-- a layered card (11-04): Plate, Face { Art, Shade, Item [Pose] } [Pose], Tag, Name, Sub, BuyBtn, Pose
local function card(parent: Instance, name: string, x: number, y: number, pw: number, ph: number, col: number, tagName: string?, tagAt: { number }?, nameBox: { number }, subBox: { number }, title: string, sub: string): Frame
	local frame = new("Frame", name, parent, { x, y, CARD_W, CARD_H }, pw, ph, 1) :: Frame
	pose(frame)
	image("Plate", frame, nil, CARD_W, CARD_H, COL.Plates[col], 1)
	local face = new("Frame", "Face", frame, FACE_BOX, CARD_W, CARD_H, 2) :: Frame
	pose(face)
	image("Art", face, nil, FACE_BOX[3], FACE_BOX[4], COL.Faces[col], 1)
	image("Shade", face, nil, FACE_BOX[3], FACE_BOX[4], COL.Shade, 2)
	local item = image("Item", face, ITEM_BOX, FACE_BOX[3], FACE_BOX[4], nil, 3)
	pose(item)
	local look = TAGS[tagName or "EPIC"]
	local at = tagAt or { 19.1, 12 }
	local tagFrame = tag("Tag", frame, { at[1], at[2], look.W, look.H }, CARD_W, CARD_H, tagName or "", look.Fill, look.Text, 3)
	tagFrame.Visible = tagName ~= nil
	text("Name", frame, nameBox, CARD_W, CARD_H, title, COL.White, 3)
	text("Sub", frame, subBox, CARD_W, CARD_H, sub, COL.Sub, 3)
	buyButton(frame, CARD_BUY, CARD_W, CARD_H, CARD_SPLAT, "R$ 2,500", 4)
	return frame
end

----------------------------------------------------------------------------------------------------------- the tree
function StandIn.build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = StandIn.Name
	gui.Archivable = false
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui:SetAttribute("Version", "ShopFinal")
	gui:SetAttribute("Figma", "Splatoon UI › InkShot › FinalShop (1598:738)")
	gui:SetAttribute("DesignWidth", W)
	gui:SetAttribute("DesignHeight", H)
	gui:SetAttribute("StandIn", true)

	local screen = new("Frame", "Screen", gui) :: Frame
	local background = new("Frame", "Background", screen, nil, W, H, 1) :: Frame
	background.BackgroundColor3 = COL.Purple
	background.BackgroundTransparency = 0
	local pattern = image("Pattern", background, nil, W, H, COL.White, 1)
	pattern.ImageTransparency = 0.85

	local board = new("Frame", "Board", screen, nil, W, H, 2) :: Frame
	pose(board)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / H
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = board

	-- corner splats behind the deals (Splats Behind 1613:47): [cx, cy, w, h, Figma turn]
	local behind = new("Frame", "SplatsBehind", board, nil, W, H, 1) :: Frame
	for name, s in { SplatTopLeft = { 1006, 141, 190, 190, -18 }, SplatTopRight = { 1866, 200, 104, 104, 0 }, SplatBottomRight = { 1828, 912, 159, 150, 10 } } do
		local splat = image(name, behind, { s[1] - s[3] / 2, s[2] - s[4] / 2, s[3], s[4] }, W, H, COL.Green, 1)
		splat.Rotation = -s[5]
	end

	-- the Featured card (box 81, 97, 871.7 x 814.1; its parts relative to that box)
	local FW, FH = 871.7, 814.1
	local featured = new("Frame", "Featured", board, { 81, 97, FW, FH }, W, H, 2) :: Frame
	pose(featured)
	image("Art", featured, { -16, -6, 903, 846 }, FW, FH, COL.White, 1)
	local border = image("SplatOnBorder", featured, { 844 - 60, 603 - 60, 120, 120 }, FW, FH, COL.Green, 2)
	border.Rotation = 40
	tag("FeaturedTag", featured, { 31.7, 40.7, 176, 40.06 }, FW, FH, "FEATURED", COL.Pink, COL.White, 3)
	pose(text("Title", featured, { 36.3, 104.8, 323, 86 }, FW, FH, "CHRONOS", COL.White, 3))
	pose(text("Subtitle", featured, { 36.7, 189.9, 220, 37 }, FW, FH, "DARK EVO. SKIN", COL.Gold, 3))
	tag("RarityTag", featured, { 34.7, 239.7, 176, 40.06 }, FW, FH, "LEGENDARY", COL.Legend, COL.White, 3)
	pose(text("Includes", featured, { 37.2, 294.3, 248, 21 }, FW, FH, "INCLUDES SKIN • TRAIL • EMOTE", COL.Includes, 3))
	local TW, TH = 215.04, 45.12
	local timer = new("Frame", "Timer", featured, { 38.4, 720, TW, TH }, FW, FH, 3) :: Frame
	pose(timer)
	image("Pill", timer, nil, TW, TH, COL.Pill, 1)
	image("Clock", timer, { 56.4 - 38.4, 732.2 - 720, 19.76, 19.76 }, TW, TH, COL.Gold, 2)
	local ends = text("Label", timer, { 87.2 - 38.4, 730.8 - 720, 133, 23 }, TW, TH, "ENDS IN 2D 14H", COL.White, 2)
	ends.TextXAlignment = Enum.TextXAlignment.Left
	-- the price block: union of the button (524.7, 707.7, 255 x 70), the 3,600 tag (centre 788, 695; 62.4 x 25) and the sticker
	local PX, PY, PW, PH = 472.7, 682.5, 346.5, 95.2
	local price = new("Frame", "Price", featured, { PX, PY, PW, PH }, FW, FH, 4) :: Frame
	buyButton(price, { 524.7 - PX, 707.7 - PY, 255, 70 }, PW, PH, { -3.89, 36.51, 97.83, 95.69, 41.39 }, "R$ 2,500", 1)
	local OW, OH = 62.4, 25
	local old = new("Frame", "OldPrice", price, { 788 - OW / 2 - PX, 695 - OH / 2 - PY, OW, OH }, PW, PH, 2) :: Frame
	old.Rotation = -8 -- D29: Figma +8 (anticlockwise)
	pose(old)
	local oldLabel = text("Label", old, { 0.71, 0, 61, 25 }, OW, OH, "3,600", COL.Old, 1)
	oldLabel.FontFace = OLD_FONT
	local strike = new("Frame", "Strike", old, nil, OW, OH, 2) :: Frame
	strike.AnchorPoint = Vector2.new(0, 0.5) -- E4: it draws across from the left
	strike.Position = UDim2.fromScale(0, (11.83 + 2.88 / 2) / OH)
	strike.Size = UDim2.fromScale(1, 2.88 / OH)
	strike.BackgroundColor3 = COL.Old
	strike.BackgroundTransparency = 0
	local discount = tag("Discount", price, { 472.7 - PX, 688.7 - PY, 80, 32 }, PW, PH, "-30%", COL.Pink, COL.White, 3)
	local _ = discount

	-- DAILY DEALS (box 1013.7, 100.7, 850.3 x 397.42) and CURRENCY PACKS (1013.6, 522.7, 846.39 x 400.42)
	local DX, DY, DW, DH = 1013.7, 100.7, 850.3, 397.42
	local deals = new("Frame", "DailyDeals", board, { DX, DY, DW, DH }, W, H, 2) :: Frame
	tag("Header", deals, { 0, 0, 289, 40.06 }, DW, DH, "DAILY DEALS", COL.Header, COL.HeaderLabel, 2)
	local refresh = text("Refresh", deals, { 1671 - DX, 111.2 - DY, 175, 24 }, DW, DH, "REFRESH IN 5H 12M", COL.Refresh, 2)
	refresh.TextXAlignment = Enum.TextXAlignment.Right
	pose(refresh)
	local dealTags: { [number]: { any } } = { { "EPIC", { 19.1, 12 } }, { nil, nil }, { "NEW", { 13.1, 12 } } }
	for i, x in { 1017.6, 1311.6, 1605.6 } do
		local t = dealTags[i]
		card(deals, "Card" .. i, x - DX, 153 - DY, DW, DH, i, t[1], t[2], { 67.7, 212.2, 126, 25 }, { 80.7, 242.1, 99, 18 }, "CACTUS GUN", "WEAPON SKIN")
	end
	local KX, KY, KW, KH = 1013.6, 522.7, 846.39, 400.42
	local packs = new("Frame", "CurrencyPacks", board, { KX, KY, KW, KH }, W, H, 2) :: Frame
	tag("Header", packs, { 1013.7 - KX, 0, 289, 40.06 }, KW, KH, "CURRENCY PACKS", COL.Header, COL.HeaderLabel, 2)
	local packTags: { [number]: { any } } = { { nil, nil }, { "POPULAR", { 14.4, 11 } }, { "BEST VALUE", { 12.1, 11 } } }
	for i, x in { 1013.6, 1307.6, 1601.6 } do
		local t = packTags[i]
		card(packs, "Card" .. i, x - KX, 578 - KY, KW, KH, i, t[1], t[2], { 84.4, 212, 90, 25 }, { 97.4, 237, 64, 18 }, "500 Gems", "Currency")
	end

	-- BACK (17, 970, 265.3 x 83.5)
	local BW, BH = 265.3, 83.5
	local left = new("Frame", "Left", board, { 17, 970, BW, BH }, W, H, 3) :: Frame
	local back = new("ImageButton", "BackBtn", left, nil, BW, BH, 1) :: ImageButton
	back.ImageTransparency = 1
	back.AutoButtonColor = false
	pose(back)
	image("Face", back, nil, BW, BH, COL.Red, 1)
	text("Label", back, nil, BW, BH, "BACK", COL.White, 2)

	-- coins + gems (Right: 1414, 24, 450 x 61)
	local RX, RY, RW, RH = 1414, 24, 450, 61
	local right = new("Frame", "Right", board, { RX, RY, RW, RH }, W, H, 3) :: Frame
	local function counter(name: string, box: { number }, icon: { number }, holder: { number }, count: { number }, plus: { number }, gain: { number }, value: string, ink: Color3)
		local frame = new("Frame", name, right, { box[1] - RX, box[2] - RY, box[3], box[4] }, RW, RH, 1) :: Frame
		pose(frame)
		local bw, bh = box[3], box[4]
		local rel = function(b: { number }): { number }
			return { b[1] - box[1], b[2] - box[2], b[3], b[4] }
		end
		local holderImage = image("Holder", frame, rel(holder), bw, bh, COL.Black, 1)
		holderImage.ImageTransparency = 0.45
		local iconImage = image("Icon", frame, rel(icon), bw, bh, ink, 2)
		pose(iconImage)
		local countLabel = text("Count", frame, rel(count), bw, bh, value, COL.White, 3)
		pose(countLabel)
		local plusButton = new("ImageButton", "PlusBtn", frame, rel(plus), bw, bh, 3) :: ImageButton
		plusButton.AutoButtonColor = false
		pose(plusButton)
		plusButton.ImageColor3 = ink
		local gainLabel = text("Gain", frame, rel(gain), bw, bh, "+500", ink, 4)
		gainLabel.TextXAlignment = Enum.TextXAlignment.Left
		gainLabel.Visible = false
	end
	counter("Coins", { 1414, 31, 218, 49.5 }, { 1414, 31, 49.5, 49.5 }, { 1439.6, 34.3, 192.4, 42.9 }, { 1463.4, 34.3, 121.9, 42.8 }, { 1593.3, 38.2, 34.7, 34.7 }, { 1414 + 49.5 * 0.2, 34.3 + 42.9 + 6, 120, 32 }, "143,879", COL.Gold)
	counter("Gems", { 1640, 24, 224, 61 }, { 1640, 24, 61, 61 }, { 1670.7, 33.1, 193.3, 43.1 }, { 1705.2, 36.1, 101, 36 }, { 1823.2, 36.9, 34.4, 34.4 }, { 1640 + 61 * 0.2, 33.1 + 43.1 + 6, 120, 32 }, "0", hex("3aa8ff"))

	-- the toast (Notice), the fly layer and the pad focus ring
	local toast = text("Toast", board, { 660, 975, 600, 56 }, W, H, "", COL.White, 45)
	toast.Visible = false
	local toastStroke = Instance.new("UIStroke")
	toastStroke.Thickness = 2.5
	toastStroke.Color = Color3.fromRGB(10, 7, 18)
	toastStroke.Parent = toast
	new("Frame", "FlyLayer", board, nil, W, H, 40)
	local ring = new("Frame", "FocusRing", board, { 81 + 524.7 - 8, 97 + 707.7 - 8, 255 + 16, 70 + 16 }, W, H, 50) :: Frame
	ring.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = COL.White
	stroke.Thickness = 4
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = ring
	local glow = image("Glow", ring, nil, 271, 86, COL.Green, 1)
	glow.ImageTransparency = 0.5

	-- pictures a binder clones
	local templates = new("Frame", "Templates", screen, nil, W, H, 1) :: Frame
	templates.Visible = false
	image("Gem", templates, { 0, 0, 34, 34 }, W, H, hex("3aa8ff"), 1)
	return gui
end

-- The real template: the live StarterGui.UI.WeaponShopScreen once it is the Final design (Version "ShopFinal", the
-- lead's swap), else the draft StarterGui.UI.Drafts.WeaponShopScreen_Final while shop-import's build is parked there.
function StandIn.template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("WeaponShopScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "ShopFinal" then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild(StandIn.Name) else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- A fresh copy to bind: the real draft's clone, else a code-built stand-in.
function StandIn.clone(): ScreenGui
	local draft = StandIn.template()
	if draft ~= nil then
		local copy = draft:Clone()
		copy.Archivable = false
		return copy
	end
	return StandIn.build()
end

return table.freeze(StandIn)
