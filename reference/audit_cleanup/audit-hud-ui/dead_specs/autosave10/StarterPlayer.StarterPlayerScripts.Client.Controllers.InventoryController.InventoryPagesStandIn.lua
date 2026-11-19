--!strict
--[[
	InventoryController.InventoryPagesStandIn — a code-built stand-in of the FinalInventory PAGES template (build contract
	reference/final_inventory_v2/build/CONTRACT.md §3; record reference/final_inventory_v2/build/binder/CHANGES.md), so the
	binder (InventoryScreenPages) and the specs can bind and drive every flow before / without the real import
	(StarterGui.UI.Drafts.InventoryScreen_Pages). Same names, same tree, the Figma boxes (board px of the 1920 x 1080 board,
	converted to Scale), AnchorPoint 0.5, 0.5 on every GuiObject; plain shapes instead of the pictures (the card bodies and
	Selected looks are flat colours, the Body_ / Sel_ attributes stay empty). The measured Figma boxes of CONTRACT §9 00:3xZ: the
	card's selected picture is `SelectedArt` (a child "Selected" collides with GuiObject.Selected), Count 80 x 80 with its Clip at
	(0, 24), the pager splats 94.15 x 92.29, ArtView's SkinBox / TitleBox.

	InventoryPagesStandIn.build(opts?) -> ScreenGui   an "InventoryScreen" ScreenGui (not parented) holding
	    Screen (a dummy of the 10-14 look, visible), Minimal (hidden), Final (a dummy of the 11-05 look, hidden) and Pages
	    (the §3 tree, hidden). opts: { Name = "InventoryScreen", Look = "Pages" (the ScreenGui attribute; false = none),
	    Enabled = true, Visible = false (Pages' Visible) }
	InventoryPagesStandIn.Version = "InventoryPagesStandIn" (Pages' attribute StandIn)
	Nothing runs by itself; nothing yields. Owner: FinalInventory pages build, inv2-binder session (2026-11-11).
]]

local InventoryPagesStandIn = {}

InventoryPagesStandIn.Version = "InventoryPagesStandIn"

local WHITE = Color3.new(1, 1, 1)
local GREEN = Color3.fromHex("49f365")
local PINK = Color3.fromHex("f4b4b4")
local PAGER_TEXT = Color3.fromHex("7a3a3a")
local FONT = Enum.Font.FredokaOne
local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }

type Box = { number }

-- design sizes of the containers built so far (children are placed in their parent's design px)
local function builder()
	local sizes: { [Instance]: Vector2 } = {}
	local function put(parent: Instance, class: string, name: string, b: Box?, props: { [string]: any }?): any
		local inst: any = Instance.new(class)
		inst.Name = name
		if inst:IsA("GuiObject") then
			inst.AnchorPoint = Vector2.new(0.5, 0.5)
			inst.BorderSizePixel = 0
			if b ~= nil then
				local ps = sizes[parent] or Vector2.new(1920, 1080)
				inst.Position = UDim2.fromScale((b[1] + b[3] / 2) / ps.X, (b[2] + b[4] / 2) / ps.Y)
				inst.Size = UDim2.fromScale(b[3] / ps.X, b[4] / ps.Y)
				sizes[inst] = Vector2.new(b[3], b[4])
			end
			if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
				inst.BackgroundTransparency = 1
				inst.Image = ""
			elseif inst:IsA("TextLabel") or inst:IsA("TextButton") then
				inst.BackgroundTransparency = 1
				inst.Font = FONT
				inst.TextColor3 = WHITE
				inst.TextScaled = true
				inst.Text = ""
			else
				inst.BackgroundTransparency = 1
			end
		end
		if props ~= nil then
			for k, v in props do
				inst[k] = v
			end
		end
		inst.Parent = parent
		return inst
	end
	local function setSize(inst: Instance, w: number, h: number)
		sizes[inst] = Vector2.new(w, h)
	end
	return put, setSize
end

-- a button with the parts the binder and the ink touch: Pose (UIScale, first), Art, Texture?, Splat (hidden), Label
local function button(put: any, parent: Instance, name: string, b: Box, color: Color3, label: string, extra: { [string]: any }?): any
	local btn = put(parent, "ImageButton", name, b, { AutoButtonColor = false, Selectable = true })
	put(btn, "UIScale", "Pose")
	local w, h = b[3], b[4]
	put(btn, "ImageLabel", "Art", { 0, 0, w, h }, { BackgroundTransparency = 0, BackgroundColor3 = WHITE, ImageColor3 = color })
	local o = extra or {}
	if o.Texture then
		put(btn, "ImageLabel", "Texture", { w - 55.39, 0, 55.39, math.min(h, 69.9) }, { ImageTransparency = 1 })
	end
	local splat = o.Splat or { 0.075 * h - 0.715 * h, h / 2 - 0.715 * h, 1.43 * h, 1.43 * h, 9 }
	put(btn, "ImageLabel", "Splat", { splat[1], splat[2], splat[3], splat[4] }, {
		Visible = false,
		ImageColor3 = color,
		Rotation = -(splat[5] or 0),
		BackgroundTransparency = 0.2,
		BackgroundColor3 = color,
	})
	put(btn, "TextLabel", "Label", { 0, 0, w, h }, { Text = label })
	if o.Spinner then
		put(btn, "ImageLabel", "Spinner", { w / 2 - 12, h / 2 - 12, 24, 24 }, { Visible = false, BackgroundTransparency = 0.5 })
	end
	return btn
end

-- a pager arrow (75 x 76): the pink square and its ">" at the pager's 35 % (each part's own transparency), the click
-- splat centred (hidden), the LB / RB glyph (console only, hidden)
local function arrow(put: any, parent: Instance, name: string, x: number, flip: boolean)
	local btn = put(parent, "ImageButton", name, { x, 0, 75, 76.16 }, { AutoButtonColor = false, Selectable = true })
	put(btn, "UIScale", "Pose")
	put(btn, "ImageLabel", "Splat", { 37.5 - 47.075, 34 - 46.145, 94.15, 92.29 }, {
		Visible = false,
		ImageColor3 = PINK,
		BackgroundTransparency = 0.2,
		BackgroundColor3 = PINK,
		Rotation = if flip then 14 else -14,
	})
	put(btn, "Frame", "Box", { 0, 0, 75, 76.16 }, { BackgroundTransparency = 0.65, BackgroundColor3 = PINK })
	put(btn, "TextLabel", "Label", { 0, 0, 75, 76.16 }, {
		Text = ">",
		TextColor3 = PAGER_TEXT,
		TextTransparency = 0.65,
		Rotation = if flip then 180 else 0,
	})
	put(btn, "TextLabel", "Glyph", { if flip then -78 else 89, 18, 64, 40 }, {
		Visible = false,
		Text = if flip then "LB" else "RB",
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromHex("3a3f4b"),
	})
end

function InventoryPagesStandIn.build(opts: { [string]: any }?): ScreenGui
	local o = opts or {}
	local put, setSize = builder()
	local gui = Instance.new("ScreenGui")
	gui.Name = o.Name or "InventoryScreen"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = if o.Enabled == false then false else true
	gui:SetAttribute("DesignWidth", 1920)
	gui:SetAttribute("DesignHeight", 1080)
	if o.Look ~= false then
		gui:SetAttribute("Look", o.Look or "Pages")
	end
	setSize(gui, 1920, 1080)
	-- the other looks (dummies: the binder only hides / shows them)
	put(gui, "Frame", "Screen", { 0, 0, 1920, 1080 }, { Visible = true })
	put(gui, "Frame", "Minimal", { 0, 0, 1920, 1080 }, { Visible = false })
	put(gui, "Frame", "Final", { 0, 0, 1920, 1080 }, { Visible = false })

	local pages = put(gui, "Frame", "Pages", { 0, 0, 1920, 1080 }, { Visible = o.Visible == true })
	pages:SetAttribute("Version", "InventoryPages")
	pages:SetAttribute("Figma", "1606:1144 FInalInventory")
	pages:SetAttribute("DesignWidth", 1920)
	pages:SetAttribute("DesignHeight", 1080)
	pages:SetAttribute("StandIn", InventoryPagesStandIn.Version)

	local bg = put(pages, "Frame", "Background", { -960, -540, 3840, 2160 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("ff5c5c") })
	put(bg, "ImageLabel", "Pattern", { 0, 0, 3840, 2160 }, { ImageTransparency = 0.85 })

	local board = put(pages, "Frame", "Board", { 0, 0, 1920, 1080 })
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1920 / 1080
	aspect.Parent = board

	-- the strip: the wells under it, the band (no hard clip: cards fade by their centre x)
	put(board, "Frame", "Wells", { 360, 100, 1200, 860 })
	put(board, "Frame", "Band", { 360, 100, 1200, 860 }, { ClipsDescendants = false })

	-- the pager (1972:98) at its 35 %: ‹, the Page Count pill, ›
	local pager = put(board, "Frame", "Pager", { 785, 972, 350, 76.16 })
	arrow(put, pager, "PrevBtn", 0, true)
	local count = put(pager, "Frame", "Count", { 81.4, 0, 186.94, 76.16 })
	put(count, "Frame", "Pill", { 0, 0, 186.94, 76.16 }, { BackgroundTransparency = 0.65, BackgroundColor3 = PINK })
	local clip = put(count, "Frame", "Clip", { 0, 0, 186.94, 76.16 }, { ClipsDescendants = true })
	put(clip, "TextLabel", "LabelA", { 0, 14, 186.94, 46.2 }, { Text = "1/3", TextColor3 = PAGER_TEXT, TextTransparency = 0.65 })
	put(clip, "TextLabel", "LabelB", { 0, 14, 186.94, 46.2 }, { Text = "", TextColor3 = PAGER_TEXT, TextTransparency = 1 })
	arrow(put, pager, "NextBtn", 275, false)

	-- BACK (Left wraps it; pinned to the left edge on wide screens)
	local left = put(board, "Frame", "Left", { 17, 970, 265.29, 83.47 })
	button(put, left, "BackBtn", { 0, 0, 265.29, 83.47 }, Color3.fromHex("ff3d5e"), "BACK")

	-- coins and gems (Right wraps both): holder, icon, amount, "+", the "+N" a refund raises
	local right = put(board, "Frame", "Right", { 1414, 24, 450, 61 })
	local function currency(name: string, outer: Box, hold: Box, icon: Box, amount: Box, plus: Box, gain: Box, color: Color3)
		local f = put(right, "Frame", name, outer)
		put(f, "ImageLabel", "Holder", hold, { BackgroundTransparency = 0.3, BackgroundColor3 = Color3.fromHex("0e0e0e") })
		put(f, "ImageLabel", "Icon", icon, { BackgroundTransparency = 0, BackgroundColor3 = color })
		put(f, "TextLabel", "Amount", amount, { Text = "999,999", TextXAlignment = Enum.TextXAlignment.Right })
		local s = 2.2 * 0.6 * plus[3]
		button(put, f, "PlusBtn", plus, color, "+", { Splat = { plus[3] / 2 - s / 2, plus[4] / 2 - s / 2, s, s, 0 } })
		put(f, "TextLabel", "Gain", gain, { Visible = false, Text = "+2,500", TextXAlignment = Enum.TextXAlignment.Left })
	end
	currency("Coins", { 0, 7, 218, 49.6 }, { 24.6, 2.3, 195, 45 }, { 0, 0, 49.6, 49.6 }, { 46, 7.35, 125.27, 34.7 }, { 179.35, 7.25, 34.7, 34.7 }, { 9.9, 52.2, 160, 31.2 }, Color3.fromHex("fcc604"))
	currency("Gems", { 226, 0, 224, 61 }, { 29.7, 8.1, 196, 46 }, { 5.6, 5.6, 49.8, 49.8 }, { 63, 12.75, 103.22, 34.7 }, { 183.2, 12.9, 34.4, 34.4 }, { 12.2, 58.2, 160, 31.2 }, Color3.fromHex("2e95fa"))

	-- the pop-up (CrateOpening, 656, 327, 704 x 376.16): the dark panel (the Box px origin) at (0, 68) inside it
	local pop = put(board, "Frame", "Popup", { 656, 327, 704, 376.16 }, { Visible = false })
	put(pop, "UIScale", "Pose")
	local flash = put(pop, "Frame", "Flash", { 0, 68, 635.52, 308.16 })
	put(flash, "ImageLabel", "Ink1", { 635.52 * -0.18, 308.16 * -0.24, 635.52 * 1.36, 308.16 * 1.48 }, { Visible = false })
	put(flash, "ImageLabel", "Ink2", { 635.52 * -0.18, 308.16 * -0.24, 635.52 * 1.36, 308.16 * 1.48 }, { Visible = false })
	local box = put(pop, "ImageLabel", "Box", { -12.5, 59.32, 661, 334 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("212121") })
	box:SetAttribute("Panel", Rect.new(12.5, 8.68, 648.02, 316.84))
	local close = put(pop, "ImageButton", "CloseBtn", { 576.5, 7.5, 120, 120 }, { AutoButtonColor = false, Selectable = true })
	put(close, "UIScale", "Pose")
	put(close, "ImageLabel", "Splat", { 60 - 58.841, 60 - 57.68, 117.682, 115.359 }, {
		ImageColor3 = Color3.fromHex("f34949"),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromHex("f34949"),
		Rotation = -10.407,
	})
	put(close, "TextLabel", "X", { 40.65, 39.55, 40, 40.4 }, { Text = "X" })
	put(pop, "TextLabel", "Title", { 77.5, 83.9, 500, 46.2 }, { Text = "Koi Crate" })
	put(pop, "ImageLabel", "Art", { 253, 141, 147.84, 144.96 }, { ScaleType = Enum.ScaleType.Fit, BackgroundTransparency = 0.6 })
	local artView = put(pop, "Frame", "ArtView", { 253, 141, 147.84, 144.96 }, { Visible = false })
	artView:SetAttribute("SkinBox", Rect.new(-80, -2, 228, 104))
	artView:SetAttribute("TitleBox", Rect.new(-70, 0, 218, 96))
	put(pop, "TextLabel", "Owned", { 267.5, 238.8, 120, 40.4 }, { Text = "x7", TextColor3 = Color3.fromHex("cfcfcf") })
	put(pop, "TextLabel", "Rarity", { 137.5, 245.9, 380, 31.2 }, { Visible = false, Text = "Legendary \u{00B7} Ink Burst Rifle", TextColor3 = Color3.fromHex("f58f01") })
	local desc = put(pop, "Frame", "Desc", { 56, 297.48, 159, 50 }, { Visible = false })
	put(desc, "ImageLabel", "Bg", { -1, -1, 161, 52 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("2e2e2e") })
	put(desc, "TextLabel", "Line1", { 4, 7.25, 151, 18.5 }, { Text = "Doubles coins", TextColor3 = Color3.fromHex("cfcfcf") })
	put(desc, "TextLabel", "Line2", { 4, 24.25, 151, 18.5 }, { Text = "30 min each use", TextColor3 = Color3.fromHex("cfcfcf") })
	-- (hidden; only with InventoryMotion.Pages.Contents = true) the 11-04 CONTENTS toggle and its odds list
	local list = put(pop, "Frame", "List", { 44, 140, 548, 144 }, { Visible = false })
	for j = 1, 5 do
		local row = put(list, "Frame", "Row" .. j, { 0, (j - 1) * 29.5, 548, 26 })
		put(row, "Frame", "Bar", { 0, 2, 7, 22 }, { BackgroundTransparency = 0, BackgroundColor3 = WHITE })
		put(row, "TextLabel", "Tier", { 18, 1.45, 150, 23.1 }, { Text = "LEGENDARY", TextXAlignment = Enum.TextXAlignment.Left })
		put(row, "TextLabel", "Skins", { 172, 4.25, 190, 18.5 }, { Text = "2 skins \u{00B7} 0 owned", TextColor3 = Color3.fromHex("cfcfcf"), TextXAlignment = Enum.TextXAlignment.Left })
		local track = put(row, "Frame", "Track", { 362, 8, 118, 10 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("2e2e2e"), ClipsDescendants = true })
		put(track, "Frame", "Fill", { 0, 0, 118, 10 }, { BackgroundTransparency = 0, BackgroundColor3 = WHITE })
		put(row, "TextLabel", "Chance", { 486, 1.45, 62, 23.1 }, { Text = "6%", TextXAlignment = Enum.TextXAlignment.Right })
	end
	local blueSplat = { -6.205 - 30.156, 30.544 - 28.589, 60.312, 57.177, 28.992 }
	local contents = button(put, pop, "ContentsBtn", { 56, 297.48, 159, 50 }, Color3.fromHex("5ab2ff"), "CONTENTS", { Texture = true, Splat = blueSplat })
	contents.Visible = false
	for j, x in { 167.5, 266.5, 365.5 } do
		button(put, pop, "Open" .. j, { x, 297.48, 75, 50 }, GREEN, ({ "x1", "x5", "x10" })[j], {
			Texture = true,
			Spinner = true,
			Splat = { -9.161 - 40.667, 27.839 - 39.864, 81.333, 79.727, 30.503 },
		})
	end
	-- the skin / title state (2001:340): INSPECT (or PREVIEW) and EQUIP, 159 each, 64 apart, centred on Box x 304
	local inspect = button(put, pop, "InspectBtn", { 113, 297.48, 159, 50 }, Color3.fromHex("5ab2ff"), "INSPECT", { Texture = true, Splat = blueSplat })
	inspect.Visible = false
	local equip = button(put, pop, "EquipBtn", { 336, 297.48, 159, 50 }, GREEN, "EQUIP", { Texture = true, Splat = blueSplat })
	equip.Visible = false
	put(pop, "TextLabel", "Notice", { 40, 350.5, 555.52, 20.8 }, { Visible = false, Text = "", TextColor3 = Color3.fromHex("cfcfcf") })

	-- the empty state (1643:49 as edited 11-11): one line + SHOP, NO title
	local empty = put(board, "Frame", "Empty", { 606, 424, 754, 190 }, { Visible = false })
	put(empty, "TextLabel", "Sub", { 0, 33.75, 754, 29 }, { Text = "Open crates and play Missions to fill it", TextColor3 = Color3.fromHex("ffe3e3") })
	button(put, empty, "ShopBtn", { 754 / 2 - 99.4, 86.25, 198.8, 62.5 }, GREEN, "SHOP")

	put(board, "Frame", "FlyLayer", { 0, 0, 1920, 1080 })
	local ring = put(board, "Frame", "FocusRing", { 0, 0, 100, 100 }, { Visible = false })
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Thickness = 4
	stroke.Parent = ring

	-- the parts the binder clones
	local templates = put(pages, "Frame", "Templates", { 0, 0, 1920, 1080 }, { Visible = false })
	local card = put(templates, "ImageButton", "Card", { 439.4, 148, 194.4, 241.2 }, { AutoButtonColor = false, Selectable = true })
	for _, rarity in RARITIES do
		card:SetAttribute("Body_" .. rarity, "")
		card:SetAttribute("Sel_" .. rarity, "")
	end
	put(card, "UIScale", "Pose")
	put(card, "ImageLabel", "Body", { -20, -20, 240, 290 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("f58f01") })
	local selected = put(card, "ImageLabel", "SelectedArt", { -20, -20, 240, 290 }, { ImageTransparency = 1 })
	put(selected, "UIScale", "SelPose")
	put(card, "Frame", "Shine", { 5.3, 5.3, 183.8, 230.6 }, { ClipsDescendants = true })
	put(card, "ImageLabel", "Item", { 43.9, 69.1, 106.4, 104.4 }, { ScaleType = Enum.ScaleType.Fit })
	put(card, "Frame", "ItemWide", { 10, 72, 174.4, 100 })
	put(card, "TextLabel", "ItemName", { 9, 182.65, 176.4, 17.1 }, { Text = "Koi Crate", TextWrapped = true })
	put(card, "TextLabel", "Subtitle", { 9, 200.4, 176.4, 12.6 }, { Text = "Weapon Skin Crate", TextColor3 = Color3.fromHex("cfcfcf") })
	-- the count (centre on the card's top-left corner): the green splat, the clip with its two labels (E6)
	local countF = put(card, "Frame", "Count", { 2.88 - 40, 2.88 - 40, 80, 80 })
	put(countF, "ImageLabel", "Splat", { 40 - 31.38, 40 - 30.765, 62.76, 61.53 }, {
		ImageColor3 = GREEN,
		BackgroundTransparency = 0,
		BackgroundColor3 = GREEN,
		Rotation = -10.41,
	})
	local countClip = put(countF, "Frame", "Clip", { 0, 24, 80, 32 }, { ClipsDescendants = true })
	put(countClip, "TextLabel", "LabelA", { 0, 3.55, 80, 24.9 }, { Text = "x7" })
	put(countClip, "TextLabel", "LabelB", { 0, 3.55, 80, 24.9 }, { Text = "", TextTransparency = 1 })
	put(templates, "ImageLabel", "Well", { 439.4, 148, 194.4, 241.2 }, {
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 0.84,
		BackgroundTransparency = 0.84,
		BackgroundColor3 = Color3.new(0, 0, 0),
	})

	return gui
end

return table.freeze(InventoryPagesStandIn)
