-- Edit-mode preview of Drafts.WeaponShopScreen_Page (shop2-import 2026-11-11): a non-Archivable copy in StarterGui
-- (DisplayOrder 1000) with every slot filled from Templates the way the binder will (Figma's sample data), so a
-- screen_capture shows the first screen; SCROLL = 1080 shows the second. Run with SCROLL set; delete with CLEAN = true.
local SCROLL, CLEAN = __SCROLL__, __CLEAN__
local SG = game:GetService("StarterGui")
local old = SG:FindFirstChild("ShopPagePreview")
if old then old:Destroy() end
if CLEAN then return "preview removed" end
local src = SG.UI.Drafts.WeaponShopScreen_Page
local gui = Instance.new("ScreenGui")
gui.Name = "ShopPagePreview"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 1000
for k, v in src:GetAttributes() do gui:SetAttribute(k, v) end
local screen = src.Screen:Clone()
screen.Parent = gui
local tpl = screen.Templates
local content = screen.Board.Page.Content
-- Figma's three skin pictures (the import's DailyDeals.Cards.CardN.Item: R17 / R28 / R33, w x h in card px)
local SKINS = {
	["DailyDeals.Cards.Card1.Item"] = { "rbxassetid://130873340213183", 238, 88.2 },
	["DailyDeals.Cards.Card2.Item"] = { "rbxassetid://132941475030954", 238, 143.4 },
	["DailyDeals.Cards.Card3.Item"] = { "rbxassetid://74660364714171", 167.1, 150 },
}
-- Figma's cards (11-11): section, slot, rarity, item, name, sub, price, gems?, tag, count
local CARDS = {
	{ "DailyDeals", 1, "Epic", "skin:DailyDeals.Cards.Card1.Item", "Golden Carp", "Ink Sniper skin", "R$ 349", false, "EPIC" },
	{ "DailyDeals", 2, "Rare", "skin:DailyDeals.Cards.Card2.Item", "Lotus", "Ink Shotgun skin", "R$ 279", false, nil },
	{ "DailyDeals", 3, "Uncommon", "skin:DailyDeals.Cards.Card3.Item", "Stencil", "Ink Pistol skin", "R$ 199", false, "NEW" },
	{ "CratesBoosts", 1, "Uncommon", "Items.NeonArcade", "Neon Arcade Crate", "Weapon Skin Crate", "300", true, nil },
	{ "CratesBoosts", 2, "Epic", "Items.CosmicVault", "Cosmic Vault Crate", "Weapon Skin Crate", "600", true, "POPULAR" },
	{ "CratesBoosts", 3, "Rare", "Items.QuestReroll", "Quest Reroll", "Swaps a weekly quest", "250", true, "BEST VALUE", "x5" },
	{ "GemPacks", 1, "Rare", "Piles.Gem1", "500 Gems", "Gem Pack", "R$ 99" }, { "GemPacks", 2, "Rare", "Piles.Gem2", "1,200 Gems", "+8% Bonus", "R$ 219" },
	{ "GemPacks", 3, "Rare", "Piles.Gem3", "3,000 Gems", "+24% Bonus", "R$ 479", false, "POPULAR" },
	{ "GemPacks", 4, "Rare", "Piles.Gem4", "6,500 Gems", "+43% Bonus", "R$ 899" },
	{ "GemPacks", 5, "Rare", "Piles.Gem5", "15,000 Gems", "+65% Bonus", "R$ 1,799", false, "BEST VALUE" },
	{ "CoinPacks", 1, "Legendary", "Piles.Coin1", "5,000 Coins", "Coin Pack", "R$ 99" }, { "CoinPacks", 2, "Legendary", "Piles.Coin2", "12,000 Coins", "+8% Bonus", "R$ 219" },
	{ "CoinPacks", 3, "Legendary", "Piles.Coin3", "30,000 Coins", "+24% Bonus", "R$ 479", false, "POPULAR" },
	{ "CoinPacks", 4, "Legendary", "Piles.Coin4", "65,000 Coins", "+43% Bonus", "R$ 899" },
	{ "CoinPacks", 5, "Legendary", "Piles.Coin5", "150,000 Coins", "+65% Bonus", "R$ 1,799", false, "BEST VALUE" },
}
local placed = 0
for _, c in CARDS do
	local slot = content[c[1]].Cards["Slot" .. c[2]]
	local wide = slot:GetAttribute("Wide") == true
	local card = (wide and tpl.CardWide or tpl.Card):Clone()
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(1, 1)
	local r = tpl.Rarities[c[3]]
	card.Plate.Image = (wide and r.PlateWide or r.Plate).Image
	card.Face.Art.Image = (wide and r.FaceWide or r.Face).Image
	local item = card.Face.Item
	local kind, path = string.match(c[4], "^(%w+):(.+)$")
	if kind == "skin" then
		local sk = SKINS[path]
		item.Image = sk[1]
		item.Size = UDim2.fromScale(sk[2] / 250.73, sk[3] / 336.88) -- the skin picture's own box, in the face's scale
	else
		local g, n = string.match(c[4], "^(%w+)%.(%w+)$")
		local pic = tpl[g][n]
		local cc, cs = pic:GetAttribute("CardCenter"), pic:GetAttribute("CardSize")
		local fw, fh = (wide and 544.73 or 250.73), 336.88
		item.Image = pic.Image
		item.Position = UDim2.fromScale(cc.X / fw, cc.Y / fh)
		item.Size = UDim2.fromScale(cs.X / fw, cs.Y / fh)
	end
	card:FindFirstChild("Name").Text = c[5]
	card.Sub.Text = c[6]
	local buy = card.BuyBtn
	buy.Label.Text = c[7]
	if c[8] then
		buy.GemIcon.Visible = true
		buy.Label.Position = buy.Label:GetAttribute("GemPosition")
		buy.Label.Size = buy.Label:GetAttribute("GemSize")
	end
	card.GiftBtn.Visible = not c[8]
	if c[9] then
		local look = tpl.Tags[c[9]]
		card.Tag.Size = UDim2.fromScale(card.Tag.Size.X.Scale * look.Size.X.Scale / tpl.Tags.EPIC.Size.X.Scale, card.Tag.Size.Y.Scale)
		card.Tag.Shape.Image = look.Shape.Image
		card.Tag.Label.Text = look.Label.Text
		card.Tag.Label.TextColor3 = look.Label.TextColor3
		card.Tag.Visible = true
	else
		card.Tag.Visible = false
	end
	if c[10] then
		card.CountSplat.Visible = true
		card.CountSplat.Label.Text = c[10]
		local p = card.Tag.Position
		card.Tag.Position = UDim2.new((card.Tag:GetAttribute("LeftWithCount") + card.Tag.Size.X.Scale * 258.4 / 2) / 258.4, 0, p.Y.Scale, p.Y.Offset)
	end
	card.Parent = slot
	placed += 1
end
screen.Board.Page.CanvasPosition = Vector2.new(0, 0)
gui.Parent = SG
task.wait()
local page = screen.Board.Page
page.CanvasPosition = Vector2.new(0, SCROLL * page.AbsoluteWindowSize.Y / 1080)
-- preload the pictures (ImageLabel instances, not id strings)
local list = {}
for _, d in gui:GetDescendants() do
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then table.insert(list, d) end
end
task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(list) end) end)
return string.format("preview: %d cards, %d pictures, window %s, canvas %s, scroll %s", placed, #list, tostring(page.AbsoluteWindowSize), tostring(page.AbsoluteCanvasSize), tostring(page.CanvasPosition))
