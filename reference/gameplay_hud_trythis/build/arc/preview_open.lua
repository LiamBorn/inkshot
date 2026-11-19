-- Edit-mode visual check of the ink arc (no playtest, nothing under StarterGui.UI): a non-Archivable ScreenGui
-- "ArcPreview_ArcAgent" in StarterGui on the right half of the viewport, 8 rigs (x2) each stepped to one moment. The rig
-- module is the LIVE one unless ArcScratch.CrosshairRig exists (the pre-push copy). preview_close.lua removes it all.
local CoreGui = game:GetService("StarterGui") -- (CoreGui guis do not draw in Edit captures)
local ServerStorage = game:GetService("ServerStorage")
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")

local old = CoreGui:FindFirstChild("ArcPreview_ArcAgent")
if old then
	old:Destroy()
end
local USE_COPY = __USE_COPY__
local module: ModuleScript
if USE_COPY then
	local folder = ServerStorage:FindFirstChild("ArcScratch")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "ArcScratch"
		folder.Archivable = false
		folder.Parent = ServerStorage
	end
	local copy = folder:FindFirstChild("CrosshairRig")
	if copy == nil then
		copy = Instance.new("ModuleScript")
		copy.Name = "CrosshairRig"
		copy.Parent = folder
	end
	local src = Http:GetAsync("http://127.0.0.1:8866/code/CrosshairRig.lua?t=" .. os.clock(), true)
	SES:UpdateSourceAsync(copy, function()
		return src
	end)
	module = copy :: ModuleScript
else
	module = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CrosshairRig
end
local FreshRequire = loadstring(ServerStorage.DevTools.FreshRequire.Source)()
local Rig = FreshRequire.new():Require(module)

local gui = Instance.new("ScreenGui")
gui.Name = "ArcPreview_ArcAgent"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Position = UDim2.fromOffset(566, 4)
panel.Size = UDim2.fromOffset(892, 630)
panel.BorderSizePixel = 0
panel.BackgroundColor3 = Color3.fromRGB(98, 160, 214)
local grad = Instance.new("UIGradient")
grad.Rotation = 90
grad.Color = ColorSequence.new(Color3.fromRGB(70, 140, 220), Color3.fromRGB(120, 130, 150))
grad.Parent = panel
panel.Parent = gui
gui.Parent = CoreGui

local PINK = Color3.fromHex("#fd3ae4")
local LIME = Color3.fromHex("#a2f00c")
local DT = 1 / 240
local results = {}

local function scene(label: string, cx: number, cy: number, ink: Color3, script: (b: any) -> ())
	local box = Instance.new("Frame")
	box.Name = "Crosshair"
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromOffset(cx, cy)
	box.Size = UDim2.fromOffset(400, 400)
	box.BackgroundTransparency = 1
	box:SetAttribute("GaugeStyle", "Arc")
	box.Parent = panel
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Position = UDim2.fromOffset(cx - 110, cy + 104)
	text.Size = UDim2.fromOffset(220, 20)
	text.Font = Enum.Font.GothamBold
	text.TextSize = 13
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.4
	text.Text = label
	text.Parent = panel
	local rig = Rig.new(box)
	rig:SetBoxSize(400)
	local b = {
		Rig = rig,
		Now = 10,
		Share = 1,
		Low = false,
		Alpha = 1,
		Ink = ink,
		Input = { WeaponId = "InkAK", Spread = 0, Charge = 0, Zoom = 0, Hostile = false, Squid = false, Swim = 1, Lateral = 0, YawRate = 0, Reloading = false, Ammo = 30, Reduced = false },
	}
	function b.run(seconds: number, share: (number) -> number)
		local frames = math.max(1, math.ceil(seconds / DT - 1e-6))
		local start = b.Now
		for _ = 1, frames do
			b.Now += DT
			rig:Step(b.Now, DT, table.clone(b.Input))
			rig:SetGauge(share(b.Now - start), b.Low, b.Ink)
			rig:SetGaugeAlpha(b.Alpha)
			rig:Render(b.Now, false)
		end
	end
	script(b)
	results[label] = rig:Inspect().Arc
end
local function level(v: number)
	return function()
		return v
	end
end

-- row 1
scene("0.60 + ghost (just shot)", 100, 150, PINK, function(b)
	b.run(0.5, level(0.75))
	b.Rig:Shot(b.Now)
	b.run(0.06, level(0.6))
end)
scene("refused (empty, red)", 320, 150, PINK, function(b)
	b.run(0.5, level(0))
	b.Rig:Refused(b.Now)
	b.run(0.05, level(0))
end)
scene("full: shine + pop", 540, 150, PINK, function(b)
	b.run(0.5, level(0.9))
	b.run(0.2, function(t)
		return math.min(1, 0.9 + t)
	end)
	b.run(0.07, level(1))
end)
scene("low 0.2 pulse + refill", 760, 150, PINK, function(b)
	b.Low = true
	b.run(0.4, level(0.15))
	b.run(0.42, function(t)
		return 0.15 + 0.12 * t
	end)
end)
-- row 2
scene("squid tilt 20, 0.8", 100, 460, PINK, function(b)
	b.Input.Lateral = 1
	b.run(0.2, level(0.8))
	b.Input.Squid = true
	b.run(0.3, level(0.8))
end)
scene("lime 0.45", 320, 460, LIME, function(b)
	b.run(0.5, level(0.45))
end)
scene("refused at 0.3 (red above)", 540, 460, PINK, function(b)
	b.run(0.5, level(0.3))
	b.Rig:Refused(b.Now)
	b.run(0.27, level(0.3))
end)
scene("lime 0.04 + refill", 760, 460, LIME, function(b)
	b.run(0.4, level(0.02))
	b.run(0.5, function(t)
		return 0.02 + 0.04 * t
	end)
end)

local lines = {}
for label, arc in results do
	table.insert(lines, string.format("%s: ghost %.2f pop %.3f shake %.2f shine %s red %s men %s", label, arc.Ghost, arc.Pop, arc.Shake, tostring(arc.Shining), tostring(arc.Red), tostring(arc.Meniscus)))
end
table.sort(lines)
return table.concat(lines, "\n")
