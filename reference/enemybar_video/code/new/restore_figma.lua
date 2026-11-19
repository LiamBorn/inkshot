--!nocheck
-- (2026-10-07, user request) "make the enemy health bar how it originally was, but using the color of the new one
-- and the effect/tween of the new one": the Figma capsule back (outline, drop shadow, rounded ends, gloss), its
-- fill painted the video's salmon pink, plus the video version's Ghost (near-white lost health) and Flash (the hit
-- line). The video version goes to Drafts.Backups.EnemyHealthbar_Video. No name label (the original had none).
local CHS = game:GetService("ChangeHistoryService")
local UI = game.StarterGui.UI
local screen = UI.GameplayHUDScreen.Screen
local backups = UI.Drafts.Backups
local current = screen:FindFirstChild("EnemyHealthbar")
local figma = backups:FindFirstChild("EnemyHealthbar_Figma")
assert(current and current.Bar:FindFirstChild("Flash") and current:FindFirstChild("PlayerName"), "the live bar is not the video version")
assert(figma and figma.Bar:FindFirstChild("Fill"), "Drafts.Backups.EnemyHealthbar_Figma is missing")
assert(backups:FindFirstChild("EnemyHealthbar_Video") == nil, "EnemyHealthbar_Video already exists")
local PINK = Color3.fromRGB(226, 124, 140)
local report = {}
local recording = CHS:TryBeginRecording("Enemy health bar: the Figma capsule in the video's pink")
local ok, err = pcall(function()
	local old = figma:FindFirstChild("Bar").Fill:FindFirstChildOfClass("UIGradient")
	local oldKeys = {}
	if old then
		for _, k in old.Color.Keypoints do
			table.insert(oldKeys, string.format("%.2f:(%d,%d,%d)", k.Time, k.Value.R * 255, k.Value.G * 255, k.Value.B * 255))
		end
	end
	table.insert(report, "Figma fill gradient was " .. table.concat(oldKeys, " "))
	local restored = figma:Clone()
	-- the video version out, the capsule in (same place in the screen)
	current.Name = "EnemyHealthbar_Video"
	current:SetAttribute("Note", "The 2026-10-07 restyle after the user's video (name, square see-through bar); replaced the same day by the Figma capsule in its colours")
	current.Parent = backups
	restored.Name = "EnemyHealthbar"
	restored.Position = current.Position
	restored.Size = current.Size
	restored.Visible = false
	restored.Parent = screen
	local bar = restored.Bar
	local fill = bar.Fill
	-- the fill in the video's pink, keeping the capsule's shading: each gradient key keeps its brightness
	-- relative to the old fill's middle key
	local gradient = fill:FindFirstChildOfClass("UIGradient")
	if gradient then
		local keys = gradient.Color.Keypoints
		local mid = keys[math.ceil(#keys / 2)].Value
		local midL = (mid.R + mid.G + mid.B) / 3
		local new = {}
		for _, k in keys do
			local l = (k.Value.R + k.Value.G + k.Value.B) / 3
			local f = if midL > 0 then l / midL else 1
			table.insert(new, ColorSequenceKeypoint.new(k.Time, Color3.new(math.clamp(PINK.R * f, 0, 1), math.clamp(PINK.G * f, 0, 1), math.clamp(PINK.B * f, 0, 1))))
		end
		gradient.Color = ColorSequence.new(new)
		fill.BackgroundColor3 = Color3.new(1, 1, 1)
	else
		fill.BackgroundColor3 = PINK
	end
	fill:SetAttribute("Note", "Health left: the video's salmon pink with the capsule's shading (EnemyBars sizes it)")
	fill.ZIndex = 2
	-- the video's effect parts: Ghost (rounded like the fill) and Flash
	local ghost = current.Bar.Ghost:Clone()
	ghost.AnchorPoint = fill.AnchorPoint
	ghost.Position = UDim2.new(ghost.Position.X.Scale, 0, fill.Position.Y.Scale, fill.Position.Y.Offset)
	ghost.Size = UDim2.new(ghost.Size.X.Scale, 0, fill.Size.Y.Scale, fill.Size.Y.Offset)
	local corner = fill:FindFirstChildOfClass("UICorner")
	if corner then corner:Clone().Parent = ghost end
	ghost.ZIndex = 1
	ghost.Parent = bar
	local flash = current.Bar.Flash:Clone()
	flash.ZIndex = 3
	flash.Visible = false
	flash.Parent = bar
	restored:SetAttribute("Note", "Look only (hidden): EnemyBars copies it over enemies. The Figma capsule, filled with the 2026-10-07 video's salmon pink, with its Ghost (lost health, near-white) and Flash (the hit line); the video's square version is in Drafts.Backups.EnemyHealthbar_Video")
	table.insert(report, "restored the capsule; fill pink; Ghost + Flash added")
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, err)
local off = 0
for _, d in screen.EnemyHealthbar:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then off += 1 end
end
table.insert(report, "not centre-anchored: " .. off)
return table.concat(report, "\n")
