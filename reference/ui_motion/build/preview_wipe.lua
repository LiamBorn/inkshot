-- Edit-mode preview of the respawn's SplatWipe (reference/ui_motion). A non-archivable copy of the live
-- InkSplatterScreen in StarterGui.UiMotionPreview, the wipe stepped by hand at 60 fps to DevTools attribute PreviewT
-- (seconds since the cover started), released at PreviewRelease (nil: still covered), left shown for a capture.
local StarterGui = game:GetService("StarterGui")
local ContentProvider = game:GetService("ContentProvider")
local dev = game.ServerStorage.DevTools
local F = loadstring(dev.FreshRequire.Source)()
local loader = F.new()
local Client = game.StarterPlayer.StarterPlayerScripts.Client
local SplatWipe = loader:Require(Client.UI.SplatWipe)
local ScreenCloner = loader:Require(Client.Controllers.UiScreens.ScreenCloner)

local old = StarterGui:FindFirstChild("UiMotionPreview")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "UiMotionPreview"
folder.Archivable = false
folder.Parent = StarterGui
local gui = ScreenCloner.CloneScreen(StarterGui.UI.InkSplatterScreen, folder, 200)
gui.Name = "WipePreview"
pcall(function()
	ContentProvider:PreloadAsync({ gui })
end)
local T = dev:GetAttribute("PreviewT") or 0.5
local release = dev:GetAttribute("PreviewRelease")
local handle = SplatWipe.Play({ Color = Color3.fromRGB(166, 240, 26), Screen = gui, Manual = true, Sound = false, Hold = 0.12 })
local t = 0
while t < T do
	t = math.min(T, t + 1 / 60)
	if release ~= nil and t >= release and handle:GetPhase() ~= "Clearing" then
		handle:Release(release)
	end
	handle:StepAt(t)
end
return string.format("T=%.2f phase %s covered %s diameter %.3f done %s", T, handle:GetPhase(), tostring(handle:IsCovered()), handle:GetDiameter(), tostring(handle:IsDone()))
