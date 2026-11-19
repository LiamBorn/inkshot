--!strict
-- Shop/ShopInk (2026-11-04, Shop build; reference/shop/build/ink/CHANGES.md): the FinalShop ink on the InkSplat kit
-- (PLAN.md §5a I1-I14, §5b E5 / E6, §5d; CONTRACT §4.5). Every call's parts and where they sit (the click splats from
-- a button's LEFT end, 12 % of its height in, 1.7 x its height; the price's own Splat landing itself on its authored
-- turn and size; the header's splat; the gems' curve), the timing at the kit's TimeScale 4 (controls' times real), the
-- droplet budget per graphics tier, the switches (InkFx off, CornerSplats, SelectSplat, ClickSplatSide, RestSelected,
-- InkTimeScale), Close drying everything within M9's 0.40 s, and nothing left behind (Clear, Destroy, no connections).
-- A code-built CONTRACT §3 board (800 x 450 in an unparented 800 x 600 ScreenGui, centred parts) and a fake clock
-- through Step(dt); then the same calls on shop-screen's ShopFinal.StandIn or the template, once either exists.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local ShopFinal = Client.Controllers.LobbyController.Screens.ShopFinal
local InkSplat = require(Client.UI.InkSplat)
local ShopInk = require(ShopFinal.ShopInk) :: any
local ShopMotion = require(ShopFinal.ShopMotion) :: any

local P = InkSplat.Presets
local T = ShopMotion.T
local C = ShopMotion.C
local CORNER_ART = "rbxassetid://104354803303416"

type World = {
	Gui: ScreenGui,
	Screen: Frame,
	Board: Frame,
	Fly: Frame,
	Ink: any,
	Tier: { string },
	Pixel: number,
	P: { [string]: any },
}

-- a centred part (AnchorPoint 0.5, 0.5, as the template), from its top-left (x, y) and its size in px of its parent
local function part(class: string, name: string, parent: Instance, x: number, y: number, w: number, h: number, z: number?): any
	local made = Instance.new(class) :: any
	made.Name = name
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	made.Size = UDim2.fromOffset(w, h)
	made.ZIndex = z or 1
	made.BackgroundTransparency = 1
	made.BorderSizePixel = 0
	made.Parent = parent
	return made
end

local function pose(parent: Instance): UIScale
	local scale = Instance.new("UIScale")
	scale.Name = "Pose"
	scale.Parent = parent
	return scale
end

-- a price button (CONTRACT §3): Face, SelectedFace, OwnedFace, Splat (the user's yellow splat on its left edge, its
-- Figma turn, hidden at rest, under Label), Label, Pose
local function price(parent: Instance, x: number, y: number, w: number, h: number, z: number, turn: number): (any, any)
	local button = part("ImageButton", "BuyBtn", parent, x, y, w, h, z)
	part("ImageLabel", "Face", button, 0, 0, w, h, 1)
	local selected = part("ImageLabel", "SelectedFace", button, 0, 0, w, h, 2)
	selected.ImageTransparency = 1
	local owned = part("ImageLabel", "OwnedFace", button, 0, 0, w, h, 2)
	owned.Visible = false
	local sw, sh = math.floor(1.36 * h / 2) * 2, math.floor(1.42 * h / 2) * 2
	local splat = part("ImageLabel", "Splat", button, -sw / 2, h / 2 - sh / 2, sw, sh, 3)
	splat.Image = CORNER_ART
	splat.ImageColor3 = C.Yellow
	splat.ImageTransparency = 1
	splat.Rotation = turn
	part("TextLabel", "Label", button, 0, 0, w, h, 4)
	pose(button)
	return button, splat
end

local function header(parent: Instance, label: string): any
	local made = part("Frame", "Header", parent, 0, 0, 120, 18, 2)
	part("ImageLabel", "Shape", made, 0, 0, 120, 18, 1)
	local text = part("TextLabel", "Label", made, 0, 0, 120, 18, 2)
	text.Text = label
	pose(made)
	return made
end

local function card(parent: Instance, index: number, P: { [string]: any }, prefix: string)
	local made = part("Frame", "Card" .. index, parent, (index - 1) * 122, 24, 108, 144, 3)
	part("ImageLabel", "Plate", made, 0, 0, 108, 144, 1)
	local face = part("Frame", "Face", made, 2, 2, 104, 140, 2)
	part("ImageLabel", "Art", face, 0, 0, 104, 140, 1)
	part("ImageLabel", "Shade", face, 0, 0, 104, 140, 2)
	local item = part("ImageLabel", "Item", face, 24, 40, 58, 62, 3)
	pose(item)
	pose(face)
	part("Frame", "Tag", made, 8, 4, 40, 10, 4)
	local name = part("TextLabel", "Name", made, 28, 88, 52, 10, 5)
	part("TextLabel", "Sub", made, 34, 100, 40, 8, 5)
	local buy, splat = price(made, 18, 110, 80, 22, 6, -33.6)
	pose(made)
	P[prefix .. "Buy"][index] = buy
	P[prefix .. "Splat"][index] = splat
	P[prefix .. "Name"][index] = name
	P[prefix .. "Item"][index] = item
	table.insert(P.AllBuys, buy)
	table.insert(P.AllSplats, splat)
end

local function counter(parent: Instance, name: string, x: number, icon: number): any
	local made = part("Frame", name, parent, x, 6, 110, 30, 1)
	local image = part("ImageLabel", "Icon", made, 0, 2, icon, icon, 3)
	image.Image = "rbxassetid://" .. (if name == "Gems" then "2" else "3")
	part("ImageLabel", "Holder", made, 14, 2, 70, 26, 1)
	part("TextLabel", "Count", made, 24, 2, 56, 26, 2)
	local plus = part("ImageButton", "PlusBtn", made, 88, 8, 14, 14, 4)
	pose(plus)
	local gain = part("TextLabel", "Gain", made, 20, 30, 40, 10, 2)
	gain.Visible = false
	return made
end

