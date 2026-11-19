-- template_v3.lua (2026-10-17, LoadoutSelect, ls-binder; reference/loadout_select/build/binder/CHANGES.md "Template
-- contract"): builds StarterGui.UI.Drafts.EquipScreen_V3, the runtime template EquipViewV3 binds, from a CLONE of the
-- lead's Figma import StarterGui.UI.Drafts.EquipScreen_LoadoutSelectImport (1014:147; the import is never edited).
--   * keeps the user's parts: Header (Map pill), Heading (Weapons / Abilities), the 3 slots (Render, Badge.Key, the
--     5-tier Names stack), the List box, the SPAWN button; the Slot1 Stroke becomes the one Content.Stroke
--   * regroups: Board > Content (the D9 respawn fit scales it) > FxBack, Header, Heading, Arrows, Slots { Weapons,
--     Abilities }, Stroke, List, SpawnBtn, Hint, BackBtn, Toast, PassTag, FxFront, Templates { Tile, Splat, Drip }
--   * C1: the rows centred on x 960; the tier frames of a Names stack share the Common frame's spot
--   * adds natively (PLAN §4): arrows + Q / E caps (C6), SOON tags (C5), check / white edge / padlock + coin price on
--     the tile (C3, C4), the hint line (C7, D16), Back + Backspace cap (C8), the pass tag (C10), a toast, the Epic /
--     Legendary shine label and the Legendary sparkles (M13), splat + drip templates (slime)
--   * phones: TouchPosition / TouchSize / TouchHidden on Content's children (D20)
-- Refuses to overwrite: with REBUILD = true an existing EquipScreen_V3 is renamed _old, rebuilt, checked, then the old
-- one is destroyed. Returns a summary (parts, anchors not 0.5, contract paths missing).
local REBUILD = true

local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")
local CHS = game:GetService("ChangeHistoryService")

local W, H = 1920, 1080
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local DARK = Color3.fromRGB(5, 7, 12)
local OUTLINE = Color3.fromRGB(10, 7, 18)
local SPLAT_ART = "rbxassetid://100490368720940" -- InkSplat.Art.Splats[1]
local PADLOCK = "rbxassetid://125345203976546" -- the Equip v2 tile's Lock
local COIN = "rbxassetid://98454709120077"
local SOON = {
	{ Name = "Rain Cloud", Image = "rbxassetid://91607049072825" },
	{ Name = "Splash", Image = "rbxassetid://77976707559129" },
}

local ui = StarterGui:FindFirstChild("UI")
assert(ui ~= nil, "no StarterGui.UI")
local drafts = ui:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")
local import = drafts:FindFirstChild("EquipScreen_LoadoutSelectImport")
assert(import ~= nil and import:IsA("ScreenGui"), "the import Drafts.EquipScreen_LoadoutSelectImport is missing")
local live = ui:FindFirstChild("EquipScreen")
local old = drafts:FindFirstChild("EquipScreen_V3")
if old ~= nil then
	assert(REBUILD, "Drafts.EquipScreen_V3 already exists (set REBUILD = true to replace it)")
end

------------------------------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------------------------------

local function px(x: number, y: number): UDim2 -- Content design px -> scale
	return UDim2.fromScale(x / W, y / H)
end

local function make(class: string, props: { [string]: any }, parent: Instance?): Instance
	local inst = Instance.new(class)
	if inst:IsA("GuiObject") then
		inst.AnchorPoint = Vector2.new(0.5, 0.5)
		inst.BorderSizePixel = 0
		if not props.BackgroundTransparency then
			inst.BackgroundTransparency = 1
		end
	end
	if inst:IsA("TextLabel") then
		inst.FontFace = FONT
		inst.TextColor3 = Color3.new(1, 1, 1)
		inst.TextWrapped = true -- (TextWrapped = false switches TextScaled off)
		inst.TextScaled = true
	end
	if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		inst.ScaleType = Enum.ScaleType.Fit
	end
	for k, v in props do
		(inst :: any)[k] = v
	end
	if parent ~= nil then
		inst.Parent = parent
	end
	return inst
