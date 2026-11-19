--!strict
--[[
	Shop/ShopLayout (Shop build, 2026-11-04; reference/shop/build/layout/CHANGES.md): LobbyController.Screens.ShopFinal.
	ShopLayout lays the FinalShop screen out per device (reference/shop/PLAN.md §6, M10, M11, E8; CONTRACT §4.4).
	Checked: modeFor at the importer's 11 sizes (iPhone SE ... 4K, 21:9, the iPads, a TV) and the device edges;
	touchGeom and every touch rest box against golden numbers dumped from the approved preview
	(reference/shop/preview/shop.js, the videos' engine; reference/shop/build/layout/golden/); the board modes against
	the preview's BOARD (the importer's frame), the 21:9 edge pins (D13) and the TV's x0.92 + B glyph; nothing off
	screen, no overlaps on the touch row, text >= 14 pt and buttons >= 44 pt at every touch size; the scroll glide
	(T.Scroll), the soft ends and the bar; the "+" touch areas; the round trip back to the authored board and Destroy.
	Since the 2026-11-05 live check, also what Roblox draws on touch with the real binder (Screens.ShopFinal) at 11 touch
	sizes: the row's canvas is the row, no card / name / price clipped by it, the tag / header / price texts inside
	their shapes, REFRESH IN clear of CURRENCY PACKS.
	It runs on a clone of shop-import's template (Drafts.WeaponShopScreen_Final) when it exists, else on a code-built
	CONTRACT §3 fixture, inside a non-Archivable ServerStorage folder (Edit mode: nothing is drawn, nothing stays).
]]

local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ShopFinal = StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal
local ShopLayout = require(ShopFinal.ShopLayout) :: any
local ShopMotion = require(ShopFinal.ShopMotion) :: any

