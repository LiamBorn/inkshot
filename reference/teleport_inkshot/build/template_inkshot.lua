-- Builds StarterGui.UI.Drafts.StageMapScreen_InkShot from the live StageMapScreen (Figma "Teleporting" 493:875) for the
-- InkShot Teleporting frame (Splatoon UI › InkShot › Teleporting, 994:3551). The title, description and marker of the
-- new frame are the same parts (same Figma values), so they are kept; the key bar and the example markers 2-3 go;
-- the X well (Close + Badge) and the version line are added at the frame's values. Every anchor 0.5, 0.5.
-- (2026-10-16, reference/teleport_inkshot/build/CHANGES.md)
local CHS = game:GetService("ChangeHistoryService")
local ui = game.StarterGui.UI
local live = ui:FindFirstChild("StageMapScreen")
assert(live and live:GetAttribute("Figma") and string.find(live:GetAttribute("Figma"), "493:875", 1, true), "live StageMapScreen is not the Teleporting design")
assert(ui.Drafts:FindFirstChild("StageMapScreen_InkShot") == nil, "Drafts.StageMapScreen_InkShot already exists")
local rec = CHS:TryBeginRecording("Teleporting InkShot template")

local DW, DH = 1920, 1080
local gui = live:Clone()
gui.Name = "StageMapScreen_InkShot"
gui.Enabled = false
gui:SetAttribute("Figma", "Splatoon UI › InkShot › Teleporting (994:3551)")
gui:SetAttribute("Version", "TeleportingInkShot")
local screen = gui.Screen
for _, name in { "SuperJumpBar", "Marker2", "Marker3" } do
	local part = screen:FindFirstChild(name)
	if part then
		part:Destroy()
	end
end

local fredoka = screen.Marker1.Username.FontFace

-- X well: 100 x 100 at (1718, 103) -> centre (1768, 153); the well is the marker's well (same gradient / stroke)
local close = Instance.new("ImageButton")
close.Name = "Close"
close.AnchorPoint = Vector2.new(0.5, 0.5)
close.Position = UDim2.fromScale(1768 / DW, 153 / DH)
close.Size = UDim2.fromScale(100 / DW, 100 / DH)
close.BackgroundTransparency = 1
close.Image = ""
close.AutoButtonColor = false
close.ZIndex = 8
close:SetAttribute("Note", "Closes the map (MapController connects Activated). Badge = the key that closes it.")
local ar = Instance.new("UIAspectRatioConstraint")
ar.AspectRatio = 1
ar.Parent = close
local pose = Instance.new("UIScale")
pose.Name = "Pose"
pose.Parent = close

local well = screen.Marker1.Well:Clone()
local clip = well:FindFirstChild("AvatarClip")
if clip then
	clip:Destroy()
end
well.Name = "Well"
well.AnchorPoint = Vector2.new(0.5, 0.5)
well.Position = UDim2.fromScale(0.5, 0.5)
well.Size = UDim2.fromScale(1, 1)
well.ZIndex = 2
well.Parent = close

-- "X": Fredoka Bold 75, white, 4 px outside black stroke; box 52 x 91 at (24, 5) in the well
local x = Instance.new("TextLabel")
x.Name = "X"
x.AnchorPoint = Vector2.new(0.5, 0.5)
x.Position = UDim2.fromScale(0.5, 0.505)
x.Size = UDim2.fromScale(0.52, 0.91)
x.BackgroundTransparency = 1
x.Text = "X"
x.TextScaled = true
x.TextColor3 = Color3.new(1, 1, 1)
x.FontFace = fredoka
x.ZIndex = 3
x:SetAttribute("FitLine", true)
local xs = Instance.new("UIStroke")
xs.Color = Color3.new(0, 0, 0)
xs.Thickness = 4
xs:SetAttribute("BaseThickness", 4)
xs.Parent = x
x.Parent = close

-- Badge: the marker's key cap at 0.62 on the well's lower right (the key that closes the map: M / VIEW / none)
local badge = screen.Marker1.Keycap:Clone()
badge.Name = "Badge"
badge.AnchorPoint = Vector2.new(0.5, 0.5)
badge.Position = UDim2.fromScale(0.815, 0.795)
badge.Size = UDim2.fromScale(0.31, 0.31)
badge.ZIndex = 4
local bs = badge:FindFirstChildOfClass("UIStroke")
if bs then
	bs:SetAttribute("BaseThickness", 2)
	bs.Thickness = 2
end
local sh = badge:FindFirstChildOfClass("UIShadow")
if sh then
	sh:SetAttribute("BaseOffset", Vector2.new(0, 2))
	sh:SetAttribute("BaseSpread", 4)
end
local key = badge:FindFirstChild("Key")
if key and key:IsA("TextLabel") then
	key.Text = "M"
	key.Size = UDim2.fromScale(0.6, 0.808)
end
badge.Parent = close
close.Parent = screen

-- Version line: Fredoka Bold 20, black at 38 %, centred at y 1027 (box 328 x 24 at (796, 1015)); wider box for
-- longer country names, the text keeps its 24 px line
local version = Instance.new("TextLabel")
version.Name = "Version"
version.AnchorPoint = Vector2.new(0.5, 0.5)
version.Position = UDim2.fromScale(0.5, 1027 / DH)
version.Size = UDim2.fromScale(640 / DW, 24 / DH)
version.BackgroundTransparency = 1
version.Text = "v12544 (BETA) • United States • 31ms"
version.TextScaled = true
version.TextColor3 = Color3.new(0, 0, 0)
version.TextTransparency = 0.62
version.FontFace = fredoka
version.ZIndex = 8
version:SetAttribute("FitLine", true)
local va = Instance.new("UIAspectRatioConstraint")
va.AspectRatio = 640 / 24
va.Parent = version
version.Parent = screen

-- every anchor 0.5, 0.5
local off = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
		off += 1
	end
end
gui.Parent = ui.Drafts
if rec then
	CHS:FinishRecording(rec, Enum.FinishRecordingOperation.Commit)
end
local names = {}
for _, c in screen:GetChildren() do
	table.insert(names, c.Name)
end
table.sort(names)
return "built Drafts.StageMapScreen_InkShot: " .. table.concat(names, ", ") .. " | anchors off: " .. off