end

local function corner(parent: Instance, radius: UDim)
	make("UICorner", { CornerRadius = radius }, parent)
end

local function stroke(parent: Instance, thickness: number, color: Color3, transparency: number?, contextual: boolean?)
	local s = make("UIStroke", {
		Thickness = thickness,
		Color = color,
		Transparency = transparency or 0,
		ApplyStrokeMode = if contextual then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, parent)
	s:SetAttribute("BaseThickness", thickness)
	return s
end

local function textWidth(text: string, size: number): number
	return TextService:GetTextSize(text, size, Enum.Font.FredokaOne, Vector2.new(10000, 10000)).X
end

-- a white key cap (C6 / C8 / D16): the mock-up's .kc (white -> #d9dde6, dark outline + a dark lip under it)
local function keycap(parent: Instance, name: string, text: string, centre: Vector2, size: Vector2, parentSize: Vector2, z: number)
	local lip = make("Frame", {
		Name = name .. "Lip",
		Position = UDim2.fromScale(centre.X / parentSize.X, (centre.Y + 3) / parentSize.Y),
		Size = UDim2.fromScale(size.X / parentSize.X, size.Y / parentSize.Y),
		BackgroundTransparency = 0,
		BackgroundColor3 = DARK,
		ZIndex = z,
	}, parent)
	corner(lip, UDim.new(0.24, 0))
	stroke(lip, 2, DARK)
	local cap = make("Frame", {
		Name = name,
		Position = UDim2.fromScale(centre.X / parentSize.X, centre.Y / parentSize.Y),
		Size = UDim2.fromScale(size.X / parentSize.X, size.Y / parentSize.Y),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = z + 1,
	}, parent)
	corner(cap, UDim.new(0.24, 0))
	stroke(cap, 2, DARK)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(217, 221, 230)),
	}, cap)
	make("TextLabel", {
		Name = "Label",
		Text = text,
		TextColor3 = Color3.fromRGB(16, 19, 28),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.78, 0.62),
		ZIndex = z + 2,
	}, cap)
	return cap
end

-- a chevron of two rounded bars (‹ / ›), drawn natively (FredokaOne has no guillemets)
local function chevron(parent: Instance, pointsLeft: boolean, z: number)
	local glyph = make("Frame", { Name = "Glyph", Position = UDim2.fromScale(if pointsLeft then 0.74 else 0.26, 0.47), Size = UDim2.fromScale(30 / 96, 44 / 70), ZIndex = z }, parent)
	local tip, arm = if pointsLeft then 6 else 24, if pointsLeft then 24 else 6
	for _, sign in { -1, 1 } do
		local x0, y0, x1, y1 = tip, 22, arm, 22 + sign * 16
		local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) + 8
		local bar = make("Frame", {
			Name = if sign < 0 then "Up" else "Down",
			Position = UDim2.fromScale(((x0 + x1) / 2) / 30, ((y0 + y1) / 2) / 44),
			Size = UDim2.fromScale(len / 30, 8 / 44),
			Rotation = math.deg(math.atan2(y1 - y0, x1 - x0)),
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.new(1, 1, 1),
			ZIndex = z,
		}, glyph)
		corner(bar, UDim.new(1, 0))
		stroke(bar, 2, OUTLINE, 0.35)
	end
	return glyph
end

