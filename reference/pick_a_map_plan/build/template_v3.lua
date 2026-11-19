-- template_v3.lua (2026-11-17, Pick A Map go-live; reference/pick_a_map_plan/build/CHANGES.md)
-- Builds StarterGui.UI.Drafts.MapVotingScreen_V3, the runtime template of the Pick A Map vote, from:
--   * the raw Figma import StarterGui.UI.Drafts.MapVotingScreen_PickAMap (NewInkShot 2246:3225): header texts, card art ids,
--     name / tag / REPLAY! text frames, pad hints;
--   * the live InkShotVote template (StarterGui.UI.MapVotingScreen): Screen.Tint, a card's Clip.Glint, Templates.VoterSplat
--     + PlusSplat (the binder clones them);
--   * two ring overlays made for this build (build/art/make_rings.py): the card plate with the photo window cut out, drawn
--     above the map photo so the photo's rectangle never shows past the window's chamfers / slants.
-- Every card holds both looks: Rest (the NonSelected navy plate) and Selected (the Selected · Legendary plate, slanted, x1.09;
-- its photo is cut along the slanted top edge by a turned CanvasGroup). All boxes are design px of the 1920 x 1080 board,
-- written as Scale of their parents, AnchorPoint 0.5, 0.5.
local CHS = game:GetService("ChangeHistoryService")
local UI = game:GetService("StarterGui"):FindFirstChild("UI")
assert(UI, "StarterGui.UI is missing")
local drafts = UI:FindFirstChild("Drafts")
assert(drafts, "Drafts missing")
local import = drafts:FindFirstChild("MapVotingScreen_PickAMap")
assert(import, "the raw import Drafts.MapVotingScreen_PickAMap is missing")
local live = UI:FindFirstChild("MapVotingScreen")
assert(live and live:GetAttribute("Version") == "InkShotVote", "the live InkShotVote template is missing")
assert(drafts:FindFirstChild("MapVotingScreen_V3") == nil, "Drafts.MapVotingScreen_V3 already exists")

local ID = {
	Plate = "rbxassetid://122080963213856", Inner = "rbxassetid://93878495778640", RingRest = "rbxassetid://99590156286045",
	Shade = "rbxassetid://118632626736382", Checker = "rbxassetid://78079219974895", Halftone = "rbxassetid://120170270444878",
	SelPlate = "rbxassetid://81915987476956", SelInner = "rbxassetid://137595703296971", RingSel = "rbxassetid://108697373862595",
	SelShade = "rbxassetid://111275165134302", SelChecker = "rbxassetid://90069874869297", Glow = "rbxassetid://88194385459130",
	Picture = "rbxassetid://108337289662090",
}
local NAVY = Color3.fromRGB(0, 5, 26)
local CARD_W, CARD_H = 400.3, 279.4
local ALPHA = 5.795022 -- the Selected window's top edge (deg)

local function box(inst, pw, ph, x, y, w, h)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale((x + w / 2) / pw, (y + h / 2) / ph)
	inst.Size = UDim2.fromScale(w / pw, h / ph)
	return inst
end
local function frame(name, parent, z)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end
local function image(name, parent, id, z, tint)
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.BorderSizePixel = 0
	i.Image = id
	i.ScaleType = Enum.ScaleType.Stretch
	i.ZIndex = z or 1
	if tint then
		i.ImageColor3 = tint
	end
	i.Parent = parent
	return i
end
local function uiscale(name, parent)
	local s = Instance.new("UIScale")
	s.Name = name
	s.Parent = parent
	return s
end
local function sourceAt(root, path)
	local cur = root
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	assert(cur, "missing " .. root.Name .. "." .. path)
	return cur
end

local gui = Instance.new("ScreenGui")
gui.Name = "MapVotingScreen_V3"
gui.Enabled = false
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui.DisplayOrder = live.DisplayOrder
gui:SetAttribute("Version", "PickAMap")
gui:SetAttribute("DesignWidth", 1920)
gui:SetAttribute("DesignHeight", 1080)
gui:SetAttribute("Figma", "2246:3225 Pick A Map (NewInkShot, ★ picks + Luckiest Guy, 2026-11-17)")
gui:SetAttribute("Built", "template_v3.lua 2026-11-17")
import.Scaler:Clone().Parent = gui

