-- wf-layout capture setup (Edit, paste into execute_luau with CASE filled in): a NON-ARCHIVABLE ScreenGui "WFL_Capture"
-- in StarterGui with a dark backdrop, a device frame of the case's size scaled to fit the viewport, a copy of the
-- template's Final laid out by WeaponsFinalLayout.apply (touch: the short stat labels the binder shows; Console: glyph
-- stand-ins at Layout.glyphs), images preloaded. screen_capture next; `game.StarterGui.WFL_Capture:Destroy()` after the last.
local CASE = { Name = "__NAME__", W = __W__, H = __H__, Mode = "__MODE__" }
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local L = F.new():Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsFinalLayout)
local src = game.StarterGui.UI.Drafts.WeaponsScreen_Import.Final
local gui = game.StarterGui:FindFirstChild("WFL_Capture")
if gui then gui:Destroy() end
gui = Instance.new("ScreenGui")
gui.Name = "WFL_Capture"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = game.StarterGui
local vp = workspace.CurrentCamera.ViewportSize
local back = Instance.new("Frame")
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
back.BorderSizePixel = 0
back.Parent = gui
local k = math.min((vp.X - 24) / CASE.W, (vp.Y - 56) / CASE.H)
local device = Instance.new("Frame")
device.Name = "Device"
device.AnchorPoint = Vector2.new(0.5, 0)
device.Position = UDim2.new(0.5, 0, 0, 10)
device.Size = UDim2.fromOffset(CASE.W, CASE.H)
device.BackgroundColor3 = Color3.new(0, 0, 0)
device.BorderSizePixel = 0
device.ClipsDescendants = true
device.Parent = back
local scale = Instance.new("UIScale")
scale.Scale = k
scale.Parent = device
local caption = Instance.new("TextLabel")
caption.AnchorPoint = Vector2.new(0.5, 1)
caption.Position = UDim2.new(0.5, 0, 1, -8)
caption.Size = UDim2.new(1, -20, 0, 30)
caption.BackgroundTransparency = 1
caption.TextColor3 = Color3.fromRGB(235, 238, 245)
caption.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
caption.TextSize = 20
caption.Parent = back
local final = src:Clone()
final.Parent = device
local plan = L.apply(final, CASE.Mode, { Viewport = Vector2.new(CASE.W, CASE.H) })
local board = final.Board
if plan.ShortLabels then
	for i, t in { "DPS", "DAMAGE", "HEADSHOT", "RPM", "RANGE", "MODE" } do
		local st = board.Stats:FindFirstChild("Stat" .. i)
		if st and st:FindFirstChild("Label") then st.Label.Text = t end
	end
end
if plan.Mode == "Console" then
	for name, pos in L.glyphs("Console") do
		local g = Instance.new("TextLabel")
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = pos
		g.Size = L.glyphSize("Console", name)
		g.BackgroundColor3 = ({ LB = Color3.fromRGB(58, 63, 75), RB = Color3.fromRGB(58, 63, 75), B = Color3.fromRGB(216, 52, 78), Y = Color3.fromRGB(224, 179, 32), X = Color3.fromRGB(47, 125, 225) })[name]
		g.Text = name
		g.TextColor3 = Color3.new(1, 1, 1)
		g.TextScaled = true
		g.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		g.ZIndex = 50
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = g
		g.Parent = board
	end
end
caption.Text = string.format("%s  ·  %d × %d  ·  %s  ·  unit %.3f  ·  WeaponsFinalLayout %s", CASE.Name, CASE.W, CASE.H, plan.Mode, plan.Unit, L.Version)
local images = {}
for _, d in final:GetDescendants() do
	if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then table.insert(images, d) end
end
game:GetService("ContentProvider"):PreloadAsync(images)
task.wait()
return string.format("%s %dx%d %s: shown at x%.3f in a %dx%d viewport, %d images", CASE.Name, CASE.W, CASE.H, plan.Mode, k, vp.X, vp.Y, #images)
