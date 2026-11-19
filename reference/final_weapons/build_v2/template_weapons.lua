-- (2026-11-08) FinalWeapons, the user's reworked Figma frame (1639:2455): a copy of the live UI.WeaponsScreen.Final with the
-- parts that changed rebuilt from the new art (build_v2/art/uploads.json; boxes = build_v2/art/boxes.json, Figma px).
-- Unchanged parts keep their imported pictures and spots. Output: StarterGui.UI.Drafts.WeaponsScreen_V3 (a ScreenGui holding
-- `Final`, Enabled false). Idempotent: rebuilds the draft from the live template. Nothing live is touched.
local UI = game.StarterGui.UI
local live = UI.WeaponsScreen
local Drafts = UI.Drafts
local A = {
	rest_plate = "rbxassetid://93665796854897", rest_face = "rbxassetid://105279285566133", rest_shade = "rbxassetid://132645807054454",
	rest_tex = "rbxassetid://123398615412294", sel_edge = "rbxassetid://89559771940183", sel_plate = "rbxassetid://72977879454989",
	sel_face = "rbxassetid://92952712379667", sel_shade = "rbxassetid://103655794639566", sel_tex = "rbxassetid://115347419035285",
	lock_shade = "rbxassetid://127650083121007", lock_icon = "rbxassetid://77202277317712", panel225 = "rbxassetid://120365924356076",
}
local WHITE = Color3.new(1, 1, 1)
local TAB = Color3.fromHex("171513")
local COLORS = {
	Common = { Color3.fromHex("4D4D4D"), Color3.fromHex("E9E9E9") }, Uncommon = { Color3.fromHex("44BE5A"), Color3.fromHex("01F511") },
	Rare = { Color3.fromHex("4467BE"), Color3.fromHex("0192F5") }, Epic = { Color3.fromHex("7844BE"), Color3.fromHex("BC01F5") },
	Legendary = { Color3.fromHex("C58C3C"), Color3.fromHex("F58F01") },
}

local previous = Drafts:FindFirstChild("WeaponsScreen_V3")
if previous then
	previous:Destroy()
end
local holder = Instance.new("ScreenGui")
holder.Name = "WeaponsScreen_V3"
holder.Enabled = false
holder.IgnoreGuiInset = live.IgnoreGuiInset
holder.ScreenInsets = live.ScreenInsets
holder.ZIndexBehavior = live.ZIndexBehavior
holder.ResetOnSpawn = live.ResetOnSpawn
holder.DisplayOrder = live.DisplayOrder
holder:SetAttribute("Note", "FinalWeapons 1639:2455 reworked 2026-11-08 (reference/final_weapons/build_v2/); swapped in as UI.WeaponsScreen.Final")

local final = live.Final:Clone()
final.Parent = holder
final:SetAttribute("Figma", "FinalWeapons 1639:2455 (2026-11-08 rework)")
local board = final.Board
local BW, BH = 1920, 1080

local function box(o: GuiObject, x: number, y: number, w: number, h: number, pw: number, ph: number)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromScale((x + w / 2) / pw, (y + h / 2) / ph)
	o.Size = UDim2.fromScale(w / pw, h / ph)
end

---------------------------------------------------------------------------------------------------
-- the centre column (the gun, its name, Total Kills): now centred on the board
---------------------------------------------------------------------------------------------------
box(board.ItemName, 736, 74, 448, 91, BW, BH)
box(board.Kills, 835, 166, 250, 50, BW, BH)
box(board.Stage, 710, 330, 500, 472, BW, BH)

---------------------------------------------------------------------------------------------------
-- the bottom row: FAVORITE (new) | EDIT (the old SKINS) | PREVIEW (the old TEST), the coin pill (the old BUY) above EDIT
---------------------------------------------------------------------------------------------------
local test = board.TestBtn
box(test, 1083, 970, 225, 80, BW, BH)
test.Image = A.panel225
test.ImageColor3 = WHITE
if test:FindFirstChild("Texture") then
	test.Texture:Destroy() -- the reworked PREVIEW has no halftone
end
test.Label.Text = "PREVIEW"
box(test.Label, 15, 13, 195, 54, 225, 80)
test.Splat.Visible = false