local screen = frame("Screen", gui, 1)
screen.AnchorPoint = Vector2.new(0.5, 0.5)
screen.Position = UDim2.fromScale(0.5, 0.5)
screen.Size = UDim2.fromScale(1, 1)
local tint = live.Screen.Tint:Clone()
tint.ZIndex = 1
tint.Parent = screen
local board = import.Screen.Board:Clone()
for _, c in board:GetChildren() do
	if c:IsA("GuiObject") then
		c:Destroy()
	end
end
board.ZIndex = 2
board.Parent = screen

-- Header: Title, Next (hidden), Bar { Track (the underline), Fill (+ Window gradient), Shine (+ Band gradient), Flash }
local header = sourceAt(import, "Screen.Board.Header"):Clone()
header.ZIndex = 3
header.Parent = board
uiscale("Phone", header)
local underline = header:FindFirstChild("Underline")
local timer = header:FindFirstChild("Timer")
local fillSource = timer:FindFirstChild("Fill")
local bar = frame("Bar", header, underline.ZIndex)
bar.AnchorPoint = underline.AnchorPoint
bar.Position = underline.Position
bar.Size = underline.Size
local function full(inst, z, name)
	inst.Name = name
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale(0.5, 0.5)
	inst.Size = UDim2.fromScale(1, 1)
	inst.Rotation = 0
	inst.ZIndex = z
	inst.Parent = bar
	return inst
end
local track = full(underline, 1, "Track")
local fill = full(fillSource:Clone(), 2, "Fill")
local window = Instance.new("UIGradient")
window.Name = "Window"
window.Transparency = NumberSequence.new(1)
window.Parent = fill
local shine = full(fillSource:Clone(), 3, "Shine")
shine.Visible = false
local band = Instance.new("UIGradient")
band.Name = "Band"
band.Transparency = NumberSequence.new(1)
band.Parent = shine
local flash = full(underline:Clone(), 4, "Flash")
flash.ImageColor3 = Color3.new(1, 1, 1)
flash.ImageTransparency = 1
timer:Destroy()
track:SetAttribute("Note", "M1: draws out from its centre; M7 flash = Flash")
fill:SetAttribute("Note", "M7: the timer fill; the binder opens Window (UIGradient) from the centre")
shine:SetAttribute("Note", "M7 / E2: the 120 px tick shine (Band UIGradient)")
local nextTitle = header:FindFirstChild("Next")
nextTitle.Visible = false
nextTitle:SetAttribute("Note", "M10: replaces the Title at the reveal")

-- Cards: a full-board holder; Card1..3 at the rest boxes
local cards = frame("Cards", board, 2)
cards.AnchorPoint = Vector2.new(0.5, 0.5)
cards.Position = UDim2.fromScale(0.5, 0.5)
cards.Size = UDim2.fromScale(1, 1)
uiscale("Phone", cards)
local srcCard = sourceAt(import, "Screen.Board.Cards.Card1")
local glint = live.Screen.Board.Cards.Card1.Clip.Glint
local LEFTS = { 302, 742.9, 1183.8 }
local PICTURES = {
	sourceAt(import, "Screen.Board.Cards.Card1.Photo.Picture").Image,
	sourceAt(import, "Screen.Board.Cards.Card2.Photo.Picture").Image,
	sourceAt(import, "Screen.Board.Cards.Card3.Photo.Picture").Image,
}
local function textClone(name, parent, x, y, w, h, z)
	local src = srcCard:FindFirstChild(name)
	assert(src, "import Card1." .. name .. " missing")
	local c = src:Clone()
	box(c, CARD_W, CARD_H, x, y, w, h)
	c.ZIndex = z
	c.Parent = parent
	return c
