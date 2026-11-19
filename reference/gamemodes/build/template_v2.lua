--[[
	template_v2.lua — the InkShot Gamemodes runtime template (2026-10-19; LobbyHUDNew build, decision D1 ★;
	reference/lobby_hud_new/build/CONTRACT.md §2.2). Run once in Studio Edit through the build server
	(checksum-first loader).

	Builds StarterGui.UI.Drafts.GamemodesScreen_V2 from the checked Figma import Drafts.GamemodesScreen_Import
	(Figma 962:26, reference/gamemodes_figma_export/README.md), with the part names the lead's specs and swap pin:
	  * gui: Enabled = false, IgnoreGuiInset, DeviceSafeInsets, Sibling, ResetOnSpawn = false, the import's Scaler kept
	    (checked against the live screens' copy); attributes Version = "InkShotGamemodes", Figma = "962:26 Gamemodes",
	    DesignWidth / DesignHeight 1920 x 1080.
	  * Screen is the 16:9 board (the import's Board flattened into it: Screen.BackBtn, Screen.Version, Screen.Party sit
	    right under Screen) and keeps the composed layout lined up on every screen shape.
	  * Screen.Backdrop: the design's Dim (black 18 %), 2 x 2 boards so it covers any screen; never Active (the free
	    mouse turns the lobby camera under it).
	  * every mode card an ImageButton <Mode>Card with ModeId (Duel, Duo, Trio, Squad, Ranked, GunGame, TeamDeathmatch,
	    FreeForAll) and Playable (true only on TeamDeathmatchCard: the Join card; the rest answer Soon!).
	  * TeamDeathmatchCard (the Join card): a lime NowPlaying chip (top left, the ARCADE chip's look), a Live pill at the
	    bottom (Dot, Text = the current round, Join pill) and a lime JoinGlow outline; the binder fills the texts.
	  * Screen.Party: MePlate (your slot) + Me (the headshot ImageLabel over it) and Invite1-3 (ImageButtons, Soon!).
	Every GuiObject is checked for AnchorPoint 0.5, 0.5, and no full-screen frame is Active. Refuses to overwrite an
	existing template (rename it _old first).
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local StarterGui = game:GetService("StarterGui")

local DW, DH = 1920, 1080
local LIME = Color3.fromRGB(178, 240, 44)
local LIME_TOP = Color3.fromRGB(206, 255, 96)
local LIME_BOTTOM = Color3.fromRGB(146, 206, 22)
local INK = Color3.fromRGB(10, 7, 18)
local SCALER_BYTES, SCALER_SUM = 4123, 4277262801 -- the live screens' Scaler (CONTRACT §2.2)
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"

local CARDS = {
	{ Name = "Duel1v1Card", ModeId = "Duel", Section = "Competitive" },
	{ Name = "Duo2v2Card", ModeId = "Duo", Section = "Competitive" },
	{ Name = "Trio3v3Card", ModeId = "Trio", Section = "Competitive" },
	{ Name = "Squad4v4Card", ModeId = "Squad", Section = "Competitive" },
	{ Name = "RankedCard", ModeId = "Ranked", Section = "Competitive" },
	{ Name = "GunGameCard", ModeId = "GunGame", Section = "Arcade" },
	{ Name = "TeamDeathmatchCard", ModeId = "TeamDeathmatch", Section = "Arcade", Playable = true },
	{ Name = "FreeForAllCard", ModeId = "FreeForAll", Section = "Arcade" },
}

local UI = StarterGui:FindFirstChild("UI")
local drafts = UI and UI:FindFirstChild("Drafts")
local import = drafts and drafts:FindFirstChild("GamemodesScreen_Import")
if import == nil then
	return "refused: StarterGui.UI.Drafts.GamemodesScreen_Import is missing"
end
if drafts:FindFirstChild("GamemodesScreen_V2") ~= nil then
	return "refused: Drafts.GamemodesScreen_V2 already exists (rename it _old first)"
end

local function checksum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

-- the standard Scaler: the import's when it matches the live screens' copy, else a live screen's
local function standardScaler(): (LocalScript?, string)
	local own = import:FindFirstChild("Scaler")
	if own ~= nil and own:IsA("LocalScript") and #own.Source == SCALER_BYTES and checksum(own.Source) == SCALER_SUM then
		return nil, "import's"
	end
	for _, screen in UI:GetChildren() do
		local scaler = screen:IsA("ScreenGui") and screen:FindFirstChild("Scaler")
		if scaler and scaler:IsA("LocalScript") and #scaler.Source == SCALER_BYTES and checksum(scaler.Source) == SCALER_SUM then
			return scaler, screen.Name .. "'s"
		end
	end
	error("no Scaler with the live screens' source (" .. SCALER_BYTES .. " bytes, " .. SCALER_SUM .. ") found")
end

local function textLabel(name: string, text: string, weight: Enum.FontWeight, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.FontFace = Font.new(MONTSERRAT, weight, Enum.FontStyle.Normal)
	label.TextWrapped = true -- (before TextScaled: setting it after would switch TextScaled off)
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	return label
end

local function corner(parent: Instance, px: number, w: number, h: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(math.min(px / math.min(w, h), 0.5), 0)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, transparency: number, px: number, text: boolean, inner: boolean?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = px
	s.LineJoinMode = Enum.LineJoinMode.Round
	s:SetAttribute("BaseThickness", px)
	if text then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	else
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		if inner then
			pcall(function()
				s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
			end)
		end
	end
	s.Parent = parent
	return s
end

-- a child box in design px of its parent (left, top, width, height), centre-anchored
local function place(item: GuiObject, parentW: number, parentH: number, x: number, y: number, w: number, h: number)
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = UDim2.fromScale((x + w / 2) / parentW, (y + h / 2) / parentH)
	item.Size = UDim2.fromScale(w / parentW, h / parentH)
end

local recording: string? = nil
pcall(function()
	recording = ChangeHistoryService:TryBeginRecording("Gamemodes template V2")
end)

local ok, result = pcall(function()
	local liveScaler, scalerFrom = standardScaler()
	local gui = import:Clone() :: ScreenGui
	gui.Name = "GamemodesScreen_V2"
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui:SetAttribute("DesignWidth", DW)
	gui:SetAttribute("DesignHeight", DH)
	gui:SetAttribute("Version", "InkShotGamemodes")
	gui:SetAttribute("Figma", "962:26 Gamemodes")
	gui:SetAttribute("FigmaNode", "Splatoon UI › InkShot › InkShot Gamemodes (962:26)")
	gui:SetAttribute("Built", "2026-10-19 template_v2.lua (reference/gamemodes/build)")
	if liveScaler ~= nil then
		local old = gui:FindFirstChild("Scaler")
		if old then
			old:Destroy()
		end
		liveScaler:Clone().Parent = gui
	end

	-- Screen = the 16:9 board (the import's Board flattened into it)
	local screen = gui:FindFirstChild("Screen") :: Frame
	local board = screen and screen:FindFirstChild("Board") :: Frame
	assert(screen ~= nil and board ~= nil, "the import has no Screen.Board")
	local aspect = board:FindFirstChildOfClass("UIAspectRatioConstraint")
	assert(aspect ~= nil, "Board has no UIAspectRatioConstraint")
	aspect.Parent = screen
	screen.AnchorPoint = Vector2.new(0.5, 0.5)
	screen.Position = UDim2.fromScale(0.5, 0.5)
	screen.Size = UDim2.fromScale(1, 1)
	for _, child in board:GetChildren() do
		child.Parent = screen
	end
	board:Destroy()

	-- the dim backdrop (the design's Dim): covers any screen shape, never Active
	local dim = screen:FindFirstChild("Dim") :: Frame
	assert(dim ~= nil, "Screen.Dim missing")
	dim.Name = "Backdrop"
	dim.AnchorPoint = Vector2.new(0.5, 0.5)
	dim.Position = UDim2.fromScale(0.5, 0.5)
	dim.Size = UDim2.fromScale(2, 2)
	dim.ZIndex = 0
	dim.Active = false
	dim:SetAttribute("Note", "Figma Dim (black 18 %); the 3D lobby shows behind; never Active (free mouse)")

	-- the mode cards
	for _, spec in CARDS do
		local section = screen:FindFirstChild(spec.Section)
		local card = section and section:FindFirstChild(spec.Name)
		assert(card ~= nil and card:IsA("ImageButton"), spec.Section .. "." .. spec.Name .. " missing or not an ImageButton")
		card:SetAttribute("ModeId", spec.ModeId)
		card:SetAttribute("Playable", spec.Playable == true)
		card.Active = true
		card.Selectable = true
	end

	-- the Join card: NowPlaying chip, Live pill, JoinGlow (design px of the 394 x 210 card)
	local tdm = screen.Arcade.TeamDeathmatchCard :: ImageButton
	local CW, CH = 394, 210
	local border = tdm:FindFirstChild("Border") :: Frame
	assert(border ~= nil, "TeamDeathmatchCard.Border missing")
	local top = border.ZIndex
	local arcadeChip = tdm:FindFirstChild("ArcadeChip") :: Frame
	assert(arcadeChip ~= nil and arcadeChip:FindFirstChild("Label"), "TeamDeathmatchCard.ArcadeChip.Label missing")

	local chip = arcadeChip:Clone()
	chip.Name = "NowPlaying"
	place(chip, CW, CH, 12, 12, 122, 22)
	chip.ZIndex = top + 1
	local chipGradient = chip:FindFirstChildOfClass("UIGradient")
	if chipGradient then
		chipGradient.Color = ColorSequence.new(LIME_TOP, LIME_BOTTOM)
	end
	local chipLabel = chip:FindFirstChild("Label") :: TextLabel
	place(chipLabel, 122, 22, 8, 3, 106, 16)
	chipLabel.Text = "NOW PLAYING"
	chipLabel.TextColor3 = INK
	chip:SetAttribute("Note", "Join card mark: NOW PLAYING while a round runs, NEXT ROUND between rounds (binder)")
	chip.Parent = tdm

	local live = Instance.new("Frame")
	live.Name = "Live"
	place(live, CW, CH, 10, 172, 374, 30)
	live.BackgroundColor3 = INK
	live.BackgroundTransparency = 0.25
	live.BorderSizePixel = 0
	live.ZIndex = top + 1
	live:SetAttribute("Note", "the current round (Net RotationStateChanged), filled by the binder; Join = SPAWN")
	corner(live, 15, 374, 30)
	stroke(live, LIME, 0.55, 1.5, false, true)
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	place(dot, 374, 30, 10, 10.5, 9, 9)
	dot.BackgroundColor3 = LIME
	dot.BorderSizePixel = 0
	dot.ZIndex = 2
	corner(dot, 4.5, 9, 9)
	dot.Parent = live
	local liveText = textLabel("Text", "Capture the Flag on Tidewater • 2:31", Enum.FontWeight.Bold, Color3.new(1, 1, 1))
	place(liveText, 374, 30, 26, 6, 272, 18)
	liveText.TextXAlignment = Enum.TextXAlignment.Left
	liveText.ZIndex = 2
	stroke(liveText, Color3.new(0, 0, 0), 0.4, 1.5, true)
	liveText.Parent = live
	local join = Instance.new("Frame")
	join.Name = "Join"
	place(join, 374, 30, 304, 4, 64, 22)
	join.BackgroundColor3 = Color3.new(1, 1, 1)
	join.BorderSizePixel = 0
	join.ZIndex = 2
	corner(join, 11, 64, 22)
	local joinGradient = Instance.new("UIGradient")
	joinGradient.Color = ColorSequence.new(LIME_TOP, LIME_BOTTOM)
	joinGradient.Rotation = 90
	joinGradient.Parent = join
	stroke(join, INK, 0.3, 1.5, false, true)
	local joinLabel = textLabel("Label", "JOIN", Enum.FontWeight.Heavy, INK)
	place(joinLabel, 64, 22, 6, 3, 52, 16)
	joinLabel.ZIndex = 2
	joinLabel.Parent = join
	join.Parent = live
	live.Parent = tdm

	local glow = Instance.new("Frame")
	glow.Name = "JoinGlow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1, 1)
	glow.BackgroundTransparency = 1
	glow.BorderSizePixel = 0
	glow.ZIndex = top + 2
	glow:SetAttribute("Note", "the Join card's lime outline (playable now)")
	corner(glow, 8, CW, CH)
	stroke(glow, LIME, 0, 3, false, true)
	glow.Parent = tdm

	-- the party row: MePlate (your slot) + Me (the headshot over it); Invite1-3 stay ImageButtons
	local party = screen:FindFirstChild("Party") :: Frame
	local slot = party and party:FindFirstChild("Me") :: Frame
	local avatar = slot and slot:FindFirstChild("Avatar") :: ImageLabel
	local plate = slot and slot:FindFirstChild("Plate") :: Frame
	assert(avatar ~= nil and plate ~= nil, "Party.Me.Avatar / Plate missing")
	local slotPos, slotSize = slot.Position, slot.Size
	plate.Name = "MePlate"
	plate.Position = slotPos
	plate.Size = UDim2.fromScale(slotSize.X.Scale * plate.Size.X.Scale, slotSize.Y.Scale * plate.Size.Y.Scale)
	plate.ZIndex = slot.ZIndex
	plate.Parent = party
	avatar.Name = "Me"
	avatar.Position = UDim2.fromScale(
		slotPos.X.Scale + (avatar.Position.X.Scale - 0.5) * slotSize.X.Scale,
		slotPos.Y.Scale + (avatar.Position.Y.Scale - 0.5) * slotSize.Y.Scale
	)
	avatar.Size = UDim2.fromScale(slotSize.X.Scale * avatar.Size.X.Scale, slotSize.Y.Scale * avatar.Size.Y.Scale)
	avatar.ZIndex = slot.ZIndex + 1
	avatar.ScaleType = Enum.ScaleType.Crop
	avatar:SetAttribute("Note", "your headshot (rbxthumb AvatarHeadShot), set by GamemodesController; the Figma sample until then")
	avatar.Parent = party
	slot:Destroy()
	for i = 1, 3 do
		local invite = party:FindFirstChild("Invite" .. i)
		assert(invite ~= nil and invite:IsA("ImageButton"), "Party.Invite" .. i .. " missing or not an ImageButton")
		invite:SetAttribute("Note", "stand-by: Party is not built yet (SoonBubble)")
	end

	-- checks: the contract's parts, anchors, no full-screen Active frame
	local function need(path: string, class: string): Instance
		local node: Instance? = gui
		for part in string.gmatch(path, "[^%.]+") do
			node = if node ~= nil then node:FindFirstChild(part) else nil
		end
		assert(node ~= nil and node:IsA(class), path .. " missing or not a " .. class)
		return node :: Instance
	end
	need("Screen.BackBtn", "GuiButton")
	need("Screen.Version", "TextLabel")
	need("Screen.Party.Me", "ImageLabel")
	for i = 1, 3 do
		need("Screen.Party.Invite" .. i, "GuiButton")
	end
	local off, active = {}, {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			if d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
				table.insert(off, d:GetFullName())
			end
			if d.Active and not d:IsA("GuiButton") and d.Size.X.Scale >= 0.99 and d.Size.Y.Scale >= 0.99 then
				table.insert(active, d:GetFullName())
			end
		end
	end
	assert(#off == 0, "anchors not 0.5,0.5: " .. table.concat(off, ", "))
	assert(#active == 0, "full-screen Active frames: " .. table.concat(active, ", "))

	gui.Parent = drafts
	local counts = {}
	for _, d in gui:GetDescendants() do
		counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
	end
	return string.format(
		"%s built (Scaler: %s): Frame=%d ImageButton=%d ImageLabel=%d TextLabel=%d | anchors not 0.5,0.5: 0 | full-screen Active: 0",
		gui:GetFullName(),
		scalerFrom,
		counts.Frame or 0,
		counts.ImageButton or 0,
		counts.ImageLabel or 0,
		counts.TextLabel or 0
	)
end)

if recording then
	ChangeHistoryService:FinishRecording(
		recording,
		if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
	)
end
if not ok then
	return "ERROR " .. tostring(result)
end
return result
