--!nocheck
-- Fixes after build.lua (TeleportingScreen draft), run once in Studio Edit mode. Anchors stay 0.5, 0.5.
-- 1. Text above 100 px: one-line labels ("FitLine") lose their UITextSizeConstraint (MaxTextSize 100). The
--    Scaler draws a line taller than 100 px at 100 px and enlarges it with a "BigText" UIScale, but the
--    constraint capped the RENDERED size at 100 as well, so "Test Map" (115.5 px) came out ~10 % small.
--    Below 100 px the Scaler uses TextScaled, which Roblox caps at 100 by itself.
-- 2. Each marker's round Well clips its avatar to the circle, as Figma's clipping frame does: Roblox's
--    ClipsDescendants only clips to the rectangle, so the Avatar moves into a full-size "AvatarClip"
--    CanvasGroup with a 0.5 UICorner (anything dropped in there, e.g. a player headshot, is clipped round).
local CHS = game:GetService("ChangeHistoryService")
local gui = game.StarterGui.UI.Drafts.TeleportingScreen
local screen = gui.Screen
local recording = CHS:TryBeginRecording("Teleporting: post-build fixes")
local caps = 0
for _, d in gui:GetDescendants() do
	if d:IsA("TextLabel") and d:GetAttribute("FitLine") then
		local cap = d:FindFirstChildOfClass("UITextSizeConstraint")
		if cap then
			cap:Destroy()
			caps += 1
		end
	end
end
local clips = 0
for _, marker in { "Marker1", "Marker2", "Marker3" } do
	local well = screen:FindFirstChild(marker) and screen[marker]:FindFirstChild("Well")
	assert(well, marker .. ".Well is missing")
	if well:FindFirstChild("AvatarClip") == nil then
		local avatar = well:FindFirstChild("Avatar")
		assert(avatar, marker .. ".Well.Avatar is missing")
		local clip = Instance.new("CanvasGroup")
		clip.Name = "AvatarClip"
		clip.AnchorPoint = Vector2.new(0.5, 0.5)
		clip.Position = UDim2.fromScale(0.5, 0.5)
		clip.Size = UDim2.fromScale(1, 1)
		clip.BackgroundTransparency = 1
		clip.BorderSizePixel = 0
		clip.ZIndex = avatar.ZIndex
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = clip
		clip.Parent = well
		avatar.Parent = clip -- same size as the Well: the avatar's scale position / size are unchanged
		well.ClipsDescendants = false
		clips += 1
	end
end
if recording then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return string.format("post-build: removed %d text caps on one-line labels, %d round avatar clips", caps, clips)
