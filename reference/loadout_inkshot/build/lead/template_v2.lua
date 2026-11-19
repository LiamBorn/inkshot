--!nocheck
-- InkShot Loadout runtime template (2026-10-15; reference/loadout_inkshot/PLAN.md, build/CONTRACT.md).
-- Builds StarterGui.UI.Drafts.WeaponsScreen_V2 from the Figma import Drafts.WeaponsScreen_Import (Figma 938:147
-- "InkShotLoadout · Build"). The import stays untouched. Run once through the lead's server; refuses to overwrite.
-- What it changes on the copy (every GuiObject stays AnchorPoint 0.5, 0.5; new strokes carry BaseThickness so the
-- Scaler keeps them proportional; new texts are Frame{Shadow, Text} like the import's):
--   * Bg leaves the 16:9 Board and fills the whole screen (ScaleType Crop);
--   * Board.Templates (hidden): Tile (from TileCommon + the locked parts of TileRare, plus Selected ring, Equipped
--     check, Chip, Icon host; tier faces as Face_<Tier> attributes), Toast (one message line), Passive (a badge);
--   * Select.List: the six sample tiles go (they live on as Templates.Tile + the Face_* ids); a horizontal
--     ScrollingFrame "Scroll" and an "Empty" line take their place;
--   * Select.SearchBar: a real TextBox "Input" over the Placeholder, a "Count" line and a focus "Ring";
--   * WeaponCard.Picture: Face_<Tier> attributes (FaceCommon..FaceLegendary labels are removed), Icon emptied (the
--     LoadoutStage card picture goes in it), a "Passives" holder; Render / card Icons emptied (stage hosts);
--     ability tiles get an "Icon" picture; Board.Toasts holds the message stack.
local UI = game:GetService("StarterGui"):WaitForChild("UI")
local Drafts = UI:WaitForChild("Drafts")
local import = Drafts:FindFirstChild("WeaponsScreen_Import")
if import == nil then
	return "no Drafts.WeaponsScreen_Import"
end
if Drafts:FindFirstChild("WeaponsScreen_V2") ~= nil then
	return "Drafts.WeaponsScreen_V2 exists: rename it WeaponsScreen_V2_old first"
end
local CHS = game:GetService("ChangeHistoryService")
local recording = CHS:TryBeginRecording("Loadout V2 template")

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local function px(parentW, parentH, cx, cy, w, h) -- design px (centre, size) in a parent of design size -> scale
	return UDim2.fromScale(cx / parentW, cy / parentH), UDim2.fromScale(w / parentW, h / parentH)
end
local function new(class, name, parent, props)
	local o = Instance.new(class)
	o.Name = name
	for k, v in props or {} do
		o[k] = v
	end
	if o:IsA("GuiObject") then
		o.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	o.Parent = parent
	return o
end
local function stroke(parent, color, thickness)
	local s = new("UIStroke", "UIStroke", parent, { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	s:SetAttribute("BaseThickness", thickness)
	return s
end
local function corner(parent, scale)
	return new("UICorner", "UICorner", parent, { CornerRadius = UDim.new(scale, 0) })
end
-- a text the import's way: Frame{Shadow, Text} with a dark outline; FitLine lets the Scaler size it
local function textFrame(name, parent, pos, size, text, align, outline)
	local f = new("Frame", name, parent, { Position = pos, Size = size, BackgroundTransparency = 1 })
	for _, part in { "Shadow", "Text" } do
		local l = new("TextLabel", part, f, {
			Position = if part == "Shadow" then UDim2.fromScale(0.5, 0.56) else UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne,
			Text = text,
			TextScaled = true,
			TextWrapped = false,
			TextColor3 = if part == "Shadow" then BLACK else WHITE,
			TextTransparency = if part == "Shadow" then 0.45 else 0,
			TextXAlignment = align or Enum.TextXAlignment.Center,
		})
		l:SetAttribute("FitLine", true)
		if part == "Text" then
			stroke(l, BLACK, outline or 1.5).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual -- outline the letters, not the box
		end
	end
	return f
end

local ok, result = pcall(function()
	local gui = import:Clone()
	gui.Name = "WeaponsScreen_V2"
	gui.Enabled = false
	gui:SetAttribute("Version", "LoadoutV2")
	gui:SetAttribute("Note", "InkShot Loadout runtime template (Figma 938:147 InkShotLoadout · Build). Binder: LobbyController.Screens.WeaponsScreen (dispatcher) -> WeaponsScreenV2. Built by reference/loadout_inkshot/build/lead/template_v2.lua, 2026-10-15.")
	local screen = gui.Screen
	local board = screen.Board

	-- 1. the backdrop fills the screen, under the Board
	local bg = board.Bg
	bg.Parent = screen
	bg.Position = UDim2.fromScale(0.5, 0.5)
	bg.Size = UDim2.fromScale(1, 1)
	bg.ScaleType = Enum.ScaleType.Crop
	bg.ZIndex = 0

	-- 2. prototypes
	local templates = new("Frame", "Templates", board, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	local select = board.Select
	local list = select.List
	local tile = list.TileCommon:Clone()
	tile.Name = "Tile"
	tile.Position = UDim2.fromScale(0.5, 0.5)
	tile.Size = UDim2.fromScale(115 / 1920, 115 / 1080)
	tile.Parent = templates
	local faces = { Common = "TileCommon", Uncommon = "TileUncommon", Rare = "TileRare", Epic = "TileEpic", Legendary = "TileLegendary" }
	for tier, name in faces do
		tile:SetAttribute("Face_" .. tier, list[name].Face.Image)
	end
	local rare = list.TileRare
	for _, part in { "Locked", "Lock", "Price" } do
		local c = rare[part]:Clone()
		c.Visible = false
		c.Parent = tile
	end
	-- the gun / ability picture host, above the face, under the name
	local icon = new("ImageLabel", "Icon", tile, { BackgroundTransparency = 1, Image = "", ScaleType = Enum.ScaleType.Fit })
	icon.Position, icon.Size = px(115, 115, 57.5, 46, 99, 70)
	icon.ZIndex = tile.Face.ZIndex
	local selected = new("Frame", "Selected", tile, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.02, 1.02), BackgroundTransparency = 1, Visible = false })
	corner(selected, 0.07)
	stroke(selected, WHITE, 4)
	local equipped = new("Frame", "Equipped", tile, { BackgroundColor3 = Color3.fromRGB(24, 163, 42), Visible = false })
	equipped.Position, equipped.Size = px(115, 115, 104, 10, 28, 28)
	corner(equipped, 0.5)
	stroke(equipped, Color3.fromRGB(10, 74, 16), 2.5)
	local tick1 = new("Frame", "TickShort", equipped, { BackgroundColor3 = WHITE, BorderSizePixel = 0, Rotation = 45 })
	tick1.Position, tick1.Size = px(28, 28, 10, 16, 4, 9)
	local tick2 = new("Frame", "TickLong", equipped, { BackgroundColor3 = WHITE, BorderSizePixel = 0, Rotation = 40 })
	tick2.Position, tick2.Size = px(28, 28, 16, 13, 4, 15)
	local chip = new("Frame", "Chip", tile, { BackgroundColor3 = BLACK, BackgroundTransparency = 0.35, Visible = false })
	chip.Position, chip.Size = px(115, 115, 40, 13, 68, 18)
	corner(chip, 0.3)
	local chipPos, chipSize = px(68, 18, 34, 9, 62, 15)
	textFrame("Label", chip, chipPos, chipSize, "SECONDARY")
	local sheen = new("Frame", "Sheen", tile, { BackgroundColor3 = WHITE, BackgroundTransparency = 0.72, Visible = false })
	sheen.Position, sheen.Size = px(115, 115, 57.5, 30, 109, 52)
	corner(sheen, 0.12)
	new("UIGradient", "UIGradient", sheen, { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }) })
	-- one message line (toasts stack these)
	local toastPos, toastSize = px(1920, 1080, 960, 22, 1100, 40)
	textFrame("Toast", templates, toastPos, toastSize, "Equipped to PRIMARY", Enum.TextXAlignment.Center, 2.5)
	-- a passive badge (I / II / III) for the card's strip
	local badge = new("Frame", "Passive", templates, { BackgroundColor3 = Color3.fromRGB(26, 26, 30) })
	badge.Position, badge.Size = px(1920, 1080, 960, 540, 30, 30)
	corner(badge, 0.5)
	stroke(badge, WHITE, 2)
	local roman = textFrame("Tier", badge, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.8, 0.6), "I")
	roman.Name = "Tier"

	-- 3. the list: a scroller for the runtime tiles
	for _, name in faces do
		list[name]:Destroy()
	end
	list.TileSelected:Destroy()
	local scrollPos, scrollSize = px(1109, 161, 554.5, 80.5, 1066, 150)
	local scroll = new("ScrollingFrame", "Scroll", list, {
		Position = scrollPos, Size = scrollSize, BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 0, CanvasSize = UDim2.new(0, 0, 0, 0),
		ElasticBehavior = Enum.ElasticBehavior.Never, ClipsDescendants = true, ZIndex = 2,
	})
	scroll:SetAttribute("DesignWidth", 1066)
	local emptyPos, emptySize = px(1109, 161, 554.5, 80.5, 800, 30)
	local empty = textFrame("Empty", list, emptyPos, emptySize, "Nothing matches")
	empty.Visible = false

	-- 4. the search box
	local bar = select.SearchBar
	local holder = bar.Placeholder
	local input = new("TextBox", "Input", bar, {
		Position = holder.Position, Size = holder.Size, BackgroundTransparency = 1, Font = Enum.Font.FredokaOne,
		Text = "", PlaceholderText = "", TextColor3 = WHITE, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false, ZIndex = holder.ZIndex + 1,
	})
	stroke(input, BLACK, 1.2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local countPos, countSize = px(1108, 41, 1030, 20.5, 140, 22)
	textFrame("Count", bar, countPos, countSize, "", Enum.TextXAlignment.Right)
	local ring = new("Frame", "Ring", bar, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
	corner(ring, 0.15)
	stroke(ring, WHITE, 2.5)

	-- 5. the card: tier faces as attributes, the picture host, the passive strip
	local card = board.WeaponCard
	local picture = card.Picture
	picture:SetAttribute("Face_Epic", picture.Face.Image)
	for _, tier in { "Common", "Uncommon", "Rare", "Legendary" } do
		local f = card["Face" .. tier]
		picture:SetAttribute("Face_" .. tier, f.Image)
		f:Destroy()
	end
	picture.Icon.Image = ""
	local passives = new("Frame", "Passives", picture, { BackgroundTransparency = 1, Visible = false })
	passives.Position, passives.Size = px(271, 270, 245, 72, 34, 120)

	-- 6. stage hosts: the big gun, the slot cards' and ability tiles' pictures
	board.Render.Image = ""
	board.BigLock.Visible = false
	for _, name in { "PrimaryCard", "SecondaryCard", "UtilityCard" } do
		board.Home.Cards[name].Icon.Image = ""
	end
	for i = 1, 3 do
		local a = board.Home.Abilities["Ability" .. i]
		local ai = new("ImageLabel", "Icon", a, { BackgroundTransparency = 1, Image = "", ScaleType = Enum.ScaleType.Fit })
		ai.Position, ai.Size = px(120, 120, 60, 48, 76, 76)
		ai.ZIndex = a.Face.ZIndex
	end

	-- 7. the message stack (top centre, under the kills pill)
	local toastsPos, toastsSize = px(1920, 1080, 960, 340, 1100, 200)
	new("Frame", "Toasts", board, { Position = toastsPos, Size = toastsSize, BackgroundTransparency = 1, ZIndex = 20 })

	-- 8. checks: every GuiObject centred
	local off = 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
			off += 1
		end
	end
	gui.Parent = Drafts
	return string.format("Drafts.WeaponsScreen_V2 built: %d descendants, anchors not 0.5,0.5: %d", #gui:GetDescendants(), off)
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
return if ok then result else "template failed: " .. tostring(result)