-- the five tier frames share the Common frame's spot; Epic / Legendary get a shine label, Legendary three sparkles
local function dressNames(names: Instance)
	local common = names:FindFirstChild("Common")
	assert(common ~= nil and common:IsA("GuiObject"), "Names without Common: " .. names:GetFullName())
	for _, tier in { "Uncommon", "Rare", "Epic", "Legendary" } do
		local state = names:FindFirstChild(tier)
		if state ~= nil and state:IsA("GuiObject") then
			state.Position = common.Position
			state.Size = common.Size
		end
	end
	for _, tier in { "Epic", "Legendary" } do
		local state = names:FindFirstChild(tier)
		local textFrame = if state ~= nil then state:FindFirstChild("Text") else nil
		local label = if textFrame ~= nil then textFrame:FindFirstChild("Text") else nil
		if label ~= nil and label:IsA("TextLabel") and textFrame:FindFirstChild("Shine") == nil then
			local shine = label:Clone()
			shine.Name = "Shine"
			shine.ZIndex = label.ZIndex + 1
			shine.TextColor3 = Color3.new(1, 1, 1)
			shine.Visible = false
			for _, c in shine:GetChildren() do
				c:Destroy() -- no tier gradient / outline: a white band only
			end
			make("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.4, 1),
					NumberSequenceKeypoint.new(0.5, 0.05),
					NumberSequenceKeypoint.new(0.6, 1),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Rotation = 10,
				Offset = Vector2.new(-1, 0),
			}, shine)
			shine.Parent = textFrame
		end
	end
	local legendary = names:FindFirstChild("Legendary")
	if legendary ~= nil and legendary:FindFirstChild("Sparkles") == nil then
		local sparkles = make("Frame", { Name = "Sparkles", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 4 }, legendary)
		for i, spot in { { 0.12, -0.25, 0.11 }, { 0.9, 0.12, 0.085 }, { 0.48, 1.05, 0.075 } } do
			local s = make("Frame", { Name = "S" .. i, Position = UDim2.fromScale(spot[1], spot[2]), Size = UDim2.fromScale(spot[3], spot[3] * 6.06), ZIndex = 4, Visible = false }, sparkles)
			make("UIAspectRatioConstraint", { AspectRatio = 1 }, s)
			for _, rot in { 0, 90 } do
				local bar = make("Frame", { Name = if rot == 0 then "H" else "V", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 0.22), Rotation = rot, BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(255, 246, 170), ZIndex = 4 }, s)
				corner(bar, UDim.new(1, 0))
			end
			local dot = make("Frame", { Name = "Dot", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.42, 0.42), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4 }, s)
			corner(dot, UDim.new(1, 0))
		end
	end
end

-- the slot / tile number: a thin dark outline so it reads over the white guns (the mock-up's text shadow)
local function outlineKey(cell: Instance)
	local badge = cell:FindFirstChild("Badge")
	local key = if badge ~= nil then badge:FindFirstChild("Key") else nil
	if key ~= nil and key:IsA("TextLabel") and key:FindFirstChildOfClass("UIStroke") == nil then
		stroke(key, 2.5, DARK, 0.1, true)
	end
end

local function soonTag(cell: Instance, cellPx: number, z: number)
	local tag = make("Frame", {
		Name = "Soon",
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(82 / cellPx, 30 / cellPx),
		Rotation = -8,
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(255, 216, 74),
		ZIndex = z,
		Visible = false,
	}, cell)
	corner(tag, UDim.new(0.27, 0))
	stroke(tag, 3, DARK)
	make("TextLabel", { Name = "Label", Text = "SOON", TextColor3 = Color3.fromRGB(36, 25, 0), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.82, 0.7), ZIndex = z + 1 }, tag)
	return tag
end

local function setNames(names: Instance, text: string, tier: string, alpha: number)
	for _, t in { "Common", "Uncommon", "Rare", "Epic", "Legendary" } do
		local state = names:FindFirstChild(t)
		if state ~= nil and state:IsA("GuiObject") then
			state.Visible = t == tier
		end
	end
	local state = names:FindFirstChild(tier)
	for _, d in (state :: Instance):GetDescendants() do
		if d:IsA("TextLabel") and d.Name ~= "Shine" then
			d.Text = text
			d.TextTransparency = 1 - (1 - d.TextTransparency) * alpha
		end
	end