local FOLDER = "ShopLayoutSpec"
local TOL = 0.5 -- px: rest boxes vs the plan's numbers
local EPS = 1e-3 -- UDim2 holds float32s
local TOPBAR = 58 -- Roblox's top bar at its tallest (LobbyLayout.spec's TOPBAR, GuiService:GetGuiInset().Y)
local BLEED = 2.5 -- px of art overhang tolerated at the screen edge (LobbyLayout.spec's)
-- parts whose import box carries a stroke or a turn (the gem icon at 15°, the 3,600 tag at 8°, the -30 % sticker's
-- outline): their centres are the plan's, their sizes the template's own, scaled with the layout
local OWN_SIZE: { [string]: boolean } = {
	["Right.Coins.Icon"] = true,
	["Right.Coins.Holder"] = true,
	["Right.Gems.Icon"] = true,
	["Right.Gems.Holder"] = true,
	["Featured.Price.OldPrice"] = true,
	["Featured.Price.Discount"] = true,
}

-- the touch layouts' golden boxes (canvas px), dumped from the preview's touchGeom for the plan's phone and an iPad
local GOLD = {
	Phone = {
		View = Vector2.new(844, 390), K = 1.3, W = 1097.2, H = 507, ContentW = 1840, MaxScroll = 742.8,
		Strip = { 58, 434 }, TagScale = 1.12, CardTag = { 8, 9 },
		Boxes = {
			["Featured"] = { 14, 62, 392, 366 },
			["Featured.FeaturedTag"] = { 26, 78, 132, 30 },
			["Featured.RarityTag"] = { 26, 184, 132, 30 },
			["Featured.Timer.Pill"] = { 26, 380, 176, 38 },
			["Featured.Price.BuyBtn"] = { 226, 358, 168, 58 },
			["Featured.Price.Discount"] = { 181, 341.6, 70, 28 },
			["Featured.Price.OldPrice"] = { 326.435, 333.956, 55.13, 22.087 },
			["Featured.SplatOnBorder"] = { 361.165, 260.789, 64.756, 64.756 },
			["DailyDeals.Header"] = { 432, 62, 220, 32 },
			["CurrencyPacks.Header"] = { 1142, 62, 220, 32 },
			["DailyDeals.Card1"] = { 432, 104, 220, 300 },
			["DailyDeals.Card1.Face"] = { 435.235, 107.564, 213.478, 292.837 },
			["DailyDeals.Card1.Face.Item"] = { 481.77, 156, 120.46, 127.152 },
			["DailyDeals.Card1.BuyBtn"] = { 454, 332, 176, 58 },
			["DailyDeals.Card2"] = { 664, 104, 220, 300 },
			["DailyDeals.Card2.Face"] = { 667.235, 107.564, 213.478, 292.837 },
			["DailyDeals.Card2.Face.Item"] = { 713.77, 156, 120.46, 127.152 },
			["DailyDeals.Card2.BuyBtn"] = { 686, 332, 176, 58 },
			["DailyDeals.Card3"] = { 896, 104, 220, 300 },
			["DailyDeals.Card3.Face"] = { 899.235, 107.564, 213.478, 292.837 },
			["DailyDeals.Card3.Face.Item"] = { 945.77, 156, 120.46, 127.152 },
			["DailyDeals.Card3.BuyBtn"] = { 918, 332, 176, 58 },
			["CurrencyPacks.Card1"] = { 1142, 104, 220, 300 },
			["CurrencyPacks.Card1.Face"] = { 1145.235, 107.564, 213.478, 292.837 },
			["CurrencyPacks.Card1.Face.Item"] = { 1191.77, 156, 120.46, 127.152 },
			["CurrencyPacks.Card1.BuyBtn"] = { 1164, 332, 176, 58 },
			["CurrencyPacks.Card2"] = { 1374, 104, 220, 300 },
			["CurrencyPacks.Card2.Face"] = { 1377.235, 107.564, 213.478, 292.837 },
			["CurrencyPacks.Card2.Face.Item"] = { 1423.77, 156, 120.46, 127.152 },
			["CurrencyPacks.Card2.BuyBtn"] = { 1396, 332, 176, 58 },
			["CurrencyPacks.Card3"] = { 1606, 104, 220, 300 },
			["CurrencyPacks.Card3.Face"] = { 1609.235, 107.564, 213.478, 292.837 },
			["CurrencyPacks.Card3.Face.Item"] = { 1655.77, 156, 120.46, 127.152 },
			["CurrencyPacks.Card3.BuyBtn"] = { 1628, 332, 176, 58 },
			["Left.BackBtn"] = { 14, 437, 176, 58 },
			["Right.Coins.Icon"] = { 708.921, 6.326, 41.86, 41.86 },
			["Right.Coins.Holder"] = { 729.014, 8, 177.488, 36 },
			["Right.Coins.PlusBtn"] = { 873.014, 11.349, 29.302, 29.302 },
			["Right.Gems.Icon"] = { 926.456, -0.372, 51.07, 51.07 },
			["Right.Gems.Holder"] = { 958.27, 8, 128.93, 36 },
			["Right.Gems.PlusBtn"] = { 1053.712, 11.349, 29.302, 29.302 },
			["SplatsBehind.SplatTopLeft"] = { 371, 43, 110, 110 },
			["SplatsBehind.SplatTopRight"] = { 1784, 80, 76, 76 },
			["SplatsBehind.SplatBottomRight"] = { 1758, 353, 100, 94 },
		},
	},
	Tablet = {
		View = Vector2.new(1024, 768), K = 1.041667, W = 1066.667, H = 800, ContentW = 2392, MaxScroll = 1325.333,
		Strip = { 112.8, 601.6 }, TagScale = 1.456, CardTag = { 10.4, 11.7 },
		Boxes = {
			["Featured"] = { 18.2, 118, 509.6, 475.8 },
			["Featured.FeaturedTag"] = { 33.8, 138.8, 171.6, 39 },
			["Featured.RarityTag"] = { 33.8, 276.6, 171.6, 39 },
			["Featured.Timer.Pill"] = { 33.8, 531.4, 228.8, 49.4 },
			["Featured.Price.BuyBtn"] = { 293.8, 502.8, 218.4, 75.4 },
			["Featured.Price.Discount"] = { 235.3, 481.48, 91, 36.4 },
			["Featured.Price.OldPrice"] = { 424.365, 471.543, 71.669, 28.714 },
			["Featured.SplatOnBorder"] = { 469.515, 376.425, 84.183, 84.183 },
			["DailyDeals.Header"] = { 561.6, 118, 286, 41.6 },
			["CurrencyPacks.Header"] = { 1484.6, 118, 286, 41.6 },
			["DailyDeals.Card1"] = { 561.6, 172.6, 286, 390 },
			["DailyDeals.Card1.Face"] = { 565.806, 177.233, 277.521, 380.688 },
			["DailyDeals.Card1.Face.Item"] = { 626.301, 240.2, 156.598, 165.298 },
			["DailyDeals.Card1.BuyBtn"] = { 590.2, 469, 228.8, 75.4 },
			["DailyDeals.Card2"] = { 863.2, 172.6, 286, 390 },
			["DailyDeals.Card2.Face"] = { 867.406, 177.233, 277.521, 380.688 },
			["DailyDeals.Card2.Face.Item"] = { 927.901, 240.2, 156.598, 165.298 },
			["DailyDeals.Card2.BuyBtn"] = { 891.8, 469, 228.8, 75.4 },
			["DailyDeals.Card3"] = { 1164.8, 172.6, 286, 390 },
			["DailyDeals.Card3.Face"] = { 1169.006, 177.233, 277.521, 380.688 },
			["DailyDeals.Card3.Face.Item"] = { 1229.501, 240.2, 156.598, 165.298 },
			["DailyDeals.Card3.BuyBtn"] = { 1193.4, 469, 228.8, 75.4 },
			["CurrencyPacks.Card1"] = { 1484.6, 172.6, 286, 390 },
			["CurrencyPacks.Card1.Face"] = { 1488.806, 177.233, 277.521, 380.688 },
			["CurrencyPacks.Card1.Face.Item"] = { 1549.301, 240.2, 156.598, 165.298 },
			["CurrencyPacks.Card1.BuyBtn"] = { 1513.2, 469, 228.8, 75.4 },
			["CurrencyPacks.Card2"] = { 1786.2, 172.6, 286, 390 },
			["CurrencyPacks.Card2.Face"] = { 1790.406, 177.233, 277.521, 380.688 },
			["CurrencyPacks.Card2.Face.Item"] = { 1850.901, 240.2, 156.598, 165.298 },
			["CurrencyPacks.Card2.BuyBtn"] = { 1814.8, 469, 228.8, 75.4 },
			["CurrencyPacks.Card3"] = { 2087.8, 172.6, 286, 390 },
			["CurrencyPacks.Card3.Face"] = { 2092.006, 177.233, 277.521, 380.688 },
			["CurrencyPacks.Card3.Face.Item"] = { 2152.501, 240.2, 156.598, 165.298 },
			["CurrencyPacks.Card3.BuyBtn"] = { 2116.4, 469, 228.8, 75.4 },
			["Left.BackBtn"] = { 18.2, 709, 228.8, 75.4 },
			["Right.Coins.Icon"] = { 588.992, 9.953, 51.163, 51.163 },
			["Right.Coins.Holder"] = { 613.55, 12, 216.93, 44 },
			["Right.Coins.PlusBtn"] = { 789.55, 16.093, 35.814, 35.814 },
			["Right.Gems.Icon"] = { 857.202, 1.767, 62.419, 62.419 },
			["Right.Gems.Holder"] = { 896.085, 12, 157.581, 44 },
			["Right.Gems.PlusBtn"] = { 1012.736, 16.093, 35.814, 35.814 },
			["SplatsBehind.SplatTopLeft"] = { 482.3, 93.3, 143, 143 },
			["SplatsBehind.SplatTopRight"] = { 2319.2, 141.4, 98.8, 98.8 },
			["SplatsBehind.SplatBottomRight"] = { 2285.4, 496.3, 130, 122.2 },
		},
	},
}

-- the board (design px from the Base Color corner): the preview's BOARD, i.e. the importer's frame
local BOARD: { [string]: { number } } = {
	["Featured"] = { 81, 97, 871.7, 814.1 },
	["Featured.FeaturedTag"] = { 112.7, 137.7, 176, 40.06 },
	["Featured.RarityTag"] = { 115.7, 336.7, 176, 40.06 },
	["Featured.Timer.Pill"] = { 119.4, 817, 215.04, 45.12 },
	["Featured.Price.BuyBtn"] = { 605.7, 804.7, 255, 70 },
	["Featured.Price.Discount"] = { 553.7, 785.7, 80, 32 },
	["Featured.Price.OldPrice"] = { 837.8, 779.5, 62.4, 25 },
	["Featured.SplatOnBorder"] = { 865, 640, 120, 120 },
	["DailyDeals.Header"] = { 1013.7, 100.7, 289, 40.06 },
	["CurrencyPacks.Header"] = { 1013.7, 522.7, 289, 40.06 },
	["Left.BackBtn"] = { 17, 970, 265.3, 83.5 },
	["Right.Coins.Icon"] = { 1414, 31, 49.5, 49.5 },
	["Right.Coins.Holder"] = { 1439.6, 34.3, 192.4, 42.9 },
	["Right.Coins.PlusBtn"] = { 1593.3, 38.2, 34.7, 34.7 },
	["Right.Gems.Icon"] = { 1640, 24, 61, 61 },
	["Right.Gems.Holder"] = { 1670.7, 33.1, 193.3, 43.1 },
	["Right.Gems.PlusBtn"] = { 1823.2, 36.9, 34.4, 34.4 },
	["SplatsBehind.SplatTopLeft"] = { 911, 46, 190, 190 },
	["SplatsBehind.SplatTopRight"] = { 1814, 148, 104, 104 },
	["SplatsBehind.SplatBottomRight"] = { 1748.5, 837, 159, 150 },
}
for i = 1, 3 do
	for _, c in { { "DailyDeals.Card" .. i, 1017.6 + 294 * (i - 1), 153 }, { "CurrencyPacks.Card" .. i, 1013.6 + 294 * (i - 1), 578 } } do
		local p, x, y = c[1] :: string, c[2] :: number, c[3] :: number
		BOARD[p] = { x, y, 258.39, 345.12 }
		BOARD[p .. ".Face"] = { x + 3.8, y + 4.1, 250.73, 336.88 }
		BOARD[p .. ".Face.Item"] = { x + 58.4, y + 98.9, 141.48, 149.34 }
		BOARD[p .. ".BuyBtn"] = { x + 44.9, y + 266, 191.4, 51.5 }
	end
end

-- the importer's 11 check sizes (figma-roblox-ui-import probe.lua) with the device each one is and its mode
local SIZES = {
	{ "iPhone SE", 667, 375, "Touch", false, "Phone" },
	{ "iPhone 15 safe", 734, 372, "Touch", false, "Phone" },
	{ "Android 20:9", 844, 390, "Touch", false, "Phone" },
	{ "iPad 4:3", 1024, 768, "Touch", false, "Tablet" },
	{ "iPad Air", 1180, 820, "Touch", false, "Tablet" },
	{ "Console 720p", 1280, 720, "Gamepad", true, "Console" },
	{ "Steam Deck", 1280, 800, "Gamepad", false, "Board" },
	{ "PC 1080p", 1920, 1080, "MouseKeyboard", false, "Board" },
	{ "21:9", 2560, 1080, "MouseKeyboard", false, "Wide" },
	{ "Ultrawide 1440", 3440, 1440, "MouseKeyboard", false, "Wide" },
	{ "4K", 3840, 2160, "MouseKeyboard", false, "Board" },
}

------------------------------------------------------------------------------------------------- the §3 fixture
local function unionOf(list: { { number } }): { number }
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, b in list do
		x0, y0 = math.min(x0, b[1]), math.min(y0, b[2])
		x1, y1 = math.max(x1, b[1] + b[3]), math.max(y1, b[2] + b[4])
	end
	return { x0, y0, x1 - x0, y1 - y0 }
end

local function node(class: string, name: string, parent: Instance, b: { number }?, pw: number?, ph: number?): any
	local o = Instance.new(class) :: any
	o.Name = name
	if o:IsA("GuiObject") then
		o.BackgroundTransparency = 1
		o.BorderSizePixel = 0
		o.AnchorPoint = Vector2.new(0.5, 0.5)
		if b ~= nil and pw ~= nil and ph ~= nil then
			o.Position = UDim2.fromScale((b[1] + b[3] / 2) / pw, (b[2] + b[4] / 2) / ph)
			o.Size = UDim2.fromScale(b[3] / pw, b[4] / ph)
		else
			o.Position = UDim2.fromScale(0.5, 0.5)
			o.Size = UDim2.fromScale(1, 1)
		end
	end
	o.Parent = parent
	return o
end

-- a one-line label as the importer draws one: 1.155 x the Figma size tall (Montserrat 1.219), its box x1.06 + 4 wide
local function label(parent: Instance, name: string, b: { number }, fs: number, align: string, pw: number, ph: number, montserrat: boolean?): TextLabel
	local ts = fs * (if montserrat then 1.219 else 1.155)
	local w = b[3] * 1.06 + 4
	local x = if align == "L" then b[1] elseif align == "R" then b[1] + b[3] - w else b[1] + (b[3] - w) / 2
	local l = node("TextLabel", name, parent, { x, b[2] + b[4] / 2 - ts / 2, w, ts }, pw, ph) :: TextLabel
	l.Text = name
	l.TextScaled = true
	l.FontFace = if montserrat then Font.fromName("Montserrat", Enum.FontWeight.Black) else Font.fromEnum(Enum.Font.FredokaOne)
	l.TextXAlignment = if align == "L" then Enum.TextXAlignment.Left elseif align == "R" then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
	l:SetAttribute("FitLine", true)
	return l
end

local function pose(parent: Instance)
	local s = Instance.new("UIScale")
	s.Name = "Pose"
	s.Parent = parent
end

local function priceButton(parent: Instance, b: { number }, pw: number, ph: number, fs: number, splat: { number })
	local btn = node("ImageButton", "BuyBtn", parent, b, pw, ph)
	for _, n in { "Face", "SelectedFace", "OwnedFace" } do
		node("ImageLabel", n, btn, { -6, -2, b[3] + 12, b[4] + 12 }, b[3], b[4])
	end
	node("ImageLabel", "Splat", btn, { splat[1] - splat[3] / 2, splat[2] - splat[4] / 2, splat[3], splat[4] }, b[3], b[4])
	label(btn, "Label", { 0, 0, b[3], b[4] }, fs, "C", b[3], b[4])
	pose(btn)
end

local function tagFrame(parent: Instance, name: string, b: { number }, pw: number, ph: number): Frame
	local t = node("Frame", name, parent, b, pw, ph)
	node("ImageLabel", "Shape", t, { -6, -2, b[3] + 12, b[4] + 13 }, b[3], b[4])
	label(t, "Label", { 0, 0, b[3], b[4] }, 20, "C", b[3], b[4])
	pose(t)
	return t
end

-- CONTRACT §3 built from BOARD (names exact, AnchorPoint 0.5, Scale units, texts by the importer's rule)
local function fixture(parent: Instance): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "WeaponShopScreen_Fixture"
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui:SetAttribute("Version", "ShopFinal")
	gui.Parent = parent
	local screen = node("Frame", "Screen", gui)
	local bg = node("Frame", "Background", screen)
	bg.BackgroundTransparency = 0
	bg.BackgroundColor3 = Color3.fromHex("c05cff")
	node("ImageLabel", "Pattern", bg)
	local board = node("Frame", "Board", screen)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1920 / 1080
	aspect.Parent = board
	local W, H = 1920, 1080
	local behind = node("Frame", "SplatsBehind", board, { 0, 0, W, H }, W, H)
	for _, s in { { "SplatTopLeft", 1006, 141, 190, 190 }, { "SplatTopRight", 1866, 200, 104, 104 }, { "SplatBottomRight", 1828, 912, 159, 150 } } do
		node("ImageLabel", s[1] :: string, behind, { (s[2] :: number) - (s[4] :: number) / 2, (s[3] :: number) - (s[5] :: number) / 2, s[4] :: number, s[5] :: number }, W, H)
	end
	local fw, fh = 871.7, 814.1
	local f = node("Frame", "Featured", board, { 81, 97, fw, fh }, W, H)
	node("ImageLabel", "Art", f, { -16, -6, 903, 846 }, fw, fh)
	node("ImageLabel", "SplatOnBorder", f, { 784, 543, 120, 120 }, fw, fh)
	tagFrame(f, "FeaturedTag", { 31.7, 40.7, 176, 40.06 }, fw, fh)
	label(f, "Title", { 36.3, 104.8, 323, 86 }, 71.3, "L", fw, fh)
	label(f, "Subtitle", { 36.7, 189.9, 220, 37 }, 30.2, "L", fw, fh)
	tagFrame(f, "RarityTag", { 34.7, 239.7, 176, 40.06 }, fw, fh)
	label(f, "Includes", { 37.2, 294.3, 248, 21 }, 17.1, "L", fw, fh)
	local pill = { 38.4, 720, 215.04, 45.12 }
	local timer = node("Frame", "Timer", f, pill, fw, fh)
	node("Frame", "Pill", timer, { 0, 0, pill[3], pill[4] }, pill[3], pill[4])
	node("ImageLabel", "Clock", timer, { 18, 12.2, 19.76, 19.76 }, pill[3], pill[4])
	label(timer, "Label", { 48.8, 10.8, 133, 23 }, 19.2, "L", pill[3], pill[4])
	local buyB, oldB, discB = { 524.7, 707.7, 255, 70 }, { 756.8, 682.5, 62.4, 25 }, { 472.7, 688.7, 80, 32 }
	local U = unionOf({ buyB, oldB, discB })
	local price = node("Frame", "Price", f, U, fw, fh)
	local function rel(b: { number }): { number }
		return { b[1] - U[1], b[2] - U[2], b[3], b[4] }
	end
	priceButton(price, rel(buyB), U[3], U[4], 40, { -3.89, 36.51, 97.83, 95.69 })
	local old = node("Frame", "OldPrice", price, rel(oldB), U[3], U[4])
	old.Rotation = -8
	label(old, "Label", { 0.71, 0, 61, 25 }, 20.6, "C", 62.4, 25, true)
	local strike = node("Frame", "Strike", old, { 0, 11.83, 62.4, 2.88 }, 62.4, 25)
	strike.AnchorPoint = Vector2.new(0, 0.5)
	strike.Position = UDim2.fromScale(0, (11.83 + 1.44) / 25)
	pose(old)
	local disc = node("Frame", "Discount", price, rel(discB), U[3], U[4])
	node("ImageLabel", "Shape", disc, { 0, 0, 80, 32 }, 80, 32)
	label(disc, "Label", { 9.85, 3.5, 60, 26 }, 20, "C", 80, 32)
	pose(disc)
	local CW, CH = 258.39, 345.12
	local function section(name: string, header: { number }, xs: { number }, y: number, nameB: { number }, subB: { number }, tags: { any }, refresh: { number }?)
		local list = { header }
		for _, x in xs do
			table.insert(list, { x, y, CW, CH })
		end
		if refresh ~= nil then
			table.insert(list, refresh)
		end
		local S = unionOf(list)
		local sec = node("Frame", name, board, S, W, H)
		local function inS(b: { number }): { number }
			return { b[1] - S[1], b[2] - S[2], b[3], b[4] }
		end
		local hd = node("Frame", "Header", sec, inS(header), S[3], S[4])
		node("ImageLabel", "Shape", hd, { -6, -2, header[3] + 12, header[4] + 13 }, header[3], header[4])
		label(hd, "Label", { 0, 0, header[3], header[4] }, 20, "C", header[3], header[4])
		if refresh ~= nil then
			label(sec, "Refresh", inS(refresh), 20, "R", S[3], S[4])
		end
		for i, x in xs do
			local card = node("Frame", "Card" .. i, sec, inS({ x, y, CW, CH }), S[3], S[4])
			node("ImageLabel", "Plate", card, { 0, 0, CW, CH }, CW, CH)
			local face = node("Frame", "Face", card, { 3.8, 4.1, 250.73, 336.88 }, CW, CH)
			node("ImageLabel", "Art", face, { -6, -4, 263, 349 }, 250.73, 336.88)
			node("ImageLabel", "Shade", face, { 0, 0, 250.73, 336.88 }, 250.73, 336.88)
			pose(node("ImageLabel", "Item", face, { 54.6, 94.8, 141.48, 149.34 }, 250.73, 336.88))
			local tb = if tags[i] then tags[i] else { 19.1, 12, 105, 31 }
			tagFrame(card, "Tag", tb, CW, CH).Visible = tags[i] ~= false
			label(card, "Name", nameB, 20.6, "C", CW, CH)
			label(card, "Sub", subB, 15.1, "C", CW, CH)
			priceButton(card, { 44.9, 266, 191.4, 51.5 }, CW, CH, 30, { -6.87, 25.05, 70, 73.02 })
			pose(card)
		end
	end
	section("DailyDeals", { 1013.7, 100.7, 289, 40.06 }, { 1017.6, 1311.6, 1605.6 }, 153, { 67.7, 212.2, 126, 25 }, { 80.7, 242.1, 99, 18 },
		{ { 19.1, 12, 105, 31 }, false, { 13.1, 12, 105, 31 } }, { 1671, 111.2, 175, 24 })
	section("CurrencyPacks", { 1013.7, 522.7, 289, 40.06 }, { 1013.6, 1307.6, 1601.6 }, 578, { 84.4, 212, 90, 25 }, { 97.4, 237, 64, 18 },
		{ false, { 14.4, 11, 105, 32 }, { 12.1, 11, 119, 31 } }, nil)
	local back = { 17, 970, 265.3, 83.5 }
	local left = node("Frame", "Left", board, back, W, H)
	local backBtn = node("ImageButton", "BackBtn", left, { 0, 0, back[3], back[4] }, back[3], back[4])
	node("ImageLabel", "Face", backBtn, { 0, 0, back[3], back[4] }, back[3], back[4])
	label(backBtn, "Label", { 0, 0, back[3], back[4] }, 40, "C", back[3], back[4])
	pose(backBtn)
	local groups: { [string]: { [string]: { number } } } = {
		Coins = { icon = { 1414, 31, 49.5, 49.5 }, hold = { 1439.6, 34.3, 192.4, 42.9 }, num = { 1463.4, 34.3, 121.9, 42.8 }, plus = { 1593.3, 38.2, 34.7, 34.7 } },
		Gems = { icon = { 1640, 24, 61, 61 }, hold = { 1670.7, 33.1, 193.3, 43.1 }, num = { 1705.2, 36.1, 101, 36 }, plus = { 1823.2, 36.9, 34.4, 34.4 } },
	}
	local unions: { [string]: { number } } = {}
	for name, g in groups do
		g.gain = { g.icon[1] + g.icon[3] * 0.2, g.hold[2] + g.hold[4] + 6, 80, 27 * 1.155 }
		unions[name] = unionOf({ g.icon, g.hold, g.num, g.plus, g.gain })
	end
	local R = unionOf({ unions.Coins, unions.Gems })
	local right = node("Frame", "Right", board, R, W, H)
	for name, g in groups do
		local G = unions[name]
		local grp = node("Frame", name, right, { G[1] - R[1], G[2] - R[2], G[3], G[4] }, R[3], R[4])
		local function inG(b: { number }): { number }
			return { b[1] - G[1], b[2] - G[2], b[3], b[4] }
		end
		node("ImageLabel", "Holder", grp, inG(g.hold), G[3], G[4])
		node("ImageLabel", "Icon", grp, inG(g.icon), G[3], G[4])
		label(grp, "Count", inG(g.num), 30, "C", G[3], G[4])
		pose(node("ImageButton", "PlusBtn", grp, inG(g.plus), G[3], G[4]))
		local gain = node("TextLabel", "Gain", grp, inG(g.gain), G[3], G[4])
		gain.TextScaled = true
		gain:SetAttribute("FitLine", true)
		gain.Visible = false
	end
	local toast = node("TextLabel", "Toast", board, { 760, 940, 400, 46.2 }, W, H)
	toast.TextScaled = true
	toast:SetAttribute("FitLine", true)
	toast.Visible = false
	node("Frame", "FlyLayer", board, { 0, 0, W, H }, W, H).ZIndex = 50
	node("Frame", "FocusRing", board, { 0, 0, 100, 100 }, W, H).Visible = false
	local templates = node("Frame", "Templates", screen)
	templates.Visible = false
	node("ImageLabel", "Gem", templates)
	return gui
end

------------------------------------------------------------------------------------------------- rigs
local function source(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("WeaponShopScreen_Final") else nil
	if draft ~= nil and draft:IsA("ScreenGui") then
		return draft
	end
	local live = if ui ~= nil then ui:FindFirstChild("WeaponShopScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "ShopFinal" then
		return live
	end
	return nil
end

type Rig = { Folder: Folder, Gui: ScreenGui, Screen: Frame, Board: Frame, Layout: any, Parts: { [string]: any }, Before: { [Instance]: any }, Real: boolean }

-- clear = false: the plan's layouts as approved (ClearTopbar off), for the checks against the preview's own numbers
local function rig(view: Vector2, device: string?, tenFoot: boolean?, clear: boolean?): Rig
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local src = source()
	local gui: ScreenGui
	if src ~= nil then
		gui = src:Clone()
		gui.Enabled = false
		gui.Parent = folder
	else
		gui = fixture(folder)
	end
	local screen = gui:FindFirstChild("Screen") :: Frame
	local board = screen:FindFirstChild("Board") :: Frame
	local parts: { [string]: any } = {}
	for _, path in ShopLayout.Paths do
		local n: Instance? = board
		for name in string.gmatch(path, "[^%.]+") do
			n = if n ~= nil then n:FindFirstChild(name) else nil
		end
		parts[path] = n
	end
	local before: { [Instance]: any } = {}
	for _, d in screen:GetDescendants() do
		if d:IsA("GuiObject") then
			before[d] = { Parent = d.Parent, Position = d.Position, Size = d.Size, ZIndex = d.ZIndex, Visible = d.Visible }
		end
	end
	if clear == false then
		gui:SetAttribute("ClearTopbar", false)
	end
	local layout = ShopLayout.new(screen, {
		Viewport = view,
		Device = device or "MouseKeyboard",
		TenFoot = tenFoot == true,
		Insets = { Top = TOPBAR },
		Motion = ShopMotion,
	})
	layout:Apply()
	return { Folder = folder, Gui = gui, Screen = screen, Board = board, Layout = layout, Parts = parts, Before = before, Real = src ~= nil }
end

local function done(r: Rig)
	r.Layout:Destroy()
	r.Folder:Destroy()
end

------------------------------------------------------------------------------------------------- checks
local function show(b: any): string
	if b == nil then
		return "nil"
	end
	return string.format("(%.2f, %.2f, %.2f, %.2f)", b.x, b.y, b.w, b.h)
end

local function sameBox(errs: { string }, name: string, got: any, want: { number }, tol: number)
	if got == nil then
		table.insert(errs, name .. ": missing")
	elseif math.abs(got.x - want[1]) > tol or math.abs(got.y - want[2]) > tol or math.abs(got.w - want[3]) > tol or math.abs(got.h - want[4]) > tol then
		table.insert(errs, string.format("%s %s want (%.2f, %.2f, %.2f, %.2f)", name, show(got), want[1], want[2], want[3], want[4]))
	end
end

local function sameCentre(errs: { string }, name: string, got: any, want: { number }, tol: number)
	if got == nil then
		table.insert(errs, name .. ": missing")
	elseif math.abs(got.x + got.w / 2 - (want[1] + want[3] / 2)) > tol or math.abs(got.y + got.h / 2 - (want[2] + want[4] / 2)) > tol then
		table.insert(errs, string.format("%s %s want its centre at (%.2f, %.2f)", name, show(got), want[1] + want[3] / 2, want[2] + want[4] / 2))
	end
end

local function contains(errs: { string }, name: string, outer: any, inner: any)
	if outer == nil or inner == nil then
		table.insert(errs, name .. ": missing")
	elseif inner.x < outer.x - TOL or inner.y < outer.y - TOL or inner.x + inner.w > outer.x + outer.w + TOL or inner.y + inner.h > outer.y + outer.h + TOL then
		table.insert(errs, string.format("%s %s does not cover %s", name, show(outer), show(inner)))
	end
end

local function near(errs: { string }, name: string, got: number?, want: number, tol: number?)
	if got == nil or math.abs(got - want) > (tol or TOL) then
		table.insert(errs, string.format("%s %s want %.3f", name, tostring(got), want))
	end
end

local function inside(errs: { string }, name: string, b: any, x0: number, y0: number, x1: number, y1: number)
	if b == nil then
		table.insert(errs, name .. ": missing")
	elseif b.x < x0 - TOL or b.y < y0 - TOL or b.x + b.w > x1 + TOL or b.y + b.h > y1 + TOL then
		table.insert(errs, string.format("%s %s outside (%.1f, %.1f)-(%.1f, %.1f)", name, show(b), x0, y0, x1, y1))
	end
end

local function overlaps(a: any, b: any): boolean
	return a.x < b.x + b.w - TOL and b.x < a.x + a.w - TOL and a.y < b.y + b.h - TOL and b.y < a.y + a.h - TOL
end

local function report(t: TestKit.Context, errs: { string })
	if #errs > 0 then
		t.fail(#errs .. " problem(s): " .. table.concat(errs, " | "))
	end
end

local ROW_ITEMS = { "Featured", "DailyDeals.Header", "CurrencyPacks.Header", "DailyDeals.Refresh" }
local CARDS: { string } = {}
for i = 1, 3 do
	table.insert(CARDS, "DailyDeals.Card" .. i)
	table.insert(CARDS, "CurrencyPacks.Card" .. i)
end
local FIXED = { "Left.BackBtn", "Right.Coins.Icon", "Right.Coins.Holder", "Right.Coins.PlusBtn", "Right.Coins.Count", "Right.Gems.Icon", "Right.Gems.Holder", "Right.Gems.PlusBtn", "Right.Gems.Count" }

-- a touch layout's rules at one size (PLAN §6): on screen, no overlaps in the row, readable, tappable
local function touchRules(errs: { string }, r: Rig, name: string)
	local L = r.Layout
	local info = L:Inspect()
	local W, H, strip = info.Canvas.W, info.Canvas.H, info.Strip
	local box = function(path: string): any
		return L:Box(r.Parts[path])
	end
	for _, path in FIXED do
		inside(errs, name .. " " .. path, box(path), 0, 0, W, H)
	end
	for area in L:TouchAreas() do
		inside(errs, name .. " TouchArea", L:Box(area), 0, 0, W, H)
	end
	inside(errs, name .. " Row", L:Box(r.Board:FindFirstChild("Row")), 0, 0, W, H)
	if strip.Top < 56 - TOL then
		table.insert(errs, name .. " the row starts at " .. strip.Top .. " (Roblox's top bar keeps 56)")
	end
	local items: { any } = {}
	for _, path in ROW_ITEMS do
		table.insert(items, { path, box(path) })
	end
	for _, path in CARDS do
		table.insert(items, { path, box(path) })
	end
	for _, it in items do
		inside(errs, name .. " " .. it[1], it[2], 0, strip.Top, info.ContentW, strip.Bottom)
	end
	for i = 1, #items do
		for j = i + 1, #items do
			local a, b = items[i], items[j]
			if a[2] ~= nil and b[2] ~= nil and overlaps(a[2], b[2]) then
				table.insert(errs, string.format("%s %s overlaps %s", name, a[1], b[1]))
			end
		end
	end
	-- top to bottom inside each card and down the Featured card's text column (1 px: text boxes carry their leading)
	local function above(a: string, b: string)
		local ba, bb = box(a), box(b)
		if ba ~= nil and bb ~= nil and ba.y + ba.h > bb.y + 1 then
			table.insert(errs, string.format("%s %s runs into %s", name, a, b))
		end
	end
	for _, c in CARDS do
		above(c .. ".Face.Item", c .. ".Name")
		above(c .. ".Name", c .. ".Sub")
		above(c .. ".Sub", c .. ".BuyBtn")
	end
	above("Featured.FeaturedTag", "Featured.Title")
	above("Featured.Title", "Featured.Subtitle")
	above("Featured.Subtitle", "Featured.RarityTag")
	above("Featured.RarityTag", "Featured.Includes")
	above("Featured.Includes", "Featured.Price.Discount")
	local pill, buy = box("Featured.Timer.Pill"), box("Featured.Price.BuyBtn")
	if pill ~= nil and buy ~= nil and pill.x + pill.w > buy.x + 1 then
		table.insert(errs, name .. " the timer pill runs into the Featured price")
	end
	local back = box("Left.BackBtn")
	if back ~= nil and back.y < strip.Bottom - TOL then
		table.insert(errs, name .. " BACK rises into the row")
	end
	for _, tx in info.Texts do
		if tx.Pt < 14 - EPS then
			table.insert(errs, string.format("%s %s %.2f pt", name, tx.Path, tx.Pt))
		end
	end
	if #info.Texts < 30 then
		table.insert(errs, name .. " only " .. #info.Texts .. " texts placed")
	end
	for _, b in info.Buttons do
		if math.min(b.W, b.H) < 44 - EPS then
			table.insert(errs, string.format("%s %s %.1f x %.1f pt", name, b.Path, b.W, b.H))
		end
	end
	if #info.Buttons < 10 then
		table.insert(errs, name .. " only " .. #info.Buttons .. " buttons placed")
	end
	if #info.Missing > 0 then
		table.insert(errs, name .. " missing: " .. table.concat(info.Missing, ", "))
	end
end

------------------------------------------------------------------------------------------------- the static audit
-- (2026-11-04, the lead: LobbyLayout.spec's static audit of the shop moves here once the Final shop is live) every
-- part that draws and shows at rest, on the screen (GUI px): inside the safe frame (the screen; a TV's 92 %
-- title-safe frame) give or take BLEED, and clear of Roblox's top bar (TOPBAR) unless it is the coins / gems on the
-- right half (the user's Figma puts them level with the bar, as the lobby's top bar). Decor (the green ink splats,
-- LayoutDecor) is skipped as LobbyLayout.spec skips LayoutDecor; the row's cards are clipped to the row.
local function shown(part: Instance, stop: Instance): boolean
	local node: Instance? = part
	while node ~= nil and node ~= stop do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return true
end

local function audit(r: Rig, where: string): { string }
	local problems: { string } = {}
	local L = r.Layout
	local info = L:Inspect()
	local view = Vector2.new(info.View.X, info.View.Y)
	local px, bb = info.Px, info.BoardBox
	if bb == nil then
		return { where .. ": no board box" }
	end
	local tv = info.Mode == "Console"
	local fx, fy = if tv then view.X * 0.04 else 0, if tv then view.Y * 0.04 else 0
	local fw, fh = if tv then view.X * 0.92 else view.X, if tv then view.Y * 0.92 else view.Y
	local row = r.Board:FindFirstChild("Row") :: GuiObject?
	local rowBox = if row ~= nil and row.Visible then L:Box(row) else nil
	local right = r.Parts.Right
	for _, d in r.Board:GetDescendants() do
		if d:IsA("GuiObject") and ShopLayout.draws(d) and shown(d, r.Gui) and not ShopLayout.isDecor(d) then
			local b = L:Box(d)
			if b ~= nil and rowBox ~= nil and row ~= nil and d:IsDescendantOf(row) then
				local x0, y0 = math.max(b.x, rowBox.x), math.max(b.y, rowBox.y)
				local x1, y1 = math.min(b.x + b.w, rowBox.x + rowBox.w), math.min(b.y + b.h, rowBox.y + rowBox.h)
				b = if x1 > x0 and y1 > y0 then { x = x0, y = y0, w = x1 - x0, h = y1 - y0 } else nil
			end
			if b ~= nil and b.w > 0 and b.h > 0 then
				local x, y, w, h = bb.x + b.x * px, bb.y + b.y * px, b.w * px, b.h * px
				local name = string.match(d:GetFullName(), "Board%.(.*)$") or d.Name
				if x < fx - BLEED or y < fy - BLEED or x + w > fx + fw + BLEED or y + h > fy + fh + BLEED then
					table.insert(problems, string.format("%s %s leaves the safe frame (%.1f, %.1f %.1f x %.1f)", where, name, x, y, w, h))
				end
				local strip = right ~= nil and d:IsDescendantOf(right) and x >= view.X * 0.5
				if y < TOPBAR + 0.5 and not strip then
					table.insert(problems, string.format("%s %s is under the top bar (top %.1f)", where, name, y))
				end
			end
		end
	end
	return problems
end

------------------------------------------------------------------------------------------------- drawn: the binder + ShopLayout
-- (2026-11-05, the lead's live check at 1464 x 640 on Touch: every card and the Featured card drew 1.64x too tall,
-- their names and prices clipped by the row, their tags' texts grown past the tags. The layout's boxes above were
-- right: CanvasSize's Scale counts in the row's PARENT, so the row's canvas was the Board's 800 canvas px tall.) The
-- real binder (Screens.ShopFinal) with this ShopLayout on a clone of the live UI.WeaponShopScreen (else the draft,
-- else the binder's StandIn), its Screen drawn at the size, opened and at rest; checked on what Roblox DRAWS
-- (AbsolutePosition / AbsoluteSize / AbsoluteCanvasSize / TextBounds): Studio lays a ServerStorage clone out too.
local DRAWN_SIZES = {
	{ "Studio 1464x640 (the live check)", 1464, 640, "Tablet" },
	{ "iPad 4:3", 1024, 768, "Tablet" },
	{ "iPad Air", 1180, 820, "Tablet" },
	{ "iPad Pro 12.9", 1366, 1024, "Tablet" },
	{ "Tablet 16:10", 1280, 800, "Tablet" },
	{ "Touch laptop", 1366, 768, "Tablet" },
	{ "iPhone SE", 667, 375, "Phone" },
	{ "Android 20:9", 844, 390, "Phone" },
	{ "iPhone Pro Max", 932, 430, "Phone" },
	{ "Android 915", 915, 412, "Phone" },
	{ "Android 20:9, ClearTopbar off", 844, 390, "Phone", false },
}

local function priceView(text: string): { [string]: any }
	return { Text = text, State = "Buy" }
end

-- the longest texts the shop shows (LEGENDARY, BEST VALUE, REFRESH IN 23H 59M; the live check's prices)
local DRAWN_VIEW = {
	Day = 20000,
	Featured = {
		Key = "Featured", Title = "TEST BUNDLE", Subtitle = "KOI SKIN BUNDLE", Rarity = "LEGENDARY", Includes = "INCLUDES 2 WEAPON SKINS",
		EndsText = "ENDS IN 99D 23H", OldPrice = "R$ 3,600", Discount = "-30%", Price = priceView("R$ 2,500"),
	},
	Deals = {
		{ Key = "Deal1", Id = "D1", Name = "KOI AK", Sub = "WEAPON SKIN", Tag = "EPIC", Price = priceView("R$ 149") },
		{ Key = "Deal2", Id = "D2", Name = "BUB. GUM BOB", Sub = "BUNDLE", Tag = "LEGENDARY", Price = priceView("R$ 199") },
		{ Key = "Deal3", Id = "D3", Name = "INK PISTOL", Sub = "WEAPON SKIN", Tag = "NEW", Price = priceView("R$ 249") },
	},
	Packs = {
		{ Key = "Pack1", Id = "Gems500", Name = "500 Gems", Sub = "Currency", Gems = 500, Price = priceView("R$ 99") },
		{ Key = "Pack2", Id = "Gems1200", Name = "1,200 Gems", Sub = "+20% BONUS", Tag = "POPULAR", Gems = 1200, Price = priceView("R$ 219") },
		{ Key = "Pack3", Id = "Gems3000", Name = "3,000 Gems", Sub = "+50% BONUS", Tag = "BEST VALUE", Gems = 3000, Price = priceView("R$ 479") },
	},
	RefreshText = "REFRESH IN 23H 59M",
	Coins = 149930,
	Gems = 1070,
	Badge = 0,
}

-- the parts the live check saw clipped, checked by their own drawn boxes (the rest by what they draw inside their parent)
local DRAWN_PARTS = { "Featured", "Featured.Price", "Featured.Price.BuyBtn", "Featured.Price.OldPrice", "Featured.Price.Discount", "Featured.Timer", "DailyDeals.Header", "DailyDeals.Refresh", "CurrencyPacks.Header" }
for _, c in CARDS do
	for _, sub in { "", ".Face", ".Name", ".Sub", ".BuyBtn" } do
		table.insert(DRAWN_PARTS, c .. sub)
	end
end

type Drawn = { B: any, Gui: ScreenGui, Folder: Folder, Screen: Frame, Live: boolean }

local function walk(root: Instance?, path: string): any
	local node = root
	for name in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	return node
end

local function drawnRig(W: number, H: number, clear: boolean?): Drawn
	local Binder = require(ShopFinal) :: any
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Archivable = false
	folder.Parent = ServerStorage
	local ui = StarterGui:FindFirstChild("UI")
	local live = if ui ~= nil then ui:FindFirstChild("WeaponShopScreen") else nil
	local src: ScreenGui? = if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "ShopFinal" then live else source()
	local gui: ScreenGui = if src ~= nil then src:Clone() else (require(ShopFinal.StandIn) :: any).build()
	gui.Archivable = false
	if clear == false then
		gui:SetAttribute("ClearTopbar", false)
	end
	gui.Parent = folder
	local screen = gui:FindFirstChild("Screen") :: Frame
	screen.Size = UDim2.fromOffset(W, H) -- drawn at the size (the clone's ScreenGui is the Edit viewport's)
	local b = Binder.new(gui, {
		Layout = ShopLayout,
		ShopController = false,
		Device = "Touch",
		Viewport = Vector2.new(W, H),
		Seed = 7,
		NoWipe = true,
	}, {
		Back = function() end,
	})
	b:SetShop(DRAWN_VIEW)
	b:Open({ Data = { Coins = DRAWN_VIEW.Coins, Gems = DRAWN_VIEW.Gems } })
	b:PlayIntro()
	for _ = 1, 80 do
		b:Step(0.05) -- the whole open (M1), then at rest
	end
	task.wait() -- Studio lays the clone out and measures its texts
	return { B = b, Gui = gui, Folder = folder, Screen = screen, Live = src == live and src ~= nil }
end

local function drawnDone(d: Drawn)
	d.B:Destroy()
	d.Folder:Destroy()
end

-- a part's drawn box in the row's canvas (GUI px, unscrolled)
local function drawnBox(g: GuiObject, row: ScrollingFrame): any
	local p = g.AbsolutePosition - row.AbsolutePosition + row.CanvasPosition
	return { x = p.X, y = p.Y, w = g.AbsoluteSize.X, h = g.AbsoluteSize.Y }
end

local function clipTo(a: any, b: any): any
	local x0, y0 = math.max(a.x, b.x), math.max(a.y, b.y)
	local x1, y1 = math.min(a.x + a.w, b.x + b.w), math.min(a.y + a.h, b.y + b.h)
	return if x1 > x0 and y1 > y0 then { x = x0, y = y0, w = x1 - x0, h = y1 - y0 } else nil
end

-- where a label's text draws (GUI px on the screen): its TextBounds placed by its alignment
local function textBox(label: TextLabel): any
	local tb, p, s = label.TextBounds, label.AbsolutePosition, label.AbsoluteSize
	local ax, ay = label.TextXAlignment, label.TextYAlignment
	local x = if ax == Enum.TextXAlignment.Left then p.X elseif ax == Enum.TextXAlignment.Right then p.X + s.X - tb.X else p.X + (s.X - tb.X) / 2
	local y = if ay == Enum.TextYAlignment.Top then p.Y elseif ay == Enum.TextYAlignment.Bottom then p.Y + s.Y - tb.Y else p.Y + (s.Y - tb.Y) / 2
	return { x = x, y = y, w = tb.X, h = tb.Y }
end

-- the row: its canvas is the row (and the content wide); every card, its Name / Sub / BuyBtn, the Featured card and its
-- price inside the visible row; everything else that draws inside the row where it sits inside its parent (the
-- Featured art's drop shadow overhangs the card by design, and the preview's strip clips its tail too)
local function drawnRow(errs: { string }, name: string, d: Drawn)
	local info = d.B:Inspect().Layout
	local row = walk(d.Screen, "Board.Row")
	if row == nil or not row:IsA("ScrollingFrame") or not row.Visible then
		table.insert(errs, name .. ": no row")
		return
	end
	local canvas, window = row.AbsoluteCanvasSize, row.AbsoluteWindowSize
	if window.Y < 1 then
		table.insert(errs, name .. ": the row is not drawn")
		return
	end
	if math.abs(canvas.Y - window.Y) > 0.5 then
		table.insert(errs, string.format("%s: the row's canvas is %.1f tall in a %.1f row", name, canvas.Y, window.Y))
	end
	if math.abs(canvas.X - info.ContentW * info.Px) > 1 then
		table.insert(errs, string.format("%s: the row's canvas is %.1f wide for %.1f of content", name, canvas.X, info.ContentW * info.Px))
	end
	local function inRow(what: string, b: any)
		if b.y < -0.5 or b.y + b.h > window.Y + 0.5 or b.x < -0.5 or b.x + b.w > canvas.X + 0.5 then
			table.insert(errs, string.format("%s: %s is clipped by the row (%.1f, %.1f %.1f x %.1f; the row %.1f x %.1f)", name, what, b.x, b.y, b.w, b.h, canvas.X, window.Y))
		end
	end
	for _, path in DRAWN_PARTS do
		local part = walk(row, path)
		if part == nil or not part:IsA("GuiObject") then
			table.insert(errs, name .. ": " .. path .. " is not in the row")
		elseif shown(part, d.Gui) then
			inRow(path, drawnBox(part, row))
		end
	end
	local more = 0
	for _, g in row:GetDescendants() do
		if g:IsA("GuiObject") and ShopLayout.draws(g) and shown(g, d.Gui) and not ShopLayout.isDecor(g) then
			local b = drawnBox(g, row)
			local parent = g.Parent
			if parent ~= row and parent ~= nil and parent:IsA("GuiObject") then
				b = clipTo(b, drawnBox(parent, row))
			end
			if b ~= nil then
				local before = #errs
				inRow(string.match(g:GetFullName(), "Row%.(.*)$") or g.Name, b)
				if #errs > before then
					more += 1
					if more > 6 then
						table.remove(errs)
					end
				end
			end
		end
	end
	if more > 6 then
		table.insert(errs, string.format("%s: %d more parts clipped", name, more - 6))
	end
end

-- the texts: each tag's, header's, price's and name's text inside its shape; REFRESH IN within the deals, clear of
-- CURRENCY PACKS (the live check: FEATURED / LEGENDARY wider than their tags, REFRESH IN up against the packs header)
local function drawnTexts(errs: { string }, name: string, d: Drawn)
	local row = walk(d.Screen, "Board.Row")
	if row == nil then
		table.insert(errs, name .. ": no row")
		return
	end
	local function fits(what: string, labelPath: string, shapePath: string)
		local label, shape = walk(row, labelPath), walk(row, shapePath)
		if label == nil or shape == nil or not label:IsA("TextLabel") or not shape:IsA("GuiObject") then
			table.insert(errs, name .. ": " .. what .. " missing")
			return
		end
		if label.Text == "" or label.TextTransparency >= 0.99 or not shown(label, d.Gui) or label:FindFirstChildOfClass("UIScale") ~= nil then
			return -- nothing to show (a card without a tag), or a BigText label (none at these sizes)
		end
		local tb = textBox(label :: TextLabel)
		if tb.w < 1 or tb.h < 1 then
			table.insert(errs, name .. ": " .. what .. "'s text was not measured")
			return
		end
		local p, s = (shape :: GuiObject).AbsolutePosition, (shape :: GuiObject).AbsoluteSize
		if tb.x < p.X - 1 or tb.x + tb.w > p.X + s.X + 1 or tb.y < p.Y - 1 or tb.y + tb.h > p.Y + s.Y + 1 then
			table.insert(errs, string.format("%s: %s's text (%.1f x %.1f) is not inside its shape (%.1f x %.1f)", name, what, tb.w, tb.h, s.X, s.Y))
		end
	end
	fits("FEATURED", "Featured.FeaturedTag.Label", "Featured.FeaturedTag")
	fits("the rarity", "Featured.RarityTag.Label", "Featured.RarityTag")
	fits("ENDS IN", "Featured.Timer.Label", "Featured.Timer")
	fits("the -30 %", "Featured.Price.Discount.Label", "Featured.Price.Discount")
	fits("the Featured price", "Featured.Price.BuyBtn.Label", "Featured.Price.BuyBtn")
	fits("DAILY DEALS", "DailyDeals.Header.Label", "DailyDeals.Header")
	fits("CURRENCY PACKS", "CurrencyPacks.Header.Label", "CurrencyPacks.Header")
	for _, c in CARDS do
		fits(c .. "'s tag", c .. ".Tag.Label", c .. ".Tag")
		fits(c .. "'s price", c .. ".BuyBtn.Label", c .. ".BuyBtn")
		fits(c .. "'s name", c .. ".Name", c)
		fits(c .. "'s sub line", c .. ".Sub", c)
	end
	local refresh, card3, packs = walk(row, "DailyDeals.Refresh"), walk(row, "DailyDeals.Card3"), walk(row, "CurrencyPacks.Header")
	if refresh ~= nil and refresh:IsA("TextLabel") and card3 ~= nil and packs ~= nil then
		local tb = textBox(refresh :: TextLabel)
		local right = card3.AbsolutePosition.X + card3.AbsoluteSize.X
		if tb.x + tb.w > right + 2 then
			table.insert(errs, string.format("%s: REFRESH IN ends %.1f px past the deals' right edge", name, tb.x + tb.w - right))
		end
		if tb.x + tb.w > packs.AbsolutePosition.X - 8 then
			table.insert(errs, string.format("%s: REFRESH IN ends %.1f px from the CURRENCY PACKS header", name, packs.AbsolutePosition.X - (tb.x + tb.w)))
		end
	end
end

return function(t: TestKit.Context)
	t.afterEach(function()
		local left = ServerStorage:FindFirstChild(FOLDER)
		while left ~= nil do
			left:Destroy()
			left = ServerStorage:FindFirstChild(FOLDER)
		end
	end)

	t.describe("modeFor (pure)", function()
		t.it("the importer's 11 sizes: phones, iPads, a TV, the Steam Deck, PC, 21:9, ultrawide, 4K", function()
			local errs = {}
			for _, s in SIZES do
				local got = ShopLayout.modeFor(Vector2.new(s[2], s[3]), s[4], { TenFoot = s[5] })
				if got ~= s[6] then
					table.insert(errs, string.format("%s: %s want %s", s[1], tostring(got), s[6]))
				end
			end
			report(t, errs)
		end)
		t.it("device edges: a TV, a keyboard on an iPad, a pad on a phone, the 500 px line, 1920 x 1000, names", function()
			local m = ShopLayout.modeFor
			t.expect(m(Vector2.new(1920, 1080), "Console")).toBe("Console")
			t.expect(m(Vector2.new(1920, 1080), "TV")).toBe("Console")
			t.expect(m(Vector2.new(1920, 1080), "Gamepad", { TenFoot = true })).toBe("Console")
			t.expect(m(Vector2.new(1024, 768), "MouseKeyboard")).toBe("Board")
			t.expect(m(Vector2.new(844, 390), "Gamepad")).toBe("Wide")
			t.expect(m(Vector2.new(844, 499), "Touch")).toBe("Phone")
			t.expect(m(Vector2.new(844, 500), "Touch")).toBe("Tablet")
			t.expect(m(Vector2.new(844, 390), "Touch", { TenFoot = true })).toBe("Phone")
			t.expect(m(Vector2.new(1920, 1000), "MouseKeyboard")).toBe("Wide")
			t.expect(m(Vector2.new(1920, 1080), nil)).toBe("Board")
			t.expect(m(Vector2.new(1920, 1080), "KeyboardMouse")).toBe("Board")
			t.expect(m(Vector2.new(1280, 800), "Gamepad")).toBe("Board")
		end)
		t.it("scales: canvas 507 / H on a phone, 800 / H on a tablet; the board min(W / 1920, H / 1080), x0.92 on a TV", function()
			t.expect(ShopLayout.canvasK("Phone", Vector2.new(844, 390))).toBeCloseTo(1.3, 1e-9)
			t.expect(ShopLayout.canvasK("Tablet", Vector2.new(1024, 768))).toBeCloseTo(800 / 768, 1e-9)
			t.expect(ShopLayout.canvasK("Board", Vector2.new(1920, 1080))).toBeNil()
			t.expect(ShopLayout.boardScale("Board", Vector2.new(2560, 1080))).toBeCloseTo(1, 1e-9)
			t.expect(ShopLayout.boardScale("Console", Vector2.new(1920, 1080))).toBeCloseTo(0.92, 1e-9)
		end)
	end)

	t.describe("touchGeom = the preview's numbers", function()
		t.it("the plan's phone (1097 x 507) and an iPad (1067 x 800): row, cards, BACK, counters", function()
			local errs = {}
			for _, kind in { "Phone", "Tablet" } do
				local g = GOLD[kind]
				local G = ShopLayout.touchGeom(g.W, g.H, kind)
				near(errs, kind .. " contentW", G.contentW, g.ContentW, 1e-3)
				near(errs, kind .. " maxScroll", G.maxScroll, g.MaxScroll, 1e-3)
				near(errs, kind .. " strip top", G.stripY[1], g.Strip[1], 1e-3)
				near(errs, kind .. " strip bottom", G.stripY[2], g.Strip[2], 1e-3)
				near(errs, kind .. " tag scale", G.tagScale, g.TagScale, 1e-3)
				sameBox(errs, kind .. " F.box", { x = G.F.box[1], y = G.F.box[2], w = G.F.box[3], h = G.F.box[4] }, g.Boxes.Featured, 1e-3)
				sameBox(errs, kind .. " back", { x = G.back.box[1], y = G.back.box[2], w = G.back.box[3], h = G.back.box[4] }, g.Boxes["Left.BackBtn"], 1e-3)
				local c = G.cards.packs[2].box
				sameBox(errs, kind .. " pack 2", { x = c[1], y = c[2], w = c[3], h = c[4] }, g.Boxes["CurrencyPacks.Card2"], 1e-3)
				local p = G.cur.gem.plus
				sameBox(errs, kind .. " gem +", { x = p[1], y = p[2], w = p[3], h = p[4] }, g.Boxes["Right.Gems.PlusBtn"], 1e-3)
			end
			report(t, errs)
		end)
	end)

	t.describe("board modes keep the frame (BOARD, D13, the TV)", function()
		t.it("PC 1080p and 4K: every part where the importer put it, nothing moved, no touch parts", function()
			local errs = {}
			for _, v in { Vector2.new(1920, 1080), Vector2.new(3840, 2160) } do
				local r = rig(v, "MouseKeyboard")
				local L = r.Layout
				local info = L:Inspect()
				local name = string.format("%dx%d", v.X, v.Y)
				if info.Mode ~= "Board" then
					table.insert(errs, name .. " mode " .. info.Mode)
				end
				near(errs, name .. " px", info.Px, v.Y / 1080, 1e-9)
				if info.Placed ~= 0 or info.Row or info.Glyph then
					table.insert(errs, name .. " moved something / showed a touch part")
				end
				for path, want in BOARD do
					if OWN_SIZE[path] then
						sameCentre(errs, name .. " " .. path, L:Box(r.Parts[path]), want, TOL)
					else
						sameBox(errs, name .. " " .. path, L:Box(r.Parts[path]), want, TOL)
					end
				end
				if r.Board:FindFirstChildOfClass("UIAspectRatioConstraint") == nil then
					table.insert(errs, name .. " lost its 16:9 lock")
				end
				done(r)
			end
			report(t, errs)
		end)
		t.it("21:9 and ultrawide: BACK pins to the left edge, coins / gems to the right, the shop stays centred", function()
			local errs = {}
			for _, v in { Vector2.new(2560, 1080), Vector2.new(3440, 1440) } do
				local r = rig(v, "MouseKeyboard")
				local L = r.Layout
				local name = string.format("%dx%d", v.X, v.Y)
				t.expect(L:Mode()).toBe("Wide")
				local px = v.Y / 1080
				local ext = (v.X / px - 1920) / 2 -- design px each side of the board
				local back = L:Box(r.Parts["Left.BackBtn"])
				near(errs, name .. " BACK from the left edge", back and back.x + ext, 17)
				local plus = L:Box(r.Parts["Right.Gems.PlusBtn"])
				near(errs, name .. " gem + from the right edge", plus and 1920 + ext - (plus.x + plus.w), 1920 - 1857.6)
				for _, path in { "Featured", "DailyDeals.Card1", "CurrencyPacks.Card3" } do
					sameBox(errs, name .. " " .. path, L:Box(r.Parts[path]), BOARD[path], TOL)
				end
				done(r)
			end
			report(t, errs)
		end)
		t.it("a TV: the board x0.92 in the title-safe area, a B glyph right of BACK; a pad on PC shows the glyph too", function()
			local errs = {}
			local r = rig(Vector2.new(1280, 720), "Gamepad", true)
			local L = r.Layout
			local info = L:Inspect()
			t.expect(info.Mode).toBe("Console")
			near(errs, "TV px", info.Px, 0.92 * 720 / 1080, 1e-9)
			local before = r.Before[r.Board]
			local s = r.Board.Size
			near(errs, "board width x0.92", s.X.Scale, before.Size.X.Scale * 0.92, 1e-6)
			near(errs, "board height x0.92", s.Y.Scale, before.Size.Y.Scale * 0.92, 1e-6)
			t.expect(info.Glyph).toBe(true)
			local glyph = L:Box(r.Parts.Left:FindFirstChild("Glyph"))
			sameBox(errs, "B glyph", glyph, { 17 + 265.3 + 14, 970 + 20, 44, 44 }, TOL)
			-- 4 % of the screen stays clear round the board
			local margin = (1280 - 1920 * info.Px) / 2
			near(errs, "TV side margin", margin, 1280 * 0.04, 0.01)
			done(r)
			local deck = rig(Vector2.new(1280, 800), "Gamepad")
			t.expect(deck.Layout:Mode()).toBe("Board")
			t.expect(deck.Layout:Inspect().Glyph).toBe(true)
			done(deck)
			local pc = rig(Vector2.new(1920, 1080), "MouseKeyboard")
			t.expect(pc.Layout:Inspect().Glyph).toBe(false)
			done(pc)
			report(t, errs)
		end)
	end)

	t.describe("touch modes = touchGeom (D12, the tablet x1.3)", function()
		for _, kind in { "Phone", "Tablet" } do
			t.it(kind .. ": every rest box within 0.5 px of the preview, the sections in the scrolling row", function()
				local g = GOLD[kind]
				local errs = {}
				local r = rig(g.View, "Touch", false, false) -- the plan's numbers (ClearTopbar off)
				local L = r.Layout
				-- the board boxes first: the card tags' x1.12u, the own-size parts' and the "+" pictures' scaling
				L:Apply("Board")
				local boardTags: { [string]: any } = {}
				for _, c in CARDS do
					boardTags[c] = L:Box(r.Parts[c .. ".Tag"])
				end
				local board0: { [string]: any } = {}
				for path in g.Boxes do
					local part = r.Parts[path]
					board0[path] = L:Box(part)
					local art = if part ~= nil then part:FindFirstChild("Art") else nil
					if art ~= nil then
						board0[path .. ".Art"] = L:Box(art)
					end
				end
				L:Apply()
				local info = L:Inspect()
				t.expect(info.Mode).toBe(kind)
				near(errs, "k", info.K, g.K, 1e-5)
				near(errs, "canvas W", info.Canvas.W, g.W, 1e-2)
				near(errs, "canvas H", info.Canvas.H, g.H, 1e-6)
				near(errs, "max scroll", info.MaxScroll, g.MaxScroll, 1e-2)
				near(errs, "strip top", info.Strip.Top, g.Strip[1], 1e-6)
				near(errs, "strip bottom", info.Strip.Bottom, g.Strip[2], 1e-6)
				near(errs, "px", info.Px, 1 / g.K, 1e-5)
				for path, want in g.Boxes do
					local part = r.Parts[path]
					local b0, ref = board0[path], BOARD[path]
					local art = if part ~= nil then part:FindFirstChild("Art") else nil
					if OWN_SIZE[path] and b0 ~= nil and ref ~= nil then
						-- the plan's centre; the template's own size x (touch / BOARD)
						local w, h = b0.w * want[3] / ref[3], b0.h * want[4] / ref[4]
						sameBox(errs, path, L:Box(part), { want[1] + want[3] / 2 - w / 2, want[2] + want[4] / 2 - h / 2, w, h }, TOL)
					elseif string.match(path, "%.PlusBtn$") and art ~= nil and b0 ~= nil and ref ~= nil and board0[path .. ".Art"] ~= nil then
						-- the "+" grew to its hit box; its picture (Art) keeps the plan's spot and size
						local a0 = board0[path .. ".Art"]
						local sx, sy = want[3] / ref[3], want[4] / ref[4]
						local ax = want[1] + want[3] / 2 + (a0.x + a0.w / 2 - (b0.x + b0.w / 2)) * sx
						local ay = want[2] + want[4] / 2 + (a0.y + a0.h / 2 - (b0.y + b0.h / 2)) * sy
						sameBox(errs, path .. ".Art", L:Box(art), { ax - a0.w * sx / 2, ay - a0.h * sy / 2, a0.w * sx, a0.h * sy }, TOL)
						contains(errs, path .. " hit box", L:Box(part), L:Box(art))
					else
						sameBox(errs, path, L:Box(part), want, TOL)
					end
				end
				for _, c in CARDS do
					local tag, cb, b0 = L:Box(r.Parts[c .. ".Tag"]), L:Box(r.Parts[c]), boardTags[c]
					if tag ~= nil and cb ~= nil and b0 ~= nil then
						sameBox(errs, c .. ".Tag", tag, { cb.x + g.CardTag[1], cb.y + g.CardTag[2], b0.w * g.TagScale, b0.h * g.TagScale }, TOL)
					end
				end
				local row = r.Board:FindFirstChild("Row")
				t.expect(row ~= nil and row:IsA("ScrollingFrame")).toBe(true)
				for _, name in { "SplatsBehind", "Featured", "DailyDeals", "CurrencyPacks" } do
					if r.Parts[name] ~= nil and r.Parts[name].Parent ~= row then
						table.insert(errs, name .. " is not in the row")
					end
				end
				t.expect(info.Row).toBe(true)
				t.expect(info.ScrollingEnabled).toBe(true)
				t.expect(info.Glyph).toBe(false)
				t.expect(r.Board:FindFirstChildOfClass("UIAspectRatioConstraint")).toBeNil()
				touchRules(errs, r, kind)
				done(r)
				report(t, errs)
			end)
		end
		t.it("every touch size: nothing off screen, no overlaps on the row, text >= 14 pt, buttons >= 44 pt", function()
			local errs = {}
			for _, s in SIZES do
				if s[4] == "Touch" then
					local r = rig(Vector2.new(s[2], s[3]), "Touch")
					t.expect(r.Layout:Mode()).toBe(s[6])
					touchRules(errs, r, s[1])
					done(r)
				end
			end
			report(t, errs)
		end)
		t.it("the '+' tiles: 44 pt touch targets on touch only (the tile grows round its picture, or a TouchArea sits behind it)", function()
			local errs = {}
			for _, s in SIZES do
				if s[4] == "Touch" then
					local r = rig(Vector2.new(s[2], s[3]), "Touch")
					local L = r.Layout
					local info = L:Inspect()
					local k, W, H = info.K, info.Canvas.W, info.Canvas.H
					local areas = L:TouchAreas()
					for _, which in { "Coins", "Gems" } do
						local name = s[1] .. " " .. which
						local plus = r.Parts["Right." .. which .. ".PlusBtn"]
						local art = if plus ~= nil then plus:FindFirstChild("Art") else nil
						local hit: any = nil
						if art ~= nil then
							hit = L:Box(plus) -- the see-through tile is the target; its picture stays put inside it
							contains(errs, name .. " hit box", hit, L:Box(art))
						else
							for area, owner in areas do
								if owner == plus then
									hit = L:Box(area)
									if not area.Visible or area.BackgroundTransparency ~= 1 or area.Text ~= "" or area.Selectable or area.Parent ~= plus.Parent or plus.ZIndex <= area.ZIndex then
										table.insert(errs, name .. " TouchArea is not an invisible area behind its tile")
									end
								end
							end
							contains(errs, name .. " touch area", hit, L:Box(plus))
						end
						if hit == nil or math.min(hit.w, hit.h) / k < 44 - EPS then
							table.insert(errs, name .. " touch target under 44 pt: " .. show(hit))
						end
						inside(errs, name .. " touch target", hit, 0, 0, W, H)
					end
					L:Apply("Board")
					for area, plus in areas do
						if area.Visible or plus.ZIndex ~= r.Before[plus].ZIndex then
							table.insert(errs, s[1] .. " a TouchArea stays on the board")
						end
					end
					for _, which in { "Coins", "Gems" } do
						local plus = r.Parts["Right." .. which .. ".PlusBtn"]
						if plus ~= nil and (plus.Position ~= r.Before[plus].Position or plus.Size ~= r.Before[plus].Size) then
							table.insert(errs, s[1] .. " " .. which .. " + did not go back to its board box")
						end
					end
					done(r)
				end
			end
			report(t, errs)
		end)
	end)

	t.describe("scroll (M11, M8, E8)", function()
		t.it("ScrollTo glides T.Scroll (Cubic Out, 0.52 .. 0.70 s); the soft ends and the bar follow", function()
			local r = rig(GOLD.Phone.View, "Touch", false, false) -- the plan's numbers (ClearTopbar off)
			local L = r.Layout
			local W, max = GOLD.Phone.W, GOLD.Phone.MaxScroll
			local info = L:Inspect()
			t.expect(info.Scroll).toBe(0)
			t.expect(info.Edges.Left).toBeCloseTo(0, 1e-6) -- nothing hides on the left yet
			t.expect(info.Edges.Right).toBeCloseTo(1, 1e-6) -- cards hide on the right
			t.expect(L:ScrollTo("Packs")).toBeCloseTo(max, 0.01) -- M8 on touch: the row scrolls to the packs
			local time = ShopMotion.T.Scroll.Time + (ShopMotion.T.Scroll.MaxTime - ShopMotion.T.Scroll.Time) * math.clamp(max / W, 0, 1)
			t.expect(time).toBeGreaterThanOrEqual(0.52)
			t.expect(time).toBeLessThanOrEqual(0.70)
			for _ = 1, 26 do
				L:Step(0.01)
			end
			t.expect(L:Inspect().Gliding).toBe(true)
			t.expect(L:Inspect().Scroll).toBeCloseTo(max * ShopMotion.ease(ShopMotion.T.Scroll, 0.26 / time), 0.5)
			for _ = 1, 60 do
				L:Step(0.01)
			end
			info = L:Inspect()
			t.expect(info.Gliding).toBe(false)
			t.expect(info.Scroll).toBeCloseTo(max, 0.01)
			t.expect(info.Edges.Left).toBeCloseTo(1, 1e-6)
			t.expect(info.Edges.Right).toBeCloseTo(0, 1e-6)
			local bar = L:Box(r.Board:FindFirstChild("ScrollBar"))
			t.expect(bar.x + bar.w).toBeCloseTo(W - 10, 0.5) -- the thin bar ends 10 px from the right
			t.expect(bar.y).toBeCloseTo(GOLD.Phone.Strip[2] + 2, 0.01)
			L:ScrollTo("Start", 0)
			t.expect(L:Inspect().Scroll).toBe(0)
			t.expect(L:Box(r.Board:FindFirstChild("ScrollBar")).x).toBeCloseTo(10, 0.5)
			-- a card off to the right scrolls just into view (14 px past it); one in view stays put
			local card = r.Parts["DailyDeals.Card3"]
			local cb = L:Box(card)
			t.expect(L:ScrollTo(card)).toBeCloseTo(cb.x + cb.w + 14 - W, 0.01)
			L:ScrollTo("Start", 0)
			t.expect(L:ScrollTo(r.Parts["DailyDeals.Card1"])).toBeCloseTo(0, 1e-6)
			-- the board modes don't scroll
			L:Apply("Board")
			t.expect(L:ScrollTo("Packs")).toBe(0)
			t.expect(L:Inspect().Gliding).toBe(false)
			done(r)
		end)
	end)

	t.describe("the static audit (LobbyLayout.spec's shop audit, moved here) and Roblox's top bar", function()
		-- every mode a device gets at each size (a mouse, a pad, touch, a TV: Board / Wide / Console / Phone / Tablet)
		t.it("the 11 sizes in every mode: everything inside the safe frame, nothing but the coins / gems under the top bar", function()
			local errs = {}
			local seen: { [string]: boolean } = {}
			for _, s in SIZES do
				local r = rig(Vector2.new(s[2], s[3]), "MouseKeyboard")
				for _, device in { "MouseKeyboard", "Gamepad", "Touch", "Console" } do
					r.Layout:SetDevice(device)
					local mode = r.Layout:Mode()
					seen[mode] = true
					for _, problem in audit(r, s[1] .. " " .. device .. "/" .. mode) do
						table.insert(errs, problem)
					end
				end
				done(r)
			end
			for _, mode in ShopLayout.Modes do
				if not seen[mode] then
					table.insert(errs, "no size laid out " .. mode)
				end
			end
			report(t, errs)
		end)
		t.it("the top bar: 1080p, 720p, 21:9, 4K, a TV and the iPads keep their layout; a phone's row and a small board fit below it", function()
			local errs = {}
			for _, c in { { 1920, 1080, "MouseKeyboard", false }, { 1280, 720, "MouseKeyboard", false }, { 2560, 1080, "MouseKeyboard", false },
				{ 3840, 2160, "MouseKeyboard", false }, { 1280, 720, "Gamepad", true }, { 1024, 768, "Touch", false }, { 1180, 820, "Touch", false } } do
				local r = rig(Vector2.new(c[1], c[2]), c[3], c[4])
				if r.Layout:Inspect().Cleared then
					table.insert(errs, string.format("%dx%d %s moved below the bar", c[1], c[2], r.Layout:Mode()))
				end
				done(r)
			end
			for _, s in SIZES do
				if s[6] == "Phone" then
					local r = rig(Vector2.new(s[2], s[3]), "Touch")
					local info = r.Layout:Inspect()
					if not info.Cleared then
						table.insert(errs, s[1] .. " phone row not cleared")
					end
					-- the row starts 1 px below the bar; the canvas still ends at the screen's bottom
					near(errs, s[1] .. " row top", info.BoardBox.y + info.Strip.Top * info.Px, TOPBAR + 1, 0.01)
					near(errs, s[1] .. " canvas bottom", info.BoardBox.y + info.BoardBox.h, s[3], 0.01)
					touchRules(errs, r, s[1] .. " (cleared)")
					done(r)
				end
			end
			-- the plan's phone layout is one switch away (ClearTopbar = false): the canvas from the screen's top at k 1.3
			local plan = rig(GOLD.Phone.View, "Touch", false, false)
			local info = plan.Layout:Inspect()
			t.expect(info.Cleared).toBe(false)
			t.expect(info.BoardBox.y).toBe(0)
			t.expect(info.K).toBeCloseTo(1.3, 1e-9)
			done(plan)
			-- a phone-sized window with a mouse (Wide): the board fits below the bar, its bottom edge stays
			local small = rig(Vector2.new(844, 390), "MouseKeyboard")
			info = small.Layout:Inspect()
			t.expect(info.Mode).toBe("Wide")
			t.expect(info.Cleared).toBe(true)
			t.expect(info.BoardBox.y + info.ContentTop * info.Px).toBeGreaterThanOrEqual(TOPBAR + 1 - EPS)
			t.expect(info.BoardBox.y + info.BoardBox.h).toBeLessThanOrEqual(390 + EPS)
			done(small)
			report(t, errs)
		end)
	end)

	t.describe("device switches and the round trip", function()
		t.it("SetViewport / SetDevice / ForceLayout re-apply by themselves (no size signals needed)", function()
			local r = rig(Vector2.new(1920, 1080), "MouseKeyboard")
			local L = r.Layout
			t.expect(L:Mode()).toBe("Board")
			L:SetViewport(Vector2.new(844, 390))
			t.expect(L:Mode()).toBe("Wide") -- a phone-shaped window with a mouse
			L:SetDevice("Touch")
			t.expect(L:Mode()).toBe("Phone")
			r.Gui:SetAttribute("ForceLayout", "Tablet")
			L:Apply()
			t.expect(L:Mode()).toBe("Tablet")
			r.Gui:SetAttribute("ForceLayout", nil)
			L:Apply()
			t.expect(L:Mode()).toBe("Phone")
			L:SetDevice("Gamepad")
			t.expect(L:Mode()).toBe("Wide")
			t.expect(L:Inspect().Glyph).toBe(true)
			L:SetDevice(nil)
			t.expect(L:Mode()).toBe("Wide")
			t.expect(L:Inspect().Glyph).toBe(false)
			done(r)
		end)
		t.it("Rest: the authored box for parts it leaves alone, the written box for the ones it places; Px = 1 / k", function()
			local r = rig(GOLD.Phone.View, "Touch", false, false) -- the plan's numbers (ClearTopbar off)
			local L = r.Layout
			local feat = r.Parts.Featured
			local art = feat:FindFirstChild("Art")
			local p, s = L:Rest(art)
			t.expect(p).toBe(r.Before[art].Position)
			t.expect(s).toBe(r.Before[art].Size)
			p, s = L:Rest(feat)
			t.expect(p).toBe(feat.Position)
			t.expect(s).toBe(feat.Size)
			t.expect(p == r.Before[feat].Position).toBe(false)
			t.expect(L:Px()).toBeCloseTo(1 / 1.3, 1e-9)
			done(r)
		end)
		t.it("Board -> Phone -> Tablet -> Wide -> TV -> Board puts every part back; Destroy leaves no part of its own", function()
			local r = rig(Vector2.new(1920, 1080), "MouseKeyboard")
			local L = r.Layout
			L:SetDevice("Touch")
			L:SetViewport(Vector2.new(844, 390))
			t.expect(L:Mode()).toBe("Phone")
			L:ScrollTo("End", 0)
			L:SetViewport(Vector2.new(1024, 768))
			t.expect(L:Mode()).toBe("Tablet")
			L:SetDevice("MouseKeyboard")
			L:SetViewport(Vector2.new(2560, 1080))
			t.expect(L:Mode()).toBe("Wide")
			L:Apply("Console")
			t.expect(L:Mode()).toBe("Console")
			L:SetViewport(Vector2.new(1920, 1080))
			t.expect(L:Mode()).toBe("Board")
			local errs = {}
			local function same(where: string)
				for inst, was in r.Before do
					if inst.Parent ~= was.Parent or inst.Position ~= was.Position or inst.Size ~= was.Size or inst.ZIndex ~= was.ZIndex or inst.Visible ~= was.Visible then
						table.insert(errs, where .. " " .. inst:GetFullName())
					end
					local base = inst:GetAttribute("BaseSize")
					if base ~= nil and base ~= was.Size then
						table.insert(errs, where .. " BaseSize " .. inst:GetFullName())
					end
				end
			end
			same("after the trip")
			if r.Board:FindFirstChildOfClass("UIAspectRatioConstraint") == nil then
				table.insert(errs, "the 16:9 lock is gone")
			end
			local info = L:Inspect()
			if info.Row or info.Glyph or info.Placed ~= 0 then
				table.insert(errs, "touch parts still showing")
			end
			L:Destroy()
			same("after Destroy")
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute(ShopLayout.Attribute) == true then
					table.insert(errs, "left behind: " .. d:GetFullName())
				end
			end
			t.expect(L:Inspect().Destroyed).toBe(true)
			r.Folder:Destroy()
			local src = source()
			if src ~= nil then
				for _, d in src:GetDescendants() do
					if d:GetAttribute(ShopLayout.Attribute) ~= nil then
						table.insert(errs, "the template has a runtime part: " .. d:GetFullName())
					end
				end
			end
			report(t, errs)
		end)
	end)

	t.describe("drawn on touch: the binder and ShopLayout together (the 2026-11-05 live check)", function()
		t.it("every touch size: the row's canvas is the row; every card's Name / BuyBtn and the Featured price inside the visible row", function()
			local errs = {}
			for _, s in DRAWN_SIZES do
				local d = drawnRig(s[2], s[3], s[5])
				local info = d.B:Inspect().Layout
				if info.Mode ~= s[4] then
					table.insert(errs, string.format("%s: %s, want %s", s[1], tostring(info.Mode), s[4]))
				end
				if #info.Missing > 0 then
					table.insert(errs, s[1] .. ": missing " .. table.concat(info.Missing, ", "))
				end
				drawnRow(errs, s[1], d)
				drawnDone(d)
			end
			report(t, errs)
		end)
		t.it("every touch size: tag, header, price and name texts inside their shapes; REFRESH IN clear of CURRENCY PACKS", function()
			local errs = {}
			for _, s in DRAWN_SIZES do
				local d = drawnRig(s[2], s[3], s[5])
				drawnTexts(errs, s[1], d)
				drawnDone(d)
			end
			report(t, errs)
		end)
		t.it("runs on the live UI.WeaponShopScreen (the swapped Final shop) when it is in the place", function()
			local ui = StarterGui:FindFirstChild("UI")
			local live = if ui ~= nil then ui:FindFirstChild("WeaponShopScreen") else nil
			local d = drawnRig(1464, 640)
			local onLive = d.Live
			drawnDone(d)
			if live ~= nil and live:GetAttribute("Version") == "ShopFinal" then
				t.expect(onLive).toBe(true)
			end
		end)
	end)
end
