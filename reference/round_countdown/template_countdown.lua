-- Round countdown (2026-11-08): adds Content.Countdown { Phone, Ring, Number { Shadow, Text }, Caption } to the live GameLoadout screen, the look of the user's Figma "Countdown" 965:1805 (Gameplay Polishing) at 0.8: a mint ring (965:1807: 10 px stroke at 50 %, blur 10) and a white Fredoka number with a dark outline and a hard shadow. Bound by EquipViewV5:Countdown.
local CHS = game:GetService("ChangeHistoryService")
local live = game.StarterGui.UI.EquipScreen
assert(live:GetAttribute("Version") == "GameLoadout", "the live screen is not GameLoadout")
local content = live.Screen.Board.Content
assert(content:FindFirstChild("Countdown") == nil, "Countdown exists")
local W, H = 1920, 1080
local BOX_W, BOX_H = 440, 270
local RING_Y = 95
local DARK = Color3.fromHex("#0A0712")
local function P(x, y) return UDim2.fromScale(x, y) end
local function text(name, parent, pos, size, color, thickness, z, words)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Position = pos
	l.Size = size
	l.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	l.TextColor3 = color
	l.Text = words
	l.TextScaled = true
	l.ZIndex = z
	l:SetAttribute("FitLine", true)
	local stroke = Instance.new("UIStroke")
	stroke.Color = DARK
	stroke.Thickness = thickness
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke:SetAttribute("BaseThickness", thickness)
	stroke.Parent = l
	l.Parent = parent
	return l
end
local rec = CHS:TryBeginRecording("Round countdown template")
local ok, err = pcall(function()
	local frame = Instance.new("Frame")
	frame.Name = "Countdown"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Position = P(960.5 / W, 920 / H)
	frame.Size = P(BOX_W / W, BOX_H / H)
	frame.ZIndex = 5
	frame.Visible = false
	frame:SetAttribute("Note", "The round's countdown on a match server's opening pick (Figma Countdown 965:1805). The server's numbers: QueueConfig.Matchmaking.RoundCountdown")
	local phone = Instance.new("UIScale")
	phone.Name = "Phone"
	phone.Parent = frame
	local ring = Instance.new("ImageLabel")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Image = "rbxassetid://85213021442213"
	ring.ImageColor3 = Color3.fromHex("#D8FFCA")
	ring.ImageTransparency = 0.5
	ring.ScaleType = Enum.ScaleType.Stretch
	ring.Position = P(0.5, RING_Y / BOX_H)
	ring.Size = P(208 / BOX_W, 208 / BOX_H)
	ring.ZIndex = 1
	ring.Parent = frame
	local number = Instance.new("Frame")
	number.Name = "Number"
	number.AnchorPoint = Vector2.new(0.5, 0.5)
	number.BackgroundTransparency = 1
	number.BorderSizePixel = 0
	number.Position = P(0.5, RING_Y / BOX_H)
	number.Size = P(200 / BOX_W, 92 / BOX_H)
	number.ZIndex = 2
	number.Parent = frame
	text("Shadow", number, P(0.5, 0.5 + 3.2 / 92), P(1, 1), DARK, 6.4, 1, "10")
	text("Text", number, P(0.5, 0.5), P(1, 1), Color3.new(1, 1, 1), 6.4, 2, "10")
	text("Caption", frame, P(0.5, 228 / BOX_H), P(1, 34 / BOX_H), Color3.fromHex("#E3E8FF"), 3, 3, "ROUND STARTS IN")
	frame.Parent = content
end)
if rec then CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel) end
if not ok then error(err, 0) end
local off = 0
for _, d in content.Countdown:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then off += 1 end
end
return "Countdown added, children: " .. #content.Countdown:GetChildren() .. ", anchors off: " .. off