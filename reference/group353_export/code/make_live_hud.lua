-- How StarterGui.UI.Drafts.TeamDeathmatchHUDScreen (the Group 353 import) became the live
-- StarterGui.UI.GameplayHUDScreen on 2026-10-04. Run in Studio (Edit mode, execute_luau) in three steps;
-- kept here as run, so the same template can be rebuilt after a re-import of Group 353.
-- Step 1 also moved the Group 307 HUD to StarterGui.UI.Drafts.GameplayHUDScreen_Group307 (backup).

------------------------------------------------------------------------------------------------
-- Step 1: transform a copy of the import to GameplayScreen's part contract, then swap it in
------------------------------------------------------------------------------------------------
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local drafts = ui:FindFirstChild("Drafts")
local source = drafts and drafts:FindFirstChild("TeamDeathmatchHUDScreen")
local oldHud = ui:FindFirstChild("GameplayHUDScreen")
assert(source and oldHud, "missing source or current HUD")
assert(drafts:FindFirstChild("GameplayHUDScreen_Group307") == nil, "backup name already used")

local DEAD_CROSS = oldHud.Screen.Top.Roster.LimePlayer1.Dead.Image -- reuse the old HUD's splatted cross

local hud = source:Clone()
local screen = hud.Screen

-- (1) designer text frames: "X" + "XShadow" labels -> Frame "X" { Shadow, Text } (the old HUD's shape)
local function wrap(label: TextLabel, shadow: TextLabel?, frameName: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = frameName
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = label.AnchorPoint
	frame.Position = label.Position
	frame.Size = label.Size
	frame.Rotation = label.Rotation
	frame.Visible = label.Visible
	frame.ZIndex = if shadow then math.min(label.ZIndex, shadow.ZIndex) else label.ZIndex
	frame.Parent = label.Parent
	if shadow then
		local dx = (shadow.Position.X.Scale - label.Position.X.Scale) / math.max(label.Size.X.Scale, 1e-6)
		local dy = (shadow.Position.Y.Scale - label.Position.Y.Scale) / math.max(label.Size.Y.Scale, 1e-6)
		shadow.Name = "Shadow"
		shadow.AnchorPoint = Vector2.zero
		shadow.Position = UDim2.fromScale(dx, dy)
		shadow.Size = UDim2.fromScale(1, 1)
		shadow.Rotation = 0
		shadow.ZIndex = 1
		shadow.Parent = frame
	end
	label.Name = "Text"
	label.AnchorPoint = Vector2.zero
	label.Position = UDim2.fromScale(0, 0)
	label.Size = UDim2.fromScale(1, 1)
	label.Rotation = 0
	label.ZIndex = 2
	label.Parent = frame
	return frame
end
local pairs_ = {}
for _, d in screen:GetDescendants() do
	if d:IsA("TextLabel") and d.Parent and d.Parent:FindFirstChild(d.Name .. "Shadow") then
		table.insert(pairs_, d)
	end
end
for _, label in pairs_ do
	local shadow = label.Parent:FindFirstChild(label.Name .. "Shadow")
	if label.Name == "Text" then
		shadow.Name = "Shadow" -- already inside its frame (the score boxes)
	else
		wrap(label, shadow, label.Name)
	end
end
for _, row in { screen.KillFeed.Kill1, screen.KillFeed.Kill2 } do
	for _, name in { "Killer", "Victim" } do
		local label = row:FindFirstChild(name)
		if label and label:IsA("TextLabel") then
			wrap(label, nil, name)
		end
	end
end

-- (2) crosshair: Points { Label = text frame } (the ammo text, HP number and LOW INK copy its style)
screen.Crosshair.Points:FindFirstChild("Points").Name = "Label"

-- (3) top bar: the score plates are the art the code paints in each team's ink
screen.Top.TopBar.LimeScore.Art.Name = "Blob"
screen.Top.TopBar.MagentaScore.Art.Name = "Blob"

-- (4) kill bar cards: Blob (the badge, team ink), Well + Weapon (avatar headshot), Dead (splatted cross)
for _, card in screen.Top.Roster:GetChildren() do
	if card:IsA("GuiObject") then
		local badge = card:FindFirstChild("Badge")
		badge.Name = "Blob"
		badge.ZIndex = 1
		local center = badge.Position -- AnchorPoint 0.5, 0.5
		local function inner(name: string, class: string, k: number, z: number): GuiObject
			local item = Instance.new(class)
			item.Name = name
			item.BackgroundTransparency = 1
			item.BorderSizePixel = 0
			item.AnchorPoint = Vector2.new(0.5, 0.5)
			item.Position = center
			item.Size = UDim2.fromScale(badge.Size.X.Scale * k, badge.Size.Y.Scale * k)
			item.ZIndex = z
			item.Parent = card
			return item
		end
		local well = inner("Well", "Frame", 0.7, 2) -- step 2 sets 0.74 (the badge's inner disc)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = well
		local photo = inner("Weapon", "ImageLabel", 0.7, 3) :: ImageLabel
		photo.Image = ""
		local dead = inner("Dead", "ImageLabel", 0.45, 4) :: ImageLabel
		dead.Image = DEAD_CROSS
		dead.Visible = false
		for _, name in { "Rank", "Score" } do
			card:FindFirstChild(name).ZIndex = 5
		end
		-- "#16" needs more room than the design's "1": widen the rank box to the right
		local rank = card:FindFirstChild("Rank")
		local s = rank.Size
		rank.Position = rank.Position + UDim2.fromScale(s.X.Scale * (3.1 - 1) / 2, 0)
		rank.Size = UDim2.new(s.X.Scale * 3.1, 0, s.Y.Scale, 0)
	end
end

-- (5) kill feed rows: the slot between the names for the weapon model / pictogram
for _, row in { screen.KillFeed.Kill1, screen.KillFeed.Kill2 } do
	local weapon = Instance.new("ImageLabel")
	weapon.Name = "Weapon"
	weapon.BackgroundTransparency = 1
	weapon.BorderSizePixel = 0
	weapon.Image = ""
	weapon.AnchorPoint = Vector2.zero
	weapon.Position = UDim2.fromScale(0.375, 0.08)
	weapon.Size = UDim2.fromScale(0.2, 0.84)
	weapon.ZIndex = 5
	weapon.Parent = row
end

-- (6) loadout slots: Blob (the tile, painted per state), Weapon (placeholder art), Well (holds the model)
for i = 1, 3 do
	local button = screen.Loadout:FindFirstChild("Item" .. i .. "Btn")
	button.Tile.Name = "Blob"
	local icon = button.Icon
	icon.Name = "Weapon"
	local well = Instance.new("Frame")
	well.Name = "Well"
	well.BackgroundTransparency = 1
	well.BorderSizePixel = 0
	well.AnchorPoint = icon.AnchorPoint
	well.Position = icon.Position
	well.Size = icon.Size -- step 2 divides it by 1.45 (GameplayScreen ITEM_ICON_SIZE)
	well.ZIndex = icon.ZIndex + 1
	well.Parent = button
end

-- (7) health bar: the fill shrinks from the right (left-anchored)
local fill = screen.Loadout.HealthBar.Fill
local fs = fill.Size
fill.AnchorPoint = Vector2.new(0, 0.5)
fill.Position = UDim2.fromScale(0, 0.5)
fill.Size = UDim2.new(fs.X.Scale, 0, fs.Y.Scale, 0)

-- (8) ink tank: the rotated Figma bar rebuilt upright, filling from the bottom
local bar = screen.InkTank.Bar
bar.Rotation = 0
bar.AnchorPoint = Vector2.zero
bar.Position = UDim2.fromScale(0, 0)
bar.Size = UDim2.fromScale(1, 1)
local grad = bar:FindFirstChildOfClass("UIGradient")
if grad then grad.Rotation = 0 end -- the dark-to-navy shade runs across the bar, as in Figma
local inkFill = bar.Fill
inkFill.AnchorPoint = Vector2.new(0, 1)
inkFill.Position = UDim2.fromScale(0, 1)
inkFill.Size = UDim2.fromScale(1, 0.3) -- Figma: 122 of 405 px
local gloss = inkFill.Gloss
gloss.AnchorPoint = Vector2.zero
gloss.Position = UDim2.fromScale(0.175, 0.14)
gloss.Size = UDim2.fromScale(0.15, 0.705)

-- (9) the screen itself
hud.Name = "GameplayHUDScreen"
hud.Enabled = false
hud:SetAttribute("FigmaNode", "Splatoon UI › Gameplay HUD › Group 353 (358:146)")
hud:SetAttribute("Figma", nil)

local rec = CHS:TryBeginRecording("Replace GameplayHUDScreen with the Group 353 HUD")
oldHud.Name = "GameplayHUDScreen_Group307"
oldHud.Parent = drafts
hud.Parent = ui
source:Destroy()
if rec then CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end

------------------------------------------------------------------------------------------------
-- Step 2: fit runtime text and models (after the first test run)
------------------------------------------------------------------------------------------------
local function align(frame: Instance, alignment: Enum.TextXAlignment)
	for _, label in frame:GetChildren() do
		if label:IsA("TextLabel") then
			label.TextXAlignment = alignment
		end
	end
end
screen = ui.GameplayHUDScreen.Screen
align(screen.ModeLabel.Mode, Enum.TextXAlignment.Left) -- shorter mode names hug the star
local time = screen.Top.TopBar.Timer.Time -- "10:00" / "+1:23" keep the authored size
local centre = time.Position.X.Scale + time.Size.X.Scale * (0.5 - time.AnchorPoint.X)
time.AnchorPoint = Vector2.new(0.5, 0.5)
time.Position = UDim2.fromScale(centre, time.Position.Y.Scale)
time.Size = UDim2.fromScale(0.36, time.Size.Y.Scale)
align(time, Enum.TextXAlignment.Center)
for _, side in { screen.Top.TopBar.LimeScore, screen.Top.TopBar.MagentaScore } do -- three-digit scores
	side.Score.Size = UDim2.fromScale(0.3, side.Score.Size.Y.Scale)
	align(side.Score, Enum.TextXAlignment.Center)
end
for _, card in screen.Top.Roster:GetChildren() do
	if card:IsA("GuiObject") then
		align(card.Rank, Enum.TextXAlignment.Left) -- "#1" .. "#16" from the design's left edge
		local badge = card.Blob
		for _, name in { "Well", "Weapon" } do -- the photo fills the badge's inner disc (0.75 of it)
			card[name].Size = UDim2.fromScale(badge.Size.X.Scale * 0.74, badge.Size.Y.Scale * 0.74)
		end
	end
end
for i = 1, 3 do -- the model is drawn at 1.45x the well: well = the design's icon box / 1.45
	local button = screen.Loadout["Item" .. i .. "Btn"]
	local icon = button.Weapon
	button.Well.Size = UDim2.fromScale(icon.Size.X.Scale / 1.45, icon.Size.Y.Scale / 1.45)
	button.Well.Position = icon.Position
	button.Well.AnchorPoint = icon.AnchorPoint
end
ui.GameplayHUDScreen:SetAttribute("TeamColors", true)

------------------------------------------------------------------------------------------------
-- Step 3: kill feed rows anchored top-left (GameplayScreen moves rows to UDim2.new(0, 0, slot * step, 0))
------------------------------------------------------------------------------------------------
for _, name in { "Kill1", "Kill2" } do
	local row = screen.KillFeed[name]
	local p, s, a = row.Position, row.Size, row.AnchorPoint
	row.AnchorPoint = Vector2.zero
	row.Position = UDim2.new(p.X.Scale - s.X.Scale * a.X, 0, p.Y.Scale - s.Y.Scale * a.Y, 0)
end
