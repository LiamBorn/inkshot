-- NewCrossHair Edit-mode preview (2026-10-27, polish/crosshair): paste into execute_luau (Edit) with Studio IN FRONT
-- (drawing), screen_capture, then run the cleanup at the bottom. Six live rigs (the real module through FreshRequire) on
-- a grey card in a non-Archivable StarterGui.CrosshairNewPreview, each stepped on its own synthetic clock to one moment:
-- rest, the land mid-draw (the ring's clockwise sweep), the splat (diamond + ink burst + droplets), squid tilt (the arc
-- turns too), the sniper's charge aimed (ticks + lines toward the diamond), hostile + a headshot (red, ring 75 %, dot x1.7).
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local Rig = F.new():Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CrosshairRig)
local old = game.StarterGui:FindFirstChild("CrosshairNewPreview")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "CrosshairNewPreview"
folder.Archivable = false
local gui = Instance.new("ScreenGui")
gui.Name = "Preview"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.Parent = folder
local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.fromRGB(70, 78, 92)
bg.Parent = gui
local cases = {
	{ "rest (rifle)", function(c) c.run(0.8) end },
	{ "land t=0.12", function(c) c.rig:Reset(); c.run(0.12) end },
	{ "splat t=0.18", function(c) c.run(0.8); c.rig:Hit(c.now, "kill"); c.run(0.18) end },
	{ "squid tilt", function(c) c.run(0.8); c.run(0.3, { Squid = true, Lateral = 1 }) end },
	{ "sniper charge 0.7 aimed", function(c) c.run(0.6, { WeaponId = "InkSniper", Spread = Rig.minSpread("InkSniper") }); c.run(0.4, { Charge = 0.7, Zoom = 1 }) end },
	{ "hostile + head hit", function(c) c.run(0.8, { Hostile = true }); c.rig:Hit(c.now, "head"); c.run(0.05) end },
}
for i, case in cases do
	local cell = Instance.new("Frame")
	cell.Name = "Cell" .. i
	cell.BackgroundTransparency = 1
	cell.AnchorPoint = Vector2.new(0.5, 0.5)
	cell.Position = UDim2.new(((i - 1) % 3 + 0.5) / 3, 0, ((i - 1) // 3 + 0.5) / 2, 0)
	cell.Size = UDim2.fromOffset(150, 150) -- the rig's box: x0.75 of the 1080p HUD's
	cell:SetAttribute("CrosshairStyle", "New")
	cell:SetAttribute("GaugeStyle", "Arc")
	cell.Parent = bg
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = case[1]
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 14
	label.Size = UDim2.fromOffset(200, 20)
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 1, 50)
	label.Parent = cell
	local rig = Rig.new(cell)
	rig:SetBoxSize(150)
	local c = { rig = rig, now = 10 }
	local input = { WeaponId = "InkAK", Spread = Rig.minSpread("InkAK"), Charge = 0, Zoom = 0, Hostile = false, Squid = false, Swim = 1, Lateral = 0, YawRate = 0, Reloading = false, Ammo = 30, Reduced = false }
	function c.run(seconds, changes)
		for k, v in changes or {} do
			input[k] = v
		end
		local dt = 1 / 240
		for _ = 1, math.max(1, math.ceil(seconds / dt - 1e-6)) do
			c.now += dt
			rig:Step(c.now, dt, table.clone(input))
			rig:SetGauge(0.6, false, Color3.fromHex("#a6f01a"))
			rig:SetGaugeAlpha(1)
			rig:Render(c.now, false)
		end
	end
	case[2](c)
end
folder.Parent = game.StarterGui
local holders = {}
for _, d in folder:GetDescendants() do
	if d:IsA("ImageLabel") then
		table.insert(holders, d)
	end
end
pcall(function()
	game:GetService("ContentProvider"):PreloadAsync(holders)
end)
return "preview up: screen_capture, then clean up"

-- cleanup (a separate execute_luau):
-- local p = game.StarterGui:FindFirstChild("CrosshairNewPreview") if p then p:Destroy() end