local side = board.Side
box(side, 613, 970, 460, 80, BW, BH)
local SW, SH = 460, 80
local function panel(button: ImageButton, x: number, y: number, text: string?)
	box(button, x, y, 225, 80, SW, SH)
	button.Image = A.panel225
	button.ImageColor3 = TAB
	button.ScaleType = Enum.ScaleType.Stretch
	if text ~= nil then
		button.Label.Text = text
		box(button.Label, 9, 13, 207, 54, 225, 80)
	end
end
panel(side.SkinsBtn, 235, 0, "EDIT")
panel(side.PassivesBtn, 0, 0, "PASSIVES") -- shows in FAVORITE's place in the skins view
local favorite = side.SkinsBtn:Clone()
favorite.Name = "FavoriteBtn"
favorite.Parent = side
panel(favorite, 0, 0, "FAVORITE")
local splat = test.Splat:Clone() -- the design's "on" look: white + its splat at the left end (FiringRangeUI's FAVORITE: ink 3 x the height, centred 0.5 x the height left of the end)
splat.Name = "Splat"
splat.Visible = false
splat.Parent = favorite
box(splat, -156, -75, 230, 230, 225, 80)
splat.Rotation = 10.7
local buy = side.BuyBtn
panel(buy, 235, -105, nil)
box(buy.Coin, 47, 19, 49.5, 49.5, 225, 80)
buy.Coin.Image = "rbxassetid://93848657319439"
box(buy.Label, 97, 19, 110, 42, 225, 80)
buy.Label.Text = "1,000"
buy.Label.TextColor3 = WHITE
buy.Label.TextXAlignment = Enum.TextXAlignment.Left
buy.Visible = false
box(side.Message, 215, -137, 265, 26, SW, SH)

---------------------------------------------------------------------------------------------------
-- the cards: 175 x 175, a rarity plate + face, the halftone on every card; Selected = its own tilted pictures + a white edge
---------------------------------------------------------------------------------------------------
local grid = board.Grid
local gw, gh = grid.Size.X.Scale * BW, grid.Size.Y.Scale * BH
local gx, gy = grid.Position.X.Scale * BW - gw / 2, grid.Position.Y.Scale * BH - gh / 2
local proto = grid.Card2.Plate:Clone()
local CARD = 175
local function part(parent: Instance, name: string, image: string, x: number, y: number, w: number, h: number, color: Color3, z: number, transparency: number?): ImageLabel
	local o = proto:Clone()
	o.Name = name
	for _, c in o:GetChildren() do
		c:Destroy()
	end
	o.Image = image
	o.ImageColor3 = color
	o.ImageTransparency = transparency or 0
	o.ZIndex = z
	o.Visible = true
	o.Parent = parent
	box(o, x, y, w, h, CARD, CARD)
	return o
end
local function clearCard(card: Instance, keep: { [string]: boolean })
	for _, c in card:GetChildren() do
		if not keep[c.Name] then
			c:Destroy()
		end
	end
end
local function restLook(card: GuiObject, rarity: string)
	local c = COLORS[rarity]
	part(card, "Plate", A.rest_plate, 0, 0, 175, 175, c[1], 1)
	part(card, "Face", A.rest_face, 5, 5, 165, 165, c[2], 2)
	part(card, "Shade", A.rest_shade, 5, 5, 165, 165, WHITE, 3)
	part(card, "Texture", A.rest_tex, 5, 5, 165, 165, WHITE, 4, 0.75)
end
local function render(card: Instance)
	local r = card.Render
	r.ZIndex = 5
	box(r, 12.5, 22, 150, 100, CARD, CARD)
end
local function tag(card: Instance)
	local t = card:FindFirstChild("Tag")
	if t then
		t.ZIndex = 7
		box(t, 10, 10, 92, 29, CARD, CARD)
		t.Visible = false -- guns have no tag in the rework; the binder shows it on skins (stars) and SOON
	end
end
local function place(card: GuiObject, x: number, y: number)
	box(card, x - gx, y - gy, 175, 175, gw, gh)
	card.Rotation = 0
end

