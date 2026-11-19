-- (2026-11-10) FinalWeapons as updated in Figma (group 1639:2455, read 2026-11-10): StarterGui.UI.Drafts.WeaponsScreen_V4 = a copy of the
-- live UI.WeaponsScreen.Final (the 11-08 rework + the Legendary shine) with what changed in the Figma:
--   * every card names its item (white; grey #928F86 on a locked card; the Selected card's name tilts with its card). The lock's own
--     name line (Lock.LockName) goes: the card's Name says it now.
--   * the card texture: sunburst + checker + sparkles (build_v3/art, untinted) with the corner accent as a child "Accent" (tinted per
--     rarity by the binder). The halftone's fill is off in the Figma, so the Texture / SelTexture layers carry the new texture instead.
--   * the third column at x 472 (was 478); the title at y 136 (was 144)
--   * the tabs at x 72 / 270 / 431 / 592 (y 218), the open tab with your two splats (Splat Left / Right, pictures)
--   * the price: your yellow tilted splat by the gun (the page overlay "Favorite" 1911:240 + "[Icon]" 1919:252) instead of the dark pill
--     above EDIT (the Figma's "Coin Pill · Locked Guns Only" is hidden): BUY on a locked gun, one press, as before
-- Idempotent (rebuilds the draft from the 11-08 frame: live before the swap, parked after it). Nothing live is touched;
-- build_v3/lead/swap.lua swaps it in (after the swap: lead/reswap.lua puts a rebuilt draft live).
local UI = game.StarterGui.UI
local Drafts = UI.Drafts
local live = UI.WeaponsScreen
local A = {
	-- (second pass, 2026-11-10) the texture untinted (sunburst, checker, sparkles in their own white) + the corner accent alone (tinted)
	texRest = "rbxassetid://139551074510391",
	texSel = "rbxassetid://88312553113766",
	accRest = "rbxassetid://73043176014502",
	accSel = "rbxassetid://87598737207504",
	splatL = "rbxassetid://102652231551017",
	splatR = "rbxassetid://105186973415375",
	price = "rbxassetid://136623382949972",
	coin = "rbxassetid://93848657319439",
}
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromHex("928F86")
local PRICE = Color3.fromHex("FFC25A")
local BLACK = Color3.new(0, 0, 0)
-- the corner accent's light colour per rarity (each card's Triangle fill in the Figma)
local ACCENT = {
	Common = Color3.fromHex("D1D1D1"), Uncommon = Color3.fromHex("B1F1B5"), Rare = Color3.fromHex("B1D7F1"),
	Epic = Color3.fromHex("E2B1F1"), Legendary = Color3.fromHex("F1D6B1"),
}
local PLATES = { ["4d4d4d"] = "Common", ["44be5a"] = "Uncommon", ["4467be"] = "Rare", ["7844be"] = "Epic", ["c58c3c"] = "Legendary" }

local previous = Drafts:FindFirstChild("WeaponsScreen_V4")
if previous then
	previous:Destroy()
end
local holder = Instance.new("ScreenGui")
holder.Name = "WeaponsScreen_V4"
holder.Enabled = false
holder.IgnoreGuiInset = live.IgnoreGuiInset
holder.ScreenInsets = live.ScreenInsets
holder.ZIndexBehavior = live.ZIndexBehavior
holder.ResetOnSpawn = live.ResetOnSpawn
holder.DisplayOrder = live.DisplayOrder
holder:SetAttribute("Note", "FinalWeapons 1639:2455 as updated 2026-11-10 (reference/final_weapons/build_v3/); swapped in as UI.WeaponsScreen.Final")

-- the base: the 11-08 frame (live until the swap, parked as Drafts.WeaponsScreen_FinalV2 after it)
local base = if live:GetAttribute("FinalV3") == true then Drafts.WeaponsScreen_FinalV2.Final else live.Final
local final = base:Clone()
final.Parent = holder
final:SetAttribute("Figma", "FinalWeapons 1639:2455 (2026-11-10 update)")
local board = final.Board
local grid = board.Grid

---------------------------------------------------------------------------------------------------
-- cards (175 x 175 card px)
---------------------------------------------------------------------------------------------------
local function cardBox(o: GuiObject, x: number, y: number, w: number, h: number)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromScale((x + w / 2) / 175, (y + h / 2) / 175)
	o.Size = UDim2.fromScale(w / 175, h / 175)
end
local function rarityOf(card: Instance): string
	local plate = card:FindFirstChild("Plate") or card:FindFirstChild("SelPlate")
	return if plate ~= nil then (PLATES[string.lower(plate.ImageColor3:ToHex())] or "Common") else "Common"
end

-- the name line: a copy of the 11-08 lock line (FredokaOne, FitLine, the thin dark outline that stands in for the design's drop shadow)
local protoName = grid.Card3.Lock.LockName:Clone()
local NAMES = {
	Card1 = { "AK", WHITE, -5.85 }, -- the Selected card: tilted with its card (Figma +5.85 = counter-clockwise)
	Card2 = { "BURST RIFLE", WHITE, 0 },
	Card3 = { "SNIPER", GREY, 0 },
	Card4 = { "SHOTGUN", GREY, 0 },
}
for cardName, spec in NAMES do
	local card = grid:FindFirstChild(cardName)
	if card == nil then
		continue
	end
	local name = protoName:Clone()
	name.Name = "Name"
	name.Text = spec[1]
	name.TextColor3 = spec[2]
	name.Rotation = spec[3]
	cardBox(name, 87.2 - 79.5, 124.9 - 8.5, 159, 17) -- the Figma name's centre (87.2, 124.9); 17 px tall = its 16.4 px Fredoka's width
	name.ZIndex = 8
	name.Parent = card
	local lock = card:FindFirstChild("Lock")
	if lock ~= nil and lock:FindFirstChild("LockName") ~= nil then
		lock.LockName:Destroy()
	end
	-- the texture: the rest look's on Texture, the Selected look's on SelTexture (alpha baked in the pictures, untinted), each with
	-- its corner accent as a child "Accent" (white art, tinted per card by the binder: Model.accent; it fades with its texture)
	local tint = ACCENT[rarityOf(card)]
	local function accentOn(texture: ImageLabel, image: string)
		local accent = Instance.new("ImageLabel")
		accent.Name = "Accent"
		accent.Image = image
		accent.ImageColor3 = tint
		accent.BackgroundTransparency = 1
		accent.ScaleType = Enum.ScaleType.Stretch
		accent.AnchorPoint = Vector2.new(0.5, 0.5)
		accent.Position = UDim2.fromScale(0.5, 0.5)
		accent.Size = UDim2.fromScale(1, 1)
		accent:SetAttribute("TintByRarity", true)
		accent.Parent = texture
	end
	local tex = card:FindFirstChild("Texture")
	if tex ~= nil then
		tex.Image = A.texRest
		tex.ImageTransparency = 0
		tex.ImageColor3 = WHITE
		tex.ScaleType = Enum.ScaleType.Stretch
		cardBox(tex, 4.773, 4.772, 166, 166)
		accentOn(tex, A.accRest)
	end
	local sel = card:FindFirstChild("SelTexture")
	if sel ~= nil then
		sel.Image = A.texSel
		sel.ImageTransparency = 0
		sel.ImageColor3 = WHITE
		sel.ScaleType = Enum.ScaleType.Stretch
		cardBox(sel, 4.448, 4.6, 167, 167)
		accentOn(sel, A.accSel)
	end
end
protoName:Destroy()

-- the third column at x 472: the grid is (40, 268) 640 x 690 board px
local card4 = grid:FindFirstChild("Card4")
if card4 ~= nil then
	card4.Position = UDim2.fromScale((472 + 87.5 - 40) / 640, card4.Position.Y.Scale)
end

---------------------------------------------------------------------------------------------------
-- the title and the tabs
---------------------------------------------------------------------------------------------------
board.Title.Position = UDim2.fromScale(board.Title.Position.X.Scale, (136 + 31) / 1080)

local tabs = board.Tabs
local TX, TY, TW, TH = 72, 217, 664, 47 -- the tabs' box (the buttons are 146 x 48 round the 144 x 46 panels)
tabs.Position = UDim2.fromScale((TX + TW / 2) / 1920, (TY + TH / 2) / 1080)
tabs.Size = UDim2.fromScale(TW / 1920, TH / 1080)
for i, name in { "PrimaryTab", "SecondaryTab", "UtilityTab", "AbilityTab" } do
	local x = ({ 72, 270, 431, 592 })[i] -- each panel's left edge
	local b = tabs[name]
	b.Position = UDim2.fromScale((x + 72 - TX) / TW, (241 - TY) / TH)
	b.Size = UDim2.fromScale(146 / TW, 48 / TH)
end
-- the open tab's splats (PRIMARY's in the template; the binder makes one pair per tab): px from the 146 x 48 button's top-left
local primary = tabs.PrimaryTab
local splatL = primary:FindFirstChild("Splat") :: ImageLabel
splatL.Image = A.splatL
splatL.ImageColor3 = WHITE
splatL.ImageTransparency = 0
splatL.Rotation = 0
splatL.ScaleType = Enum.ScaleType.Stretch
local function inButton(o: GuiObject, x: number, y: number, w: number, h: number)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromScale((x + w / 2) / 146, (y + h / 2) / 48)
	o.Size = UDim2.fromScale(w / 146, h / 48)
end
inButton(splatL, 1 - 65.96, 1 - 24.553, 102, 93) -- Splat Left: (-65.96, -24.553) from the panel's corner (panel = button + 1 px)
local splatR = splatL:Clone()
splatR.Name = "SplatR"
splatR.Image = A.splatR
inButton(splatR, 1 + 112.501, 1 - 24.576, 102, 93)
splatR.Parent = primary

---------------------------------------------------------------------------------------------------
-- the price (BUY): your yellow splat, tilted 15 degrees, by the gun
---------------------------------------------------------------------------------------------------
local side = board.Side
local SX, SY, SW, SH = 613, 970, 460, 80 -- Side's box (board px)
local function sideBox(o: GuiObject, x: number, y: number, w: number, h: number)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromScale((x + w / 2 - SX) / SW, (y + h / 2 - SY) / SH)
	o.Size = UDim2.fromScale(w / SW, h / SH)
end
local buy = side.BuyBtn
-- the press target = the tilted panel's bounds; the ink (Splat) reaches past them
local BX, BY, BW, BH = 1039.911, 739.844, 183.371, 107.52
sideBox(buy, BX, BY, BW, BH)
buy.ImageTransparency = 1
buy.ImageColor3 = WHITE
buy:SetAttribute("Figma", "Favorite 1911:240 + [Icon] 1919:252 (page overlay, 2026-11-10)")
local function inBuy(o: GuiObject, cx: number, cy: number, w: number, h: number)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromScale((cx - BX) / BW, (cy - BY) / BH)
	o.Size = UDim2.fromScale(w / BW, h / BH)
end
local ink = Instance.new("ImageLabel")
ink.Name = "Splat"
ink.Image = A.price
ink.ImageColor3 = PRICE
ink.BackgroundTransparency = 1
ink.ScaleType = Enum.ScaleType.Stretch
ink.ZIndex = 0
inBuy(ink, 957.5 + 345 / 2, 713.499 + 171 / 2, 345, 171)
ink.Parent = buy
local coin = buy.Coin
coin.Image = A.coin
coin.Rotation = -15
coin.ZIndex = 1
inBuy(coin, 1065.35, 812.33, 49.545, 49.545)
local label = buy.Label
label.Text = "1,000"
label.TextColor3 = BLACK
label.TextXAlignment = Enum.TextXAlignment.Center
label.Rotation = -15
label.ZIndex = 2
inBuy(label, 1131.86, 793.67, 81, 42)
for _, d in label:GetChildren() do
	if d:IsA("UIStroke") then
		d:Destroy() -- black on yellow: no outline
	end
end
-- "Not enough coins": under the splat, above the bottom row
sideBox(side.Message, 1131 - 132.5, 892, 265, 26)

holder.Parent = Drafts

-- checks
local out = {}
for _, n in { "Card1", "Card2", "Card3", "Card4" } do
	local c = grid:FindFirstChild(n)
	if c then
		local nm = c:FindFirstChild("Name")
		local t = c:FindFirstChild("Texture") or c:FindFirstChild("SelTexture")
		table.insert(out, string.format("%s %s name=%s rot=%.2f tex=%s tint=%s lockName=%s", n, rarityOf(c), nm and nm.Text or "-", nm and nm.Rotation or 0,
			t and t.Image:match("%d+$") or "-", t and t.ImageColor3:ToHex() or "-", tostring(c:FindFirstChild("Lock") ~= nil and c.Lock:FindFirstChild("LockName") ~= nil)))
	end
end
table.insert(out, "tabs " .. tostring(tabs.Size) .. " | primary splats " .. #primary:GetChildren() .. " children")
table.insert(out, "buy " .. tostring(buy.Position) .. " " .. tostring(buy.Size) .. " kids " .. #buy:GetChildren())
return table.concat(out, "\n")
