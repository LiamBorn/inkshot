--!nocheck
-- Inventory v2 template (2026-10-14): turns a copy of the Figma import StarterGui.UI.Drafts.InventoryScreen_Import
-- into the live screen's shape, as StarterGui.UI.Drafts.InventoryScreen_V2 (reference/inventory_v2/PLAN.md §5 T1-T8).
-- Every GuiObject stays anchored 0.5, 0.5 in scale units of its parent (1920 x 1080 Board design px).
--   Screen
--     Backdrop                      full-screen dim behind everything (the lobby shows through, blurred by nothing)
--     Board (16:9)
--       Backpack [UIScale Phone]    Heading, CloseBtn (= BACK), Grid (ScrollingFrame: the binder lays slots out)
--       SideBar                     the party bar: Visible false, PartyEnabled false (stand-by)
--       PopupDim                    full-screen dim under the pop-up (Active: a click closes the card)
--       Popup [UIScale Phone]       Card [UIScale Pose] > Plate, Clip (ClipsDescendants) > CardView, OddsView, DetailsView
--     Templates (hidden)            Slot, Well, OddsRow
-- Button faces get a "Face" frame (UIScale Pose) holding their layers, so the binder can stamp them in without
-- touching UiFx's UiFxScale on the button. Refuses to overwrite: delete Drafts.InventoryScreen_V2 first to rebuild.
local CHS = game:GetService("ChangeHistoryService")
local drafts = game.StarterGui.UI.Drafts
local source = drafts:FindFirstChild("InventoryScreen_Import")
assert(source, "Drafts.InventoryScreen_Import is missing")
assert(drafts:FindFirstChild("InventoryScreen_V2") == nil, "Drafts.InventoryScreen_V2 already exists")

local W, H = 1920, 1080
local made = 0

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	if o:IsA("GuiObject") then
		o.AnchorPoint = Vector2.new(0.5, 0.5)
		o.BorderSizePixel = 0
	end
	o.Parent = parent
	made += 1
	return o
end
-- place a GuiObject by its design box (centre + size, px) inside a parent of design size pw x ph
local function box(o, pw, ph, cx, cy, w, h)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromScale(cx / pw, cy / ph)
	o.Size = UDim2.fromScale(w / pw, h / ph)
end
-- design box of a child (scale units) inside a parent of design size pw x ph
local function boxOf(o, pw, ph)
	return o.Position.X.Scale * pw, o.Position.Y.Scale * ph, o.Size.X.Scale * pw, o.Size.Y.Scale * ph
end
-- move `o` (inside a parent of design size pw x ph whose top-left is at (px, py) in some common space) into a new
-- parent of design size nw x nh at (nx, ny) in that same space, keeping its spot on screen
local function rehome(o, pw, ph, px, py, newParent, nw, nh, nx, ny)
	local cx, cy, w, h = boxOf(o, pw, ph)
	o.Parent = newParent
	box(o, nw, nh, px + cx - nx, py + cy - ny, w, h)
end
local function corner(o, radiusScale)
	return new("UICorner", { CornerRadius = UDim.new(radiusScale, 0) }, o)
end
local function stroke(o, color, thickness, transparency)
	local s = new("UIStroke", { Color = color, Thickness = thickness, Transparency = transparency or 0, LineJoinMode = Enum.LineJoinMode.Round }, o)
	s:SetAttribute("BaseThickness", thickness)
	return s
end
local function label(name, text, props, parent)
	local l = new("TextLabel", {
		Name = name, Text = text, BackgroundTransparency = 1, TextScaled = true, FontFace = Font.fromEnum(Enum.Font.FredokaOne),
		TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center,
	}, parent)
	for k, v in props or {} do
		l[k] = v
	end
	return l
