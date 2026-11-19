--!nocheck
--[[
	tools/template.lua (2026-10-28, hit markers + kill streak; reference/hit_kill_fx/build/CHANGES.md). Adds to the live
	templates; no existing part changes:
	  UI.CombatTextScreen.Screen.DamageNumbers: InkHit (RedHit restyled: the reference video's red, a dark maroon edge,
	    a dark shadow down-right, x1.55, tilted -7: the reference's italics in FredokaOne), Spike (the ink shard picture,
	    red), attribute Look = "Ink" ("Classic" = the 2026-10-07 white / gold / red numbers: the rollback)
	  UI.GameplayHUDScreen.Screen.XPFeed: Templates.Line.Streak + StreakCore (the kill streak, XP10), attribute
	    KillStreak = true (false = off)
	Refuses to run twice (InkHit / Streak already there).
]]
local UI = game:GetService("StarterGui").UI
local CHS = game:GetService("ChangeHistoryService")
local SPIKE = "rbxassetid://112654885613250"
local STREAK = "rbxassetid://117173002857702"
local dn = UI.CombatTextScreen.Screen.DamageNumbers
local feed = UI.GameplayHUDScreen.Screen.XPFeed
local line = feed.Templates.Line
assert(dn:FindFirstChild("InkHit") == nil, "InkHit already exists")
assert(line:FindFirstChild("Streak") == nil, "Line.Streak already exists")
local out = {}
local rec = CHS:TryBeginRecording("Hit markers Ink look + kill streak")
local ok, err = pcall(function()
	-- the Ink numbers
	local red = dn.RedHit
	local ink = red:Clone()
	ink.Name = "InkHit"
	ink.Size = UDim2.fromScale(red.Size.X.Scale * 1.55, red.Size.Y.Scale * 1.55)
	ink.Position = UDim2.fromScale(red.Position.X.Scale, -0.12)
	ink.Rotation = -7
	ink.ZIndex = 4
	ink.Visible = false
	ink:SetAttribute("Note", "2026-10-28 Ink look (reference/hit_kill_fx): every hit draws in this (the reference video's red, in FredokaOne like the rest of the game); CombatTextScreen puts it left of the enemy's head with the reference's pop and finish")
	local text = ink:FindFirstChild("Text")
	local shadow = ink:FindFirstChild("Shadow")
	local grad = text:FindFirstChildOfClass("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("FF6A6A")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("FF2E2E")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("D10F1F")),
	})
	grad.Rotation = 90
	for _, label in { text, shadow } do
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Color = Color3.fromHex("4A0712")
			stroke.Thickness = 4.2
		end
	end
	shadow.TextColor3 = Color3.fromHex("14040A")
	shadow.Position = UDim2.fromScale(0.515, 0.565)
	shadow.TextTransparency = 0.12
	ink.Parent = dn
	-- the hit marker's ink shard
	local spike = Instance.new("ImageLabel")
	spike.Name = "Spike"
	spike.Image = SPIKE
	spike.ImageColor3 = Color3.fromRGB(255, 42, 42)
	spike.BackgroundTransparency = 1
	spike.BorderSizePixel = 0
	spike.AnchorPoint = Vector2.new(0.5, 0.5)
	spike.Position = UDim2.fromScale(0.5, 1.1)
	spike.Size = UDim2.fromOffset(34, 11)
	spike.ScaleType = Enum.ScaleType.Stretch
	spike.ZIndex = 0
	spike.Visible = false
	spike:SetAttribute("Note", "2026-10-28 Ink look: the hit marker's ink shard (a long teardrop, its point at the hit); CombatTextScreen bursts copies out of the hit point and sizes them; recolour with ImageColor3")
	spike.Parent = dn
	dn:SetAttribute("Look", "Ink")
	dn:SetAttribute("LookNote", "2026-10-28: Ink = the reference video 2 hit markers (every hit red in InkHit, left of the enemy, ink shards); Classic = the 2026-10-07 white / gold / red numbers (rollback)")
	-- the kill streak (XP10): behind the whole line, the core drawn over the smear (same ZIndex, later child)
	local function streakPart(name, size, pos, transparency)
		local img = Instance.new("ImageLabel")
		img.Name = name
		img.Image = STREAK
		img.ImageColor3 = Color3.new(1, 1, 1)
		img.ImageTransparency = transparency
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Size = size
		img.Position = pos
		img.ScaleType = Enum.ScaleType.Stretch
		img.ZIndex = 0
		img.Visible = false
		img.Parent = line
		return img
	end
	local smear = streakPart("Streak", UDim2.fromScale(1.3, 1.5), UDim2.fromScale(0.5, 0.5), 0.06)
	smear:SetAttribute("Note", "2026-10-28 XP10: the kill streak behind a Kill line (the reference video's light streak, as goo); Final.XPFeed tints it your ink, splats it in, then it dries")
	local core = streakPart("StreakCore", UDim2.fromScale(1.17, 0.63), UDim2.fromScale(0.5, 0.46), 0.3)
	core:SetAttribute("Note", "2026-10-28 XP10: the kill streak's white glossy core (fades first)")
	feed:SetAttribute("KillStreak", true)
	feed:SetAttribute("KillStreakNote", "2026-10-28 XP10 (reference/hit_kill_fx): a Kill line splats a goo streak behind it; false = off")
	table.insert(out, string.format("InkHit %s rot %d, Spike, Look=%s | Line.Streak + StreakCore, KillStreak=%s",
		tostring(ink.Size), ink.Rotation, tostring(dn:GetAttribute("Look")), tostring(feed:GetAttribute("KillStreak"))))
end)
if rec then
	CHS:FinishRecording(rec, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
if not ok then
	error(err)
end
return table.concat(out, "\n")
