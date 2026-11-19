-- Edit-mode preview of the death screen's Splat motion (reference/ui_motion). Builds a non-archivable copy of the
-- live SplattedScreen in StarterGui.UiMotionPreview, drives MatchHud's SplattedScreen at 60 fps up to the time in
-- ServerStorage.DevTools attribute PreviewT, and leaves it shown for a screen capture. Run preview_cleanup.lua after.
local StarterGui = game:GetService("StarterGui")
local ContentProvider = game:GetService("ContentProvider")
local dev = game.ServerStorage.DevTools
local F = loadstring(dev.FreshRequire.Source)()
local loader = F.new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local DeathScreen = loader:Require(Controllers.UIController.MatchHud.Screens.SplattedScreen)
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)

local old = StarterGui:FindFirstChild("UiMotionPreview")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "UiMotionPreview"
folder.Archivable = false
folder.Parent = StarterGui
local gui = ScreenCloner.CloneScreen(StarterGui.UI.SplattedScreen, folder, 200)
gui.Name = "SplattedPreview"
gui.Enabled = false
local T = dev:GetAttribute("PreviewT") or 1
local DIED = 1000
local screen = DeathScreen.new({
	LocalColor = function()
		return Color3.fromRGB(166, 240, 26)
	end,
	RequestRespawnNow = function() end,
	SetShown = function(shown)
		gui.Enabled = shown
	end,
	IsHudVisible = nil,
	CanRespawn = function()
		return true
	end,
}, function()
	return gui
end)
pcall(function()
	ContentProvider:PreloadAsync({ gui })
end)
screen:Show({
	KillerName = "LiamBorn",
	WeaponId = "InkAK",
	Color = Color3.fromRGB(224, 44, 216),
	RespawnAt = DIED + 5,
	DiedAt = DIED,
	KillerUserId = 156,
}, 0)
local now = 0
while now < T do
	now = math.min(T, now + 1 / 60)
	screen:Step({ Dt = 1 / 60, Now = now, ServerNow = DIED + now, Canvas = gui.AbsoluteSize, Scale = 1, Camera = nil })
end
local view = screen:Inspect()
return string.format("T=%.2f flood %.3f hit %s falling %s droplets %s entered %s count %s", T, view.Flood, tostring(view.Hit), tostring(view.Falling), tostring(view.Droplets), tostring(view.Entered), view.Count)
