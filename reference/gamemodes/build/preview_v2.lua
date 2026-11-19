-- preview_v2.lua — Edit-mode preview of Drafts.GamemodesScreen_V2 bound by the real binder (GamemodesScreen, through
-- FreshRequire), for screen_capture (Studio must be in front to draw). An unsaved, non-Archivable copy in StarterGui
-- (DisplayOrder 1000) with the Scaler's maths applied; a fake round (Capture the Flag on Tidewater, 2:31 left), the
-- version line and the user's headshot. STATE = "Rest" | "Hover" (the Join card hovered). Close it with
-- preview_close (game.StarterGui.GamemodesScreen_V2Preview:Destroy()).
local STATE = "__STATE__"
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Binder = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesScreen)
local old = game.StarterGui:FindFirstChild("GamemodesScreen_V2Preview")
if old then
	old:Destroy()
end
local gui = game.StarterGui.UI.Drafts.GamemodesScreen_V2:Clone()
gui.Name = "GamemodesScreen_V2Preview"
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
local scaler = gui:FindFirstChild("Scaler")
if scaler then
	scaler:Destroy()
end
gui.Parent = game.StarterGui
task.wait()
local s = gui.AbsoluteSize
local f = math.min(s.X / 1920, s.Y / 1080)
for _, d in gui:GetDescendants() do
	if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") then
		d.Thickness = math.max(d:GetAttribute("BaseThickness") * f, 0.75)
	elseif d:IsA("UIShadow") then
		local o = d:GetAttribute("BaseOffset")
		if typeof(o) == "Vector2" then
			d.Offset = UDim2.fromOffset(math.round(o.X * f), math.round(o.Y * f))
		end
		local b = d:GetAttribute("BaseBlur")
		if b then
			d.BlurRadius = UDim.new(0, math.round(b * f))
		end
	end
end
local binder = Binder.bind(gui, { Join = function() end, Soon = function() end, Back = function() end })
local now = workspace:GetServerTimeNow()
binder:SetRotation({ Phase = "Round", MapId = "TidewaterPlaza", ModeId = "CaptureTheFlag", RoundEndsAt = now + 151, Deployed = false }, now)
binder:SetVersion("v12544 (BETA) \u{2022} United States \u{2022} 31ms")
binder:SetHeadshot("rbxthumb://type=AvatarHeadShot&id=68666864&w=150&h=150")
if STATE == "Hover" then
	binder:SetHover("TeamDeathmatchCard", true)
end
for _ = 1, 90 do
	binder:Step(1 / 60, now)
end
gui:SetAttribute("PreviewBinderInspect", game:GetService("HttpService"):JSONEncode(binder:Inspect()))
local images = {}
for _, d in gui:GetDescendants() do
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
		table.insert(images, d)
	end
end
local failed = 0
game:GetService("ContentProvider"):PreloadAsync(images, function(_, status)
	if status ~= Enum.AssetFetchStatus.Success then
		failed += 1
	end
end)
local view = binder:Inspect()
return string.format("preview %dx%d, factor %.3f, %d images (%d failed) | strip: %s | %s | hover TDM %.2f", s.X, s.Y, f,
	#images, failed, view.StripLabels.Chip, view.StripLabels.Text, view.Cards[7].Hover)
