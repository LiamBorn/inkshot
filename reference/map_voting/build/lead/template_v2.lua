--[[
	template_v2.lua (lead, 2026-10-22; reference/map_voting/build/CONTRACT.md "Runtime tree"): builds the runtime template
	StarterGui.UI.Drafts.MapVotingScreen_V2 for MatchHud.Screens.MapVotingScreenV2 from the import
	Drafts.MapVotingScreen_Import (Figma MapVoting 1259:419, map pictures in the cards since 2026-10-22). Run once in Edit
	(execute_luau through the build server); it refuses to overwrite.

	Changes to the import (everything else stays as imported):
	  * Screen.Tint: a full-screen #0B0816 frame behind the Board (E1's tint; transparent at rest).
	  * each Card: the card's own look (background, UIGradient, UICorner, UIShadows) moves to a new `Face`; the card itself
	    turns into a transparent holder that does not clip, so the selection frames can sit 2 px outside it. A new `Clip`
	    (ClipsDescendants) holds Picture, Grain, Shade, Halftone, Gloss + a hidden `Glint` band (I2) + `Voters` (the binder
	    parents voter splats there). `Border` (the card's stroke, drawn above the art) stays a card child, then MapName,
	    ModeTag, `Replay` (the import's Board.Replay moved into Card1, cloned into Card2 / Card3, hidden), `Dim`, `Mine` (4 px
	    white frame: your pick) and `Focus` (hover / gamepad / roulette frame), both hidden.
	  * Bar.Fill: the native fill the import skipped (its Figma stroke is a gradient): white base + UIGradient #EADCFF ->
	    #B994FF -> #EADCFF, UIStroke white 60 % transparent 1.5 px, pill corners, sized as drawn (179 px, centred); `Shine`
	    (I4 band) and `Flash` (I5 / R1) inside it.
	  * Screen.Templates (hidden): VoterSplat { Splat, Head (circle, 44 px of the 77 px splat: D9) { Photo }, Ring (lavender,
	    yours: V6) }, PlusSplat { Splat, Count }, Drop (a white circle picture, tinted per use), Burst (the white splat
	    tinted lavender: R3's goo burst).
	The gui: Version = "InkShotVote" (the dispatcher's mark), the live MapVotingScreen's ScreenGui settings, Enabled false.
	Every GuiObject's AnchorPoint is asserted 0.5, 0.5.
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local NAME = "MapVotingScreen_V2"
local CIRCLE = "rbxassetid://120483436772212" -- art/drop_circle.png (white circle, 128 px)
local CARD = Vector2.new(393, 210)
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(11, 8, 22)
local LAVENDER = Color3.fromRGB(185, 148, 255)

local UI = game:GetService("StarterGui"):WaitForChild("UI")
local drafts = UI:FindFirstChild("Drafts")
assert(drafts ~= nil, "no StarterGui.UI.Drafts")
assert(drafts:FindFirstChild(NAME) == nil, NAME .. " already exists: rename it _old first")
local source = drafts:FindFirstChild("MapVotingScreen_Import")
assert(source ~= nil and source:IsA("ScreenGui"), "no Drafts.MapVotingScreen_Import")
local live = UI:FindFirstChild("MapVotingScreen")
assert(live ~= nil and live:IsA("ScreenGui"), "no live MapVotingScreen")

local function frame(name: string, parent: Instance, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end
local function corner(parent: Instance, scale: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
	return c
end
local function stroke(parent: Instance, thickness: number, colour: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = colour
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s:SetAttribute("BaseThickness", thickness) -- the Scaler scales it with the screen
	s.Parent = parent
	return s
end
local function band(parent: Instance, rotation: number): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 1), NumberSequenceKeypoint.new(0.5, 0.15),
		NumberSequenceKeypoint.new(0.65, 1), NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = parent
	return g
end
local function need(parent: Instance, name: string): Instance
	local child = parent:FindFirstChild(name)
	assert(child ~= nil, parent:GetFullName() .. " has no " .. name)
	return child
end

local gui = source:Clone()
gui.Name = NAME
gui.Enabled = false
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = live.ZIndexBehavior
gui.DisplayOrder = live.DisplayOrder
gui:SetAttribute("Version", "InkShotVote")
gui:SetAttribute("Figma", "1259:419 MapVoting (InkShot, map pictures 2026-10-22)")
gui:SetAttribute("Built", "template_v2.lua 2026-10-22")

local screen = need(gui, "Screen") :: Frame
local board = need(screen, "Board") :: Frame
board.ZIndex = 2

-- E1 tint behind the board
local tint = frame("Tint", screen, 1)
tint.BackgroundColor3 = INK
tint.BackgroundTransparency = 1
tint:SetAttribute("Note", "E1: the binder fades it to 0.82 (18 %) while the vote shows")

-- cards
local cards = need(board, "Cards") :: Frame
local replaySource = need(board, "Replay") :: GuiObject
local card1 = need(cards, "Card1") :: Frame
-- Replay's design box in Card1's space (the import placed it on the Board: centre (414.7, 438.5), 131.2 x 34.7;
-- Card1's centre on the Board = (550.5, 560))
local REPLAY_POS = UDim2.fromScale(0.5 + (414.7 - 550.5) / CARD.X, 0.5 + (438.5 - 560) / CARD.Y)
local REPLAY_SIZE = UDim2.fromScale(131.2 / CARD.X, 34.7 / CARD.Y)

for index = 1, 3 do
	local card = need(cards, "Card" .. index) :: Frame
	local face = frame("Face", card, 1)
	face.BackgroundColor3 = card.BackgroundColor3
	face.BackgroundTransparency = card.BackgroundTransparency
	for _, item in card:GetChildren() do
		if item:IsA("UIGradient") or item:IsA("UICorner") or item:IsA("UIShadow") then
			item.Parent = face
		end
	end
	card.BackgroundTransparency = 1
	card.ClipsDescendants = false
	local clip = frame("Clip", card, 2)
	clip.ClipsDescendants = true
	for _, name in { "Picture", "Grain", "Shade", "Halftone", "Gloss" } do
		local part = need(card, name) :: GuiObject
		part.Parent = clip
	end
	need(clip, "Picture"):SetAttribute("Note", "the map picture: MapPictures.For(mapId, modeId) at runtime")
	local glint = frame("Glint", clip, 6)
	glint.Size = UDim2.fromScale(0.24, 1.6)
	glint.Rotation = 18
	glint.BackgroundColor3 = WHITE
	glint.BackgroundTransparency = 0.6
	glint.Visible = false
	band(glint, 0)
	glint:SetAttribute("Note", "I2: the gloss glint the binder sweeps across the card")
	local voters = frame("Voters", clip, 7)
	voters:SetAttribute("Note", "the binder parents voter splats (Voter_<UserId>) here")
	local border = need(card, "Border") :: Frame
	border.ZIndex = 3
	for _, name in { "MapName", "ModeTag" } do
		local unit = need(card, name) :: GuiObject
		unit.ZIndex = 4
	end
	local replay = if index == 1 then replaySource else replaySource:Clone()
	replay.Parent = card
	replay.Position = REPLAY_POS
	replay.Size = REPLAY_SIZE
	replay.ZIndex = 5
	replay.Visible = false
	replay:SetAttribute("Note", "D5: shown when the option replays the round just played")
	local dim = frame("Dim", card, 6)
	dim.BackgroundColor3 = INK
	dim.BackgroundTransparency = 1
	corner(dim, 8 / CARD.Y)
	for _, spec in { { "Mine", 4, 0, "B3: your pick (white 4 px frame + lavender glow)" }, { "Focus", 3, 0.25, "B1 / B6 / R2: hover, gamepad selection, roulette" } } do
		local f = frame(spec[1], card, 8)
		f.Size = UDim2.fromScale(1 + 4 / CARD.X, 1 + 4 / CARD.Y)
		f.Visible = false
		corner(f, 10 / (CARD.Y + 4))
		stroke(f, spec[2], WHITE, spec[3])
		f:SetAttribute("Note", spec[4])
	end
end

-- the voter splat template (card 1's sample) -> Templates
local templates = frame("Templates", screen, 3)
templates.Visible = false
templates:SetAttribute("Note", "parts the binder clones; never shown")
local voter = need(card1, "VoterSplat") :: Frame
voter.Parent = templates
voter.Position = UDim2.fromScale(0.5, 0.5)
local splat = need(voter, "Splat") :: ImageLabel
local photo = need(voter, "Photo") :: ImageLabel
local headCentre = UDim2.fromScale(photo.Position.X.Scale, photo.Position.Y.Scale)
local head = frame("Head", voter, 2)
head.Position = headCentre
head.Size = UDim2.fromScale(44 / 77, 44 / 77)
head.BackgroundColor3 = WHITE
head.BackgroundTransparency = 0
corner(head, 0.5)
head.ClipsDescendants = true
photo.Parent = head
photo.Position = UDim2.fromScale(0.5, 0.5)
photo.Size = UDim2.fromScale(1, 1)
photo.ZIndex = 3
corner(photo, 0.5)
photo:SetAttribute("Note", "the voter's AvatarHeadShot (rbxthumb) at runtime")
local ring = frame("Ring", voter, 4)
ring.Position = headCentre
ring.Size = UDim2.fromScale(50 / 77, 50 / 77)
ring.Visible = false
corner(ring, 0.5)
stroke(ring, 3, LAVENDER, 0)
ring:SetAttribute("Note", "V6: your splat's lavender ring")
splat.ZIndex = 1

local plus = frame("PlusSplat", templates, 1)
plus.Size = voter.Size
local plusSplat = splat:Clone()
plusSplat.Parent = plus
local count = Instance.new("TextLabel")
count.Name = "Count"
count.AnchorPoint = Vector2.new(0.5, 0.5)
count.Position = UDim2.fromScale(0.5, 0.47)
count.Size = UDim2.fromScale(0.62, 0.4)
count.BackgroundTransparency = 1
count.Font = Enum.Font.FredokaOne
count.Text = "+3"
count.TextScaled = true
count.TextColor3 = Color3.fromRGB(42, 22, 96)
count.ZIndex = 2
count.Parent = plus

local drop = Instance.new("ImageLabel")
drop.Name = "Drop"
drop.AnchorPoint = Vector2.new(0.5, 0.5)
drop.Position = UDim2.fromScale(0.5, 0.5)
drop.Size = UDim2.fromScale(0.02, 0.02)
drop.BackgroundTransparency = 1
drop.Image = CIRCLE
drop.ImageColor3 = WHITE
drop.Parent = templates
drop:SetAttribute("Note", "a goo droplet (E2 lavender, V2 white, R1 lavender); the binder tints and sizes it")

local burst = splat:Clone()
burst.Name = "Burst"
burst.ImageColor3 = Color3.fromRGB(201, 173, 255)
burst.Parent = templates
burst:SetAttribute("Note", "R3: the winner's lavender goo burst")

-- the bar's fill (native), shine and flash
local bar = need(board, "Bar") :: Frame
local track = need(bar, "Track") :: Frame
local fill = frame("Fill", bar, (track.ZIndex or 1) + 1)
fill.Size = UDim2.fromScale(179 / 1252, 1)
fill.BackgroundColor3 = WHITE
fill.BackgroundTransparency = 0
fill.ClipsDescendants = true
corner(fill, 0.5)
local fillGradient = Instance.new("UIGradient")
fillGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(234, 220, 255)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(185, 148, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(234, 220, 255)),
})
fillGradient.Parent = fill
stroke(fill, 1.5, WHITE, 0.6)
fill:SetAttribute("Note", "the timer: grows from the track's centre (E5 / I4 / I5 / R1)")
local shine = frame("Shine", fill, 2)
shine.Size = UDim2.fromScale(0.2, 1.4)
shine.BackgroundColor3 = WHITE
shine.BackgroundTransparency = 0.15
shine.Visible = false
band(shine, 0)
local flash = frame("Flash", fill, 3)
flash.BackgroundColor3 = WHITE
flash.BackgroundTransparency = 1

-- anchors
local off = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
		table.insert(off, d:GetFullName())
	end
end
assert(#off == 0, "anchors not 0.5, 0.5: " .. table.concat(off, ", "))

local recording = ChangeHistoryService:TryBeginRecording("MapVotingScreen_V2 template")
local ok, err = pcall(function()
	gui.Parent = drafts
end)
if recording then
	ChangeHistoryService:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)

local counts = {}
for _, d in gui:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
end
return string.format("%s built: Frame=%d ImageLabel=%d TextLabel=%d UIStroke=%d | anchors off: 0", gui:GetFullName(),
	counts.Frame or 0, counts.ImageLabel or 0, counts.TextLabel or 0, counts.UIStroke or 0)
