--[[
	template_v2.lua (2026-11-02, LobbyHUDNewPolished build, session lhp-matchbar; contract build/CONTRACT.md §3.3, record
	build/matchbar/CHANGES.md) — builds StarterGui.UI.Drafts.MatchmakingScreen_V2, the runtime template of the user's
	Matching Bar (Figma 1528:1946), from:
	  * the import StarterGui.UI.Drafts.MatchmakingScreen_MatchingBarImport (reference/matching_bar_figma_export): Pill,
	    Card.Mode, Panel { Art, Hourglass, Status, Clock }, CancelBtn { Art, X };
	  * the extra pictures (extras_uploads.json there): the card shape (white, tinted grey), the lime cancel button, the ✓;
	  * the live StarterGui.UI.MatchmakingScreen: its ScreenGui settings, gui attributes and the standard Scaler.
	Tree (CONTRACT §3.3; Hi is the art's extra: the ✖'s hover glow):
	  Screen › Bar [UIScale Fit, aspect 582:167] › Pose [UIScale Pose] › Pill, PillLime, Card { Shape, Mode [Pose] },
	  Character, Panel { Plate, Hourglass, Status [Pose], Clock [Pose] }, CancelBtn { Base, BaseLime, Hi, X [Pose],
	  Check [Pose] }
	The texts are sized by the binder (MatchmakingController.Banner.MatchingBar): no FitLine, TextScaled off, TextSize at
	1080p. The mode: an opaque fill (52 % black over the card's grey) and a 10 px white outline (Roblox centres it on the
	letter edge: 5 px shows, Figma's 5 px OUTSIDE stroke). D26: no card picture and no character art (another studio's
	art): the card is its shape in grey, the character the player's avatar (set at runtime). Refuses to overwrite an
	existing MatchmakingScreen_V2 (rename it _old first). Every GuiObject anchored 0.5, 0.5. Never touches live screens.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local NAME = "MatchmakingScreen_V2"
local IMPORT = "MatchmakingScreen_MatchingBarImport"
local DATE = "2026-11-02"
local ASSETS = {
	CardShape = "rbxassetid://132470378866296", -- extras/card_shape.png (white)
	CancelLime = "rbxassetid://74700706673680", -- extras/cancel_lime.png
	Check = "rbxassetid://98172893634937", -- extras/check.png (white)
}
local GREY = Color3.fromRGB(95, 95, 95) -- D26: the card's neutral grey (the Figma card picture's mean, #5F5F5F)
local LIME = Color3.fromRGB(178, 240, 44) -- #B2F02C
local CHECK = Color3.fromRGB(2, 56, 70) -- #023846
local SIZES = { Mode = 69.3, Status = 34.65, Clock = 46.2 } -- FredokaOne px at 1080 (Figma 60 / 30 / 40 x 1.155)
-- design boxes (frame px: left, top, width, height)
local BAR = { 661, 77, 582, 167 } -- the Matching Bar group
local CARD = { 705.21, 110.03, 179.49, 117.1 } -- the card shape picture (the shape + 1 px each side)
local CHARACTER = { 661, 77, 118, 118 } -- D26: the avatar bust square at the Figma character's top-left
local FACE = 128.99 / 150 -- the cancel button's face circle (the hover glow)

local ui = StarterGui:FindFirstChild("UI")
local drafts = ui and ui:FindFirstChild("Drafts")
assert(drafts, "StarterGui.UI.Drafts is missing")
assert(drafts:FindFirstChild(NAME) == nil, NAME .. " already exists: rename it " .. NAME .. "_old first")
local import = drafts:FindFirstChild(IMPORT)
assert(import and import:IsA("ScreenGui"), "the import " .. IMPORT .. " is missing")
local live = ui:FindFirstChild("MatchmakingScreen")
assert(live and live:IsA("ScreenGui"), "the live MatchmakingScreen is missing")

local function need(root: Instance, path: string): Instance
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		node = node and node:FindFirstChild(part)
	end
	assert(node, root.Name .. "." .. path .. " is missing")
	return node :: Instance
end

-- design px boxes of the import's parts, from their Scale values (the Bar section is BAR)
local function boxOf(inst: GuiObject, parent: { number }): { number }
	local w, h = inst.Size.X.Scale * parent[3], inst.Size.Y.Scale * parent[4]
	local cx, cy = parent[1] + inst.Position.X.Scale * parent[3], parent[2] + inst.Position.Y.Scale * parent[4]
	return { cx - w / 2, cy - h / 2, w, h }
end

-- puts `inst` at design box `box` inside a parent whose design box is `parent` (Scale units, anchored 0.5)
local function place(inst: GuiObject, box: { number }, parent: { number })
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Size = UDim2.fromScale(box[3] / parent[3], box[4] / parent[4])
	inst.Position = UDim2.fromScale((box[1] + box[3] / 2 - parent[1]) / parent[3], (box[2] + box[4] / 2 - parent[2]) / parent[4])
end

local function frame(name: string, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Active = false
	return f
end

local function uiScale(parent: Instance, name: string)
	local s = Instance.new("UIScale")
	s.Name = name
	s.Scale = 1
	s.Parent = parent
end

-- a binder-sized text: no FitLine (the Scaler leaves it alone), TextScaled off, TextSize at 1080p
local function binderText(label: TextLabel, size: number)
	label:SetAttribute("FitLine", nil)
	label:SetAttribute("BaseSize", nil)
	for _, child in label:GetChildren() do
		if child:IsA("UITextSizeConstraint") or (child:IsA("UIScale") and child.Name == "BigText") then
			child:Destroy()
		end
	end
	label.TextWrapped = false
	label.TextScaled = false
	label.TextSize = size
	label:SetAttribute("DesignTextSize", size)
	uiScale(label, "Pose")
end

local recording = ChangeHistoryService:TryBeginRecording("MatchmakingScreen_V2 (lhp-matchbar)")
local ok, result = pcall(function()
	local importBar = need(import, "Screen.Bar") :: Frame
	local gui = Instance.new("ScreenGui")
	gui.Name = NAME
	-- the live screen's settings
	gui.DisplayOrder = live.DisplayOrder
	gui.IgnoreGuiInset = live.IgnoreGuiInset
	gui.ScreenInsets = live.ScreenInsets
	gui.ZIndexBehavior = live.ZIndexBehavior
	gui.ResetOnSpawn = live.ResetOnSpawn
	gui.Enabled = false
	for key, value in live:GetAttributes() do
		if key ~= "LiveSince" then
			gui:SetAttribute(key, value)
		end
	end
	gui:SetAttribute("Version", "MatchingBar")
	gui:SetAttribute("Figma", "1528:1946 Matching Bar")
	gui:SetAttribute("FigmaNode", "Splatoon UI › InkShot › LobbyHUDNewPolished › Matching Bar (1528:1946)")
	gui:SetAttribute("Built", DATE .. " template_v2.lua (reference/lobby_hud_polished/build/matchbar)")
	gui:SetAttribute("DesignWidth", 1920)
	gui:SetAttribute("DesignHeight", 1080)
	gui:SetAttribute("PhoneScale", 1.25) -- §8: the bar x1.25 on phones (the old banner's 1.2)
	gui:SetAttribute("TvScale", 1.12)
	gui:SetAttribute("TvSafe", 0.9)
	gui:SetAttribute("FoundButton", "Check") -- D25 ("Dry" = the ✖ dries away on Match found!, the old look)
	gui:SetAttribute("Character", "Avatar") -- D26 ("None" hides it)
	gui:SetAttribute("CardArt", "Shape") -- D26 ("None" hides the card)
	gui:SetAttribute("ModeFit", 100) -- D27: design px the mode name may use
	gui:SetAttribute("UiScaleSelf", true) -- FinalSettings' UI SCALE: the binder draws it from the top centre (UiScaler skips the screen)
	gui:SetAttribute("Note", "The matchmaking search bar: the user's Matching Bar (Figma 1528:1946), bound by MatchmakingController.Banner.MatchingBar (reference/lobby_hud_polished/build/matchbar/CHANGES.md). Enabled = false: the bar never shows (searches still run). Dock = false: it stays at its spot over menus. FoundButton Check / Dry (D25), Character Avatar / None and CardArt Shape / None (D26), ModeFit (D27), PhoneHeight / PhoneScale, TvScale / TvSafe (§8).")
	local scaler = live:FindFirstChild("Scaler")
	assert(scaler and scaler:IsA("LocalScript"), "the live Scaler is missing")
	scaler:Clone().Parent = gui

	local screen = need(import, "Screen"):Clone() :: Frame
	screen:ClearAllChildren()
	screen.Parent = gui

	-- the section: the import's Bar box (aspect-locked), its Fit UIScale (device / dock)
	local bar = frame("Bar", 1)
	bar.Size = importBar.Size
	bar.Position = importBar.Position
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = BAR[3] / BAR[4]
	aspect.Parent = bar
	uiScale(bar, "Fit")
	bar.Parent = screen

	local pose = frame("Pose", 1)
	pose.AnchorPoint = Vector2.new(0.5, 0.5)
	pose.Size = UDim2.fromScale(1, 1)
	pose.Position = UDim2.fromScale(0.5, 0.5)
	uiScale(pose, "Pose")
	pose.Parent = bar

	-- the pill and its lime copy (the same white picture, tinted)
	local importPill = need(importBar, "Pill") :: ImageLabel
	local pill = importPill:Clone()
	pill.ZIndex = 1
	place(pill, boxOf(importPill, BAR), BAR)
	pill.Parent = pose
	local pillLime = pill:Clone()
	pillLime.Name = "PillLime"
	pillLime.ImageColor3 = LIME
	pillLime.ImageTransparency = 1
	pillLime.ZIndex = 2
	pillLime.Parent = pose

	-- the card: its shape in grey (D26), the mode on it
	local card = frame("Card", 3)
	place(card, CARD, BAR)
	card.Parent = pose
	local shape = Instance.new("ImageLabel")
	shape.Name = "Shape"
	shape.BackgroundTransparency = 1
	shape.BorderSizePixel = 0
	shape.Image = ASSETS.CardShape
	shape.ImageColor3 = GREY
	shape.ScaleType = Enum.ScaleType.Stretch
	shape.ZIndex = 1
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.Size = UDim2.fromScale(1, 1)
	shape.Position = UDim2.fromScale(0.5, 0.5)
	shape.Parent = card
	local importCard = need(importBar, "Card") :: Frame
	local importMode = need(importCard, "Mode") :: TextLabel
	local mode = importMode:Clone()
	place(mode, boxOf(importMode, boxOf(importCard, BAR)), CARD)
	mode.ZIndex = 2
	mode.TextColor3 = GREY:Lerp(Color3.new(0, 0, 0), 0.52) -- 52 % black over the card, opaque
	mode.TextTransparency = 0
	mode.TextXAlignment = Enum.TextXAlignment.Left
	binderText(mode, SIZES.Mode)
	local stroke = mode:FindFirstChildOfClass("UIStroke")
	if stroke == nil then
		stroke = Instance.new("UIStroke")
		stroke.Parent = mode
	end
	stroke:SetAttribute("BaseThickness", nil)
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 10
	stroke.Transparency = 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	mode.Parent = card

	-- the character: the player's avatar bust (set at runtime), fading out at its bottom
	local character = Instance.new("ImageLabel")
	character.Name = "Character"
	character.BackgroundTransparency = 1
	character.BorderSizePixel = 0
	character.Image = ""
	character.ScaleType = Enum.ScaleType.Fit
	character.ZIndex = 4
	place(character, CHARACTER, BAR)
	local fadeOut = Instance.new("UIGradient")
	fadeOut.Rotation = 90
	fadeOut.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.62, 0),
		NumberSequenceKeypoint.new(0.95, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	fadeOut.Parent = character
	character:SetAttribute("Note", "D26: the player's avatar (rbxthumb AvatarBust), set by the binder; gui Character = \"None\" hides it. The Figma character art is another studio's and is not shipped.")
	character.Parent = pose

	-- the status panel: plate (panel + grunge), hourglass, status, clock
	local importPanel = need(importBar, "Panel") :: Frame
	local panelBox = boxOf(importPanel, BAR)
	local panel = frame("Panel", 5)
	place(panel, panelBox, BAR)
	panel.Parent = pose
	local plate = need(importPanel, "Art"):Clone() :: ImageLabel
	plate.Name = "Plate"
	plate.ZIndex = 1
	plate.Parent = panel
	local hourglass = need(importPanel, "Hourglass"):Clone() :: ImageLabel
	hourglass.ZIndex = 2
	hourglass.Parent = panel
	local status = need(importPanel, "Status"):Clone() :: TextLabel
	status.ZIndex = 3
	status.TextXAlignment = Enum.TextXAlignment.Left
	binderText(status, SIZES.Status)
	status.Parent = panel
	local clock = need(importPanel, "Clock"):Clone() :: TextLabel
	clock.ZIndex = 3
	clock.TextXAlignment = Enum.TextXAlignment.Center
	binderText(clock, SIZES.Clock)
	clock.Parent = panel

	-- the cancel button: base (pink), its lime copy, the hover glow, the X and the ✓
	local importCancel = need(importBar, "CancelBtn") :: ImageButton
	local cancel = importCancel:Clone()
	cancel:ClearAllChildren()
	cancel.ZIndex = 6
	cancel.Image = ""
	cancel.BackgroundTransparency = 1
	cancel.AutoButtonColor = false
	cancel.ClipsDescendants = false -- UiFx's 44 px touch hit area is its child
	place(cancel, boxOf(importCancel, BAR), BAR)
	cancel:SetAttribute("Note", "The ✖ cancels the search (RequestLeaveQueue); on Match found! it turns lime with a ✓ (D25) and does nothing. Gamepad: Up from the lobby's party + (D18); its Up is the lobby top bar's gear.")
	cancel.Parent = pose
	local base = need(importCancel, "Art"):Clone() :: ImageLabel
	base.Name = "Base"
	base.ZIndex = 1
	base.Parent = cancel
	local baseLime = base:Clone()
	baseLime.Name = "BaseLime"
	baseLime.Image = ASSETS.CancelLime
	baseLime.ImageTransparency = 1
	baseLime.ZIndex = 2
	baseLime.Parent = cancel
	local hi = frame("Hi", 3)
	hi.AnchorPoint = Vector2.new(0.5, 0.5)
	hi.Size = UDim2.fromScale(FACE, FACE)
	hi.Position = UDim2.fromScale(0.5, 0.5)
	hi.BackgroundColor3 = Color3.new(1, 1, 1)
	hi.BackgroundTransparency = 1
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = hi
	hi:SetAttribute("Note", "B3: the face 12 % brighter while hovered / selected (a white disc over the face)")
	hi.Parent = cancel
	local x = need(importCancel, "X"):Clone() :: ImageLabel
	x.ZIndex = 4
	uiScale(x, "Pose")
	x.Parent = cancel
	local check = x:Clone()
	check.Name = "Check"
	check.Image = ASSETS.Check
	check.ImageColor3 = CHECK
	check.ImageTransparency = 1
	check.ZIndex = 5
	check.Parent = cancel

	-- every GuiObject anchored 0.5, 0.5; nothing Active but the button
	local off, active = 0, 0
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				off += 1
			end
			if d.Active and not d:IsA("GuiButton") then
				active += 1
			end
		end
	end
	assert(off == 0, off .. " GuiObjects are not anchored 0.5, 0.5")
	assert(active == 0, active .. " non-button GuiObjects are Active")
	gui.Parent = drafts
	local counts = {}
	for _, d in gui:GetDescendants() do
		counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
	end
	local parts = {}
	for class, n in counts do
		table.insert(parts, class .. "=" .. n)
	end
	table.sort(parts)
	return string.format("built StarterGui.UI.Drafts.%s: %d instances (%s) | anchors not 0.5: 0", NAME, #gui:GetDescendants(), table.concat(parts, ", "))
end)
if recording then
	pcall(function()
		ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	end)
end
if not ok then
	error(result, 0)
end
return result
