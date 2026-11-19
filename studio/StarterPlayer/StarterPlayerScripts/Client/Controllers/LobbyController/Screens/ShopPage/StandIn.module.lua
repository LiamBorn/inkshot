--!strict
--[[
	ShopPage.StandIn — the CONTRACT §3 template (StarterGui.UI.Drafts.WeaponShopScreen_Page) built in code, so the ShopPage
	binder and its specs run before shop2-import's template exists (Shop v2 build, 2026-11-11; the user: "Build it"). Names
	and nesting are reference/shop_v2/build/CONTRACT.md §3; boxes are the preview's BOARD and card geometry
	(reference/shop_v2/preview/shopv2.js lines 87-114: Figma FinalShop 1598:738, px from its Base Color corner; the page is
	1920 x 2160). Every GuiObject is anchored 0.5, 0.5 in Scale units (the old price's strike: 0, 0.5, it draws across from
	the left); every animated part has a `Pose` UIScale as its FIRST UIScale; pictures are blank placeholders (Image ""),
	tinted with the frame's colours; texts are the frame's own copy. Templates.Piles / Templates.Items pictures carry
	FaceBox = true (their Position / Size are in Scale of the card face they sit on).
	  StandIn.build(): ScreenGui         a fresh, non-Archivable tree (gui attribute StandIn = true)
	  StandIn.template(): ScreenGui?     the real template when it exists (never edit it: clone it)
	  StandIn.clone(): ScreenGui         a non-Archivable copy of the real template, else StandIn.build()
	Pure: no connections, nothing runs at require.
	Owner: Shop v2 build, session shop2-page (reference/shop_v2/build/page/CHANGES.md).
]]

local StarterGui = game:GetService("StarterGui")

local StandIn = {}

StandIn.Name = "WeaponShopScreen_Page"
StandIn.Version = "ShopPage"
StandIn.DesignWidth = 1920
StandIn.DesignHeight = 1080
StandIn.PageHeight = 2160