end
for index = 1, 3 do
	local card = frame("Card" .. index, cards, index)
	box(card, 1920, 1080, LEFTS[index], 398.5, CARD_W, CARD_H)
	-- the winner's soft white glow (M10 / E4), centred on the Selected plate
	local glow = image("Glow", card, ID.Glow, 1)
	box(glow, CARD_W, CARD_H, 217.45 - 258.5, 119.15 - 194, 517, 388)
	glow.ImageTransparency = 0.45
	glow.Visible = false
	glow:SetAttribute("Note", "M10 / E4: the winner's glow 0 -> 55 % -> 25 %")
	-- Rest look (board box 293.4, 395 418 x 297 for card 1)
	local rest = frame("Rest", card, 2)
	box(rest, CARD_W, CARD_H, -8.6, -3.5, 418, 297)
	local RW, RH = 418, 297
	box(image("Plate", rest, ID.Plate, 1, NAVY), RW, RH, 7.6, 2.5, 403, 282)
	box(image("Inner", rest, ID.Inner, 2), RW, RH, 0, 0, 418, 297)
	local clip = frame("Clip", rest, 3)
	box(clip, RW, RH, 16.2, 11.1, 385.06, 264.16)
	clip.ClipsDescendants = true
	local picture = image("Picture", clip, PICTURES[index], 1)
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = UDim2.fromScale(1.06, 1.06)
	picture.ScaleType = Enum.ScaleType.Crop
	picture:SetAttribute("Overscan", 0.06)
	picture:SetAttribute("Note", "the map picture: MapPictures.For(mapId, modeId) at runtime (Crop: the window is 385 x 264)")
	local g = glint:Clone()
	g.ZIndex = 2
	g.Parent = clip
	box(image("Ring", rest, ID.RingRest, 4), RW, RH, 0, 0, 418, 297)
	box(image("Shade", rest, ID.Shade, 5), RW, RH, 15.2, 10.1, 388, 267)
	box(image("Checker", rest, ID.Checker, 6), RW, RH, 15.2, 10.1, 388, 267)
	box(image("Halftone", rest, ID.Halftone, 7), RW, RH, 11.8, 6.4, 394, 274)
	-- Selected look (board box 1175.1, 356.55 452.6 x 327.8 for card 3), hidden at rest
	local sel = frame("Selected", card, 3)
	box(sel, CARD_W, CARD_H, -8.7, -41.95, 452.6, 327.8)
	sel.Visible = false
	sel:SetAttribute("Note", "M2: the Selected · Legendary look (hover / pad focus, else your vote, D2)")
	local SW, SH = 452.6, 327.8
	box(image("Plate", sel, ID.SelPlate, 1), SW, SH, 0, 0, 452, 323)
	box(image("Inner", sel, ID.SelInner, 2), SW, SH, 0.6, 5.8, 452, 322)
	local sclip = frame("Clip", sel, 3)
	box(sclip, SW, SH, 18.1, 16.45, 417.327, 289.28) -- the window, 2 px in on the left, 1 px on the right / bottom
	sclip.ClipsDescendants = true
	-- the slanted top edge: a CanvasGroup turned -ALPHA whose top edge runs along it (it clips its content); the picture
	-- inside turns back +ALPHA, centred on the window (make_rings.py checks the ring covers the rest)
	local cut = Instance.new("CanvasGroup")
	cut.Name = "Cut"
	cut.BackgroundTransparency = 1
	cut.BorderSizePixel = 0
	cut.AnchorPoint = Vector2.new(0.5, 0.5)
	cut.Position = UDim2.fromScale(226.111 / 417.327, 209.567 / 289.28)
	cut.Size = UDim2.fromScale(480 / 417.327, 380 / 289.28)
	cut.Rotation = -ALPHA
	cut.ZIndex = 1
	cut.Parent = sclip
	local spic = image("Picture", cut, PICTURES[index], 1)
	spic.AnchorPoint = Vector2.new(0.5, 0.5)
	spic.Position = UDim2.fromScale(228.650 / 480, 124.090 / 380)
	spic.Size = UDim2.fromScale(445.547 / 480, 307.697 / 380)
	spic.Rotation = ALPHA
	spic.ScaleType = Enum.ScaleType.Crop
	spic:SetAttribute("Overscan", 0.06)
	local sg = glint:Clone()
	sg.ZIndex = 2
	sg.Parent = cut
	box(image("Ring", sel, ID.RingSel, 4), SW, SH, 0, 0, 452.6, 327.8)
	box(image("Shade", sel, ID.SelShade, 5), SW, SH, 15.1, 15.5, 423, 293)
	box(image("Checker", sel, ID.SelChecker, 6), SW, SH, 13.3, 16.0, 423, 292)
	-- Content: name, mode tag, voters, REPLAY! (a "Look" UIScale grows it x1.085 with the Selected look, M2)
	local content = frame("Content", card, 4)
	box(content, CARD_W, CARD_H, 0, 0, CARD_W, CARD_H)
	uiscale("Look", content)
	textClone("MapName", content, 201.61 - 176, 248.4 - 19.6, 352, 39.2, 1)
	local tag = textClone("ModeTag", content, 53 - 37, 32 - 18, 74, 36, 2)
	tag.Label.Name = "Text" -- the binder's units read a "Text" label (VoteModel.modeShort goes here)
	local voters = frame("Voters", content, 3)
	box(voters, CARD_W, CARD_H, 0, 0, CARD_W, CARD_H)
	voters:SetAttribute("Note", "the binder parents voter splats (Voter_<UserId>) here")
	local replay = textClone("Replay", content, 60.1 - 65.05, -20.3 - 16.4, 130.1, 32.8, 4)
	replay.Visible = index == 1
	replay:SetAttribute("Note", "D5: shown on the option just played")
	tag:SetAttribute("Note", "D4: CTF / TDM / FFA (VoteModel.modeShort)")