local function world(options: { [string]: any }?): World
	local o = options or {}
	local tier = { o.Tier or "High" }
	local gui = Instance.new("ScreenGui")
	gui.Name = "WeaponShopScreen_Final"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("Version", "ShopFinal")
	gui:SetAttribute("DesignWidth", 1920)
	gui:SetAttribute("DesignHeight", 1080)
	for key, value in o.Attributes or {} do
		gui:SetAttribute(key, value)
	end
	local P: { [string]: any } = {
		DealBuy = {}, DealSplat = {}, DealName = {}, DealItem = {},
		PackBuy = {}, PackSplat = {}, PackName = {}, PackItem = {},
		AllBuys = {}, AllSplats = {}, Corners = {},
	}
	local screen = part("Frame", "Screen", gui, 0, 0, 800, 600, 1)
	local board = part("Frame", "Board", screen, 0, 75, 800, 450, 1)
	pose(board)
	local behind = part("Frame", "SplatsBehind", board, 0, 0, 800, 450, 1)
	for _, item in { { "SplatTopLeft", 410, 50, 80, 80 }, { "SplatTopRight", 760, 70, 44, 44 }, { "SplatBottomRight", 740, 360, 66, 62 } } do
		local splat = part("ImageLabel", item[1], behind, item[2], item[3], item[4], item[5], 1)
		splat.Image = CORNER_ART
		splat.ImageColor3 = C.Green
		table.insert(P.Corners, splat)
	end
	local featured = part("Frame", "Featured", board, 34, 40, 364, 340, 2)
	P.Featured = featured
	P.FeaturedArt = part("ImageLabel", "Art", featured, 0, 0, 364, 340, 1)
	local border = part("ImageLabel", "SplatOnBorder", featured, 330, 230, 50, 50, 2)
	border.Image = CORNER_ART
	table.insert(P.Corners, border)
	local priceFrame = part("Frame", "Price", featured, 150, 250, 160, 60, 6)
	P.FeaturedBuy, P.FeaturedSplat = price(priceFrame, 20, 16, 106, 30, 2, -41.4)
	table.insert(P.AllBuys, P.FeaturedBuy)
	table.insert(P.AllSplats, P.FeaturedSplat)
	part("Frame", "OldPrice", priceFrame, 114, 0, 26, 10, 3)
	local discount = part("Frame", "Discount", priceFrame, 0, 4, 34, 14, 4)
	part("ImageLabel", "Shape", discount, 0, 0, 34, 14, 1)
	part("TextLabel", "Label", discount, 0, 0, 34, 14, 2)
	P.Discount = discount
	local deals = part("Frame", "DailyDeals", board, 420, 40, 360, 190, 3)
	P.DealsHeader = header(deals, "DAILY DEALS")
	part("TextLabel", "Refresh", deals, 260, 2, 100, 10, 2)
	local packs = part("Frame", "CurrencyPacks", board, 420, 220, 360, 190, 3)
	P.PacksHeader = header(packs, "CURRENCY PACKS")
	for index = 1, 3 do
		card(deals, index, P, "Deal")
		card(packs, index, P, "Pack")
	end
	local left = part("Frame", "Left", board, 0, 400, 140, 50, 4)
	P.Left = left
	P.BackBtn = part("ImageButton", "BackBtn", left, 8, 6, 110, 36, 1)
	part("ImageLabel", "Face", P.BackBtn, 0, 0, 110, 36, 1)
	part("TextLabel", "Label", P.BackBtn, 0, 0, 110, 36, 2)
	pose(P.BackBtn)
	local right = part("Frame", "Right", board, 560, 4, 240, 40, 4)
	local coins = counter(right, "Coins", 0, 22)
	local gems = counter(right, "Gems", 120, 26)
	P.CoinsPlus = coins:FindFirstChild("PlusBtn")
	P.GemsPlus = gems:FindFirstChild("PlusBtn")
	P.GemsIcon = gems:FindFirstChild("Icon")
	local toast = part("TextLabel", "Toast", board, 300, 380, 200, 30, 8)
	toast.Visible = false
	P.Hidden = part("Frame", "Hidden", board, 0, 0, 0, 0, 9)
	local fly: Frame
	if o.NoFly ~= true then
		fly = part("Frame", "FlyLayer", board, 0, 0, 800, 450, 50)
	end
	local templates = part("Frame", "Templates", screen, 0, 0, 100, 100, 1)
	templates.Visible = false
	if o.NoGem ~= true then
		local gem = part("ImageLabel", "Gem", templates, 0, 0, 20, 20, 1)
		gem.Image = "rbxassetid://2"
	end
	local ink = ShopInk.new(screen, ShopMotion, {
		Tier = function(): string
			return tier[1]
		end,
		Seed = 7,
	})
	return {
		Gui = gui,
		Screen = screen,
		Board = board,
		Fly = fly or (board:FindFirstChild(ShopInk.LayerName) :: any),
		Ink = ink,
		Tier = tier,
		Pixel = board.AbsoluteSize.Y / 1080,
		P = P,
	}
end

local function holders(parent: Instance): { Frame }
	local list: { Frame } = {}
	for _, child in parent:GetChildren() do
		if child.Name == "InkSplat" and child:IsA("Frame") then
			table.insert(list, child)
		end
	end
	return list
end

local function named(parent: Instance, name: string): { any }
	local list = {}
	for _, child in parent:GetChildren() do
		if child.Name == name then
			table.insert(list, child)
		end
	end
	return list
end

local function count(root: Instance, name: string): number
	local n = 0
	for _, item in root:GetDescendants() do
		if item.Name == name then
			n += 1
		end
	end
	return n
end

local function images(holder: Instance): { ImageLabel }
	local list: { ImageLabel } = {}
	for _, child in holder:GetChildren() do
		if child:IsA("ImageLabel") then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return a.ZIndex < b.ZIndex
	end)
	return list
end

local function shownDrops(layer: Instance): number
	local n = 0
	for _, child in layer:GetChildren() do
		if child.Name == "Droplet" and child:IsA("Frame") and child.Visible then
			n += 1
		end
	end
	return n
end

local function centreOf(g: GuiObject): Vector2
	return g.AbsolutePosition + g.AbsoluteSize / 2
end

local function isArt(image: string): boolean
	return table.find(InkSplat.Art.Splats, image) ~= nil
end

local function stampedKeys(ink: any): { string }
	local list = {}
	for key in ink:Inspect().Stamps do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

