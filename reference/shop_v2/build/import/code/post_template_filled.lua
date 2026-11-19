-- post-build for StarterGui.UI.Drafts.WeaponShopScreen_Page (shop2-import 2026-11-11; CONTRACT reference/shop_v2/build/
-- CONTRACT.md section 3). Run once after the builder (which built everything in the 1920 x 2160 page space).
local PLACE = {["Piles.Gem1"]={125.4,131.15,134,134},["Piles.Gem2"]={125.45,133.9,219,183},["Piles.Gem3"]={122.7,135.5,233,182},["Piles.Gem4"]={125.5,136.4,251,181},["Piles.Gem5"]={180.15,166.05,336,226},["Piles.Coin1"]={125.4,131.15,134,134},["Piles.Coin2"]={125.45,133.9,219,183},["Piles.Coin3"]={122.7,135.5,233,182},["Piles.Coin4"]={125.5,136.4,251,181},["Piles.Coin5"]={180.15,166.05,336,226},["Items.NeonArcade"]={125.4,128,150,147},["Items.CosmicVault"]={125.1,127.9,150,147},["Items.QuestReroll"]={125.4,128,150,147}}
local gui = game.StarterGui.UI.Drafts.WeaponShopScreen_Page
local screen = gui.Screen
local board = screen.Board
local live = game.StarterGui.UI:FindFirstChild("WeaponShopScreen")
local notes = {}
-- ScreenGui: as the live UI.WeaponShopScreen; Version ShopPage; the design is the 1920 x 1080 window (page 2160)
if live then
	for _, prop in { "DisplayOrder", "IgnoreGuiInset", "ResetOnSpawn", "ZIndexBehavior", "ScreenInsets", "ClipToDeviceSafeArea", "SafeAreaCompatibility" } do
		local ok = pcall(function() gui[prop] = live[prop] end)
		if not ok then table.insert(notes, "skip " .. prop) end
	end
end
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui:SetAttribute("Version", "ShopPage")
gui:SetAttribute("Figma", "Splatoon UI › InkShot › FinalShop (1598:738)")
gui:SetAttribute("DesignWidth", 1920)
gui:SetAttribute("DesignHeight", 1080)
gui:SetAttribute("PageHeight", 2160)
gui:SetAttribute("Note", "Runtime template for the Shop page (CONTRACT reference/shop_v2/build/CONTRACT.md section 3), built by shop2-import 2026-11-11 from Figma FinalShop 1598:738 (1920 x 2160); raw import = Drafts.ShopScreen_PageImport; notes reference/shop_v2/build/import/README.md")
-- the Board is the 16:9 window
board:FindFirstChildOfClass("UIAspectRatioConstraint").AspectRatio = 1920 / 1080
board.ZIndex = 1
-- Page: the vertical ScrollingFrame; Content (the 1920 x 2160 canvas) goes inside it
local content = board.Content
local page = Instance.new("ScrollingFrame")
page.Name = "Page"
page.AnchorPoint = Vector2.new(0.5, 0.5)
page.Position = UDim2.fromScale(0.5, 0.5)
page.Size = UDim2.fromScale(1, 1)
page.BackgroundTransparency = 1
page.BorderSizePixel = 0
page.ScrollingDirection = Enum.ScrollingDirection.Y
page.ScrollBarThickness = 0
page.ClipsDescendants = true
page.CanvasSize = UDim2.fromScale(1, 2) -- relative to the Board (= the Page); ShopLayout re-sets it in Offset
page.CanvasPosition = Vector2.zero
page.ElasticBehavior = Enum.ElasticBehavior.Never
page.ZIndex = 1
page:SetAttribute("Note", "Vertical page (board modes); ShopLayout drives CanvasPosition (wheel 180 px a notch, bar drag, ScrollTo)")
page.Parent = board
content.Parent = page
content.Position = UDim2.fromScale(0.5, 0.5)
content.Size = UDim2.fromScale(1, 1)
content.ZIndex = 1
-- board-level parts were authored in the first screen's 1920 x 1080: Y scales x 2 (built in the 2160 space)
for _, name in { "Left", "Right", "ScrollBar", "FlyLayer", "Pop", "FocusRing" } do
	local g = board[name]
	local p, s = g.Position, g.Size
	g.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale * 2, p.Y.Offset)
	g.Size = UDim2.new(s.X.Scale, s.X.Offset, s.Y.Scale * 2, s.Y.Offset)
