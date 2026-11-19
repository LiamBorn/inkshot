--!strict
--[[
	InventoryController.InventoryFinalStandIn — a code-built stand-in of the FinalInventory template (build contract
	reference/final_inventory/build/CONTRACT.md §3; record reference/final_inventory/build/binder/CHANGES.md), so the
	binder (InventoryScreenFinal) and the specs can bind and drive every flow before / without the real import
	(StarterGui.UI.Drafts.InventoryScreen_Final). Same names, same tree, the Figma boxes (board px of the 1920 x 1080
	board, converted to Scale), AnchorPoint 0.5, 0.5 on every GuiObject; plain shapes instead of the pictures.

	InventoryFinalStandIn.build(opts?) -> ScreenGui   an "InventoryScreen" ScreenGui (not parented) holding
	    Screen (a dummy of the 10-14 look, visible), Minimal (a dummy of the Lobby Minimal look, hidden) and Final (the §3
	    tree, hidden). opts: { Name = "InventoryScreen", Look = "Final" (the ScreenGui attribute; false = none),
	    Enabled = true, Visible = false (Final's Visible) }
	InventoryFinalStandIn.Version = "InventoryFinalStandIn" (Final's attribute StandIn)
	Nothing runs by itself; nothing yields. Owner: FinalInventory build, inv-binder session (2026-11-04).
]]

local InventoryFinalStandIn = {}

InventoryFinalStandIn.Version = "InventoryFinalStandIn"

local WHITE = Color3.new(1, 1, 1)
local GREEN = Color3.fromHex("49f365")
local FONT = Enum.Font.FredokaOne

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

function InventoryFinalStandIn.build(opts: { [string]: any }?): ScreenGui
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
		gui:SetAttribute("Look", o.Look or "Final")
	end
	setSize(gui, 1920, 1080)
	-- the other looks (dummies: the binder only hides / shows them)
	put(gui, "Frame", "Screen", { 0, 0, 1920, 1080 }, { Visible = true })
	put(gui, "Frame", "Minimal", { 0, 0, 1920, 1080 }, { Visible = false })

	local final = put(gui, "Frame", "Final", { 0, 0, 1920, 1080 }, { Visible = o.Visible == true })
	final:SetAttribute("Version", "InventoryFinal")
	final:SetAttribute("Figma", "1606:1144 FInalInventory")
	final:SetAttribute("DesignWidth", 1920)
	final:SetAttribute("DesignHeight", 1080)
	final:SetAttribute("StandIn", InventoryFinalStandIn.Version)

	local bg = put(final, "Frame", "Background", { -960, -540, 3840, 2160 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("ff5c5c") })
	put(bg, "ImageLabel", "Pattern", { 0, 0, 3840, 2160 }, { ImageTransparency = 0.85 })

	local board = put(final, "Frame", "Board", { 0, 0, 1920, 1080 })
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1920 / 1080
	aspect.Parent = board

	-- the corner splats (Figma centres 1700,213 / 820,913 / 262,896; Roblox Rotation = -Figma)
	local behind = put(board, "Frame", "SplatsBehind", { 0, 0, 1920, 1080 })
	for _, s in {
		{ "TopRight", 1700, 213, 120, 120, 12 },
		{ "BottomRight", 820, 913, 159, 150, 10 },
		{ "BottomLeft", 262, 896, 130, 130, -18 },
	} do
		put(behind, "ImageLabel", s[1] :: string, { (s[2] :: number) - (s[4] :: number) / 2, (s[3] :: number) - (s[5] :: number) / 2, s[4] :: number, s[5] :: number }, {
			ImageColor3 = GREEN,
			BackgroundTransparency = 0.3,
			BackgroundColor3 = GREEN,
			Rotation = -(s[6] :: number),
		})
	end

	put(board, "ScrollingFrame", "Grid", { 190, 135, 1540, 820 }, {
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		ScrollingEnabled = false,
		ClipsDescendants = true,
		Selectable = false,
		ElasticBehavior = Enum.ElasticBehavior.Never,
	})

	-- BACK (Left wraps it; pinned to the left edge on wide screens)
	local left = put(board, "Frame", "Left", { 17, 970, 265.29, 83.47 })
	button(put, left, "BackBtn", { 0, 0, 265.29, 83.47 }, Color3.fromHex("ff3d5e"), "BACK")

	-- coins and gems (Right wraps both): holder, icon, amount, "+", the "+N" a refund raises (the template's boxes)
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

	-- the crate pop-up (CrateOpening, 656, 327, 704 x 376.16): the dark panel (the Box px origin) at (0, 68) inside it
	local pop = put(board, "Frame", "Popup", { 656, 327, 704, 376.16 }, { Visible = false })
	put(pop, "UIScale", "Pose")
	local flash = put(pop, "Frame", "Flash", { 0, 68, 635.52, 308.16 })
	put(flash, "ImageLabel", "Ink1", { 635.52 * -0.18, 308.16 * -0.24, 635.52 * 1.36, 308.16 * 1.48 }, { Visible = false })
	put(flash, "ImageLabel", "Ink2", { 635.52 * -0.18, 308.16 * -0.24, 635.52 * 1.36, 308.16 * 1.48 }, { Visible = false })
	local box = put(pop, "ImageLabel", "Box", { -12.5, 59.32, 661, 334 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("212121") })
	box:SetAttribute("Panel", Rect.new(12.5, 8.68, 648.02, 316.84))
	put(pop, "ImageLabel", "BorderSplat", { 8 - 52, 68 + 295 - 52, 104, 104 }, { ImageColor3 = GREEN, BackgroundTransparency = 0.3, BackgroundColor3 = GREEN, Rotation = 40 })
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
	put(pop, "TextLabel", "Owned", { 267.5, 238.8, 120, 40.4 }, { Text = "x7", TextColor3 = Color3.fromHex("cfcfcf") })
	local desc = put(pop, "Frame", "Desc", { 56, 297.48, 159, 50 }, { Visible = false })
	put(desc, "ImageLabel", "Bg", { -1, -1, 161, 52 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("2e2e2e") })
	put(desc, "TextLabel", "Line1", { 4, 7.25, 151, 18.5 }, { Text = "Doubles coins", TextColor3 = Color3.fromHex("cfcfcf") })
	put(desc, "TextLabel", "Line2", { 4, 24.25, 151, 18.5 }, { Text = "30 min each use", TextColor3 = Color3.fromHex("cfcfcf") })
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
	button(put, pop, "ContentsBtn", { 56, 297.48, 159, 50 }, Color3.fromHex("5ab2ff"), "CONTENTS", {
		Texture = true,
		Splat = { -6.205 - 30.156, 30.544 - 28.589, 60.312, 57.177, 28.992 },
	})
	for j, x in { 279, 378, 477 } do
		button(put, pop, "Open" .. j, { x, 297.48, 75, 50 }, GREEN, ({ "x1", "x5", "x10" })[j], {
			Texture = true,
			Spinner = true,
			Splat = { -9.161 - 40.667, 27.839 - 39.864, 81.333, 79.727, 30.503 },
		})
	end
	put(pop, "TextLabel", "Notice", { 40, 350.5, 555.52, 20.8 }, { Visible = false, Text = "", TextColor3 = Color3.fromHex("cfcfcf") })

	-- the empty state (D13)
	local empty = put(board, "Frame", "Empty", { 789.5, 424, 387, 182.5 }, { Visible = false })
	put(empty, "TextLabel", "Title", { 0, 1.25, 387, 53.1 }, { Text = "No crates yet" })
	put(empty, "TextLabel", "Sub", { -13.6, 68.15, 414.2, 27.7 }, { Text = "They'll be in the Shop when it opens", TextColor3 = Color3.fromHex("ffe3e3") })
	button(put, empty, "ShopBtn", { 94.13, 120, 198.75, 62.5 }, GREEN, "SHOP")

	put(board, "Frame", "FlyLayer", { 0, 0, 1920, 1080 })
	local ring = put(board, "Frame", "FocusRing", { 0, 0, 100, 100 }, { Visible = false })
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Thickness = 4
	stroke.Parent = ring

	-- the parts the binder clones
	local templates = put(final, "Frame", "Templates", { 0, 0, 1920, 1080 }, { Visible = false })
	local card = put(templates, "ImageButton", "Card", { 0, 0, 270, 335 }, { AutoButtonColor = false, Selectable = true })
	put(card, "UIScale", "Pose")
	put(card, "ImageLabel", "Lift", { -14, -6, 298, 361 }, { ImageTransparency = 1 })
	put(card, "ImageLabel", "Plate", { 0, 0, 270, 335 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("4d4d4d") })
	put(card, "ImageLabel", "Face", { 4, 4, 262, 327 }, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("e9e9e9") })
	local shade = put(card, "ImageLabel", "Shade", { 4, 4, 262, 327 }, { BackgroundTransparency = 0.4, BackgroundColor3 = Color3.fromHex("151515") })
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.87, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	gradient.Parent = shade
	put(card, "ImageLabel", "Texture", { 4 + 262 - 143, 4, 143, 144.5 }, { ImageTransparency = 1 })
	put(card, "ImageLabel", "Art", { 61, 96, 147.84, 144.96 }, { ScaleType = Enum.ScaleType.Fit })
	put(card, "TextLabel", "ItemName", { 10, 253.6, 250, 23.8 }, { Text = "Koi Crate" })
	put(card, "TextLabel", "Subtitle", { 10, 278.3, 250, 17.4 }, { Text = "Weapon Skin Crate", TextColor3 = Color3.fromHex("cfcfcf") })
	local count = put(card, "Frame", "Count", { -46, -46, 100, 100 })
	put(count, "ImageLabel", "Splat", { 50 - 43.586, 50 - 42.726, 87.172, 85.451 }, {
		ImageColor3 = GREEN,
		BackgroundTransparency = 0,
		BackgroundColor3 = GREEN,
		Rotation = -10.41,
	})
	put(count, "TextLabel", "Label", { 15.5, 35.55, 70, 28.9 }, { Text = "x1" })

	return gui
end

return table.freeze(InventoryFinalStandIn)
