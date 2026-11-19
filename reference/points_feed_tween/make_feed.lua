--[[
	make_feed.lua — StarterGui.UI.CombatTextScreen.Screen.PointsFeed beside the crosshair (WIP place, 2026-10-08,
	user request: the "+Np" bar must not clip any other frame or button). Run in Studio (Edit).

	It was at (1408..1886, 467..656) at 1080p: under Settings K (502..548 since GameplayPolishing2.0), next to a full
	kill feed (down to 478), and long names ran off the screen's right edge. Now its left edge is 20 px right of the
	crosshair box (1080) and its top under a full kill feed (490): (1080..1558, 490..679). MaxRight = 1.2 feed widths
	(x 1654) is how far a label may grow (CombatTextScreen; its text scales down past it). Size unchanged.
]]
local feed = game:GetService("StarterGui").UI.CombatTextScreen.Screen.PointsFeed
local W, H = 1920, 1080
local width = feed.Size.X.Scale * W
local ratio = feed:FindFirstChildOfClass("UIAspectRatioConstraint")
local height = width / (if ratio ~= nil then ratio.AspectRatio else 1)
local left, top = 1080, 490
local before = string.format("(%.1f, %.1f)", feed.Position.X.Scale * W - width / 2, feed.Position.Y.Scale * H - height / 2)
feed.Position = UDim2.fromScale((left + width / 2) / W, (top + height / 2) / H)
feed:SetAttribute("MaxRight", 1.2)
-- the second bonus row is level with the gun list's top (y 657): its labels stop at the feed's right edge
local second = feed:FindFirstChild("BonusRow2")
if second ~= nil then
	second:SetAttribute("MaxRight", 1.0)
end
feed:SetAttribute("DX", left)
feed:SetAttribute("DY", top)
feed:SetAttribute("DW", width)
feed:SetAttribute("DH", height)
feed:SetAttribute(
	"Note",
	"2026-10-08 (user request): beside the crosshair, clear of Settings K, the kill feed and the gun list (was 1408..1886 x 467..656). MaxRight = how far a label may grow, in feed widths from its left edge (x 1654 at 1080p); a longer text scales down"
)
return string.format("PointsFeed %s -> (%.1f, %.1f) size %.1f x %.1f", before, left, top, width, height)
