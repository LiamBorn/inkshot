--!nocheck
-- Fixes after build.lua (Drafts.SplattedScreen_Deathscreen), run once in Studio Edit mode. Anchors stay 0.5, 0.5.
-- 1. Text above 100 px: one-line labels ("FitLine") lose their UITextSizeConstraint (MaxTextSize 100), which
--    capped the RENDERED size under the Scaler's BigText UIScale (found on Teleporting, 2026-10-06).
-- 2. The avatar well clips its person icon to the circle, as Figma's round frame does: Roblox's ClipsDescendants
--    only clips to the rectangle, so the Glyph (and the empty Avatar box) move into a full-size "AvatarClip"
--    CanvasGroup with a 0.5 UICorner (a player headshot dropped in there is clipped round too).
-- 3. The countdown's "Seconds" label is as wide as the well's inside, so "10" fits at the same text size.
-- 4. The slime border: Screen.Border holds the 1.5x export cut 3 x 3 (the empty centre left out). It covers the
--    whole screen (no aspect lock, ScreenInsets None): the tiles stretch with the screen like the live
--    SplattedScreen's border, and overlap by 1 px so no seam shows between them.
local CHS = game:GetService("ChangeHistoryService")
local gui = game.StarterGui.UI.Drafts:FindFirstChild("SplattedScreen_Deathscreen")
assert(gui, "Drafts.SplattedScreen_Deathscreen is missing (run build.lua first)")
local screen = gui.Screen
assert(screen:FindFirstChild("Border") == nil, "Screen.Border already exists (post_build already ran)")

local TILES = {
	r0c0 = "rbxassetid://91439083432935",
	r0c1 = "rbxassetid://113825515963845",
	r0c2 = "rbxassetid://138292704893252",
	r1c0 = "rbxassetid://94414195920235",
	r1c2 = "rbxassetid://135842095593528",
	r2c0 = "rbxassetid://111109489646671",
	r2c1 = "rbxassetid://132673463123337",
	r2c2 = "rbxassetid://108737228493639",
}
local CENTER = Vector2.new(0.5, 0.5)

local recording = CHS:TryBeginRecording("Deathscreen: post-build fixes")
local ok, result = pcall(function()
	-- 1. no text cap on one-line labels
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

	-- 2. the avatar well's round clip
	local well = screen.SplatCard.AvatarWell
	local clip = Instance.new("CanvasGroup")
	clip.Name = "AvatarClip"
	clip.AnchorPoint = CENTER
	clip.Position = UDim2.fromScale(0.5, 0.5)
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = clip
	clip:SetAttribute("Note", "Round clip: pictures in here (Glyph, a headshot in Avatar) are cut to the circle")
	local moved = 0
	for _, name in { "Avatar", "Glyph" } do
		local part = well:FindFirstChild(name)
		if part then
			clip.ZIndex = math.min(clip.ZIndex, part.ZIndex)
			part.Parent = clip -- the clip has the well's size: scale positions / sizes are unchanged
			moved += 1
		end
	end
	clip.Parent = well
	well.ClipsDescendants = false

	-- 3. room for two digits
	local seconds = screen.SplatCard.Countdown.Well.Seconds
	seconds.Size = UDim2.new(120 / 150, 0, seconds.Size.Y.Scale, seconds.Size.Y.Offset)
	seconds:SetAttribute("BaseSize", nil) -- the Scaler re-reads the size

	-- 4. the slime border, behind everything
	local border = Instance.new("Frame")
	border.Name = "Border"
	border.AnchorPoint = CENTER
	border.Position = UDim2.fromScale(0.5, 0.5)
	border.Size = UDim2.fromScale(1, 1)
	border.BackgroundTransparency = 1
	border.BorderSizePixel = 0
	border.ZIndex = 0
	border:SetAttribute("Note", "The slime border (Figma Slime Border, 1.5x) in 3 x 3 tiles, stretched to the whole screen; swap a tile's Image to change it")
	local tiles = 0
	for key, asset in TILES do
		local r, c = tonumber(string.sub(key, 2, 2)), tonumber(string.sub(key, 4, 4))
		local tile = Instance.new("ImageLabel")
		tile.Name = string.format("TileR%dC%d", r, c)
		tile.AnchorPoint = CENTER
		tile.Position = UDim2.fromScale((c + 0.5) / 3, (r + 0.5) / 3)
		tile.Size = UDim2.new(1 / 3, 1, 1 / 3, 1) -- 1 px overlap: no seam at fractional pixels
		tile.BackgroundTransparency = 1
		tile.BorderSizePixel = 0
		tile.Image = asset
		tile.ScaleType = Enum.ScaleType.Stretch
		tile.ZIndex = 0
		tile.Parent = border
		tiles += 1
	end
	border.Parent = screen

	return string.format("removed %d text caps; AvatarClip holds %d parts; Seconds widened; Border with %d tiles", caps, moved, tiles)
end)
if recording then
	CHS:FinishRecording(recording, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
end
assert(ok, result)

local off = 0
for _, d in gui:GetDescendants() do
	if d:IsA("GuiObject") and d.AnchorPoint ~= CENTER then
		off += 1
	end
end
return result .. string.format("; GuiObjects not anchored 0.5,0.5: %d", off)
