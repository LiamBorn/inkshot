-- Does a UIScale scale a UIShadow's offset / blur? (gs-import, for the lead's runtime-scale question)
-- Left column: 100 px white boxes, UIShadow offset (0, 20) blur 0, then offset (0, 20) blur 10 (no UIScale).
-- Right column: the same drawn as 200 px boxes with offset (0, 40) / blur 20 inside a UIScale 0.5 holder.
-- If UIScale scales UIShadow, both columns look the same. Run with MODE = "off" to remove it.
local MODE = "__MODE__"
local old = game.StarterGui:FindFirstChild("GS_ShadowTest")
if old then old:Destroy() end
if MODE == "off" then return "shadow test removed" end
local g = Instance.new("ScreenGui")
g.Name = "GS_ShadowTest"
g.Archivable = false
g.DisplayOrder = 1001
g.IgnoreGuiInset = true
local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.fromRGB(120, 120, 140)
bg.BorderSizePixel = 0
bg.Parent = g
local function box(parent: Instance, x: number, y: number, size: number, off: number, blur: number)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BorderSizePixel = 0
	local s = Instance.new("UIShadow")
	s.Offset = UDim2.fromOffset(0, off)
	s.BlurRadius = UDim.new(0, blur)
	s.Color = Color3.new(0, 0, 0)
	s.Transparency = 0
	s.Parent = f
	f.Parent = parent
end
box(bg, 250, 200, 100, 20, 0)
box(bg, 250, 420, 100, 20, 10)
local holder = Instance.new("Frame")
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = UDim2.fromOffset(600, 310)
holder.Size = UDim2.fromOffset(400, 880)
holder.BackgroundTransparency = 1
holder.Parent = bg
local u = Instance.new("UIScale")
u.Scale = 0.5
u.Parent = holder
box(holder, 200, 220, 200, 40, 0)
box(holder, 200, 660, 200, 40, 20)
g.Parent = game.StarterGui
return "shadow test shown: left = reference (no UIScale), right = UIScale 0.5 with doubled values"
