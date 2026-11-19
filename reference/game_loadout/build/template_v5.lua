-- GameLoadout (2026-11-08): builds the runtime template StarterGui.UI.Drafts.EquipScreen_V5 from a clone of the Figma
-- import Drafts.EquipScreen_GameLoadoutImport (InkShot 1848:98, reference/game_loadout_figma_export). Bound by
-- EquipController.EquipViewV5 (Version "GameLoadout").
--
--   Screen > Board > Content
--     Title { MapName, Subtitle } + UIScale Phone
--     Slots { Glow, SlotLabel { SlotType, Status }, Slot1-4 { Base, Border, Panel, Render, Key } } + UIScale Phone
--     List                                   empty: the binder lays copies of Templates.Card in it
--     Random { Group { Panel, SplatLeft, SplatRight, Label, Hit } + UIScale Pose } + UIScale Phone
--     Toast { Bar, Label } + UIScale Phone   the old screen's toast
--     Templates (hidden) { Card { Normal, Selected, Render, Title, Lock } }
--       Normal / Selected { RaritiesBackground { 5 tiers }, RaritiesMain { 5 tiers }, Shade, Texture }
-- Every GuiObject keeps AnchorPoint 0.5, 0.5. Refuses to overwrite an existing EquipScreen_V5.
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")

local UI = game:GetService("StarterGui").UI
local Drafts = UI.Drafts
local SOURCE = Drafts:FindFirstChild("EquipScreen_GameLoadoutImport")
assert(SOURCE ~= nil, "the import Drafts.EquipScreen_GameLoadoutImport is missing")
assert(Drafts:FindFirstChild("EquipScreen_V5") == nil, "Drafts.EquipScreen_V5 exists: rename it _old first")
local LIVE = UI:FindFirstChild("EquipScreen")
assert(LIVE ~= nil and LIVE:GetAttribute("Version") == "LoadoutSelectNew", "the live screen is not LoadoutSelectNew")

local KIT = { Padlock = "rbxassetid://103792645474144", Coin = "rbxassetid://117159179392416" }
local W, H = 1920, 1080
local LIST_W, LIST_H, LIST_TOP = 1400, 640, 229
local CARD = 175

local function frame(name, pos, size, z, parent)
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

local function picture(name, image, pos, size, z, parent)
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

local function uiScale(name, parent)
	local s = Instance.new("UIScale")
	s.Name = name
	s.Scale = 1
	s.Parent = parent
	return s
end

local CENTRE, FULL = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)

