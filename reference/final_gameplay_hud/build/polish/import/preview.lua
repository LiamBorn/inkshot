-- NewPolishedGameplay XP Feed + NewCrossHair (1244:2, 1308:2) Edit-mode preview: an unsaved, non-archivable copy of the draft in StarterGui, with the
-- Scaler's math applied for the viewport (Edit mode runs no scripts), images preloaded. Destroy it after the capture:
--   game.StarterGui:FindFirstChild("NewPolishedHUDScreen_ImportPreview"):Destroy()
local src = game.StarterGui.UI.Drafts.NewPolishedHUDScreen_Import
local old = game.StarterGui:FindFirstChild("NewPolishedHUDScreen_ImportPreview")
if old then old:Destroy() end
local gui = src:Clone()
gui.Name = "NewPolishedHUDScreen_ImportPreview"
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
local scaler = gui:FindFirstChild("Scaler")
if scaler then scaler:Destroy() end
gui.Parent = game.StarterGui
task.wait()
local s = gui.AbsoluteSize
local f = math.min(s.X / 1920, s.Y / 1080)
for _, d in gui:GetDescendants() do
	if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") then
		d.Thickness = math.max(d:GetAttribute("BaseThickness") * f, 0.75)
	elseif d:IsA("UIShadow") then
		local o = d:GetAttribute("BaseOffset")
		if typeof(o) == "Vector2" then d.Offset = UDim2.fromOffset(math.round(o.X * f), math.round(o.Y * f)) end
		local b = d:GetAttribute("BaseBlur")
		if b then d.BlurRadius = UDim.new(0, math.round(b * f)) end
	end
end
local images = {}
for _, d in gui:GetDescendants() do
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then table.insert(images, d) end
end
game:GetService("ContentProvider"):PreloadAsync(images)
return string.format("preview %dx%d, factor %.3f, %d images preloaded", s.X, s.Y, f, #images)