end

-- Pad hints (D16, gamepad only): Vote, Choose, Close (lobby only); the binder centres the shown ones
local hints = sourceAt(import, "Screen.Board.PadHints"):Clone()
hints.ZIndex = 4
hints.Visible = false
hints.Parent = board
uiscale("Phone", hints)
local vote = hints:FindFirstChild("Vote")
local close = vote:Clone()
close.Name = "Close"
close.Parent = hints
close.Glyph.BackgroundColor3 = Color3.fromRGB(216, 58, 58)
local function setLabel(holder, text)
	for _, d in holder:GetDescendants() do
		if d:IsA("TextLabel") and (d.Name == "Text" or d.Name == "Shadow") then
			d.Text = text
		end
	end
end
setLabel(close.Label, "CLOSE")
close.Key.Text = "B"
close.Visible = false
close:SetAttribute("Note", "lobby servers only (Esc / B close there)")
hints:SetAttribute("Note", "D16: gamepad only; the binder lays the shown hints out centred")

-- Templates: the live vote's voter splat (ring now white, D7) and +N splat (Luckiest Guy); no ink (D9: no Drop / Burst)
local templates = live.Screen.Templates:Clone()
for _, name in { "Drop", "Burst" } do
	local t = templates:FindFirstChild(name)
	if t then
		t:Destroy()
	end
end
local ring = templates.VoterSplat.Ring
ring.UIStroke.Color = Color3.new(1, 1, 1)
ring:SetAttribute("Note", "D7: your splat's white ring")
local count = templates.PlusSplat.Count
count.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
count.TextColor3 = NAVY
templates.Parent = screen

-- every GuiObject anchored at its centre
local off = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(off, d:GetFullName())
	end
end
assert(#off == 0, "anchors not 0.5: " .. table.concat(off, ", "))
local rec = CHS:TryBeginRecording("Pick A Map template_v3")
local ok, err = pcall(function()
	gui.Parent = drafts
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, tostring(err))
local counts = {}
for _, d in gui:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
end
local list = {}
for k, v in counts do
	table.insert(list, k .. "=" .. v)
end
table.sort(list)
return gui:GetFullName() .. " built: " .. table.concat(list, ", ")
