-- preview_mm.lua — mm-gm (2026-10-20): Edit-mode preview of the live StarterGui.UI.GamemodesScreen bound by the real
-- binder (GamemodesController.GamemodesScreen through FreshRequire), for screen_capture (Studio must be in front to
-- draw). An unsaved, non-Archivable copy in StarterGui (DisplayOrder 1000) with the Scaler's maths applied, the version
-- line and the user's headshot. STATE = "Rest" | "Hover" (Capture the Flag hovered) | "SearchCTF" / "Search1v1" (the
-- SEARCHING chip + outline on that card) | "Splash" (a queue press on Capture the Flag, 0.12 s in: dip, lime ring, drops).
-- Close it with: game.StarterGui.GamemodesScreen_MMPreview:Destroy()
local STATE = "__STATE__"
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Binder = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesScreen)
local old = game.StarterGui:FindFirstChild("GamemodesScreen_MMPreview")
if old then
	old:Destroy()
end
local gui = game.StarterGui.UI.GamemodesScreen:Clone()
gui.Name = "GamemodesScreen_MMPreview"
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
local noop = function() end
local binder = Binder.bind(gui, { Queue = noop, Join = noop, Soon = noop, Back = noop })
local now = workspace:GetServerTimeNow()
binder:SetVersion("v12544 (BETA) \u{2022} United States \u{2022} 31ms")
binder:SetHeadshot("rbxthumb://type=AvatarHeadShot&id=68666864&w=150&h=150")
if STATE == "Hover" then
	binder:SetHover("CaptureTheFlagCard", true)
elseif STATE == "SearchCTF" then
	binder:SetSearching("QuickCaptureTheFlag", "SEARCHING 0:07")
elseif STATE == "Search1v1" then
	binder:SetSearching("Duels1v1", "SEARCHING 0:07")
end
for _ = 1, 90 do
	binder:Step(1 / 60, now)
end
if STATE == "Splash" then
	binder:Press("CaptureTheFlagCard")
	for _ = 1, 7 do
		binder:Step(1 / 60, now)
	end
end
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
local ctf = view.Cards[6]
return string.format("preview %dx%d, factor %.3f, %d images (%d failed) | %s | CTF hover %.2f press %.3f | searching %s %s | splash %d ring %s drops %d",
	s.X, s.Y, f, #images, failed, STATE, ctf.Hover, ctf.Press, tostring(view.Searching.Card), tostring(view.Searching.Text),
	view.Splash.Count, tostring(view.Splash.Ring), view.Splash.Drops)
