-- Edit-mode look at Drafts.GameplayHUDScreen_Trythis (lead, 2026-10-19): an unsaved copy in StarterGui with the
-- strokes / shadows scaled for the viewport (Edit runs no scripts), the team inks painted (pink you, lime them), sample
-- texts, and the Leading! badge on your side. Destroy it after the capture:
--   game.StarterGui:FindFirstChild("TrythisPreview_tmp"):Destroy()
local src = game.StarterGui.UI.Drafts.GameplayHUDScreen_Trythis
local old = game.StarterGui:FindFirstChild("TrythisPreview_tmp")
if old then
	old:Destroy()
end
local gui = src:Clone()
gui.Name = "TrythisPreview_tmp"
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
	elseif d.ClassName == "UIShadow" then
		local o = d:GetAttribute("BaseOffset")
		if typeof(o) == "Vector2" then
			(d :: any).Offset = UDim2.fromOffset(math.round(o.X * f), math.round(o.Y * f))
		end
	end
end
local PINK, LIME = Color3.fromRGB(255, 5, 223), Color3.fromRGB(162, 240, 12)
local screen = gui.Screen
local function paint(root: Instance, ink: Color3)
	for _, d in root:GetDescendants() do
		if d:IsA("ImageLabel") and d:GetAttribute("InkTint") == true then
			d.ImageColor3 = ink
		end
	end
end
paint(screen.Top.Ally, PINK)
paint(screen.Top.Enemy, LIME)
paint(screen.Leading, PINK)
paint(screen.LeadingR, LIME)
screen.LeadingR.Visible = false
-- the meter's fills in the team inks (top lightened)
local function fill(frame: Frame, ink: Color3)
	local g = frame:FindFirstChildOfClass("UIGradient")
	if g then
		local top = ink:Lerp(Color3.new(1, 1, 1), 0.4)
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, top),
			ColorSequenceKeypoint.new(0.45, top),
			ColorSequenceKeypoint.new(0.46, ink),
			ColorSequenceKeypoint.new(1, ink),
		})
	end
end
fill(screen.Top.Meter.AllyFill, PINK)
fill(screen.Top.Meter.EnemyFill, LIME)
-- the clock's RichText outline at this size
local time = screen.Top.TimerPill.Time
for _, label in { time.Shadow, time.Text } do
	local t = (label:GetAttribute("StrokeBase") or 6.2) * f
	label.Text = string.format('<stroke color="#0A0712" thickness="%.2f" transparency="%.2f">2:14</stroke>', t, label:GetAttribute("StrokeAlpha") or 0)
end
-- the glyph stands in for headshots; your card's rank / kills yellow (Ally1)
for _, side in { "Ally", "Enemy" } do
	for i = 1, 10 do
		local card = screen.Top[side][side .. i]
		for _, part in { card.Rank, card.Kills } do
			for _, l in part:GetChildren() do
				if l:IsA("TextLabel") and l.Name == "Text" then
					l.TextColor3 = if side == "Ally" and i == 1 then Color3.fromRGB(255, 226, 64) else Color3.new(1, 1, 1)
				end
			end
		end
		for _, l in card.Rank:GetChildren() do
			if l:IsA("TextLabel") then
				l.Text = "#" .. i
			end
		end
	end
end
local images = {}
for _, d in gui:GetDescendants() do
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then
		table.insert(images, d)
	end
end
pcall(function()
	game:GetService("ContentProvider"):PreloadAsync(images)
end)
return string.format("preview %dx%d factor %.3f, %d images", s.X, s.Y, f, #images)