local W, H, PH = 1920, 1080, 2160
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
	Gift = hex("bc01f5"),
	Panel = hex("191919"),
	Pill = hex("1b1b1b"),
	Track = hex("140828"),
	White = Color3.new(1, 1, 1),
	Black = Color3.new(0, 0, 0),
}
-- the five rarity pairs (WeaponsFinalModel.Colors: Main = the face, Back = the plate)
local RARITIES = {
	Common = { Main = hex("e9e9e9"), Back = hex("4d4d4d") },
	Uncommon = { Main = hex("01f511"), Back = hex("44be5a") },
	Rare = { Main = hex("0192f5"), Back = hex("4467be") },
	Epic = { Main = hex("bc01f5"), Back = hex("7844be") },
	Legendary = { Main = hex("f58f01"), Back = hex("c58c3c") },
}
-- the card tags of the frame: size (Figma px), shape colour, label colour
local TAGS = {
	EPIC = { W = 105, H = 31, Fill = COL.Epic, Text = COL.White },
	LEGENDARY = { W = 119, H = 31, Fill = COL.Legend, Text = COL.White },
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

local function button(name: string, parent: Instance, box: { number }?, pw: number, ph: number, z: number?): ImageButton
	local b = new("ImageButton", name, parent, box, pw, ph, z) :: ImageButton
	b.ImageTransparency = 1
	b.AutoButtonColor = false
	pose(b) -- first: UiFx's UiFxScale is added after it
	return b
end

-- a tag / header: Frame { Shape ImageLabel, Label TextLabel, Pose }
local function tag(name: string, parent: Instance, box: { number }, pw: number, ph: number, label: string, fill: Color3, ink: Color3, z: number?): Frame
	local frame = new("Frame", name, parent, box, pw, ph, z) :: Frame
	pose(frame)
	image("Shape", frame, nil, box[3], box[4], fill, 1)
	text("Label", frame, nil, box[3], box[4], label, ink, 2)
	return frame
end

-- a price button (CONTRACT §3): Face, SelectedFace, OwnedFace, Splat (under Label), GemIcon (hidden), Label, Pose
local function buyButton(parent: Instance, box: { number }, pw: number, ph: number, splat: { number }, label: string, z: number?): ImageButton
	local b = button("BuyBtn", parent, box, pw, ph, z)
	b.Selectable = true
	local w, h = box[3], box[4]
	image("Face", b, nil, w, h, COL.Yellow, 1)
	local selected = image("SelectedFace", b, nil, w, h, COL.Yellow, 2)
	selected.ImageTransparency = 1
	local owned = image("OwnedFace", b, nil, w, h, COL.Owned, 3)
	owned.Visible = false
	local cx, cy, sw, sh, turn = splat[1], splat[2], splat[3], splat[4], splat[5]
	local splatImage = image("Splat", b, { cx - sw / 2, cy - sh / 2, sw, sh }, w, h, COL.Yellow, 4)
	splatImage.Rotation = -turn -- Figma + (anticlockwise) = Roblox -
	splatImage.ImageTransparency = 1
	local k = h / 51.5
	local gem = image("GemIcon", b, { 34.1 * w / 163.2, 7.1 * k, 38.1 * k, 38.1 * k }, w, h, hex("3aa8ff"), 5)
	gem.Visible = false
	text("Label", b, nil, w, h, label, COL.Black, 6)
	return b
end

-- a gift square: Face (purple), Icon (white gift), Pose; hidden until its item can be gifted
local function giftButton(parent: Instance, box: { number }, pw: number, ph: number, z: number?): ImageButton
	local b = button("GiftBtn", parent, box, pw, ph, z)
	image("Face", b, nil, box[3], box[4], COL.Gift, 1)
	image("Icon", b, { box[3] * 0.2, box[4] * 0.2, box[3] * 0.6, box[4] * 0.6 }, box[3], box[4], COL.White, 2)
	b.Visible = false
	return b
end

local CARD_W, WIDE_W, CARD_H = 258.39, 552.4, 345.12
local FACE_X, FACE_Y = 3.8, 4.1
local CARD_SPLAT = { -6.87, 25.05, 70, 73.02, 33.57 }

-- a card template (11-11): Plate, Face { Art, Item [Pose], Pose }, Tag, Name, Sub, BuyBtn, GiftBtn, CountSplat, Pose
local function card(parent: Instance, name: string, wide: boolean): Frame
	local cw = if wide then WIDE_W else CARD_W
	local frame = new("Frame", name, parent, { 0, 0, cw, CARD_H }, W, H, 1) :: Frame
	pose(frame)
	image("Plate", frame, nil, cw, CARD_H, RARITIES.Rare.Back, 1)
	local fw, fh = cw - 2 * FACE_X, CARD_H - 2 * FACE_Y - 0.06
	local face = new("Frame", "Face", frame, { FACE_X, FACE_Y, fw, fh }, cw, CARD_H, 2) :: Frame
	pose(face)
	image("Art", face, nil, fw, fh, RARITIES.Rare.Main, 1)
	local item = image("Item", face, { 50.4, 54.5, 150, 147 }, fw, fh, nil, 3)
	pose(item)
	local look = TAGS.POPULAR
	local tagFrame = tag("Tag", frame, { 14.4, 11, look.W, look.H }, cw, CARD_H, "POPULAR", look.Fill, look.Text, 4)
	tagFrame.Visible = false
	if wide then
		text("Name", frame, { 293.8, 154.1, 260, 41 }, cw, CARD_H, "15,000 Gems", COL.White, 4)
		text("Sub", frame, { 323.8, 197.1, 200, 27 }, cw, CARD_H, "+65% Bonus", COL.Yellow, 4)
		buyButton(frame, { 312.5, 266, 163.2, 51.5 }, cw, CARD_H, CARD_SPLAT, "R$ 1,799", 5)
		giftButton(frame, { 483.7, 266, 51.5, 51.5 }, cw, CARD_H, 5)
	else
		text("Name", frame, { 3.8, 212.2, 250.7, 25 }, cw, CARD_H, "Golden Carp", COL.White, 4)
		text("Sub", frame, { 3.8, 242.1, 250.7, 18 }, cw, CARD_H, "Ink Sniper skin", COL.Sub, 4)
		buyButton(frame, { 17.9, 266, 163.2, 51.5 }, cw, CARD_H, CARD_SPLAT, "R$ 349", 5)
		giftButton(frame, { 189.1, 266, 51.5, 51.5 }, cw, CARD_H, 5)
	end
	local count = new("Frame", "CountSplat", frame, { -44.9, -44.9, 95.7, 95.7 }, cw, CARD_H, 6) :: Frame
	pose(count)
	image("Shape", count, { 6.15, 6.95, 83.4, 81.8 }, 95.7, 95.7, COL.Green, 1).Rotation = -10.41
	text("Label", count, nil, 95.7, 95.7, "x5", COL.White, 2)
	count.Visible = false
	return frame
end

-- a section: Header (Shape, Label, Pose), Refresh (deals), Cards { Slot1 .. SlotN } (the 5th of a pack row is wide)
local function section(parent: Instance, name: string, title: string, head: { number }, plates: { number }, y: number, wideLast: boolean, refresh: boolean)
	local x0 = head[1]
	local right = plates[#plates] + (if wideLast then WIDE_W else CARD_W)
	local sw, sh = right - x0, y + CARD_H - head[2]
	local frame = new("Frame", name, parent, { x0, head[2], sw, sh }, W, PH, 2) :: Frame
	tag("Header", frame, { 0, 0, 289, 40.06 }, sw, sh, title, COL.Header, COL.HeaderLabel, 2)
	if refresh then
		local label = text("Refresh", frame, { 1671 - x0, 111.2 - head[2], 175, 24 }, sw, sh, "REFRESH IN 5H 12M", COL.Refresh, 2)
		label.TextXAlignment = Enum.TextXAlignment.Right
	end
	local cx = plates[1]
	local cw = right - cx
	local cards = new("Frame", "Cards", frame, { cx - x0, y - head[2], cw, CARD_H }, sw, sh, 1) :: Frame
	for i, px in plates do
		local wide = wideLast and i == #plates
		local slot = new("Frame", "Slot" .. i, cards, { px - cx, 0, if wide then WIDE_W else CARD_W, CARD_H }, cw, CARD_H, 1) :: Frame
		if wide then
			slot:SetAttribute("Wide", true)
		end
	end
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
	gui:SetAttribute("Version", StandIn.Version)
	gui:SetAttribute("Figma", "Splatoon UI › InkShot › FinalShop (1598:738)")
	gui:SetAttribute("DesignWidth", W)
	gui:SetAttribute("DesignHeight", H)
	gui:SetAttribute("PageHeight", PH)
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

	-- the page: a ScrollingFrame filling the board, its Content the 1920 x 2160 canvas
	local page = new("ScrollingFrame", "Page", board, nil, W, H, 1) :: ScrollingFrame
	page.ScrollingDirection = Enum.ScrollingDirection.Y
	page.ScrollBarThickness = 0
	page.ClipsDescendants = true
	page.CanvasSize = UDim2.fromScale(1, 2)
	page.Selectable = false
	local content = new("Frame", "Content", page, nil, W, PH, 1) :: Frame

	-- the corner splats (three per screen): [cx, cy, w, h, Figma turn]
	local behind = new("Frame", "SplatsBehind", content, nil, W, PH, 1) :: Frame
	for i, s in { { 1006, 141, 190, 190, -18 }, { 1866, 200, 104, 104, 0 }, { 1828, 912, 159, 150, 10 }, { 124, 1221, 190, 190, -18 }, { 1866, 1280, 104, 104, 0 }, { 1828, 1992, 159, 150, 10 } } do
		local splat = image("Splat" .. i, behind, { s[1] - s[3] / 2, s[2] - s[4] / 2, s[3], s[4] }, W, PH, COL.Green, 1)
		splat.Rotation = -s[5]
	end

	-- the Featured card (box 81, 97, 871.7 x 814.1; its parts relative to that box)
	local FX, FY, FW, FH = 81, 97, 871.7, 814.1
	local featured = new("Frame", "Featured", content, { FX, FY, FW, FH }, W, PH, 2) :: Frame
	pose(featured)
	image("Base", featured, { 60 - FX, 80 - FY, 960, 850 }, FW, FH, hex("232323"), 1)
	image("Panel", featured, { 298 - FX, 101 - FY, 650, 806 }, FW, FH, COL.Legend, 2)
	local border = image("SplatOnBorder", featured, { 844 - 60, 603 - 60, 120, 120 }, FW, FH, COL.Green, 3)
	border.Rotation = 40
	local koiAK = image("KoiAK", featured, { 690 - 240 - FX, 345 - 120.8 - FY, 480, 241.6 }, FW, FH, nil, 4)
	koiAK.Rotation = -8
	pose(koiAK)
	local koiPistol = image("KoiPistol", featured, { 640 - 150 - FX, 625 - 134.25 - FY, 300, 268.5 }, FW, FH, nil, 4)
	koiPistol.Rotation = 4
	pose(koiPistol)
	tag("FeaturedTag", featured, { 31.7, 40.7, 176, 40.06 }, FW, FH, "FEATURED", COL.Pink, COL.White, 5)
	text("Title", featured, { 36.3, 104.8, 340, 86 }, FW, FH, "KOI", COL.White, 5).TextXAlignment = Enum.TextXAlignment.Left
	text("Subtitle", featured, { 36.7, 189.9, 260, 37 }, FW, FH, "SKIN BUNDLE", COL.Gold, 5).TextXAlignment = Enum.TextXAlignment.Left
	tag("RarityTag", featured, { 34.7, 239.7, 176, 40.06 }, FW, FH, "LEGENDARY", COL.Legend, COL.White, 5)
	text("Includes", featured, { 37.2, 294.3, 300, 21 }, FW, FH, "INCLUDES INK AK • INK PISTOL SKINS", COL.Includes, 5).TextXAlignment = Enum.TextXAlignment.Left
	local TW, TH = 215.04, 45.12
	local timer = new("Frame", "Timer", featured, { 38.4, 720, TW, TH }, FW, FH, 5) :: Frame
	pose(timer)
	image("Pill", timer, nil, TW, TH, COL.Pill, 1)
	image("Clock", timer, { 18, 12.2, 19.76, 19.76 }, TW, TH, COL.Gold, 2)
	text("Label", timer, { 48.8, 10.8, 133, 23 }, TW, TH, "ENDS IN 2D 14H", COL.White, 2).TextXAlignment = Enum.TextXAlignment.Left
	-- the price block: the button (528, 804.7, 255 x 70), the old price on its corner, the -30 % sticker
	local PX, PY, PW, PHh = 476 - FX, 779.5 - FY, 342.8, 95.2
	local price = new("Frame", "Price", featured, { PX, PY, PW, PHh }, FW, FH, 6) :: Frame
	buyButton(price, { 52, 25.2, 255, 70 }, PW, PHh, { -3.89, 36.51, 97.83, 95.69, 41.39 }, "R$ 799", 1)
	local OW, OH = 55, 25
	local old = new("Frame", "OldPrice", price, { 287.8, 0, OW, OH }, PW, PHh, 2) :: Frame
	old.Rotation = -8 -- D29: Figma +8 (anticlockwise)
	pose(old)
	local oldLabel = text("Label", old, nil, OW, OH, "1,149", COL.Old, 1)
	oldLabel.FontFace = OLD_FONT
	local strike = new("Frame", "Strike", old, nil, OW, OH, 2) :: Frame
	strike.AnchorPoint = Vector2.new(0, 0.5) -- E4: it draws across from the left
	strike.Position = UDim2.fromScale(1 / OW, (11.2 + 2.88 / 2) / OH)
	strike.Size = UDim2.fromScale(53.2 / OW, 2.88 / OH)
	strike.BackgroundColor3 = COL.Old
	strike.BackgroundTransparency = 0
	tag("Discount", price, { 0, 6.2, 80, 32 }, PW, PHh, "-30%", COL.Pink, COL.White, 3)
	giftButton(featured, { 823 - FX, 804.7 - FY, 70, 70 }, FW, FH, 6)

	-- the four sections (the frame's plates)
	section(content, "DailyDeals", "DAILY DEALS", { 1013.7, 100.7 }, { 1017.6, 1311.6, 1605.6 }, 153, false, true)
	section(content, "CratesBoosts", "CRATES & BOOSTS", { 1013.6, 522.7 }, { 1013.6, 1307.6, 1601.6 }, 578, false, false)
	section(content, "GemPacks", "GEM PACKS", { 132, 1181 }, { 135.6, 429.6, 723.6, 1017.6, 1311.6 }, 1233, true, false)
	section(content, "CoinPacks", "COIN PACKS", { 132, 1603 }, { 135.6, 429.6, 723.6, 1017.6, 1311.6 }, 1658, true, false)

	-- BACK (17, 970, 265.3 x 83.5): fixed, outside the page
	local BW, BH = 265.3, 83.5
	local left = new("Frame", "Left", board, { 17, 970, BW, BH }, W, H, 3) :: Frame
	local back = button("BackBtn", left, nil, BW, BH, 1)
	image("Face", back, nil, BW, BH, COL.Red, 1)
	text("Label", back, nil, BW, BH, "BACK", COL.White, 2)

	-- coins + gems (Right: 1414, 24, 450 x 61)
	local RX, RY, RW, RH = 1414, 24, 450, 61
	local right = new("Frame", "Right", board, { RX, RY, RW, RH }, W, H, 3) :: Frame
	local function counter(name: string, box: { number }, icon: { number }, holder: { number }, count: { number }, plus: { number }, gain: { number }, value: string, ink: Color3)
		local frame = new("Frame", name, right, { box[1] - RX, box[2] - RY, box[3], box[4] }, RW, RH, 1) :: Frame
		pose(frame)
		local bw, bh = box[3], box[4]
		local function rel(b: { number }): { number }
			return { b[1] - box[1], b[2] - box[2], b[3], b[4] }
		end
		image("Holder", frame, rel(holder), bw, bh, COL.Black, 1).ImageTransparency = 0.45
		pose(image("Icon", frame, rel(icon), bw, bh, ink, 2))
		local countLabel = text("Count", frame, rel(count), bw, bh, value, COL.White, 3)
		local _ = countLabel
		local plusButton = button("PlusBtn", frame, rel(plus), bw, bh, 3)
		plusButton.ImageTransparency = 0
		plusButton.ImageColor3 = ink
		local gainLabel = text("Gain", frame, rel(gain), bw, bh, "+500", ink, 4)
		gainLabel.TextXAlignment = Enum.TextXAlignment.Left
		gainLabel.Visible = false
	end
	counter("Coins", { 1414, 31, 218, 49.5 }, { 1414, 31, 49.5, 49.5 }, { 1439.6, 34.3, 192.4, 42.9 }, { 1463.4, 34.3, 121.9, 42.8 }, { 1593.3, 38.2, 34.7, 34.7 }, { 1414 + 49.5 * 0.2, 34.3 + 42.9 + 6, 120, 32 }, "143,879", hex("ffc83d"))
	counter("Gems", { 1640, 24, 224, 61 }, { 1640, 24, 61, 61 }, { 1670.7, 33.1, 193.3, 43.1 }, { 1705.2, 36.1, 101, 36 }, { 1823.2, 36.9, 34.4, 34.4 }, { 1640 + 61 * 0.2, 33.1 + 43.1 + 6, 120, 32 }, "900", hex("3aa8ff"))

	-- the scroll bar (Figma 2037:163: x 1893, y 112, 10 x 938; the thumb 469 = 1080 / 2160 of it)
	local bar = new("Frame", "ScrollBar", board, { 1893, 112, 10, 938 }, W, H, 4) :: Frame
	local track = new("Frame", "Track", bar, nil, 10, 938, 1) :: Frame
	track.BackgroundColor3 = COL.Track
	track.BackgroundTransparency = 0.82
	local thumb = new("Frame", "Thumb", bar, { 0, 0, 10, 469 }, 10, 938, 2) :: Frame
	thumb.BackgroundColor3 = COL.White
	thumb.BackgroundTransparency = 0.45

	new("Frame", "FlyLayer", board, nil, W, H, 40)

	-- the game's own pop-ups (Figma 2037:83 / 135 / 143 / 159)
	local pop = new("Frame", "Pop", board, nil, W, H, 45) :: Frame
	pop.Visible = false
	local dim = new("Frame", "Dim", pop, nil, W, H, 1) :: Frame
	dim.BackgroundColor3 = hex("0a0418")
	dim.BackgroundTransparency = 1
	-- BUY WITH GEMS (640 x 560, centred)
	local CW, CH = 640, 560
	local confirm = new("Frame", "GemConfirm", pop, { (W - CW) / 2, (H - CH) / 2, CW, CH }, W, H, 2) :: Frame
	pose(confirm)
	image("Panel", confirm, nil, CW, CH, COL.Panel, 1)
	text("Title", confirm, { 0, 26, CW, 36 }, CW, CH, "BUY WITH GEMS", COL.HeaderLabel, 2)
	local tile = new("Frame", "Tile", confirm, { 34, 86, 150, 150 }, CW, CH, 2) :: Frame
	image("Plate", tile, nil, 150, 150, RARITIES.Epic.Back, 1)
	image("Face", tile, { 4, 4, 142, 142 }, 150, 150, RARITIES.Epic.Main, 2)
	image("Item", tile, { 10, 10, 130, 130 }, 150, 150, nil, 3)
	text("Name", confirm, { 206, 104, 410, 40 }, CW, CH, "Cosmic Vault Crate", COL.White, 2).TextXAlignment = Enum.TextXAlignment.Left
	local priceRow = new("Frame", "Price", confirm, { 206, 188, 300, 40 }, CW, CH, 2) :: Frame
	image("GemIcon", priceRow, { 0, 0, 40, 40 }, 300, 40, hex("3aa8ff"), 1)
	text("Label", priceRow, { 48, 0, 200, 40 }, 300, 40, "600", COL.Yellow, 1).TextXAlignment = Enum.TextXAlignment.Left
	local odds = new("Frame", "Odds", confirm, { 34, 258, 572, 180 }, CW, CH, 2) :: Frame
	text("Title", odds, { 0, 0, 200, 26 }, 572, 180, "ODDS", COL.HeaderLabel, 1).TextXAlignment = Enum.TextXAlignment.Left
	new("Frame", "List", odds, { 0, 34, 572, 146 }, 572, 180, 1)
	local cancel = button("CancelBtn", confirm, { 34, 468, 250, 60 }, CW, CH, 3)
	image("Face", cancel, nil, 250, 60, hex("2c2c2c"), 1)
	text("Label", cancel, nil, 250, 60, "CANCEL", COL.White, 2)
	local buy = button("BuyBtn", confirm, { 356, 468, 250, 60 }, CW, CH, 3)
	image("Face", buy, nil, 250, 60, COL.Yellow, 1)
	image("GemIcon", buy, { 56, 12, 36, 36 }, 250, 60, hex("3aa8ff"), 2)
	text("Label", buy, { 96, 0, 140, 60 }, 250, 60, "BUY 600", COL.Black, 2)
	confirm.Visible = false
	-- SEND A GIFT (620 x 660, centred)
	local GW, GH = 620, 660
	local picker = new("Frame", "GiftPicker", pop, { (W - GW) / 2, (H - GH) / 2, GW, GH }, W, H, 2) :: Frame
	pose(picker)
	image("Panel", picker, nil, GW, GH, COL.Panel, 1)
	text("Title", picker, { 0, 26, GW, 36 }, GW, GH, "SEND A GIFT", COL.HeaderLabel, 2)
	local search = new("Frame", "Search", picker, { 30, 108, 560, 52 }, GW, GH, 2) :: Frame
	search.BackgroundColor3 = hex("0e0e0e")
	search.BackgroundTransparency = 0
	local box = new("TextBox", "Box", search, { 54, 0, 400, 52 }, 560, 52, 2) :: TextBox
	box.FontFace = FONT
	box.Text = ""
	box.PlaceholderText = "Search any username"
	box.TextColor3 = COL.White
	box.TextScaled = true
	box.ClearTextOnFocus = false
	image("Icon", search, { 16, 13, 26, 26 }, 560, 52, COL.Old, 1)
	local list = new("ScrollingFrame", "List", picker, { 30, 176, 560, 380 }, GW, GH, 2) :: ScrollingFrame
	list.ScrollBarThickness = 0
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.CanvasSize = UDim2.new()
	list.Selectable = false
	local status = text("Status", picker, { 30, 186, 560, 40 }, GW, GH, "", COL.Sub, 3)
	status.Visible = false
	local pickCancel = button("CancelBtn", picker, { 185, 578, 250, 60 }, GW, GH, 3)
	image("Face", pickCancel, nil, 250, 60, hex("2c2c2c"), 1)
	text("Label", pickCancel, nil, 250, 60, "CANCEL", COL.White, 2)
	picker.Visible = false
	-- the toast (760 x 86, bottom centre)
	local TWd, THt = 760, 86
	local toast = new("Frame", "Toast", pop, { (W - TWd) / 2, H - 200, TWd, THt }, W, H, 3) :: Frame
	pose(toast)
	image("Panel", toast, nil, TWd, THt, COL.Panel, 1)
	image("Icon", toast, { 14, 9, 68, 68 }, TWd, THt, nil, 2)
	text("Line1", toast, { 96, 12, 490, 34 }, TWd, THt, "+1 Cosmic Vault Crate", COL.White, 2).TextXAlignment = Enum.TextXAlignment.Left
	text("Line2", toast, { 96, 48, 490, 26 }, TWd, THt, "added to your Inventory", COL.Sub, 2).TextXAlignment = Enum.TextXAlignment.Left
	local action = button("ActionBtn", toast, { 600, 17, 140, 52 }, TWd, THt, 3)
	image("Face", action, nil, 140, 52, COL.Yellow, 1)
	text("Label", action, nil, 140, 52, "OPEN", COL.Black, 2)
	toast.Visible = false
	-- the bubble (Need N more gems)
	local bubble = new("Frame", "Bubble", pop, { 810, 600, 300, 50 }, W, H, 4) :: Frame
	pose(bubble)
	image("Shape", bubble, nil, 300, 50, hex("151515"), 1)
	text("Label", bubble, nil, 300, 50, "Need 300 more gems", COL.White, 2)
	bubble.Visible = false

	-- the pad focus ring
	local ring = new("Frame", "FocusRing", board, { 81 + 528 - 8, 97 + 804.7 - 8, 255 + 16, 70 + 16 }, W, H, 50) :: Frame
	ring.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = COL.White
	stroke.Thickness = 4
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = ring
	image("Glow", ring, nil, 271, 86, COL.Green, 1).ImageTransparency = 0.5

	-- the parts a binder clones
	local templates = new("Frame", "Templates", screen, nil, W, H, 1) :: Frame
	templates.Visible = false
	card(templates, "Card", false)
	card(templates, "CardWide", true)
	local rarities = new("Frame", "Rarities", templates, nil, W, H, 1)
	for name, pair in RARITIES do
		local entry = new("Frame", name, rarities, nil, W, H, 1) :: Frame
		entry:SetAttribute("Main", pair.Main)
		entry:SetAttribute("Back", pair.Back)
		image("Plate", entry, nil, W, H, pair.Back, 1)
		image("Face", entry, nil, W, H, pair.Main, 1)
		image("PlateWide", entry, nil, W, H, pair.Back, 1)
		image("FaceWide", entry, nil, W, H, pair.Main, 1)
	end
	local tags = new("Frame", "Tags", templates, nil, W, H, 1)
	for name, look in TAGS do
		tag(name, tags, { 0, 0, look.W, look.H }, W, H, name, look.Fill, look.Text, 1)
	end
	-- the piles (FaceBox: Position / Size in Scale of the card face; the 5th of each is the wide card's) and the items
	local function facePicture(parent: Instance, name: string, box: { number }, wide: boolean, color: Color3)
		local fw, fh = (if wide then WIDE_W else CARD_W) - 2 * FACE_X, CARD_H - 2 * FACE_Y - 0.06
		local picture = image(name, parent, box, fw, fh, color, 1)
		picture:SetAttribute("FaceBox", true)
	end
	local piles = new("Frame", "Piles", templates, nil, W, H, 1)
	local offsets = { { 45.4, 48.0 }, { 2.9, 26.3 }, { -6.8, 28.4 }, { -13.0, 29.7 }, { -0.8, 37.0 } }
	for i, o in offsets do
		facePicture(piles, "Gem" .. i, { o[1], o[2], 380, 300 }, i == 5, hex("3aa8ff"))
		facePicture(piles, "Coin" .. i, { o[1], o[2], 380, 300 }, i == 5, hex("ffc83d"))
	end
	local items = new("Frame", "Items", templates, nil, W, H, 1)
	facePicture(items, "NeonArcade", { 50.4, 54.5, 150, 147 }, false, RARITIES.Uncommon.Main)
	facePicture(items, "CosmicVault", { 50.1, 54.4, 150, 147 }, false, RARITIES.Epic.Main)
	facePicture(items, "QuestReroll", { 50.4, 54.5, 150, 147 }, false, RARITIES.Rare.Main)
	image("Gem", templates, { 0, 0, 34, 34 }, W, H, hex("3aa8ff"), 1)
	image("Coin", templates, { 0, 0, 34, 34 }, W, H, hex("ffc83d"), 1)
	local oddsRow = new("Frame", "OddsRow", templates, { 0, 0, 572, 29 }, W, H, 1) :: Frame
	image("Dot", oddsRow, { 0, 5.5, 18, 18 }, 572, 29, COL.White, 1)
	text("Rarity", oddsRow, { 30, 0, 220, 29 }, 572, 29, "Common", COL.White, 1).TextXAlignment = Enum.TextXAlignment.Left
	text("Percent", oddsRow, { 250, 0, 90, 29 }, 572, 29, "45%", COL.White, 1).TextXAlignment = Enum.TextXAlignment.Right
	local barFrame = new("Frame", "Bar", oddsRow, { 360, 9.5, 200, 10 }, 572, 29, 1) :: Frame
	local fill = new("Frame", "Fill", barFrame, nil, 200, 10, 1) :: Frame
	fill.BackgroundTransparency = 0
	local playerRow = button("PlayerRow", templates, { 0, 0, 560, 74 }, W, H, 1)
	playerRow.ImageTransparency = 0.94
	playerRow.Selectable = true
	image("Headshot", playerRow, { 12, 10, 54, 54 }, 560, 74, nil, 2)
	text("Name", playerRow, { 82, 12, 300, 30 }, 560, 74, "SplatQueen", COL.White, 2).TextXAlignment = Enum.TextXAlignment.Left
	text("Handle", playerRow, { 82, 42, 360, 22 }, 560, 74, "@splatqueen", COL.Old, 2).TextXAlignment = Enum.TextXAlignment.Left
	local owned = text("Owned", playerRow, { 410, 14, 132, 46 }, 560, 74, "OWNED", COL.Old, 3)
	owned.TextXAlignment = Enum.TextXAlignment.Right
	owned.Visible = false
	return gui
end

-- The real template: the live StarterGui.UI.WeaponShopScreen once it is the page design (Version "ShopPage", the lead's
-- swap), else the draft StarterGui.UI.Drafts.WeaponShopScreen_Page while shop2-import's build is parked there.
function StandIn.template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("WeaponShopScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == StandIn.Version then
		return live
	end
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild(StandIn.Name) else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end

-- A fresh copy to bind: the real template's clone, else a code-built stand-in.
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