end

------------------------------------------------------------------------------------------------
-- build
------------------------------------------------------------------------------------------------

local recording = CHS:TryBeginRecording("LoadoutSelect: build Drafts.EquipScreen_V3")
local ok, result = pcall(function()
	if old ~= nil then
		old.Name = "EquipScreen_V3_old"
	end
	local gui = import:Clone() :: ScreenGui
	gui.Name = "EquipScreen_V3"
	gui.Enabled = false
	-- the live EquipScreen's ScreenGui settings
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = if live ~= nil and live:IsA("ScreenGui") then live.DisplayOrder else 0
	if live ~= nil and live:IsA("ScreenGui") then
		gui.ClipToDeviceSafeArea = live.ClipToDeviceSafeArea
		gui.SafeAreaCompatibility = live.SafeAreaCompatibility
	end
	gui:SetAttribute("Version", "LoadoutSelect")
	gui:SetAttribute("Figma", "1014:147 LoadoutSelect (import Drafts.EquipScreen_LoadoutSelectImport)")
	gui:SetAttribute("Note", "LoadoutSelect from Figma 1014:147 (reference/loadout_select/PLAN.md); bound by EquipController.EquipViewV3; built by reference/loadout_select/build/binder/template_v3.lua (Template contract in build/binder/CHANGES.md)")
	gui:SetAttribute("TouchNote", "Phones (gui under 500 px tall): Content's children carry TouchPosition / TouchSize (UDim2) and TouchHidden, applied by EquipViewV3 (D20: bigger slots and tiles, no hint)")
	local board = gui.Screen.Board
	local function take(name: string): GuiObject
		local part = board:FindFirstChild(name)
		assert(part ~= nil and part:IsA("GuiObject"), "the import has no Board." .. name)
		return part
	end

	-- Content: everything; the respawn fit (D9) scales it about the top of the pill
	local content = make("Frame", { Name = "Content", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 1 }, board)
	make("Frame", { Name = "FxBack", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 1 }, content)

	local header = take("Header")
	header.ZIndex = 2
	header.Parent = content
	local heading = take("Heading")
	heading.Position = UDim2.new(0.5, 0, heading.Position.Y.Scale, 0) -- C1
	heading.ZIndex = 3
	heading.Parent = content
	local headY = heading.Position.Y.Scale * H

	-- arrows ‹ Q / E › beside the heading (C6)
	local arrowsW, arrowsH = 568, 70
	local arrows = make("Frame", { Name = "Arrows", Position = px(960, headY + 4), Size = px(arrowsW, arrowsH), ZIndex = 3 }, content)
	for _, spec in { { "Prev", "Q", true, 48 }, { "Next", "E", false, arrowsW - 48 } } do
		local button = make("ImageButton", {
			Name = spec[1],
			Image = "",
			AutoButtonColor = false,
			Position = UDim2.fromScale(spec[4] / arrowsW, 0.5),
			Size = UDim2.fromScale(96 / arrowsW, 1),
			ZIndex = 3,
		}, arrows)
		chevron(button, spec[3], 4)
		keycap(button, "Key", spec[2], Vector2.new(if spec[3] then 29 else 67, 35), Vector2.new(38, 38), Vector2.new(96, 70), 4)
	end

	-- the slot rows: the user's three slots are the Weapons row; the Abilities row is a copy (X / Z / none, SOON)
	local slots = take("Slots")
	slots.Position = UDim2.new(0.5, 0, slots.Position.Y.Scale, 0) -- C1: centred on x 960
	slots.ZIndex = 4
	slots.Parent = content
	local slotPx = slots.Size.Y.Scale * H
	local slot1 = slots:FindFirstChild("Slot1") :: GuiObject
	local strokeFrame = slot1:FindFirstChild("Stroke") :: GuiObject
	assert(strokeFrame ~= nil, "the import's Slot1 has no Stroke")
	local weapons = make("Frame", { Name = "Weapons", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 4 }, slots)
	for i = 1, 3 do
		local slot = slots:FindFirstChild("Slot" .. i) :: GuiObject
		assert(slot ~= nil and slot:IsA("GuiButton"), "the import's Slot" .. i .. " is not a button")
		slot.Parent = weapons
		slot.Position = UDim2.new(slot.Position.X.Scale, 0, 0.5, 0)
		local names = slot:FindFirstChild("Names")
		assert(names ~= nil, "Slot" .. i .. " has no Names")
		dressNames(names)
		soonTag(slot, slotPx, 7)
		outlineKey(slot)
	end
	-- the stroke: one Content part, the size of a slot, on slot 1 (the binder moves it)
	local slotsCentre = Vector2.new(960, slots.Position.Y.Scale * H)
	local slotsWidth = slots.Size.X.Scale * W
	local slot1X = slotsCentre.X + (slot1.Position.X.Scale - 0.5) * slotsWidth
	strokeFrame.Name = "Stroke"
	strokeFrame.Parent = content
	strokeFrame.Position = px(slot1X, slotsCentre.Y)
	strokeFrame.Size = px(slotPx, slotPx)
	strokeFrame.ZIndex = 6
	local abilities = weapons:Clone()
	abilities.Name = "Abilities"
	abilities.Parent = slots
	for i = 1, 3 do
		local slot = abilities:FindFirstChild("Slot" .. i)
		slot.Visible = false -- the binder shows the row that is up
		local badge = slot:FindFirstChild("Badge")
		local key = if badge ~= nil then badge:FindFirstChild("Key") else nil
		if key ~= nil then
			key.Text = ({ "X", "Z", "" })[i]
		end
		if i == 3 and badge ~= nil then
			badge.Visible = false
		end
		local render = slot:FindFirstChild("Render")
		if i == 1 then
			render.Image = "rbxassetid://124187274230405" -- Tidal Slam (the binder draws the real Ability 1)
			setNames(slot.Names, "Tidal Slam", "Rare", 1)
		else
			render.Image = SOON[i - 1].Image
			render.ImageColor3 = Color3.new(0.45, 0.45, 0.45)
			setNames(slot.Names, SOON[i - 1].Name, "Common", 0.55)
			slot.Soon.Visible = true
		end
	end

	-- the list box (C1: centred on x 960); Tile1 is the tile template, Tile1-10 go
	local list = take("List")
	list.Position = UDim2.new(0.5, 0, list.Position.Y.Scale, 0)
	list.ZIndex = 4
	list.Parent = content
	local tile1 = list:FindFirstChild("Tile1") :: GuiObject
	assert(tile1 ~= nil and tile1:IsA("GuiButton"), "the import's List has no Tile1 button")
	local templates = make("Frame", { Name = "Templates", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 1, Visible = false }, content)
	local tile = tile1:Clone()
	tile.Name = "Tile"
	tile.Position = UDim2.fromScale(0.5, 0.5)
	tile.Size = px(125, 125)
	tile.ZIndex = 4
	tile.Parent = templates
	for _, child in list:GetChildren() do
		if string.match(child.Name, "^Tile%d+$") then
			child:Destroy()
		end
	end
	local tilePx = 125
	dressNames(tile:FindFirstChild("Names"))
	outlineKey(tile)
	-- C3: the white edge and the check (top left) of the item in the slot
	local edge = make("Frame", { Name = "Edge", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1 - 6 / tilePx, 1 - 6 / tilePx), ZIndex = 6, Visible = false }, tile)
	corner(edge, UDim.new(0.02, 0))
	stroke(edge, 3, Color3.new(1, 1, 1))
	local check = make("Frame", { Name = "Check", Position = UDim2.fromScale(18 / tilePx, 18 / tilePx), Size = UDim2.fromScale(24 / tilePx, 24 / tilePx), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 8, Visible = false }, tile)
	corner(check, UDim.new(0.5, 0))
	stroke(check, 3, DARK, 0.15)
	local mark = make("Frame", { Name = "Mark", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 9 }, check)
	for _, arm in { { 6.2, 12.4, 10.2, 16.6 }, { 10.2, 16.6, 18, 7.6 } } do
		local x0, y0, x1, y1 = arm[1], arm[2], arm[3], arm[4]
		local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2) + 3.2
		local bar = make("Frame", {
			Name = "Arm",
			Position = UDim2.fromScale(((x0 + x1) / 2) / 24, ((y0 + y1) / 2) / 24),
			Size = UDim2.fromScale(len / 24, 3.4 / 24),
			Rotation = math.deg(math.atan2(y1 - y0, x1 - x0)),
			BackgroundTransparency = 0,
			BackgroundColor3 = DARK,
			ZIndex = 9,
		}, mark)
		corner(bar, UDim.new(1, 0))
	end
	-- C4: padlock + coin price over the greyed picture (the rarity name stays)
	make("ImageLabel", { Name = "Lock", Image = PADLOCK, Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(40 / tilePx, 49 / tilePx), ZIndex = 6, Visible = false }, tile)
	local price = make("Frame", { Name = "Price", Position = UDim2.fromScale(0.5, 77 / tilePx), Size = UDim2.fromScale(96 / tilePx, 22 / tilePx), ZIndex = 6, Visible = false }, tile)
	make("ImageLabel", { Name = "Coin", Image = COIN, Position = UDim2.fromScale(11 / 96, 0.5), Size = UDim2.fromScale(20 / 96, 20 / 22), ZIndex = 6 }, price)
	local amount = make("TextLabel", { Name = "Amount", Text = "3,000", Position = UDim2.fromScale(58 / 96, 0.5), Size = UDim2.fromScale(72 / 96, 0.95), ZIndex = 7 }, price)
	stroke(amount, 2.5, DARK, 0, true)
	soonTag(tile, tilePx, 7)

	-- slime templates: a white splat (tinted by the binder) with a gloss; a drip (rounded, shaded by its gradient)
	local splat = make("ImageLabel", { Name = "Splat", Image = SPLAT_ART, Position = UDim2.fromScale(0.5, 0.5), Size = px(236, 236), ZIndex = 1 }, templates)
	local gloss = make("Frame", { Name = "Gloss", Position = UDim2.fromScale(0.36, 0.33), Size = UDim2.fromScale(0.18, 0.07), Rotation = -30, BackgroundTransparency = 0.6, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2 }, splat)
	corner(gloss, UDim.new(0.5, 0))
	local dripFrame = make("Frame", { Name = "Drip", Position = UDim2.fromScale(0.5, 0.5), Size = px(13, 30), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 1 }, templates)
	corner(dripFrame, UDim.new(0.5, 0))
	make("UIGradient", { Rotation = 0 }, dripFrame)

	-- the user's SPAWN button (C7), centred; its label above the shine
	local spawnBtn = take("SpawnBtn")
	spawnBtn.Position = UDim2.new(0.5, 0, spawnBtn.Position.Y.Scale, 0)
	spawnBtn.ZIndex = 5
	spawnBtn.Parent = content
	local spawnLabel = spawnBtn:FindFirstChild("Label")
	if spawnLabel ~= nil and spawnLabel:IsA("GuiObject") then
		spawnLabel.ZIndex = 3
	end

	-- the hint line (C7, D16): text runs and key caps, measured at 22 px
	local runs = {
		{ "Pick your " }, { "weapons", true }, { ", then your " }, { "abilities", true }, { "  ·  " },
		{ "1", "key" }, { "–" }, { "5", "key" }, { " pick  ·  " }, { "F", "key" }, { " spawn now" },
	}
	local widths, total = {}, 0
	for i, run in runs do
		local w = if run[2] == "key" then 28 + 8 else textWidth(run[1], 22)
		widths[i] = w
		total += w
	end
	local hintW, hintH = total + 20, 40
	local hint = make("Frame", { Name = "Hint", Position = px(960, 922), Size = px(hintW, hintH), ZIndex = 5 }, content)
	local x = 10
	for i, run in runs do
		local w = widths[i]
		local centre = x + w / 2
		if run[2] == "key" then
			keycap(hint, "Key" .. run[1], run[1], Vector2.new(centre, 19), Vector2.new(28, 28), Vector2.new(hintW, hintH), 5)
		else
			local label = make("TextLabel", {
				Name = "Run" .. i,
				Text = run[1],
				TextColor3 = if run[2] == true then Color3.new(1, 1, 1) else Color3.fromRGB(238, 241, 248),
				Position = UDim2.fromScale(centre / hintW, 0.5),
				Size = UDim2.fromScale(w / hintW, 28 / hintH),
				ZIndex = 5,
			}, hint)
			stroke(label, 2, DARK, 0.35, true)
		end
		x += w
	end

	-- Back (C8): a black pill bottom left with a Backspace cap
	local capW = textWidth("Backspace", 15) + 16
	local backTextW = textWidth("Back", 28)
	local backW, backH = math.max(230, capW + 10 + backTextW + 44), 60
	local back = make("ImageButton", { Name = "BackBtn", Image = "", AutoButtonColor = false, Position = px(30 + backW / 2, 1012), Size = px(backW, backH), ZIndex = 5 }, content)
	local pill = make("Frame", { Name = "Pill", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.15, BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 5 }, back)
	corner(pill, UDim.new(0.5, 0))
	local left = (backW - (capW + 10 + backTextW)) / 2
	keycap(back, "Key", "Backspace", Vector2.new(left + capW / 2, 29), Vector2.new(capW, 28), Vector2.new(backW, backH), 6)
	local backLabel = make("TextLabel", { Name = "Label", Text = "Back", Position = UDim2.fromScale((left + capW + 10 + backTextW / 2) / backW, 0.5), Size = UDim2.fromScale((backTextW + 4) / backW, 36 / backH), ZIndex = 8 }, back)
	stroke(backLabel, 2, DARK, 0.3, true)

	-- the toast (M12 / M15) and the pass tag (C10, cloned per pass)
	local toast = make("Frame", { Name = "Toast", Position = px(960, 1000), Size = px(800, 50), BackgroundTransparency = 0.12, BackgroundColor3 = Color3.fromRGB(4, 6, 14), ZIndex = 30, Visible = false }, content)
	corner(toast, UDim.new(0.3, 0))
	make("TextLabel", { Name = "Label", Text = "Sniper is locked: buy it in the Weapons screen for 3,000 coins", Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.94, 0.6), ZIndex = 31 }, toast)
	local passTag = make("Frame", { Name = "PassTag", Position = px(960, 283), Size = px(128, 28), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 31, Visible = false }, content)
	corner(passTag, UDim.new(0.25, 0))
	stroke(passTag, 2, Color3.new(1, 1, 1))
	make("TextLabel", { Name = "Label", Text = "ONLY ONE OWNED", Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.9, 0.62), ZIndex = 32 }, passTag)
	make("Frame", { Name = "FxFront", Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 40 }, content)
	templates.Parent = content -- last child, hidden

	-- phones (D20): bigger slots and tiles, no hint
	local function touch(part: GuiObject, position: UDim2?, k: number?, hidden: boolean?)
		if position ~= nil then
			part:SetAttribute("TouchPosition", position)
		end
		if k ~= nil then
			part:SetAttribute("TouchSize", UDim2.fromScale(part.Size.X.Scale * k, part.Size.Y.Scale * k))
		end
		if hidden then
			part:SetAttribute("TouchHidden", true)
		end
	end
	local slotsK, listK = 1.2, 1.2
	local slotsY = 322
	local listTop = slotsY + slotPx * slotsK / 2 + 32
	local listH = list.Size.Y.Scale * H * listK
	touch(header, px(960, 92), 1)
	touch(heading, px(960, 176), 0.9)
	touch(arrows, px(960, 180), 1.1)
	touch(slots, px(960, slotsY), slotsK)
	touch(list, px(960, listTop + listH / 2), listK)
	touch(spawnBtn, px(960, 862), 1.15)
	touch(back, px(30 + backW * 1.25 / 2, 1000), 1.25)
	touch(hint, nil, nil, true)
	return gui
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	local partial = drafts:FindFirstChild("EquipScreen_V3")
	if partial ~= nil and partial ~= old then
		partial:Destroy()
	end
	if old ~= nil then
		old.Name = "EquipScreen_V3"
	end
	error(result, 0)