-- Card2: a rest card (Uncommon, as in the frame)
local card2 = grid.Card2
clearCard(card2, { Render = true, Tag = true })
restLook(card2, "Uncommon")
render(card2)
tag(card2)
place(card2, 272, 287)

-- Card3 / Card4: locked cards (Locked Shade, the lock at 17 %, the item's name)
local lockTemplate = grid.Card3.Lock:Clone()
local function lockLook(card: GuiObject, label: string)
	local old = card:FindFirstChild("Lock")
	if old then
		old:Destroy()
	end
	local lock = lockTemplate:Clone()
	lock.Parent = card
	box(lock, 0, 0, 175, 175, CARD, CARD)
	lock.ZIndex = 6
	local shade = lock.Shade
	shade.Image = A.lock_shade
	shade.ImageColor3 = WHITE
	shade.ImageTransparency = 0
	shade.ZIndex = 1
	box(shade, 5, 5, 165, 165, CARD, CARD)
	local icon = lock.Icon
	for _, c in icon:GetChildren() do
		c:Destroy()
	end
	icon.Image = A.lock_icon
	icon.ImageColor3 = WHITE
	icon.ImageTransparency = 0.83
	icon.ZIndex = 2
	box(icon, 69.7, 43, 35, 40.95, CARD, CARD)
	local shadeSel = shade:Clone() -- the Selected look's shape: the dark shade over a selected locked card
	shadeSel.Name = "ShadeSel"
	shadeSel.Image = A.sel_face
	shadeSel.ImageColor3 = Color3.fromHex("0B0B10")
	shadeSel.ImageTransparency = 0.28
	shadeSel.ZIndex = 1
	shadeSel.Parent = lock
	box(shadeSel, 5, 5, 165, 166, CARD, CARD)
	if lock:FindFirstChild("Coin") then
		lock.Coin:Destroy()
	end
	local name = lock.Price
	name.Name = "LockName"
	name.Text = label
	name.TextColor3 = Color3.fromHex("928F86")
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.ZIndex = 3
	box(name, 8, 113, 159, 24, CARD, CARD)
	local stroke = name:FindFirstChildOfClass("UIStroke")
	if stroke == nil then
		stroke = Instance.new("UIStroke")
		stroke.Parent = name
	end
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 1
	stroke.Transparency = 0.55
end
local card3 = grid.Card3
clearCard(card3, { Render = true, Tag = true, Lock = true })
restLook(card3, "Epic")
render(card3)
tag(card3)
lockLook(card3, "SNIPER")
place(card3, 72, 490)
local card4 = grid.Card4
clearCard(card4, { Render = true, Tag = true, Lock = true })
restLook(card4, "Rare")
render(card4)
tag(card4)
lockLook(card4, "SHOTGUN")
place(card4, 478, 287)

-- Card1: the Selected look (at the slot itself): its own tilted pictures, the white edge under them
local card1 = grid.Card1
clearCard(card1, { Render = true, Tag = true })
local c = COLORS.Legendary
part(card1, "Edge", A.sel_edge, -4.05, -1.885, 182, 182, WHITE, 1)
part(card1, "SelPlate", A.sel_plate, -4.05, -1.885, 182, 182, c[1], 2)
part(card1, "SelFace", A.sel_face, 5, 5, 165, 166, c[2], 3, 0.06)
part(card1, "SelShade", A.sel_shade, 5, 5, 165, 166, WHITE, 4)
part(card1, "SelTexture", A.sel_tex, 5, 5, 165, 166.5, WHITE, 5, 0.75)
render(card1)
card1.Render.ZIndex = 6
tag(card1)
place(card1, 272, 490)
card1.ZIndex = 3

holder.Parent = Drafts
local counts = {}
for _, d in holder:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
end
local bad = 0
for _, d in holder:GetDescendants() do
	if d:IsA("GuiObject") and (d.AnchorPoint ~= Vector2.new(0.5, 0.5)) then
		bad += 1
	end
end
local parts = {}
for k, v in counts do
	table.insert(parts, k .. "=" .. v)
end
return "built WeaponsScreen_V3: " .. table.concat(parts, ", ") .. " | anchors not 0.5: " .. bad
