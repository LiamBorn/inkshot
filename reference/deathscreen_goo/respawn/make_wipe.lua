-- Respawn wipe (2026-10-07, user request: "Do the respawn transition like the video too"), Studio Edit mode, one
-- undo step. Refuses to run twice. Adds StarterGui.UI.InkSplatterScreen.Screen.GooWipe (hidden):
--   Hole  white art, opaque with a soft blob hole in the middle; GooWipe paints it with the player's ink (InkTint)
--   Glow  the white glow around the hole's rim (NoTint)
-- The design preview here: lime, the hole at 70 % of the width. All anchors 0.5, 0.5.
local CHS = game:GetService("ChangeHistoryService")
local screenGui = game.StarterGui.UI:FindFirstChild("InkSplatterScreen")
assert(screenGui and screenGui:FindFirstChild("Screen"), "no StarterGui.UI.InkSplatterScreen")
local root = screenGui.Screen
assert(not root:FindFirstChild("GooWipe"), "Screen.GooWipe exists already")
local HOLE = "rbxassetid://78753942192806"
local GLOW = "rbxassetid://122278375493943"

local wipe = Instance.new("Frame")
wipe.Name = "GooWipe"
wipe.AnchorPoint = Vector2.new(0.5, 0.5)
wipe.Position = UDim2.fromScale(0.5, 0.5)
wipe.Size = UDim2.fromScale(1, 1)
wipe.BackgroundTransparency = 1
wipe.BorderSizePixel = 0
wipe.Visible = false
wipe.ZIndex = 10 -- above the splats
wipe:SetAttribute("Note", "The respawn wipe (UI/GooWipe; the user's reference video): the player's ink covers at once with a glow in the middle, then the hole opens from the centre past the corners. Hole = white art painted with the ink; Glow stays white. The binder sizes both and adds solid ink panels around them.")
local function picture(name: string, image: string, z: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1.4, 1.4) -- the hole (half the picture) at 70 % of the width
	label.SizeConstraint = Enum.SizeConstraint.RelativeXX
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Image = image
	label.ScaleType = Enum.ScaleType.Stretch
	label.ZIndex = z
	label.Parent = wipe
	return label
end
local recording = CHS:TryBeginRecording("Respawn wipe: InkSplatterScreen.Screen.GooWipe")
local hole = picture("Hole", HOLE, 1)
hole.ImageColor3 = Color3.fromRGB(178, 240, 44)
hole:SetAttribute("InkTint", true)
local glow = picture("Glow", GLOW, 2)
glow.ImageColor3 = Color3.new(1, 1, 1)
glow.ImageTransparency = 0.1
glow:SetAttribute("NoTint", true)
wipe.Parent = root
if recording then
	CHS:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local screens = 0
for _, child in game.StarterGui.UI:GetChildren() do
	if child:IsA("ScreenGui") then
		screens += 1
	end
end
return string.format("InkSplatterScreen.Screen.GooWipe: Hole %s, Glow %s | UI screens %d", hole.Image, glow.Image, screens)