end
local function gradient(o, top, bottom, rotation)
	return new("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = rotation or 90 }, o)
end
-- wrap a Figma "Base" button's layers in Face (size 1,1) with a Pose UIScale
local function faceUp(button)
	local face = new("Frame", { Name = "Face", BackgroundTransparency = 1, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 1 }, nil)
	for _, child in button:GetChildren() do
		if child:IsA("GuiObject") then
			child.Parent = face
		end
	end
	new("UIScale", { Name = "Pose" }, face)
	face.Parent = button
	return face
end
-- a pill (rounded frame + gradient + dark outline + label)
local function pill(name, parent, pw, ph, cx, cy, w, h, top, bottom, text, rotation)
	local p = new("Frame", { Name = name, BackgroundColor3 = Color3.new(1, 1, 1), Rotation = rotation or 0, Visible = false }, parent)
	box(p, pw, ph, cx, cy, w, h)
	corner(p, 0.5)
	gradient(p, top, bottom)
	stroke(p, Color3.fromRGB(10, 7, 18), 2)
	new("UIScale", { Name = "Pose" }, p)
	label("Text", text, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.8), ZIndex = 2 }, p)
	return p
end

local gui = source:Clone()
gui.Name = "InventoryScreen_V2"
gui.Enabled = false
gui:SetAttribute("Version", "InventoryV2")
gui:SetAttribute("Figma", "797:159 Inventory")
local screen = gui.Screen
local board = screen.Board

-- Backdrop: the dimmed lobby behind the whole screen (oversized so it reaches under notches)
local backdrop = new("Frame", { Name = "Backdrop", BackgroundColor3 = Color3.fromRGB(10, 8, 28), BackgroundTransparency = 0.38,
	Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.6, 1.6), ZIndex = 0, Active = false }, screen)
gradient(backdrop, Color3.fromRGB(26, 20, 60), Color3.fromRGB(8, 6, 22))
board.ZIndex = 1

-- Backpack: heading + big close + grid, one frame so phone mode scales them together
local BP = { x = 610, y = 118, w = 828, h = 409 } -- top-left + size (design px)
local backpack = new("Frame", { Name = "Backpack", BackgroundTransparency = 1, ZIndex = 1 }, board)
box(backpack, W, H, BP.x + BP.w / 2, BP.y + BP.h / 2, BP.w, BP.h)
new("UIScale", { Name = "Phone" }, backpack)
for _, name in { "Heading", "CloseBtn" } do
	rehome(board[name], W, H, 0, 0, backpack, BP.w, BP.h, BP.x, BP.y)
end
faceUp(backpack.CloseBtn)
new("UIScale", { Name = "Pose" }, backpack.Heading)
new("UIScale", { Name = "Pose" }, backpack.Heading.Icon)

-- Grid: a ScrollingFrame with headroom for the hover lift (8 px sides, 14 px top / bottom)
local oldGrid = board.Grid
local slotTemplate = oldGrid.Row1.Slot1
local GX, GY, GW, GH = 602, 274, 712, 261
local grid = new("ScrollingFrame", { Name = "Grid", BackgroundTransparency = 1, ZIndex = 2, ScrollBarThickness = 6,
	ScrollBarImageColor3 = Color3.new(1, 1, 1), ScrollBarImageTransparency = 0.35, ScrollingDirection = Enum.ScrollingDirection.Y,
	CanvasSize = UDim2.new(0, 0, 0, 0), ElasticBehavior = Enum.ElasticBehavior.WhenScrollable, Selectable = false }, backpack)
box(grid, BP.w, BP.h, GX + GW / 2 - BP.x, GY + GH / 2 - BP.y, GW, GH)
grid:SetAttribute("DesignHeight", GH)
grid:SetAttribute("Note", "slots are laid out by the binder: 6 columns, pitch 117 x 127 design px, first slot at 8, 14")

-- Templates
local templates = new("Frame", { Name = "Templates", BackgroundTransparency = 1, Visible = false, Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5, 0.5) }, screen)

