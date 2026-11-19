-- Edit-mode probe (throwaway): does a gradient-masked triangle (CanvasGroup with a UIGradient > Frame with a UIGradient)
-- keep its shape when an ancestor Frame turns? Row 1: rotated holder Frames at 0 / 35 / 90 degrees; row 2: the same inside
-- a CanvasGroup (like the MapClip); row 3: single-gradient right triangles (Frame + UIGradient only) under the same turns.
local StarterGui = game:GetService("StarterGui")
local old = StarterGui:FindFirstChild("MinimapProbe_tmp")
if old then
	old:Destroy()
end
local gui = Instance.new("ScreenGui")
gui.Name = "MinimapProbe_tmp"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 70
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local bg = Instance.new("Frame")
bg.Size = UDim2.fromOffset(760, 560)
bg.Position = UDim2.fromOffset(10, 10)
bg.BackgroundColor3 = Color3.fromRGB(60, 120, 60)
bg.BorderSizePixel = 0
bg.Parent = gui

local function edge(w, h, a: Vector2, b: Vector2, inside: Vector2): UIGradient
	local d = (b - a).Unit
	local n = Vector2.new(-d.Y, d.X)
	if (inside - a):Dot(n) < 0 then
		n = -n
	end
	local lo, hi = math.huge, -math.huge
	for _, c in { Vector2.zero, Vector2.new(w, 0), Vector2.new(0, h), Vector2.new(w, h) } do
		local p = c:Dot(n)
		lo, hi = math.min(lo, p), math.max(hi, p)
	end
	local t0 = (a:Dot(n) - lo) / (hi - lo)
	local g = Instance.new("UIGradient")
	g.Rotation = math.deg(math.atan2(n.Y, n.X))
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(t0 - 0.004, 1),
		NumberSequenceKeypoint.new(t0 + 0.004, 0), NumberSequenceKeypoint.new(1, 0),
	})
	return g
end
local function holder(parent: Instance, x: number, y: number, rot: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(150, 150)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 0.7
	f.Rotation = rot
	f.Parent = parent
	return f
end
-- the cone: apex bottom centre of a 120 x 80 box at (15, 35) in the holder
local function cone(parent: Instance)
	local w, h = 120, 80
	local group = Instance.new("CanvasGroup")
	group.BackgroundTransparency = 1
	group.Position = UDim2.fromOffset(15, 35)
	group.Size = UDim2.fromOffset(w, h)
	group.Parent = parent
	edge(w, h, Vector2.new(0, 0), Vector2.new(w / 2, h), Vector2.new(w / 2, h * 0.3)).Parent = group
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.Parent = group
	edge(w, h, Vector2.new(w, 0), Vector2.new(w / 2, h), Vector2.new(w / 2, h * 0.3)).Parent = fill
	-- a red dot where the apex must be
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromOffset(75, 115)
	dot.Size = UDim2.fromOffset(6, 6)
	dot.BackgroundColor3 = Color3.new(1, 0, 0)
	dot.Parent = parent
end
local function rightTri(parent: Instance)
	local w, h = 120, 80
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(15, 35)
	f.Size = UDim2.fromOffset(w, h)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Parent = parent
	edge(w, h, Vector2.new(0, 0), Vector2.new(w, h), Vector2.new(w, 0)).Parent = f
end
for i, rot in { 0, 35, 90 } do
	cone(holder(bg, 100 + (i - 1) * 200, 90, rot))
end
local clip = Instance.new("CanvasGroup")
clip.Position = UDim2.fromOffset(0, 180)
clip.Size = UDim2.fromOffset(760, 180)
clip.BackgroundTransparency = 1
clip.Parent = bg
for i, rot in { 0, 35, 90 } do
	cone(holder(clip, 100 + (i - 1) * 200, 90, rot))
end
for i, rot in { 0, 35, 90 } do
	rightTri(holder(bg, 100 + (i - 1) * 200, 450, rot))
end
gui.Parent = StarterGui
return "ok"
