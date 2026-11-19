-- LoadoutSelect v2 (2026-10-27): builds the runtime template StarterGui.UI.Drafts.EquipScreen_V4 from a clone of the
-- Figma import Drafts.EquipScreen_LoadoutSelectNewImport (InkShot 1319:24, reference/loadout_select_v2_figma_export).
-- Plan: reference/loadout_select_v2/PLAN.md §9 step 2. Bound by EquipController.EquipViewV4 (Version "LoadoutSelectNew").
--
--   Screen > Board > Content (+ UIScale "Phone": the whole screen x1.25 on phones, D12)
--     Header { Bar, Label }                    the import's
--     Slots { Slot1-4 { Base, Render } }       Render = the item picture (added; guns turned up-right, D2)
--     Stroke                                   the import's white 12 px stroke
--     List                                     empty: the binder lays copies of Templates.Card in it
--     Toast { Bar, Label }                     the header's bar look, 46 px (the picking frame 1319:102)
--     Templates (hidden) { Card }              one card, recoloured per rarity by the binder (D3, PLAN §6):
--       Card { Body { Bottom, Pattern, Lightning, Shine },     the normal card (white kit art + UIGradients)
--              Sel { WhiteFrame, Fill, Bottom, Pattern, Lightning, Shine },   the Selected look (D10, D15)
--              Render, Title { Shadow, Text }, Lock { Shade, Padlock, Price { Coin, Amount } } }   (D9)
-- Every GuiObject keeps AnchorPoint 0.5, 0.5. Refuses to overwrite an existing EquipScreen_V4.
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")

local UI = game:GetService("StarterGui").UI
local Drafts = UI.Drafts
local SOURCE = Drafts:FindFirstChild("EquipScreen_LoadoutSelectNewImport")
assert(SOURCE ~= nil, "the import Drafts.EquipScreen_LoadoutSelectNewImport is missing")
assert(Drafts:FindFirstChild("EquipScreen_V4") == nil, "Drafts.EquipScreen_V4 exists: rename it _old first")
local LIVE = UI:FindFirstChild("EquipScreen")

local KIT = {
	Bottom = "rbxassetid://135815244464754",
	NormPattern = "rbxassetid://126165810137132",
	SelFill = "rbxassetid://107095682141981",
	SelBottom = "rbxassetid://80097885247510",
	SelPattern = "rbxassetid://91862340561030",
	SelLightning = "rbxassetid://85345548961046",
	SelShine = "rbxassetid://89021548534130",
	Padlock = "rbxassetid://103792645474144",
	Coin = "rbxassetid://117159179392416",
}
local W, H = 1920, 1080

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