local function build()
	local gui = SOURCE:Clone()
	gui.Name = "EquipScreen_V5"
	for name in gui:GetAttributes() do
		if name ~= "DesignWidth" and name ~= "DesignHeight" then
			gui:SetAttribute(name, nil)
		end
	end
	gui:SetAttribute("Version", "GameLoadout")
	gui:SetAttribute("ShowLocked", false)
	gui:SetAttribute("Figma", "1848:98 GameLoadout (import Drafts.EquipScreen_GameLoadoutImport)")
	gui:SetAttribute("Note", "GameLoadout from Figma 1848:98 (reference/game_loadout/build/CHANGES.md); bound by EquipController.EquipViewV5")
	gui:SetAttribute("ShowLockedNote", "true = also list the shop's items the player does not own, shaded with a padlock and price (the 10-27 rule)")
	gui.Enabled = false
	gui.IgnoreGuiInset = LIVE.IgnoreGuiInset
	gui.ScreenInsets = LIVE.ScreenInsets
	gui.ResetOnSpawn = LIVE.ResetOnSpawn
	gui.ZIndexBehavior = LIVE.ZIndexBehavior
	gui.DisplayOrder = LIVE.DisplayOrder

	local board = gui.Screen.Board
	local content = frame("Content", CENTRE, FULL, 1, board)
	for _, name in { "Title", "Slots", "List", "Random" } do
		local part = board:FindFirstChild(name)
		assert(part ~= nil, "import is missing Board." .. name)
		part.Parent = content
	end
	content.Title.ZIndex = 1
	content.Slots.ZIndex = 2
	content.List.ZIndex = 3
	content.Random.ZIndex = 4
	uiScale("Phone", content.Title)
	uiScale("Phone", content.Slots)
	uiScale("Phone", content.Random)

	-- slots: all four carry both looks; the binder shows the selected one on the slot being picked
	local slots = content.Slots
	local slot1, slot2 = slots.Slot1, slots.Slot2
	local base = slot2.Base:Clone()
	local border, panel = slot1.Border:Clone(), slot1.Panel:Clone()
	local stroke = Instance.new("UIStroke")
	stroke.Name = "HoverOutline"
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 2.5
	stroke:SetAttribute("BaseThickness", 2.5)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = false
	stroke.Parent = base
	for i = 1, 4 do
		local slot = slots["Slot" .. i]
		for _, name in { "Base", "Border", "Panel" } do
			local old = slot:FindFirstChild(name)
			if old ~= nil then
				old:Destroy()
			end
		end
		local b = base:Clone()
		b.Position, b.Size, b.ZIndex = CENTRE, FULL, 1
		b.Visible = i ~= 1
		b.Parent = slot
		local d = border:Clone()
		d.ZIndex = 2
		d.Visible = i == 1
		d.Parent = slot
		local p = panel:Clone()
		p.ZIndex = 3
		p.Visible = i == 1
		p.Parent = slot
		local render = slot:FindFirstChild("Icon")
		assert(render ~= nil, "Slot" .. i .. " has no Icon")
		render.Name = "Render"
		render.Image = ""
		render.ScaleType = Enum.ScaleType.Fit
		render.Position, render.Size = CENTRE, FULL
		render.ZIndex = 4
		render.Visible = false
		local key = slot:FindFirstChild("Key")
		assert(key ~= nil, "Slot" .. i .. " has no Key")
		key.ZIndex = 5
		if i == 1 then
			key.Position, key.Size = UDim2.fromScale(0.864, 0.2), UDim2.fromScale(0.12, 0.14)
		else
			key.Position, key.Size = UDim2.fromScale(0.924, 0.157), UDim2.fromScale(0.147, 0.191)
		end
	end
	-- the selected slot's words grow to the left (Secondary is wider than Primary; the slot is on their right)
	local label = slots.SlotLabel
	for _, name in { "SlotType", "Status" } do
		local t = label[name]
		t.TextXAlignment = Enum.TextXAlignment.Right
		t.Position = UDim2.fromScale(18.3 / 73.3, t.Position.Y.Scale)
		t.Size = UDim2.fromScale(110 / 73.3, t.Size.Y.Scale)
		t:SetAttribute("BaseSize", nil)
	end

	-- the list: runtime cards from one template (the user's normal + hover cards as two layers)
	local list = content.List
	list.Position = UDim2.fromScale(960.5 / W, (LIST_TOP + LIST_H / 2) / H)
	list.Size = UDim2.fromScale(LIST_W / W, LIST_H / H)
	local templates = frame("Templates", list.Position, list.Size, 9, content)
	templates.Visible = false
	local card, hover = list.Card1, list.Card2
	card.Name = "Card"
	card.Position = CENTRE
	card.Size = UDim2.fromScale(CARD / LIST_W, CARD / LIST_H)
	card.ZIndex = 1
	card.Parent = templates
	local normal = frame("Normal", CENTRE, FULL, 1, card)
	local selected = frame("Selected", CENTRE, FULL, 1, card)
	selected.Visible = false
	for _, name in { "RaritiesBackground", "RaritiesMain", "Shade", "Texture" } do
		card[name].Parent = normal
		hover[name].Parent = selected
	end
	local render = card.Render
	render.Image = ""
	render.ScaleType = Enum.ScaleType.Fit
	render.ZIndex = 2
	local title = card:FindFirstChild("Name")
	assert(title ~= nil, "Card1 has no Name")
	title.Name = "Title"
	title.ZIndex = 3
	for _, child in title:GetChildren() do
		if child:IsA("TextLabel") then
			child.Text = "ITEM"
		end
	end

	-- the lock (only when the gui attribute ShowLocked is on): shade, padlock, coin + price
	local lock = frame("Lock", CENTRE, FULL, 4, card)
	lock.Visible = false
	local shade = frame("Shade", CENTRE, UDim2.fromScale(165 / CARD, 165 / CARD), 1, lock)
	shade.BackgroundColor3 = Color3.fromHex("#0A0D14")
	shade.BackgroundTransparency = 0.5
	picture("Padlock", KIT.Padlock, UDim2.fromScale(0.5, 62 / CARD), UDim2.fromScale(40 / CARD, 48 / CARD), 2, lock)
	local price = frame("Price", UDim2.fromScale(0.5, 106 / CARD), UDim2.fromScale(98 / CARD, 30 / CARD), 3, lock)
	picture("Coin", KIT.Coin, UDim2.fromScale(15 / 98, 0.5), UDim2.fromScale(30 / 98, 1), 1, price)
	local amount = Instance.new("TextLabel")
	amount.Name = "Amount"
	amount.AnchorPoint = Vector2.new(0.5, 0.5)
	amount.BackgroundTransparency = 1
	amount.Position = UDim2.fromScale((34 + 32) / 98, 0.5)
	amount.Size = UDim2.fromScale(64 / 98, 26 / 30)
	amount.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	amount.Text = "3,500"
	amount.TextColor3 = Color3.new(1, 1, 1)
	amount.TextXAlignment = Enum.TextXAlignment.Left
	amount.TextScaled = true
	amount.ZIndex = 2
	amount:SetAttribute("FitLine", true)
	local outline = Instance.new("UIStroke")
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Color = Color3.fromHex("#291A05")
	outline.Thickness = 2
	outline:SetAttribute("BaseThickness", 2)
	outline.Parent = amount
	amount.Parent = price

	for _, child in list:GetChildren() do
		child:Destroy() -- Card2's leftovers: the list is laid out at runtime
	end

	-- RANDOM: one group the hover scales; the splats wait hidden; the hit area is the white panel only
	local random = content.Random
	local group = frame("Group", CENTRE, FULL, 1, random)
	for _, name in { "Panel", "SplatLeft", "SplatRight", "Label" } do
		random[name].Parent = group
	end
	uiScale("Pose", group)
	group.SplatLeft.Visible = false
	group.SplatRight.Visible = false
	local hit = Instance.new("ImageButton")
	hit.Name = "Hit"
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	hit.BackgroundTransparency = 1
	hit.BorderSizePixel = 0
	hit.Image = ""
	hit.AutoButtonColor = false
	hit.Position = group.Panel.Position
	hit.Size = group.Panel.Size
	hit.ZIndex = 10
	hit.Parent = group

	-- the toast: the old screen's bar, between the cards and RANDOM
	local toast = LIVE.Screen.Board.Content.Toast:Clone()
	toast.Position = UDim2.fromScale(960.5 / W, 850 / H)
	toast.Size = UDim2.fromScale(460 / W, 46 / H)
	toast.ZIndex = 5
	toast.Visible = false
	toast.Parent = content
	uiScale("Phone", toast)

	local off, offsets, count = 0, 0, 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			count += 1
			if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				off += 1
			end
			local p, s = d.Position, d.Size
			if p.X.Offset ~= 0 or p.Y.Offset ~= 0 or s.X.Offset ~= 0 or s.Y.Offset ~= 0 then
				offsets += 1
			end
		end
	end
	assert(off == 0, "anchors not 0.5, 0.5: " .. off)
	assert(offsets == 0, "offset positions/sizes: " .. offsets)
	gui.Parent = Drafts
	return string.format("built Drafts.EquipScreen_V5: %d GuiObjects, anchors not 0.5: %d, offsets %d, attrs %s", count, off, offsets,
		HttpService:JSONEncode(gui:GetAttributes()))
end

local recording = ChangeHistoryService:TryBeginRecording("GameLoadout template")
local ok, result = pcall(build)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(result, 0)
end
return result