-- Slot: Body (Pose) > Ring (hover / select), Card, Icon, ItemName, Count, New, Timer
local slot = slotTemplate:Clone()
slot.Name = "Slot"
slot.Parent = templates
box(slot, W, H, 960, 540, 111, 112)
local body = new("Frame", { Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, nil)
for _, child in slot:GetChildren() do
	if child:IsA("GuiObject") then
		child.Parent = body
	end
end
new("UIScale", { Name = "Pose" }, body)
body.Parent = slot
local ring = new("Frame", { Name = "Ring", BackgroundTransparency = 1, ZIndex = 0, Visible = false }, body)
box(ring, 111, 112, 50, 62, 110, 110)
corner(ring, 0.13)
stroke(ring, Color3.fromRGB(255, 226, 64), 4)
new("UIScale", { Name = "Pose" }, body.Icon)
pill("New", body, 111, 112, 27, 27, 50, 22, Color3.fromRGB(255, 110, 120), Color3.fromRGB(226, 24, 52), "NEW", -12)
pill("Timer", body, 111, 112, 34, 27, 64, 22, Color3.fromRGB(226, 255, 128), Color3.fromRGB(96, 190, 12), "29:59", 0)
new("UIScale", { Name = "Pose" }, body.Count)
-- Well: an empty slot (the card alone, faded)
local well = body.Card:Clone()
well.Name = "Well"
well.ImageTransparency = 0.45
well.Parent = templates
box(well, W, H, 960, 540, 102, 102)
oldGrid:Destroy()

-- Popup: Card (Pose) > Plate + Clip > CardView / OddsView / DetailsView, all 600 x 400 at the screen's centre
local crateCard, oddsCard = board.CrateCard, board.OddsCard
local CW, CH = 600, 400
local dim = new("Frame", { Name = "PopupDim", BackgroundColor3 = Color3.fromRGB(4, 3, 12), BackgroundTransparency = 1, Visible = false,
	Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), ZIndex = 50, Active = true }, board)
