-- Match end build, helper D (2026-10-09): template additions to StarterGui.UI.Drafts.Top5PlayersScreen
-- (CONTRACT.md §7.3). Idempotent: re-running replaces the parts it made. Run in Studio Edit mode (execute_luau).
--   PlaceN.Award { Title, Reason }   the award title + reason above PlayerName (PlayerName's style, smaller)
--   PlaceN.YouTag                    a "YOU" sticker left of the rank (hidden; the binder shows it for the viewer)
--   Screen.LobbyBtn                  the old ResultsScreen board's LOBBY (art + label copied), bottom right
--   Screen.XpStrip { LevelUp }       "+120 XP  +40 COINS" at the top centre, "LEVEL UP!" under it
-- Every GuiObject added: AnchorPoint 0.5, 0.5, scale units, a Note attribute. Nothing authored is changed.
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local drafts = game.StarterGui.UI.Drafts
local top5 = drafts.Top5PlayersScreen
local screen = top5.Screen
local results = game.StarterGui.UI.ResultsScreen

local DARK = Color3.fromRGB(10, 7, 18) -- the import's outline / shadow colour (0.0392, 0.0275, 0.0706)
local GOLD = Color3.fromRGB(255, 206, 46)
local ADDED = "MatchEndD" -- attribute marking the parts this script made (for a clean re-run / rollback)

local function note(object: Instance, text: string)
	object:SetAttribute("Note", text)
	object:SetAttribute(ADDED, true)
end

local function noteTextFrame(frame: Instance, what: string)
	note(frame, what .. " (Frame { Shadow, Text }: the binder sets both)")
	local shadow = frame:FindFirstChild("Shadow")
	if shadow then
		note(shadow, "dark copy of the text under it, offset down (same words as Text)")
	end
	local text = frame:FindFirstChild("Text")
	if text then
		note(text, "the visible text (FredokaOne, dark outline)")
	end
end

local function setTexts(frame: Instance, words: string)
	for _, name in { "Shadow", "Text" } do
		local label = frame:FindFirstChild(name)
		if label and label:IsA("TextLabel") then
			label.Text = words
		end
	end
end

local function setStroke(frame: Instance, thickness: number)
	for _, d in frame:GetDescendants() do
		if d:IsA("UIStroke") then
			d.Thickness = thickness
			d:SetAttribute("BaseThickness", thickness)
		end
	end
end

local function clean(parent: Instance, name: string)
	local old = parent:FindFirstChild(name)
	while old do
		old:Destroy()
		old = parent:FindFirstChild(name)
	end
end

local recording = ChangeHistoryService:TryBeginRecording("MatchEndD template additions")
local ok, err = pcall(function()
	local nameTemplate = screen.Place1.PlayerName
	local font = nameTemplate.Text.FontFace
	for index = 1, 5 do
		local place = screen["Place" .. index]
		clean(place, "Award")
		clean(place, "YouTag")
		local name = place.PlayerName

		-- the award: title + reason, above the name (the player's feet go just above it)
		local award = Instance.new("Frame")
		award.Name = "Award"
		award.AnchorPoint = Vector2.new(0.5, 0.5)
		award.BackgroundTransparency = 1
		award.BorderSizePixel = 0
		-- bottom on PlayerName's top (0.0082 of the card), 0.3687 of the card tall, 1.2 cards wide (clear of the
		-- neighbouring cards' awards and names at every size)
		award.Position = UDim2.fromScale(0.5, -0.1762)
		award.Size = UDim2.fromScale(1.2, 0.3687)
		award.ZIndex = 4
		note(award, "award title + reason under the player's feet (Top5PlayersScreen: Accolades.describe; rolls in, cuts to the next every 2 s)")
		local title = name:Clone()
		title.Name = "Title"
		title.Position = UDim2.fromScale(0.5, 0.3)
		title.Size = UDim2.fromScale(1, 0.6)
		title.ZIndex = 1
		setTexts(title, "Mercenary")
		title.Parent = award
		noteTextFrame(title, "the award title, e.g. Mercenary")
		local reason = name:Clone()
		reason.Name = "Reason"
		reason.Position = UDim2.fromScale(0.5, 0.8)
		reason.Size = UDim2.fromScale(1, 0.4)
		reason.ZIndex = 2
		setTexts(reason, "Got 14 kills!")
		setStroke(reason, 2)
		reason.Parent = award
		noteTextFrame(reason, "the award's reason, e.g. Got 14 kills!")
		award.Parent = place

		-- the viewer's YOU sticker, left of the rank (every Rank box starts at 0.335 of the card; "2nd"…"5th" are
		-- wider than "1st" on the right), hidden: the binder shows it on the viewer's card
		local you = Instance.new("Frame")
		you.Name = "YouTag"
		you.AnchorPoint = Vector2.new(0.5, 0.5)
		you.Position = UDim2.fromScale(0.17, 0.4668)
		you.Size = UDim2.fromScale(0.26, 0.16)
		you.Rotation = -5
		you.BackgroundColor3 = GOLD
		you.BackgroundTransparency = 0
		you.BorderSizePixel = 0
		you.ZIndex = 5
		you.Visible = false
		note(you, "YOU sticker on the viewer's card: filled with their team ink, text dark or white for contrast (binder); hidden here")
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = you
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = DARK
		stroke.Thickness = 2
		stroke:SetAttribute("BaseThickness", 2)
		stroke.Parent = you
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.52)
		label.Size = UDim2.fromScale(0.8, 0.78)
		label.BackgroundTransparency = 1
		label.FontFace = font
		label.Text = "YOU"
		label.TextColor3 = DARK
		label.TextScaled = true
		label.ZIndex = 1
		label:SetAttribute("FitLine", true)
		note(label, "YOU (colour set by the binder)")
		label.Parent = you
		you.Parent = place
	end

	-- LOBBY: the results board's button (art + label), bottom right, clear of the cards and Roblox's controls
	clean(screen, "LobbyBtn")
	local lobby = results.Screen.Board.LobbyBtn:Clone()
	lobby.AnchorPoint = Vector2.new(0.5, 0.5)
	lobby.Position = UDim2.fromScale(0.9, 0.93)
	lobby.Size = UDim2.fromScale(0.154, 0.0611) -- 296 x 66 at 1080p (the board's was 395 x 88)
	lobby.ZIndex = 10
	lobby.Visible = true
	for _, child in lobby:GetChildren() do
		if child:IsA("UIAspectRatioConstraint") then
			child:Destroy()
		end
	end
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = (0.154 * 1920) / (0.0611 * 1080)
	ratio.AspectType = Enum.AspectType.FitWithinMaxSize
	ratio.DominantAxis = Enum.DominantAxis.Width
	ratio.Parent = lobby
	note(lobby, "LOBBY: back to the lobby (D7), copied from ResultsScreen's board; Top5PlayersScreen shows it at Top5.ButtonsAt and calls onLobby")
	for _, d in lobby:GetDescendants() do
		if d:IsA("GuiObject") then
			note(d, "part of the LOBBY button (copied from ResultsScreen's board)")
		end
	end
	lobby.Parent = screen

	-- XP strip: +XP +COINS of the round, counting up; LEVEL UP! under it
	clean(screen, "XpStrip")
	local strip = nameTemplate:Clone()
	strip.Name = "XpStrip"
	strip.Position = UDim2.fromScale(0.5, 0.085)
	strip.Size = UDim2.fromScale(0.32, 0.044) -- 614 x 47.5 at 1080p
	strip.ZIndex = 6
	setTexts(strip, "+120 XP  +40 COINS")
	local stripRatio = Instance.new("UIAspectRatioConstraint")
	stripRatio.AspectRatio = (0.32 * 1920) / (0.044 * 1080)
	stripRatio.AspectType = Enum.AspectType.FitWithinMaxSize
	stripRatio.DominantAxis = Enum.DominantAxis.Width
	stripRatio.Parent = strip
	noteTextFrame(strip, "+XP +COINS of the round (D3), counting up from 0 at Top5.ButtonsAt; hidden without a reward")
	local level = nameTemplate:Clone()
	level.Name = "LevelUp"
	level.Position = UDim2.fromScale(0.5, 1.75)
	level.Size = UDim2.fromScale(0.4, 0.85)
	level.ZIndex = 3
	setTexts(level, "LEVEL UP!")
	level.Text.TextColor3 = GOLD
	level.Parent = strip
	noteTextFrame(level, "LEVEL UP! (gold) when the round levelled the player up, after the XP count")
	strip.Parent = screen
end)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	return "template additions failed: " .. tostring(err)
end
local added = 0
for _, d in top5:GetDescendants() do
	if d:GetAttribute(ADDED) then
		added += 1
	end
end
return "template additions done: " .. added .. " parts marked " .. ADDED