end
board.Left.ZIndex = 5
board.Right.ZIndex = 5
board.ScrollBar.ZIndex = 5
board.Pop.ZIndex = 80
board.FocusRing.ZIndex = 90
board.FlyLayer.ZIndex = 100
board.FlyLayer.ClipsDescendants = false
-- Background (fixed, fills the screen) and Templates live on Screen
local bg = board.Background
bg.Parent = screen
bg.Position = UDim2.fromScale(0.5, 0.5)
bg.Size = UDim2.fromScale(1, 1)
bg.ZIndex = 0
bg.Pattern.Position = UDim2.fromScale(0.5, 0.5)
bg.Pattern.Size = UDim2.fromScale(1, 1)
bg.Pattern.ScaleType = Enum.ScaleType.Crop
local tpl = board.Templates
tpl.Parent = screen
tpl.Position = UDim2.fromScale(0.5, 0.5)
tpl.Size = UDim2.fromScale(1, 1)
tpl.Visible = false
tpl.ZIndex = 0
local ar = Instance.new("UIAspectRatioConstraint")
ar.AspectRatio = 1920 / 1080
ar.AspectType = Enum.AspectType.FitWithinMaxSize
ar.DominantAxis = Enum.DominantAxis.Width
ar.Parent = tpl
-- Pop: shared Dim (transparent at rest; Figma 0.55), every state hidden (the binder shows one at a time)
local pop = board.Pop
pop.Visible = false
pop.Dim.BackgroundTransparency = 1
pop.Dim:SetAttribute("ShowTransparency", 0.55)
for _, n in { "GemConfirm", "GiftPicker", "Toast", "Bubble" } do
	pop[n].Visible = false
end
-- GiftPicker.Search.Box -> TextBox (placeholder "Search any username", text inset past the lens)
local search = pop.GiftPicker.Search
local old = search.Box
local box = Instance.new("TextBox")
box.Name = "Box"
for _, prop in { "AnchorPoint", "Position", "Size", "BackgroundColor3", "BackgroundTransparency", "BorderSizePixel", "ZIndex", "LayoutOrder" } do
	box[prop] = old[prop]
end
box.Text = ""
box.PlaceholderText = "Search any username"
box.PlaceholderColor3 = Color3.fromRGB(138, 138, 138)
box.TextColor3 = Color3.fromRGB(255, 255, 255)
box.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
box.TextScaled = true
box.TextXAlignment = Enum.TextXAlignment.Left
box.ClearTextOnFocus = false
for _, c in old:GetChildren() do c.Parent = box end
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(54 / 560, 0)
pad.PaddingRight = UDim.new(16 / 560, 0)
pad.PaddingTop = UDim.new(13.85 / 52, 0)
pad.PaddingBottom = UDim.new(13.85 / 52, 0)
pad.Parent = box
box.Parent = search
old:Destroy()
-- GiftPicker.List -> ScrollingFrame (rows from Templates.PlayerRow: 560 x 74, 12 apart in design px)
local oldList = pop.GiftPicker.List
local list = Instance.new("ScrollingFrame")
list.Name = "List"
for _, prop in { "AnchorPoint", "Position", "Size", "ZIndex", "LayoutOrder" } do
	list[prop] = oldList[prop]
end
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255)
list.ScrollBarImageTransparency = 0.45
list.CanvasSize = UDim2.new()
list:SetAttribute("RowHeight", 74)
list:SetAttribute("RowGap", 12)
list.Parent = pop.GiftPicker
oldList:Destroy()
local odds = pop.GemConfirm.Odds.List
odds:SetAttribute("RowHeight", 27)
odds:SetAttribute("RowPitch", 30)
-- the struck old price draws across from its left end (11-05 E4 rule): Strike anchored (0, 0.5)
local strike = content.Featured.Price.OldPrice.Strike
do
	local p, s = strike.Position, strike.Size
	strike.AnchorPoint = Vector2.new(0, 0.5)
	strike.Position = UDim2.new(p.X.Scale - s.X.Scale / 2, p.X.Offset - s.X.Offset / 2, p.Y.Scale, p.Y.Offset)
end
-- slots: the wide (Best Value) slot of each pack row
for _, sec in { "GemPacks", "CoinPacks" } do
	content[sec].Cards.Slot5:SetAttribute("Wide", true)
end
-- rarity colours (WeaponsFinalModel.Colors = the Figma variants): Main = the face, Back = the plate
local COLORS = {
	Common = { Color3.fromRGB(233, 233, 233), Color3.fromRGB(77, 77, 77) },
	Uncommon = { Color3.fromRGB(1, 245, 17), Color3.fromRGB(68, 190, 90) },
	Rare = { Color3.fromRGB(1, 146, 245), Color3.fromRGB(68, 103, 190) },
	Epic = { Color3.fromRGB(188, 1, 245), Color3.fromRGB(120, 68, 190) },
	Legendary = { Color3.fromRGB(245, 143, 1), Color3.fromRGB(197, 140, 60) },
}
for r, c in COLORS do
	tpl.Rarities[r]:SetAttribute("Main", c[1])
	tpl.Rarities[r]:SetAttribute("Back", c[2])