-- the Common card (the user's grey Golden card) as the template's resting colours; the binder recolours per tier
local function gradient(parent: Instance, colors: { { number | string } }, transparency: { { number } }?): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	local keys = {}
	for _, k in colors do
		table.insert(keys, ColorSequenceKeypoint.new(k[1] :: number, hex(k[2] :: string)))
	end
	g.Color = ColorSequence.new(keys)
	if transparency ~= nil then
		local t = {}
		for _, k in transparency do
			table.insert(t, NumberSequenceKeypoint.new(k[1], k[2]))
		end
		g.Transparency = NumberSequence.new(t)
	end
	g.Parent = parent
	return g
end
local COMMON = {
	Body = { { 0, "#FFFFFF" }, { 0.6, "#D2D2D2" }, { 1, "#D2D2D2" } },
	Bottom = { { 0, "#DDDDDD" }, { 0.45, "#A6A6A6" }, { 1, "#505050" } },
	Pattern = { { 0, "#CACACA" }, { 0.6, "#B9B9B9" }, { 0.66, "#FFFFFF" }, { 1, "#FFFFFF" } },
	PatternT = { { 0, 0.68 }, { 0.6, 0.68 }, { 0.66, 0.86 }, { 1, 0.9 } },
	Lightning = "#737373",
}

local function picture(name: string, image: string, pos: UDim2, size: UDim2, z: number, parent: Instance): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name = name
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Image = image
	l.ScaleType = Enum.ScaleType.Stretch
	l.Position = pos
	l.Size = size
	l.ZIndex = z
	l.Parent = parent
	return l
end

local function frame(name: string, pos: UDim2, size: UDim2, z: number, parent: Instance): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Position = pos
	f.Size = size
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function build(): string
	local gui = SOURCE:Clone()
	gui.Name = "EquipScreen_V4"
	for name in gui:GetAttributes() do
		if name ~= "DesignWidth" and name ~= "DesignHeight" then
			gui:SetAttribute(name, nil)
		end
	end
	gui:SetAttribute("Version", "LoadoutSelectNew")
	gui:SetAttribute("Figma", "1319:24 LoadoutSelectNew (import Drafts.EquipScreen_LoadoutSelectNewImport)")
	gui:SetAttribute("Note", "LoadoutSelect v2 from Figma 1319:24 (reference/loadout_select_v2/PLAN.md); bound by "
		.. "EquipController.EquipViewV4; built by reference/loadout_select_v2/build/template_v4.lua")
	gui:SetAttribute("PhoneNote", "Phones (gui under 500 px tall): Screen.Board.Content.Phone scales the whole screen x1.25 (D12)")
	gui.Enabled = false
	if LIVE ~= nil then
		gui.IgnoreGuiInset = LIVE.IgnoreGuiInset
		gui.ScreenInsets = LIVE.ScreenInsets
		gui.ResetOnSpawn = LIVE.ResetOnSpawn
		gui.ZIndexBehavior = LIVE.ZIndexBehavior
		gui.DisplayOrder = LIVE.DisplayOrder
	end

	local board = gui.Screen.Board
	local content = frame("Content", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 1, board)
	local phone = Instance.new("UIScale")
	phone.Name = "Phone"
	phone.Scale = 1
	phone.Parent = content
	for _, name in { "Header", "Slots", "Stroke", "List" } do
		local part = board:FindFirstChild(name)
		assert(part ~= nil, "import is missing Board." .. name)
		part.Parent = content
	end

	-- slots: a picture holder each (filled by the binder)
	for i = 1, 4 do
		local slot = content.Slots["Slot" .. i]
		local render = picture("Render", "", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 2, slot)
		render.ScaleType = Enum.ScaleType.Fit
		render.Visible = false
	end

	-- the card template, from the user's grey Golden card (Card1) plus the Selected card's white frame (Card3)
	local list = content.List
	local templates = frame("Templates", list.Position, list.Size, 9, content)
	templates.Visible = false
	local card = list.Card1
	card.Name = "Card"
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Parent = templates
	card.ZIndex = 1
	local body = card.Body
	body.ZIndex = 1
	body.Bottom.Image = KIT.Bottom
	gradient(body.Bottom, COMMON.Bottom)
	body.Pattern.Image = KIT.NormPattern
	gradient(body.Pattern, COMMON.Pattern, COMMON.PatternT)
	body.Lightning.ImageColor3 = hex(COMMON.Lightning)
	local render = card.Render
	render.Image = ""
	render.ScaleType = Enum.ScaleType.Fit
	render.ZIndex = 2
	card.Title.ZIndex = 3
	for _, label in card.Title:GetChildren() do
		if label:IsA("TextLabel") then
			label.Text = "ITEM"
		end
	end

	local selected = list.Card3
	local sel = frame("Sel", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 1, card)
	sel.Visible = false
	local white = selected.WhiteFrame
	white.ZIndex = 1
	white.Parent = sel
	local panelPos, panelSize = selected.Panel.Position, selected.Panel.Size
	gradient(picture("Fill", KIT.SelFill, panelPos, panelSize, 2, sel), COMMON.Body)
	gradient(picture("Bottom", KIT.SelBottom, panelPos, panelSize, 3, sel), COMMON.Bottom)
	gradient(picture("Pattern", KIT.SelPattern, panelPos, panelSize, 4, sel), COMMON.Pattern, COMMON.PatternT)
	picture("Lightning", KIT.SelLightning, panelPos, panelSize, 5, sel).ImageColor3 = hex(COMMON.Lightning)
	picture("Shine", KIT.SelShine, panelPos, panelSize, 6, sel)
	sel:SetAttribute("TitleY", selected.Title.Position.Y.Scale) -- the Selected look's title sits a little higher

	-- the lock (the after-death frame's Funny Guy, 1319:157): shade over the body, padlock, coin + price (D9)
	local lock = frame("Lock", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), 4, card)
	lock.Visible = false
	local shade = frame("Shade", body.Position, body.Size, 1, lock)
	shade.BackgroundColor3 = hex("#0A0D14")
	shade.BackgroundTransparency = 0.5
	picture("Padlock", KIT.Padlock, UDim2.fromScale(62.5 / 125, 44 / 125), UDim2.fromScale(28 / 125, 34 / 125), 2, lock)
	local price = frame("Price", UDim2.fromScale(62.5 / 125, 76.5 / 125), UDim2.fromScale(70 / 125, 22 / 125), 3, lock)
	picture("Coin", KIT.Coin, UDim2.fromScale(11 / 70, 0.5), UDim2.fromScale(22 / 70, 1), 1, price)
	local amount = Instance.new("TextLabel")
	amount.Name = "Amount"
	amount.AnchorPoint = Vector2.new(0.5, 0.5)
	amount.BackgroundTransparency = 1
	amount.Position = UDim2.fromScale((24 + 23) / 70, 0.5)
	amount.Size = UDim2.fromScale(46 / 70, 19 / 22)
	amount.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	amount.Text = "3,500"
	amount.TextColor3 = Color3.new(1, 1, 1)
	amount.TextXAlignment = Enum.TextXAlignment.Left
	amount.TextWrapped = false
	amount.TextScaled = true
	amount.ZIndex = 2
	amount:SetAttribute("FitLine", true)
	local outline = Instance.new("UIStroke")
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Color = hex("#291A05")
	outline.Thickness = 2
	outline:SetAttribute("BaseThickness", 2)
	outline.Parent = amount
	amount.Parent = price

	for _, child in list:GetChildren() do
		child:Destroy() -- Card2-5 and the rest of Card3: the list is laid out at runtime
	end

	-- the toast (the picking frame's "Pick your utility first", 1319:153): the header's bar, 46 px tall
	local toast = frame("Toast", UDim2.fromScale(0.5, 611 / H), UDim2.fromScale(460 / W, 46 / H), 8, content)
	toast.Visible = false
	local bar = content.Header.Bar:Clone()
	bar.Parent = toast
	local label = content.Header.Label:Clone()
	label.Size = UDim2.fromScale(1, 28.8 / 46)
	label.Position = UDim2.fromScale(0.5, 0.48)
	label.Text = "Pick your primary first"
	label:SetAttribute("BaseSize", nil)
	label.Parent = toast

	-- ZIndex order inside Content: header, slots, stroke over the slots, list, toast
	content.Header.ZIndex = 1
	content.Slots.ZIndex = 2
	content.Stroke.ZIndex = 3
	list.ZIndex = 4

	local off = 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			off += 1
		end
	end
	assert(off == 0, "anchors not 0.5, 0.5: " .. off)
	gui.Parent = Drafts
	local count = 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			count += 1
		end
	end
	return string.format("built Drafts.EquipScreen_V4: %d GuiObjects, anchors not 0.5: %d, attrs %s", count, off,
		HttpService:JSONEncode(gui:GetAttributes()))
end

local recording = ChangeHistoryService:TryBeginRecording("LoadoutSelect v2 template")
local ok, result = pcall(build)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(result, 0)
end
return result