return function(t: TestKit.Context)
	t.describe("ShopInk set-up", function()
		t.it("takes ShopMotion's ink colours and switches (0.6 knob, TimeScale 4, left end); the FlyLayer is its layer", function()
			t.expect(InkSplat.TimeScale).toBe(4)
			for _, name in { "Green", "Dark", "Red", "Gold", "Blue", "InkPink", "InkYellow", "Grey" } do
				t.expect(ShopInk.Colors[name]).toEqual(C[name])
			end
			local w = world()
			local info = w.Ink:Inspect()
			t.expect(info.Size).toBe(0.6)
			t.expect(info.TimeScale).toBe(4)
			t.expect(info.Side).toBe("Left")
			t.expect(info.InkFx).toBe(true)
			t.expect(info.Tier).toBe("High")
			t.expect(info.Layer).toBe(w.Fly:GetFullName())
			for _, corner in w.P.Corners do
				t.expect(corner.Visible).toBe(true)
			end
			w.Gui:Destroy()
		end)

		t.it("does nothing while idle, and nothing for a part that isn't drawn", function()
			local w = world()
			t.expect(w.Ink:Step(1)).toBe(false)
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(#w.Fly:GetChildren()).toBe(0)
			t.expect(count(w.Gui, "InkSplat")).toBe(0)
			local hidden = w.P.Hidden
			w.Ink:Press(hidden)
			w.Ink:Grant(hidden)
			w.Ink:Dot(hidden)
			w.Ink:Sticker(hidden)
			w.Ink:Point(hidden)
			w.Ink:Deny(hidden)
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(count(w.Gui, "InkSplat")).toBe(0)
			t.expect(count(w.Gui, ShopInk.PointName)).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("refuses a target that isn't a GuiObject (a card's .Name is a string) without an error; Gems still runs onEach", function()
			local w = world()
			local card = w.P.DealBuy[1].Parent :: Frame
			t.expect(type(card.Name)).toBe("string") -- the trap: .Name is the property; the label is FindFirstChild("Name")
			for _, call in { "Press", "Stamp", "Dry", "Grant", "Dot", "Sticker", "Point", "Deny" } do
				w.Ink[call](w.Ink, card.Name)
				w.Ink[call](w.Ink, nil)
			end
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(count(w.Gui, "InkSplat")).toBe(0)
			local calls = 0
			w.Ink:Gems(card.Name, w.P.GemsIcon, 2, function()
				calls += 1
			end)
			t.expect(#named(w.Fly, ShopInk.GemName)).toBe(0)
			w.Ink:Step(0.52 + 0.04 + 0.01)
			t.expect(calls).toBe(2)
			w.Gui:Destroy()
		end)

		t.it("makes its own non-archivable layer when the screen has no FlyLayer, and destroys it with the ink", function()
			local w = world({ NoFly = true })
			local layer = w.Board:FindFirstChild(ShopInk.LayerName) :: Frame
			t.expect(layer).never.toBeNil()
			t.expect(layer.Archivable).toBe(false)
			t.expect(w.Ink:Inspect().Layer).toBe(layer:GetFullName())
			w.Ink:Press(w.P.FeaturedBuy)
			t.expect(shownDrops(layer) + #layer:GetChildren() > 0).toBe(true)
			w.Ink:Destroy()
			t.expect(w.Board:FindFirstChild(ShopInk.LayerName)).toBeNil()
			w.Gui:Destroy()
		end)

		t.it("applies CornerSplats when it is made (a gui attribute overrides ShopMotion)", function()
			local w = world({ Attributes = { CornerSplats = false } })
			for _, corner in w.P.Corners do
				t.expect(corner.Visible).toBe(false)
			end
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk Press (I3)", function()
		t.it("bursts from a price's LEFT end: 12 % of its height in, 1.7 x its height, just under it, yellow; 6 of 7 drops", function()
			local w = world()
			local buy = w.P.FeaturedBuy
			local h = buy.AbsoluteSize.Y
			w.Ink:Press(buy)
			local list = holders(buy.Parent)
			t.expect(#list).toBe(1)
			local holder = list[1]
			t.expect(holder.ZIndex).toBe(buy.ZIndex - 1)
			t.expect(holder.Archivable).toBe(false)
			local c = centreOf(holder)
			t.expect(c.X).toBeCloseTo(buy.AbsolutePosition.X + 0.12 * h, 0.6)
			t.expect(c.Y).toBeCloseTo(buy.AbsolutePosition.Y + h / 2, 0.6)
			t.expect(holder.AbsoluteSize.X).toBeCloseTo(T.Press.Splat.Size * h, 0.6)
			t.expect(holder.AbsoluteSize.Y).toBeCloseTo(T.Press.Splat.Size * h, 0.6)
			local image = images(holder)[1]
			t.expect(image.ImageColor3).toEqual(C.InkYellow)
			t.expect(isArt(image.Image)).toBe(true)
			t.expect(image.ImageTransparency).toBe(1) -- nothing shows before the first Step
			t.expect(w.Ink:Inspect().Drops).toBe(6) -- round(7 x 0.8)
			local last = w.Ink:Inspect().Last
			t.expect(last.Kind).toBe("Burst")
			t.expect(last.Left).toBe(true)
			-- the kit's burst at TimeScale 4: x0.35 -> x1 at 0.32 s (alpha 0.9), then x1.12 while it fades, gone at 1.6 s
			t.expect(w.Ink:Step(InkSplat.scaled(0.08))).toBe(true)
			t.expect(image.Size.X.Scale).toBeCloseTo(1, 1e-3)
			t.expect(image.ImageTransparency).toBeCloseTo(0.1, 1e-3)
			t.expect(shownDrops(w.Fly)).toBe(6)
			w.Ink:Step(InkSplat.burstEnd() - InkSplat.scaled(0.08) + 0.01)
			t.expect(#holders(buy.Parent)).toBe(0)
			w.Ink:Step(10)
			t.expect(w.Ink:IsBusy()).toBe(false)
			for _, child in w.Fly:GetChildren() do
				t.expect((child :: Frame).Visible).toBe(false)
				t.expect((child :: Frame).BackgroundTransparency).toBe(1) -- pooled at 1: a screen fade never records one
			end
			w.Gui:Destroy()
		end)

		t.it("measures the button at rest: a squashed Pose moves neither the anchor nor the size", function()
			local w = world()
			local buy = w.P.FeaturedBuy
			local h = buy.AbsoluteSize.Y
			local left = buy.AbsolutePosition.X
			buy.Pose.Scale = 0.94
			w.Ink:Press(buy)
			local holder = holders(buy.Parent)[1]
			t.expect(holder.AbsoluteSize.X).toBeCloseTo(T.Press.Splat.Size * h, 0.6)
			t.expect(centreOf(holder).X).toBeCloseTo(left + 0.12 * h, 0.6)
			w.Gui:Destroy()
		end)

		t.it("red on BACK; gold / blue from the middle of a '+' (2.2 x 0.6 of its side, 5 of 6 drops); InkColor and the call win", function()
			local w = world()
			w.Ink:Press(w.P.BackBtn)
			t.expect(images(holders(w.P.Left)[1])[1].ImageColor3).toEqual(C.Red)
			t.expect(w.Ink:Inspect().Drops).toBe(6)
			local coins = w.P.CoinsPlus
			w.Ink:Press(coins)
			local plus = holders(coins.Parent)[1]
			t.expect(images(plus)[1].ImageColor3).toEqual(C.Gold)
			t.expect((centreOf(plus) - centreOf(coins)).Magnitude).toBeLessThan(0.6)
			t.expect(plus.AbsoluteSize.X).toBeCloseTo(T.Press.Splat.PlusSize * 0.6 * coins.AbsoluteSize.X, 0.6)
			t.expect(w.Ink:Inspect().Drops).toBe(6 + 5)
			w.Ink:Press(w.P.GemsPlus)
			t.expect(images(holders(w.P.GemsPlus.Parent)[1])[1].ImageColor3).toEqual(C.Blue)
			local buy = w.P.FeaturedBuy
			buy:SetAttribute("InkColor", C.Green)
			w.Ink:Press(buy)
			w.Ink:Press(buy, C.Red)
			local colours = {}
			for _, holder in holders(buy.Parent) do
				table.insert(colours, images(holder)[1].ImageColor3)
			end
			t.expect(colours).toEqual({ C.Green, C.Red })
			w.Gui:Destroy()
		end)

		t.it("ClickSplatSide = \"Centre\" (a gui attribute) bursts from the middle", function()
			local w = world()
			w.Gui:SetAttribute("ClickSplatSide", "Centre")
			t.expect(w.Ink:Inspect().Side).toBe("Centre")
			local buy = w.P.FeaturedBuy
			w.Ink:Press(buy)
			local holder = holders(buy.Parent)[1]
			t.expect((centreOf(holder) - centreOf(buy)).Magnitude).toBeLessThan(0.6)
			t.expect(holder.AbsoluteSize.X).toBeCloseTo(T.Press.Splat.Size / 1.15 * 0.6 * buy.AbsoluteSize.X, 0.6)
			w.Gui:Destroy()
		end)

		t.it("InkTimeScale (a gui attribute) sets the ink's own speed and leaves the shared kit alone", function()
			local w = world({ Attributes = { InkTimeScale = 2 } })
			t.expect(w.Ink:Inspect().TimeScale).toBe(2)
			local buy = w.P.FeaturedBuy
			w.Ink:Press(buy)
			w.Ink:Step(0.08 * 2)
			t.expect(images(holders(buy.Parent)[1])[1].Size.X.Scale).toBeCloseTo(1, 1e-3)
			w.Ink:Step(0.4 * 2 - 0.16 + 0.01)
			t.expect(#holders(buy.Parent)).toBe(0)
			t.expect(InkSplat.TimeScale).toBe(4)
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk droplet budget", function()
		t.it("throws round(n x 0.8) at the 0.6 knob, then the tier: High all, Medium 60 %, Low none (I5: 8 + 3 / 5 + 2 / 0)", function()
			local w = world()
			local buy = w.P.FeaturedBuy
			w.Ink:Grant(buy)
			t.expect(w.Ink:Inspect().Drops).toBe(8 + 3)
			w.Ink:Clear()
			w.Tier[1] = "Medium"
			w.Ink:Grant(buy)
			t.expect(w.Ink:Inspect().Drops).toBe(5 + 2)
			t.expect(w.Ink:Inspect().Tier).toBe("Medium")
			w.Ink:Clear()
			w.Tier[1] = "Low"
			w.Ink:Grant(buy)
			t.expect(w.Ink:Inspect().Drops).toBe(0)
			t.expect(w.Ink:Inspect().Splats).toBe(2) -- the burst and the dot still land
			w.Gui:Destroy()
		end)

		t.it("keeps at most 60 droplets live on High, 36 on Medium, and 24 splat pictures (the oldest goes first)", function()
			local w = world()
			local buy = w.P.FeaturedBuy
			for _ = 1, 30 do
				w.Ink:Press(buy)
			end
			t.expect(w.Ink:Inspect().Drops).toBe(60)
			t.expect(w.Ink:Inspect().Splats).toBe(24)
			t.expect(w.Ink:Inspect().Holders).toBe(24)
			t.expect(#holders(buy.Parent)).toBe(24)
			w.Ink:Clear()
			w.Tier[1] = "Medium"
			for _ = 1, 30 do
				w.Ink:Press(buy)
			end
			t.expect(w.Ink:Inspect().Drops).toBe(36)
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk Stamp / Dry (I14, D27)", function()
		t.it("a click stamps the price's own Splat: shown at once, x1.6 -> x0.96 at 0.32 s -> rest at 0.72 s on its authored turn", function()
			local w = world()
			local buy, splat = w.P.FeaturedBuy, w.P.FeaturedSplat
			local authored, size = splat.Rotation, splat.Size
			w.Ink:Stamp(buy)
			t.expect(splat.ImageTransparency).toBe(0)
			t.expect(splat.Visible).toBe(true)
			local scale = splat:FindFirstChild(ShopInk.ScaleName) :: UIScale
			t.expect(scale).never.toBeNil()
			t.expect(scale.Archivable).toBe(false)
			t.expect(scale.Scale).toBeCloseTo(P.Stamp.From, 1e-6)
			t.expect(math.abs(splat.Rotation - authored)).toBeCloseTo(P.Stamp.Turn, 1e-3)
			t.expect(w.Ink:Inspect().Drops).toBe(2) -- round(3 x 0.8)
			t.expect(w.Ink._drops[1].Frame.BackgroundColor3).toEqual(splat.ImageColor3) -- its own yellow
			t.expect(w.Ink:Inspect().Stamps.Featured).toBe("Landing")
			t.expect(count(w.Gui, "InkSplat")).toBe(0) -- no second picture: the Splat lands itself
			w.Ink:Step(InkSplat.scaled(P.Stamp.Hit))
			t.expect(scale.Scale).toBeCloseTo(P.Stamp.Peak, 1e-4)
			w.Ink:Step(InkSplat.landEnd(P.Stamp) - InkSplat.scaled(P.Stamp.Hit) + 0.01)
			t.expect(splat:FindFirstChild(ShopInk.ScaleName)).toBeNil()
			t.expect(splat.Rotation).toBe(authored)
			t.expect(splat.Size).toEqual(size)
			t.expect(splat.ImageTransparency).toBe(0) -- it stays while the price is selected
			t.expect(w.Ink:Inspect().Stamps.Featured).toBe("Shown")
			w.Ink:Step(10)
			t.expect(w.Ink:IsBusy()).toBe(false) -- a shown splat at rest needs no stepping
			t.expect(splat.ImageTransparency).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("Dry: x0.85 while it fades, 0.20 s Quad In, then hidden on its authored turn and size; OWNED passes 0.30 s", function()
			local w = world()
			local buy, splat = w.P.FeaturedBuy, w.P.FeaturedSplat
			local authored, size = splat.Rotation, splat.Size
			t.expect(T.Select.Dry.Time).toBe(0.20)
			w.Ink:Stamp(buy)
			w.Ink:Step(1)
			w.Ink:Dry(buy)
			t.expect(w.Ink:Inspect().Stamps.Featured).toBe("Drying")
			w.Ink:Step(0.1)
			local scale = splat:FindFirstChild(ShopInk.ScaleName) :: UIScale
			t.expect(scale.Scale).toBeCloseTo(1 - 0.15 * 0.25, 1e-4) -- Quad In at half time = 0.25
			t.expect(splat.ImageTransparency).toBeCloseTo(0.25, 1e-4)
			w.Ink:Step(0.11)
			t.expect(splat.ImageTransparency).toBe(1)
			t.expect(splat:FindFirstChild(ShopInk.ScaleName)).toBeNil()
			t.expect(splat.Rotation).toBe(authored)
			t.expect(splat.Size).toEqual(size)
			t.expect(w.Ink:Inspect().Stamps.Featured).toBeNil()
			w.Ink:Stamp(buy)
			w.Ink:Step(1)
			w.Ink:Dry(buy, T.Buy.OwnedDry.Time)
			w.Ink:Step(0.29)
			t.expect(splat.ImageTransparency < 1).toBe(true)
			w.Ink:Step(0.02)
			t.expect(splat.ImageTransparency).toBe(1)
			w.Gui:Destroy()
		end)

		t.it("a Splat that wears its own UIScale is scaled through its Size, then put back exactly", function()
			local w = world()
			local splat = w.P.FeaturedSplat
			local own = pose(splat)
			local size = splat.Size
			w.Ink:Stamp(w.P.FeaturedBuy)
			t.expect(splat:FindFirstChild(ShopInk.ScaleName)).toBeNil() -- never a second UIScale
			t.expect(splat.Size.X.Offset).toBeCloseTo(size.X.Offset * P.Stamp.From, 1) -- offsets are whole px
			w.Ink:Step(1)
			t.expect(splat.Size).toEqual(size)
			t.expect(own.Scale).toBe(1)
			w.Gui:Destroy()
		end)

		t.it("Dry on a price that isn't stamped does nothing; a click mid-dry stamps it again", function()
			local w = world()
			local buy, splat = w.P.DealBuy[1], w.P.DealSplat[1]
			w.Ink:Dry(buy)
			t.expect(#stampedKeys(w.Ink)).toBe(0)
			t.expect(w.Ink:IsBusy()).toBe(false)
			w.Ink:Stamp(buy)
			w.Ink:Step(1)
			w.Ink:Dry(buy)
			w.Ink:Step(0.1)
			w.Ink:Stamp(buy)
			t.expect(w.Ink:Inspect().Stamps.Deal1).toBe("Landing")
			t.expect(splat.ImageTransparency).toBe(0)
			w.Ink:Step(1)
			t.expect(splat.ImageTransparency).toBe(0)
			t.expect(w.Ink:Inspect().Stamps.Deal1).toBe("Shown")
			t.expect(splat.Rotation).toBeCloseTo(-33.6, 1e-4)
			w.Gui:Destroy()
		end)

		t.it("SelectSplat = false or CornerSplats = false: no stamp (the price stays flat)", function()
			local w = world()
			w.Gui:SetAttribute("SelectSplat", false)
			w.Ink:Stamp(w.P.FeaturedBuy)
			t.expect(w.P.FeaturedSplat.ImageTransparency).toBe(1)
			w.Gui:SetAttribute("SelectSplat", nil)
			w.Gui:SetAttribute("CornerSplats", false)
			w.Ink:Stamp(w.P.FeaturedBuy)
			t.expect(w.P.FeaturedSplat.ImageTransparency).toBe(1)
			t.expect(w.Ink:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk Open (I1, corner splats, I12)", function()
		t.it("fits two splats to the Featured art (1.07 w x 1.06 h) behind it: dark at +0.02 s, green 0.05 kit s later at x0.97", function()
			local w = world()
			local art = w.P.FeaturedArt
			w.Ink:Open()
			local list = holders(w.P.Featured)
			t.expect(#list).toBe(1)
			local holder = list[1]
			t.expect(holder.ZIndex).toBe(art.ZIndex - 1)
			t.expect(holder.AbsoluteSize.X).toBeCloseTo(T.Open.InkPanel.FitW * art.AbsoluteSize.X, 0.6)
			t.expect(holder.AbsoluteSize.Y).toBeCloseTo(T.Open.InkPanel.FitH * art.AbsoluteSize.Y, 0.6)
			t.expect((centreOf(holder) - centreOf(art)).Magnitude).toBeLessThan(0.6)
			local pictures = images(holder)
			t.expect(#pictures).toBe(2)
			local dark, green = pictures[1], pictures[2]
			t.expect(dark.ImageColor3).toEqual(C.Dark)
			t.expect(green.ImageColor3).toEqual(C.Green)
			t.expect(w.Ink:Inspect().Drops).toBe(0) -- the flash throws none
			w.Ink:Step(0.015)
			t.expect(dark.ImageTransparency).toBe(1)
			w.Ink:Step(0.1)
			t.expect(dark.ImageTransparency < 1).toBe(true)
			t.expect(green.ImageTransparency).toBe(1)
			local greenStart = T.Open.InkPanel.Delay + InkSplat.scaled(T.Open.InkPanel.Gap)
			w.Ink:Step(greenStart + InkSplat.landEnd(P.Panel) + 0.01 - 0.115)
			t.expect(green.Size.X.Scale).toBeCloseTo(0.97, 1e-4)
			t.expect(dark.Size.X.Scale).toBeCloseTo(1, 1e-4)
			for _ = 1, 4 do -- fitted: turned 0° or 180° only, never turning while it lands
				t.expect(dark.Rotation % 180).toBe(0)
				t.expect(green.Rotation % 180).toBe(0)
				w.Ink:Step(0.3)
			end
			w.Ink:Step(10)
			t.expect(#holders(w.P.Featured)).toBe(0)
			t.expect(w.Ink:IsBusy()).toBe(false)
			w.Gui:Destroy()
		end)

		t.it("shows or hides the corner splats (CornerSplats), clears the last visit and puts every price's Splat at rest", function()
			local w = world()
			w.Ink:Stamp(w.P.FeaturedBuy)
			for _, splat in w.P.AllSplats do
				splat.ImageTransparency = 0 -- as a screen fade might write a stamped one back
			end
			w.Ink:Open()
			t.expect(#stampedKeys(w.Ink)).toBe(0)
			t.expect(w.P.FeaturedSplat:FindFirstChild(ShopInk.ScaleName)).toBeNil()
			for _, splat in w.P.AllSplats do
				t.expect(splat.ImageTransparency).toBe(1)
			end
			w.Gui:SetAttribute("CornerSplats", false)
			w.Ink:Open()
			for _, corner in w.P.Corners do
				t.expect(corner.Visible).toBe(false)
			end
			w.Gui:SetAttribute("CornerSplats", true)
			w.Ink:Open()
			for _, corner in w.P.Corners do
				t.expect(corner.Visible).toBe(true)
			end
			w.Gui:Destroy()
		end)

		t.it("RestSelected stamps every price at its card's +0.16 s (deals 0.12 + 0.035 i, packs 0.24 + 0.035 i), the Featured at +0.36 s", function()
			local w = world({ Attributes = { RestSelected = true } })
			w.Ink:Open()
			t.expect(w.Ink:Inspect().Timers).toBe(7)
			w.Ink:Step(0.275)
			t.expect(#stampedKeys(w.Ink)).toBe(0)
			w.Ink:Step(0.01) -- 0.285
			t.expect(stampedKeys(w.Ink)).toEqual({ "Deal1" })
			w.Ink:Step(0.07) -- 0.355
			t.expect(stampedKeys(w.Ink)).toEqual({ "Deal1", "Deal2", "Deal3" })
			w.Ink:Step(0.01) -- 0.365
			t.expect(stampedKeys(w.Ink)).toEqual({ "Deal1", "Deal2", "Deal3", "Featured" })
			w.Ink:Step(0.11) -- 0.475
			t.expect(stampedKeys(w.Ink)).toEqual({ "Deal1", "Deal2", "Deal3", "Featured", "Pack1", "Pack2", "Pack3" })
			t.expect(w.Ink:Inspect().Timers).toBe(0)
			-- one long step still starts each one on time
			local coarse = world({ Attributes = { RestSelected = true } })
			coarse.Ink:Open()
			coarse.Ink:Step(0.5) -- every timer is due, every landing still under way
			t.expect(#stampedKeys(coarse.Ink)).toBe(7)
			t.expect(coarse.Ink._stamps[coarse.P.DealSplat[1]].LandAt).toBeCloseTo(0.12 + 0.16, 1e-6)
			t.expect(coarse.Ink._stamps[coarse.P.PackSplat[3]].LandAt).toBeCloseTo(0.24 + 0.07 + 0.16, 1e-6)
			t.expect(coarse.Ink._stamps[coarse.P.FeaturedSplat].LandAt).toBeCloseTo(0.36, 1e-6)
			coarse.Gui:Destroy()
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk Grant (I5), Dot (I8), Sticker (I9)", function()
		t.it("Grant: a x1.8 burst (1.15 x 1.8 x its height) and a green Dot (1.4 x its height) at its left end", function()
			local w = world()
			local buy = w.P.DealBuy[2]
			local h = buy.AbsoluteSize.Y
			w.Ink:Grant(buy)
			local list = holders(buy.Parent)
			t.expect(#list).toBe(2)
			local burst, dot = list[1], list[2]
			t.expect(burst.AbsoluteSize.X).toBeCloseTo(1.15 * T.Buy.Grant.Size * h, 0.6)
			t.expect(dot.AbsoluteSize.X).toBeCloseTo(T.Buy.Grant.DotSize * h, 0.6)
			t.expect(images(burst)[1].ImageColor3).toEqual(C.InkYellow)
			t.expect(images(dot)[1].ImageColor3).toEqual(C.Green)
			local anchor = buy.AbsolutePosition.X + 0.12 * h
			t.expect(centreOf(burst).X).toBeCloseTo(anchor, 0.6)
			t.expect(centreOf(dot).X).toBeCloseTo(anchor, 0.6)
			w.Ink:Step(0)
			t.expect(images(dot)[1].Size.X.Scale).toBeCloseTo(P.Dot.From, 1e-6) -- a Dot lands from nothing
			w.Gui:Destroy()
		end)

		t.it("Dot: a x0.9 plop under a deal's name (x 0.6 of its longer side), green, 2 of 3 drops, gone after hold + fade", function()
			local w = world()
			local name = w.P.DealName[1]
			w.Ink:Dot(name)
			local list = holders(name.Parent)
			t.expect(#list).toBe(1)
			t.expect(list[1].ZIndex).toBe(name.ZIndex - 1)
			t.expect(list[1].AbsoluteSize.X).toBeCloseTo(0.9 * 0.6 * name.AbsoluteSize.X, 0.6)
			t.expect(images(list[1])[1].ImageColor3).toEqual(C.Green)
			t.expect(w.Ink:Inspect().Drops).toBe(2)
			w.Ink:Step(InkSplat.landEnd(P.Dot) + InkSplat.scaled(0.15 + 0.3) + 0.01)
			t.expect(#holders(name.Parent)).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("Sticker: a pink Stamp behind the -30 % sticker (1.2 x 0.6 of its longer side), 4 of 5 drops 0.16 s later", function()
			local w = world()
			local discount = w.P.Discount
			w.Ink:Sticker(discount)
			local list = holders(discount.Parent)
			t.expect(#list).toBe(1)
			t.expect(list[1].ZIndex).toBe(discount.ZIndex - 1)
			t.expect(list[1].AbsoluteSize.X).toBeCloseTo(1.2 * 0.6 * discount.AbsoluteSize.X, 0.6)
			local image = images(list[1])[1]
			t.expect(image.ImageColor3).toEqual(C.InkPink)
			t.expect(w.Ink:Inspect().Drops).toBe(4)
			t.expect(w.Ink._drops[1].Start).toBeCloseTo(InkSplat.scaled(0.04), 1e-6)
			w.Ink:Step(0)
			t.expect(image.Size.X.Scale).toBeCloseTo(P.Stamp.From, 1e-6)
			w.Ink:Step(InkSplat.landEnd(P.Stamp) + InkSplat.scaled(0.15 + 0.30) + 0.01)
			t.expect(#holders(discount.Parent)).toBe(0)
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk Point (I10)", function()
		t.it("the header's own green splat lands at its left end (1.43 h, -9°), 5 of 6 drops, stays 2.2 s, dries 0.30 s, then goes", function()
			local w = world()
			local head = w.P.PacksHeader
			local shape = head:FindFirstChild("Shape") :: GuiObject
			w.Ink:Point(head)
			local splat = head:FindFirstChild(ShopInk.PointName) :: ImageLabel
			t.expect(splat).never.toBeNil()
			t.expect(splat.Archivable).toBe(false)
			t.expect(splat.ZIndex).toBe(shape.ZIndex - 1)
			t.expect(splat.ImageColor3).toEqual(C.Green)
			t.expect(splat.Image).toBe(CORNER_ART) -- the corner splats' art
			t.expect(splat.ImageTransparency).toBe(0)
			local h = head.AbsoluteSize.Y
			t.expect(splat.Size.Y.Scale).toBeCloseTo(1.43, 1e-4)
			local centre = centreOf(splat)
			t.expect(centre.X).toBeCloseTo(head.AbsolutePosition.X + 0.075 * h + 4 * w.Pixel, 0.6)
			t.expect(centre.Y).toBeCloseTo(head.AbsolutePosition.Y + h / 2, 0.6)
			t.expect(w.Ink:Inspect().Drops).toBe(5)
			t.expect(w.Ink:Inspect().Points).toBe(1)
			local rest = InkSplat.landEnd(P.Stamp) + 0.01
			w.Ink:Step(rest)
			t.expect(splat.Rotation).toBeCloseTo(-9, 1e-4)
			t.expect(splat:FindFirstChild(ShopInk.ScaleName)).toBeNil()
			w.Ink:Step(T.Point.Hold - rest - 0.01) -- 2.19 s
			t.expect(splat.ImageTransparency).toBe(0)
			w.Ink:Step(0.16) -- 2.35 s: drying
			t.expect(splat.ImageTransparency > 0 and splat.ImageTransparency < 1).toBe(true)
			w.Ink:Step(0.16) -- 2.51 s: gone
			t.expect(head:FindFirstChild(ShopInk.PointName)).toBeNil()
			t.expect(w.Ink:Inspect().Points).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("a second Point while one holds lands it again and holds it 2.2 s from then", function()
			local w = world()
			local head = w.P.PacksHeader
			w.Ink:Point(head)
			w.Ink:Step(2.0)
			w.Ink:Point(head)
			t.expect(#named(head, ShopInk.PointName)).toBe(1)
			w.Ink:Step(2.15) -- 4.15 s (< 2.0 + 2.2)
			t.expect((head:FindFirstChild(ShopInk.PointName) :: ImageLabel).ImageTransparency).toBe(0)
			w.Ink:Step(0.4) -- 4.55 s (> 4.2 + 0.30)
			t.expect(head:FindFirstChild(ShopInk.PointName)).toBeNil()
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk Gems (E6 + I6)", function()
		t.it("5 gems fly from 35 % down the item to the gem icon, 0.04 s apart, 0.52 s, x1.35 mid-flight; onEach in order; I6", function()
			local w = world()
			local item, icon = w.P.PackItem[1], w.P.GemsIcon
			local landed: { { number } } = {}
			w.Ink:Gems(item, icon, T.Buy.Gems.Count, function(i: number, n: number)
				table.insert(landed, { i, n, w.Ink:Inspect().Clock })
			end)
			t.expect(w.Ink:Inspect().Gems).toBe(5)
			local gems = named(w.Fly, ShopInk.GemName)
			t.expect(#gems).toBe(5)
			for _, gem in gems do
				t.expect(gem.Archivable).toBe(false)
				t.expect(gem.Visible).toBe(false)
			end
			w.Ink:Step(0.001)
			local first = w.Ink._gems[1].Image :: GuiObject
			local start = Vector2.new(centreOf(item).X, item.AbsolutePosition.Y + 0.35 * item.AbsoluteSize.Y)
			t.expect((centreOf(first) - start).Magnitude).toBeLessThan(1)
			t.expect(first.Visible).toBe(true)
			t.expect((w.Ink._gems[2].Image :: GuiObject).Visible).toBe(false) -- 0.04 s later
			w.Ink:Step(T.Buy.Gems.Time / 2 - 0.001) -- the first is half way: x1.35, well above the straight line
			t.expect(first.AbsoluteSize.Y).toBeCloseTo(T.Buy.Gems.Size * w.Pixel * T.Buy.Gems.Peak, 0.6)
			t.expect(centreOf(first).Y < (start.Y + centreOf(icon).Y) / 2 - 20).toBe(true)
			for _ = 1, 50 do
				w.Ink:Step(0.01)
			end
			t.expect(#landed).toBe(5)
			for i, entry in landed do
				t.expect(entry[1]).toBe(i)
				t.expect(entry[2]).toBe(5)
				local due = T.Buy.Gems.Time + T.Buy.Gems.Stagger * (i - 1)
				t.expect(entry[3] >= due - 1e-6 and entry[3] < due + 0.0101).toBe(true)
			end
			local dots = holders(icon.Parent)
			t.expect(#dots).toBe(1) -- I6, behind the icon
			t.expect(dots[1].ZIndex).toBe(icon.ZIndex - 1)
			t.expect(images(dots[1])[1].ImageColor3).toEqual(C.Blue)
			t.expect(w.Ink:Inspect().Gems).toBe(0)
			t.expect(w.Ink:Inspect().GemPool).toBe(5)
			for _, gem in named(w.Fly, ShopInk.GemName) do
				t.expect(gem.Visible).toBe(false)
			end
			w.Gui:Destroy()
		end)

		t.it("still runs onEach on time with nothing to fly to, and flies with InkFx off (no I6 dot without ink)", function()
			local w = world({ Attributes = { InkFx = false } })
			local calls = 0
			w.Ink:Gems(w.P.PackItem[2], w.P.GemsIcon, 5, function()
				calls += 1
			end)
			t.expect(#named(w.Fly, ShopInk.GemName)).toBe(5) -- E6 isn't ink: the gems still fly
			w.Ink:Step(0.52 + 0.16 + 0.01)
			t.expect(calls).toBe(5)
			t.expect(#holders(w.P.GemsIcon.Parent)).toBe(0)
			w.Gui:SetAttribute("InkFx", nil)
			local quiet = 0
			w.Ink:Gems(w.P.PackItem[2], w.P.Hidden, 3, function()
				quiet += 1
			end)
			t.expect(w.Ink:Inspect().GemPool).toBe(5) -- nothing drawn: no gem taken
			w.Ink:Step(0.519)
			t.expect(quiet).toBe(0)
			w.Ink:Step(0.082)
			t.expect(quiet).toBe(3)
			w.Gui:Destroy()
		end)

		t.it("without Templates.Gem the counter's own icon is the gem picture", function()
			local w = world({ NoGem = true })
			w.Ink:Gems(w.P.PackItem[1], w.P.GemsIcon, 2, nil)
			local gems = named(w.Fly, ShopInk.GemName)
			t.expect(#gems).toBe(2)
			t.expect(gems[1].Image).toBe(w.P.GemsIcon.Image)
			w.Gui:Destroy()
		end)

		t.it("Close mid-flight runs the remaining onEach at once, so the counter gets every gem", function()
			local w = world()
			local calls = {}
			w.Ink:Gems(w.P.PackItem[1], w.P.GemsIcon, 5, function(i: number)
				table.insert(calls, i)
			end)
			w.Ink:Step(0.55)
			t.expect(calls).toEqual({ 1 })
			w.Ink:Close()
			t.expect(calls).toEqual({ 1, 2, 3, 4, 5 })
			t.expect(w.Ink:Inspect().Gems).toBe(0)
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk Deny (E5)", function()
		t.it("flicks 2 of 3 grey droplets from the left end and leaves the button where it is (the screen shakes it)", function()
			local w = world()
			local buy = w.P.DealBuy[3]
			local at = buy.Position
			local h = buy.AbsoluteSize.Y
			w.Ink:Deny(buy)
			t.expect(w.Ink:Inspect().Drops).toBe(2)
			t.expect(w.Ink:Inspect().Splats).toBe(0)
			t.expect(w.Ink._drops[1].Frame.BackgroundColor3).toEqual(C.Grey)
			local from = w.Ink._drops[1].Centre + w.Fly.AbsolutePosition
			t.expect(from.X).toBeCloseTo(buy.AbsolutePosition.X + 0.12 * h, 0.6)
			for _ = 1, 10 do
				w.Ink:Step(0.03)
				t.expect(buy.Position).toEqual(at)
			end
			t.expect(w.Ink:Inspect().Shakes).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("Deny(button, true) also shakes it: +-7 px of the board, 3 swings in 0.25 s, then exactly back", function()
			local w = world()
			local buy = w.P.DealBuy[3]
			local at = buy.Position
			local x0 = buy.AbsolutePosition.X
			w.Ink:Deny(buy, true)
			t.expect(w.Ink:Inspect().Shakes).toBe(1)
			local most, flips, last = 0, 0, 0
			for _ = 1, 25 do
				w.Ink:Step(0.01)
				local dx = buy.AbsolutePosition.X - x0
				most = math.max(most, math.abs(dx))
				if dx * last < 0 then
					flips += 1
				end
				if math.abs(dx) > 0.05 then
					last = dx
				end
			end
			local amplitude = T.Soon.Amplitude * w.Pixel
			t.expect(most).toBeLessThanOrEqual(amplitude + 0.01)
			t.expect(most).toBeGreaterThan(0.6 * amplitude)
			t.expect(flips).toBeGreaterThanOrEqual(4) -- + - + - + -
			w.Ink:Step(0.01)
			t.expect(buy.Position).toEqual(at)
			t.expect(w.Ink:Inspect().Shakes).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("a layout that moves the button mid-shake: it shakes round the new spot and ends there", function()
			local w = world()
			local buy = w.P.DealBuy[1]
			w.Ink:Deny(buy, true)
			w.Ink:Step(0.05)
			local moved = UDim2.fromOffset(40, 100)
			buy.Position = moved
			w.Ink:Step(0.05)
			t.expect(buy.Position ~= moved).toBe(true)
			t.expect(buy.Position.X.Offset).toBe(moved.X.Offset)
			t.expect(buy.Position.Y).toEqual(moved.Y)
			w.Ink:Step(0.2)
			t.expect(buy.Position).toEqual(moved)
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk with InkFx off", function()
		t.it("no splats, bursts or droplets; the clicked price's Splat shows still and dries; Point shows still; corners follow CornerSplats", function()
			local w = world({ Attributes = { InkFx = false } })
			t.expect(w.Ink:Inspect().InkFx).toBe(false)
			w.Ink:Open()
			w.Ink:Press(w.P.FeaturedBuy)
			w.Ink:Grant(w.P.FeaturedBuy)
			w.Ink:Dot(w.P.DealName[1])
			w.Ink:Sticker(w.P.Discount)
			w.Ink:Deny(w.P.DealBuy[1])
			t.expect(w.Ink:Inspect().Splats).toBe(0)
			t.expect(w.Ink:Inspect().Drops).toBe(0)
			t.expect(count(w.Gui, "InkSplat")).toBe(0)
			for _, corner in w.P.Corners do
				t.expect(corner.Visible).toBe(true)
			end
			local splat = w.P.FeaturedSplat
			w.Ink:Stamp(w.P.FeaturedBuy)
			t.expect(splat.ImageTransparency).toBe(0)
			t.expect(splat:FindFirstChild(ShopInk.ScaleName)).toBeNil() -- no landing
			t.expect(w.Ink:Inspect().Drops).toBe(0)
			w.Ink:Dry(w.P.FeaturedBuy)
			w.Ink:Step(0.21)
			t.expect(splat.ImageTransparency).toBe(1)
			w.Ink:Point(w.P.PacksHeader)
			local point = w.P.PacksHeader:FindFirstChild(ShopInk.PointName) :: ImageLabel
			t.expect(point.ImageTransparency).toBe(0)
			t.expect(point:FindFirstChild(ShopInk.ScaleName)).toBeNil()
			t.expect(w.Ink:Inspect().Drops).toBe(0)
			w.Ink:Step(2.6)
			t.expect(w.P.PacksHeader:FindFirstChild(ShopInk.PointName)).toBeNil()
			local buy = w.P.DealBuy[2]
			local at = buy.Position
			w.Ink:Deny(buy, true) -- the shake isn't ink
			w.Ink:Step(0.05)
			t.expect(buy.Position ~= at).toBe(true)
			w.Ink:Step(0.3)
			t.expect(buy.Position).toEqual(at)
			t.expect(w.Ink:Inspect().Drops).toBe(0)
			w.Gui:Destroy()
		end)
	end)

	t.describe("ShopInk Close (I11), Clear and Destroy", function()
		t.it("Close dries everything within M9's 0.40 s; the Step at its end clears the rest and the pools: nothing left behind", function()
			local w = world()
			local positions = {}
			for _, buy in w.P.AllBuys do
				positions[buy] = buy.Position
			end
			local turns = {}
			for _, splat in w.P.AllSplats do
				turns[splat] = splat.Rotation
			end
			w.Ink:Open()
			w.Ink:Press(w.P.FeaturedBuy)
			w.Ink:Stamp(w.P.FeaturedBuy)
			w.Ink:Grant(w.P.DealBuy[1])
			w.Ink:Stamp(w.P.PackBuy[2])
			w.Ink:Sticker(w.P.Discount)
			w.Ink:Dot(w.P.DealName[2])
			w.Ink:Point(w.P.PacksHeader)
			w.Ink:Deny(w.P.DealBuy[3], true)
			w.Ink:Press(w.P.BackBtn)
			local calls = 0
			w.Ink:Gems(w.P.PackItem[3], w.P.GemsIcon, 5, function()
				calls += 1
			end)
			w.Ink:Step(0.3)
			t.expect(w.Ink:Inspect().Splats > 0).toBe(true)
			t.expect(T.Close.Total).toBe(0.40)
			w.Ink:Close()
			t.expect(calls).toBe(5)
			t.expect(w.Ink:Inspect().Closing).toBe(true)
			t.expect(w.Ink:Inspect().Shakes).toBe(0)
			for buy, at in positions do
				t.expect(buy.Position).toEqual(at)
			end
			w.Ink:Step(0.2)
			t.expect(w.Ink:IsBusy()).toBe(true) -- still drying
			t.expect(w.Ink:Step(0.21)).toBe(false)
			t.expect(w.Ink:IsBusy()).toBe(false)
			for _, name in { "InkSplat", "Droplet", ShopInk.GemName, ShopInk.PointName, ShopInk.ScaleName } do
				t.expect(count(w.Gui, name)).toBe(0)
			end
			for _, splat in w.P.AllSplats do
				t.expect(splat.ImageTransparency).toBe(1)
				t.expect(splat.Rotation).toBe(turns[splat])
			end
			t.expect(#w.Fly:GetChildren()).toBe(0)
			w.Gui:Destroy()
		end)

		t.it("Clear removes everything at once and keeps the pools; Destroy drops them; a destroyed ink does nothing", function()
			local w = world()
			w.Ink:Open()
			w.Ink:Press(w.P.FeaturedBuy)
			w.Ink:Stamp(w.P.FeaturedBuy)
			w.Ink:Point(w.P.PacksHeader)
			w.Ink:Gems(w.P.PackItem[1], w.P.GemsIcon, 5, nil)
			w.Ink:Step(0.1)
			w.Ink:Clear()
			t.expect(w.Ink:IsBusy()).toBe(false)
			t.expect(count(w.Gui, "InkSplat")).toBe(0)
			t.expect(count(w.Gui, ShopInk.PointName)).toBe(0)
			t.expect(w.P.FeaturedSplat.ImageTransparency).toBe(1)
			t.expect(w.P.FeaturedSplat:FindFirstChild(ShopInk.ScaleName)).toBeNil()
			t.expect(#w.Fly:GetChildren() > 0).toBe(true) -- pooled droplets and gems
			for _, child in w.Fly:GetChildren() do
				t.expect((child :: GuiObject).Visible).toBe(false)
			end
			w.Ink:Destroy()
			t.expect(#w.Fly:GetChildren()).toBe(0)
			w.Ink:Press(w.P.FeaturedBuy)
			w.Ink:Stamp(w.P.FeaturedBuy)
			w.Ink:Open()
			w.Ink:Close()
			t.expect(w.Ink:Step(1)).toBe(false)
			t.expect(count(w.Gui, "InkSplat")).toBe(0)
			t.expect(w.P.FeaturedSplat.ImageTransparency).toBe(1)
			w.Gui:Destroy()
		end)

		t.it("runs only from Step: no connections, threads, waits or tweens of its own", function()
			local source = (ShopFinal.ShopInk :: ModuleScript).Source
			for _, word in { ":Connect(", ":Once(", "task.spawn", "task.delay", "task.defer", "task.wait", "RunService", "TweenService:Create", "wait(" } do
				t.expect(string.find(source, word, 1, true)).toBeNil()
			end
		end)
	end)

	-- shop-screen's code-built §3 tree, or shop-import's template once it exists (cloned: a spec never touches it)
	local drafts = StarterGui:FindFirstChild("UI")
	drafts = if drafts ~= nil then drafts:FindFirstChild("Drafts") else nil
	local template = if drafts ~= nil then drafts:FindFirstChild("WeaponShopScreen_Final") else nil
	local standIn = ShopFinal:FindFirstChild("StandIn")
	local source = if template ~= nil then "the template" elseif standIn ~= nil then "shop-screen's StandIn" else nil
	local function onBoard(): ScreenGui
		if template ~= nil then
			return (template :: any):Clone()
		end
		local module = require(standIn :: any) :: any
		local made = if type(module.build) == "function" then module.build() else module.template()
		return if made:IsDescendantOf(game) then made:Clone() else made
	end
	local function check(t2: TestKit.Context)
		local gui = onBoard()
		local screen = gui:FindFirstChild("Screen") :: Frame
		t2.expect(screen).never.toBeNil()
		local board = screen:FindFirstChild("Board") :: Frame
		local ink = ShopInk.new(screen, ShopMotion, {
			Tier = function(): string
				return "High"
			end,
			Seed = 5,
		})
		ink:Open()
		local buys = {}
		for _, item in gui:GetDescendants() do
			if item.Name == "BuyBtn" and item:FindFirstChild("Splat") ~= nil then
				table.insert(buys, item)
			end
		end
		t2.expect(#buys).toBe(7)
		for _, buy in buys do
			ink:Press(buy)
			ink:Stamp(buy)
		end
		t2.expect(#stampedKeys(ink)).toBe(7)
		ink:Grant(buys[1])
		local packs = board:FindFirstChild("CurrencyPacks") :: any
		local deals = board:FindFirstChild("DailyDeals") :: any
		local featured = board:FindFirstChild("Featured") :: any
		local right = board:FindFirstChild("Right") :: any
		ink:Point(packs.Header)
		ink:Sticker(featured.Price.Discount)
		ink:Dot(deals.Card1:FindFirstChild("Name")) -- `.Name` would be the card's name string
		local calls = 0
		ink:Gems(packs.Card1.Face.Item, right.Gems.Icon, 5, function()
			calls += 1
		end)
		ink:Deny(deals.Card2.BuyBtn)
		ink:Press((board:FindFirstChild("Left") :: any).BackBtn)
		ink:Press(right.Gems.PlusBtn)
		t2.expect(ink:Inspect().Splats > 0).toBe(true)
		-- a few long steps: every step re-lays out the whole real tree, and the Studio is shared
		ink:Step(0.25)
		ink:Step(0.25)
		ink:Close()
		ink:Step(0.2)
		ink:Step(0.25)
		t2.expect(calls).toBe(5)
		t2.expect(ink:IsBusy()).toBe(false)
		for _, name in { "InkSplat", "Droplet", ShopInk.GemName, ShopInk.PointName, ShopInk.ScaleName } do
			t2.expect(count(gui, name)).toBe(0)
		end
		for _, buy in buys do
			t2.expect((buy:FindFirstChild("Splat") :: ImageLabel).ImageTransparency).toBe(1)
		end
		ink:Destroy()
		gui:Destroy()
	end
	t.describe("ShopInk on the shop's own tree", function()
		if source ~= nil then
			t.it("every call on " .. source .. " (cloned), then Close leaves nothing behind", function()
				check(t)
			end)
		else
			t.skip("every call on shop-screen's StandIn (not pushed yet)", function() end)
		end
	end)
end