local popup = new("Frame", { Name = "Popup", BackgroundTransparency = 1, ZIndex = 60, Visible = false }, board)
box(popup, W, H, 960, 540, CW, CH)
new("UIScale", { Name = "Phone" }, popup)
local card = new("Frame", { Name = "Card", BackgroundTransparency = 1, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, popup)
new("UIScale", { Name = "Pose" }, card)
local plate = crateCard.Plate
plate.Parent = card
plate.ZIndex = 1
local clip = new("Frame", { Name = "Clip", BackgroundTransparency = 1, ClipsDescendants = true, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 2 }, card)

-- CardView (the Figma CrateCard)
local cardView = new("Frame", { Name = "CardView", BackgroundTransparency = 1, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }, clip)
for _, child in crateCard:GetChildren() do
	if child:IsA("GuiObject") then
		child.Parent = cardView
	end
end
for _, name in { "CloseBtn", "ContentsBtn", "Use1Btn", "Use5Btn", "Use10Btn" } do
	faceUp(cardView[name])
end
new("UIScale", { Name = "Pose" }, cardView.Title)
new("UIScale", { Name = "Pose" }, cardView.Icon)
new("UIScale", { Name = "Pose" }, cardView.Count)
pill("Stamp", cardView, CW, CH, 300, 200, 280, 66, Color3.fromRGB(226, 255, 128), Color3.fromRGB(96, 190, 12), "ACTIVE!", -10)
cardView.Stamp.ZIndex = 20
label("Notice", "", { Position = UDim2.fromScale(0.5, 385 / CH), Size = UDim2.fromScale(560 / CW, 24 / CH), Visible = false, ZIndex = 21,
	TextColor3 = Color3.fromRGB(255, 160, 160) }, cardView)
crateCard:Destroy()

-- OddsView (the Figma OddsCard; its plate is the shared one)
local oddsView = new("Frame", { Name = "OddsView", BackgroundTransparency = 1, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Visible = false }, clip)
oddsCard.Plate:Destroy()
for _, child in oddsCard:GetChildren() do
	if child:IsA("GuiObject") then
		child.Parent = oddsView
	end
end
faceUp(oddsView.CloseBtn)
new("UIScale", { Name = "Pose" }, oddsView.Title)
local oldList = oddsView.List
local LX, LY, LW, LH = boxOf(oldList, CW, CH)
local rowTemplate = oldList.Row1
local scrollThumb = oldList.ScrollBar
local list = new("ScrollingFrame", { Name = "List", BackgroundTransparency = 1, ZIndex = 4, ScrollBarThickness = 0,
	ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(0, 0, 0, 0), Selectable = false,
	ElasticBehavior = Enum.ElasticBehavior.WhenScrollable }, oddsView)
box(list, CW, CH, LX, LY, LW, LH)
list:SetAttribute("DesignHeight", LH)
list:SetAttribute("Note", "rows are laid out by the binder: 55 px rows, 62 px apart, then Fineprint")
-- the scrollbar: a faint track and the Figma white pill as the thumb (moved by the binder)
local tX, tY, tW = LX - LW / 2 + 555.5, LY, 15
local track = new("Frame", { Name = "ScrollTrack", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.92, ZIndex = 5 }, oddsView)
box(track, CW, CH, tX, tY, tW, LH - 12)
corner(track, 0.5)
local thumbH = scrollThumb.Size.Y.Scale * LH
scrollThumb.Parent = oddsView
scrollThumb.Name = "ScrollThumb"
scrollThumb.ZIndex = 6
box(scrollThumb, CW, CH, tX, LY - LH / 2 + 6 + thumbH / 2, tW, thumbH)
local fine = label("Fineprint", "", { TextColor3 = Color3.fromRGB(120, 120, 130), TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, ZIndex = 2 }, list)
box(fine, LW, LH, 265, 330, 530, 44)
new("UITextSizeConstraint", { MaxTextSize = 14 }, fine)
-- OddsRow template: Plate, Thumb (Back face + Icon), Info (Highlight, WeaponName, Description, Chance, Owned)
local row = rowTemplate:Clone()
row.Name = "OddsRow"
row.Parent = templates
box(row, W, H, 960, 540, 538, 55)
local owned = pill("Owned", row.Info, 421, 49, 200, 11.5, 64, 18, Color3.fromRGB(46, 118, 66), Color3.fromRGB(34, 88, 48), "OWNED", 0)
owned.Text.TextColor3 = Color3.fromRGB(112, 214, 120)
row.Thumb.Icon.ImageTransparency = 1 -- the binder puts the skinned gun (a ViewportFrame) in it
oldList:Destroy()

-- DetailsView (consumables): the odds frame's title + close, the description and the boost bar
local details = new("Frame", { Name = "DetailsView", BackgroundTransparency = 1, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Visible = false }, clip)
local dTitle = oddsView.Title:Clone()
dTitle.Text = "What it does"
dTitle.Parent = details
local dClose = oddsView.CloseBtn:Clone()
dClose.Parent = details
local desc = label("Body", "", { TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true,
	TextColor3 = Color3.fromRGB(225, 225, 232), ZIndex = 3 }, details)
box(desc, CW, CH, 300, 170, 540, 160)
new("UITextSizeConstraint", { MaxTextSize = 34 }, desc)
new("UIScale", { Name = "Pose" }, desc)
local status = new("Frame", { Name = "Status", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.92, ZIndex = 3 }, details)
box(status, CW, CH, 300, 300, 540, 50)
corner(status, 0.5)
new("UIScale", { Name = "Pose" }, status)
local fill = new("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5),
	Size = UDim2.fromScale(0.5, 1), ZIndex = 4 }, status)
fill.AnchorPoint = Vector2.new(0.5, 0.5)
fill.Position = UDim2.fromScale(0.25, 0.5)
corner(fill, 0.5)
gradient(fill, Color3.fromRGB(226, 255, 128), Color3.fromRGB(96, 190, 12))
label("Label", "LASTS 30:00 · NOT ACTIVE", { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.62), ZIndex = 5 }, status)
oddsCard:Destroy()

-- Party bar: stand-by (kept, hidden, not wired)
board.SideBar.Visible = false
board.SideBar:SetAttribute("PartyEnabled", false)
board.SideBar:SetAttribute("Note", "party system on stand-by (2026-10-14): nothing reads it yet")

-- every GuiObject anchored 0.5, 0.5
local off = {}
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		table.insert(off, d:GetFullName())
	end
end
assert(#off == 0, "anchors not 0.5: " .. table.concat(off, ", "))

local rec = CHS:TryBeginRecording("Inventory v2 template")
local ok, err = pcall(function()
	gui.Parent = drafts
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	gui:Destroy()
	error(err)
end
local n = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") then
		n += 1
	end
end
return string.format("Drafts.InventoryScreen_V2 built: %d GuiObjects (%d new instances), anchors off 0.5: 0", n, made)
