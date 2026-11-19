-- post-build for StarterGui.UI.Drafts.WeaponShopScreen_Final (shop-import 2026-11-04; CONTRACT §3). Run once after the
-- builder. ScreenGui settings as the live UI.WeaponShopScreen; Version = "ShopFinal"; Background (+ Pattern) and
-- Templates move from the Board to Screen; a "Pose" UIScale on every animated part; Strike anchored (0, 0.5);
-- K_SPLAT pictures Crop (Figma FILL); FitLine labels lose their UITextSizeConstraint; FlyLayer / FocusRing / Toast on top.
local gui = game.StarterGui.UI.Drafts.WeaponShopScreen_Final
local screen = gui.Screen
local board = screen.Board
local live = game.StarterGui.UI:FindFirstChild("WeaponShopScreen")
local notes = {}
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
gui:SetAttribute("Version", "ShopFinal")
gui:SetAttribute("Figma", "Splatoon UI › InkShot › FinalShop (1598:738)")
gui:SetAttribute("DesignWidth", 1920)
gui:SetAttribute("DesignHeight", 1080)
gui:SetAttribute("Note", "Runtime template for the Shop (CONTRACT reference/shop/build/CONTRACT.md §3), built by shop-import 2026-11-04 from Figma FinalShop 1598:738; raw import = Drafts.ShopScreen_Import; notes reference/shop/build/import/README.md")
-- Background and Templates live on Screen (the Background fills the whole screen, also outside the 16:9 board)
local bg = board.Background
bg.Parent = screen
bg.Position = UDim2.fromScale(0.5, 0.5)
bg.Size = UDim2.fromScale(1, 1)
bg.ZIndex = 0
bg.Pattern.Position = UDim2.fromScale(0.5, 0.5)
bg.Pattern.Size = UDim2.fromScale(1, 1)
bg.Pattern.ScaleType = Enum.ScaleType.Crop
board.ZIndex = 1
local tpl = board.Templates
tpl.Parent = screen
tpl.ZIndex = 0
tpl.Visible = false
-- the struck old price: the strike draws across from its left end (E4), so it is anchored (0, 0.5)
local strike = board.Featured.Price.OldPrice.Strike
local p, s = strike.Position, strike.Size
strike.AnchorPoint = Vector2.new(0, 0.5)
strike.Position = UDim2.new(p.X.Scale - s.X.Scale / 2, p.X.Offset - s.X.Offset / 2, p.Y.Scale, p.Y.Offset)
-- layers on top
board.FlyLayer.ZIndex = 100
board.FlyLayer.ClipsDescendants = false
board.FocusRing.ZIndex = 90
board.Toast.ZIndex = 80
-- pictures + labels
local removed, cropped = 0, 0
for _, d in gui:GetDescendants() do
	if d:IsA("UITextSizeConstraint") and d.Parent:IsA("TextLabel") and d.Parent:GetAttribute("FitLine") then
		d:Destroy()
		removed += 1
	elseif d:IsA("ImageLabel") and d.Image == "rbxassetid://97457283276672" then
		d.ScaleType = Enum.ScaleType.Crop
		cropped += 1
	end
end
-- Pose: one UIScale (1) per animated part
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
local F = board.Featured
for _, g in { board, F, F.FeaturedTag, F.RarityTag, F.Timer, F.Price, F.Price.BuyBtn, F.Price.OldPrice, F.Price.Discount,
	board.DailyDeals, board.CurrencyPacks, board.DailyDeals.Header, board.CurrencyPacks.Header,
	board.Left, board.Left.BackBtn, board.Right, board.Toast, board.FocusRing } do
	pose(g)
end
for _, row in { board.DailyDeals, board.CurrencyPacks } do
	for n = 1, 3 do
		local c = row["Card" .. n]
		pose(c); pose(c.Face); pose(c.Face.Item); pose(c.Tag); pose(c.BuyBtn)
	end
end
for _, name in { "Coins", "Gems" } do
	local c = board.Right[name]
	pose(c); pose(c.Icon); pose(c.Count); pose(c.PlusBtn)
end
-- checks: anchors (Strike is the one 0, 0.5 by contract), class of the buttons
local off = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then table.insert(off, d:GetFullName()) end
end
local buttons = {}
for _, d in gui:GetDescendants() do
	if d:IsA("ImageButton") then table.insert(buttons, d.Name) end
end
return string.format("post: DisplayOrder %d (live %s) | constraints removed %d | splats Crop %d | Pose %d | anchors not 0.5: %d (%s) | ImageButtons %d: %s%s",
	gui.DisplayOrder, live and tostring(live.DisplayOrder) or "-", removed, cropped, poses, #off, table.concat(off, ", "), #buttons,
	table.concat(buttons, ","), #notes > 0 and (" | " .. table.concat(notes, "; ")) or "")