end
-- each pile / item picture: Position / Size authored in Scale of a card's Face (Gem5 / Coin5: of the wide Face), FaceBox
-- (shop2-page's convention: drawn as Face.Item's child at its own box); also CardCenter / CardSize in design px
for key, v in PLACE do
	local group, name = string.match(key, "^(%w+)%.(%w+)$")
	local img = tpl[group][name]
	img:SetAttribute("FaceBox", true)
	img:SetAttribute("CardCenter", Vector2.new(v[1], v[2]))
	img:SetAttribute("CardSize", Vector2.new(v[3], v[4]))
end
for _, card in { tpl.Card, tpl.CardWide } do
	-- a gem price: the label sits right of the GemIcon (Figma's offers: the "300" text box, centre 101.55, 26.1 of the
	-- 163.2 x 51.5 button, the importer's 127.3 x 34.7 line box)
	local label = card.BuyBtn.Label
	label:SetAttribute("GemPosition", UDim2.fromScale(101.55 / 163.2, 26.1 / 51.5))
	label:SetAttribute("GemSize", UDim2.fromScale(127.3 / 163.2, 34.7 / 51.5))
	card.Tag:SetAttribute("LeftWithCount", 56) -- Figma's Quest Reroll: the tag moves right of the x5 splat (design px)
end
-- pictures: K_SPLAT draws like Figma's FILL (cover); FitLine labels lose the builder's UITextSizeConstraint
local SPLAT = "rbxassetid://97457283276672"
local removed, cropped = 0, 0
for _, d in gui:GetDescendants() do
	if d:IsA("UITextSizeConstraint") and d.Parent:IsA("TextLabel") and d.Parent:GetAttribute("FitLine") then
		d:Destroy()
		removed += 1
	elseif d:IsA("ImageLabel") and d.Image == SPLAT then
		d.ScaleType = Enum.ScaleType.Crop
		cropped += 1
	end
end
-- Pose: one UIScale (1) on every animated part
local poses = 0
local function pose(g)
	if g and not g:FindFirstChild("Pose") then
		local u = Instance.new("UIScale")
		u.Name = "Pose"
		u.Scale = 1
		u.Parent = g
		poses += 1
	end
end
local F = content.Featured
for _, g in { board, F, F.KoiAK, F.KoiPistol, F.FeaturedTag, F.RarityTag, F.Timer, F.Price, F.Price.BuyBtn, F.Price.OldPrice,
	F.Price.Discount, F.GiftBtn, board.Left, board.Left.BackBtn, board.Right, board.FocusRing, board.ScrollBar } do
	pose(g)
end
for _, n in { "DailyDeals", "CratesBoosts", "GemPacks", "CoinPacks" } do
	pose(content[n])
	pose(content[n].Header)
end
for _, n in { "Coins", "Gems" } do
	local c = board.Right[n]
	pose(c); pose(c.Icon); pose(c.Count); pose(c.PlusBtn)
end
local gc, gp, to, bu = pop.GemConfirm, pop.GiftPicker, pop.Toast, pop.Bubble
for _, g in { gc, gc.Tile, gc.CancelBtn, gc.BuyBtn, gp, gp.CancelBtn, gp.Search, to, to.ActionBtn, bu } do
	pose(g)
end
for _, card in { tpl.Card, tpl.CardWide } do
	pose(card); pose(card.Face); pose(card.Face.Item); pose(card.Tag); pose(card.BuyBtn); pose(card.GiftBtn); pose(card.CountSplat)
end
pose(tpl.PlayerRow)
pose(tpl.OddsRow)
-- checks: anchors (Strike is the one 0, 0.5 by the E4 rule), classes
local off = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then table.insert(off, d:GetFullName()) end
end
local counts = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") then counts[d.ClassName] = (counts[d.ClassName] or 0) + 1 end
end
local parts = {}
for k, v in counts do table.insert(parts, k .. " " .. v) end
table.sort(parts)
return string.format("post: DisplayOrder %d (live %s) | %s | constraints removed %d | splats Crop %d | Pose %d | anchors not 0.5: %d (%s)%s",
	gui.DisplayOrder, live and tostring(live.DisplayOrder) or "-", table.concat(parts, ", "), removed, cropped, poses, #off,
	table.concat(off, ", "), #notes > 0 and (" | " .. table.concat(notes, "; ")) or "")