end

-- checks, then parent
local gui = result :: ScreenGui
local anchorsOff, parts = {}, 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") then
		parts += 1
		if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			table.insert(anchorsOff, d:GetFullName())
		end
	end
end
local contract = {
	"Screen.Board.Content.FxBack", "Screen.Board.Content.FxFront", "Screen.Board.Content.Header.Label",
	"Screen.Board.Content.Heading.Weapons", "Screen.Board.Content.Heading.Abilities",
	"Screen.Board.Content.Arrows.Prev.Key.Label", "Screen.Board.Content.Arrows.Next.Glyph",
	"Screen.Board.Content.Stroke", "Screen.Board.Content.List", "Screen.Board.Content.SpawnBtn.Face",
	"Screen.Board.Content.SpawnBtn.Label", "Screen.Board.Content.BackBtn.Key.Label", "Screen.Board.Content.Hint",
	"Screen.Board.Content.Toast.Label", "Screen.Board.Content.PassTag.Label",
	"Screen.Board.Content.Templates.Tile.Render", "Screen.Board.Content.Templates.Tile.Badge.Key",
	"Screen.Board.Content.Templates.Tile.Names.Legendary.Sparkles", "Screen.Board.Content.Templates.Tile.Names.Epic.Text.Shine",
	"Screen.Board.Content.Templates.Tile.Check", "Screen.Board.Content.Templates.Tile.Edge",
	"Screen.Board.Content.Templates.Tile.Lock", "Screen.Board.Content.Templates.Tile.Price.Amount",
	"Screen.Board.Content.Templates.Splat.Gloss", "Screen.Board.Content.Templates.Drip",
}
for _, row in { "Weapons", "Abilities" } do
	for i = 1, 3 do
		for _, part in { "Base", "Render", "Badge.Key", "Names.Common.Text.Text", "Names.Legendary.Text.Shine", "Soon.Label" } do
			table.insert(contract, "Screen.Board.Content.Slots." .. row .. ".Slot" .. i .. "." .. part)
		end
	end
end
local missing = {}
for _, path in contract do
	local node: Instance? = gui
	for part in string.gmatch(path, "[^%.]+") do
		node = if node ~= nil then node:FindFirstChild(part) else nil
	end
	if node == nil then
		table.insert(missing, path)
	end
end
assert(#anchorsOff == 0, "anchors not 0.5: " .. table.concat(anchorsOff, ", "))
assert(#missing == 0, "contract paths missing: " .. table.concat(missing, ", "))
local recording2 = CHS:TryBeginRecording("LoadoutSelect: park Drafts.EquipScreen_V3")
local ok2, err2 = pcall(function()
	gui.Parent = drafts
	if old ~= nil then
		old:Destroy()
	end
end)
if recording2 then
	CHS:FinishRecording(recording2, if ok2 then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok2, err2)
return string.format("built %s: %d GuiObjects, %d descendants, anchors not 0.5: %d, contract paths missing: %d, Version %s",
	gui:GetFullName(), parts, #gui:GetDescendants(), #anchorsOff, #missing, tostring(gui:GetAttribute("Version")))
