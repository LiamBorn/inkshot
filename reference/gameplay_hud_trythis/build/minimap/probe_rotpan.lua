-- Edit-mode probe (throwaway): pan a map layer with ROTATIONS only (two counter-rotating pairs = a translation), so its
-- 3000 children never re-layout. Left circle: the classic pan (Position); right circle: the rotation pan. Both should
-- show the same place of the same test map, turned by the same heading. Then the CPU cost of a forced layout for each.
local StarterGui = game:GetService("StarterGui")
local old = StarterGui:FindFirstChild("MinimapProbe_tmp")
if old then
	old:Destroy()
end
local gui = Instance.new("ScreenGui")
gui.Name = "MinimapProbe_tmp"
gui.Archivable = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 50
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local SIZE = 224.6
local MAP_W, MAP_H = 1.6, 2.6 -- the map layer, in circle widths
local TX, TY = 0.62, 0.81 -- the player's place on the map (0..1)
local HEADING = 30 -- degrees (the map turns by -heading)
local L = 20 -- the pivot offset, in circle widths

local function frame(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = parent
	return f
end
local function circle(x: number): CanvasGroup
	local clip = Instance.new("CanvasGroup")
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.Position = UDim2.fromOffset(x, 260)
	clip.Size = UDim2.fromOffset(SIZE, SIZE)
	clip.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	clip.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = clip
	return clip
end
-- the test map: a checker of coloured tiles with their index written on them
local function testMap(parent: Instance): Frame
	local map = Instance.new("Frame")
	map.Name = "World"
	map.BackgroundTransparency = 1
	map.Size = UDim2.fromScale(MAP_W, MAP_H)
	map.Parent = parent
	local n = 8
	for i = 0, n - 1 do
		for j = 0, math.floor(n * MAP_H / MAP_W) - 1 do
			local tile = Instance.new("TextLabel")
			tile.BorderSizePixel = 0
			tile.Size = UDim2.new(1 / n, -2, MAP_W / MAP_H / n, -2)
			tile.Position = UDim2.fromScale(i / n, j * MAP_W / MAP_H / n)
			tile.BackgroundColor3 = Color3.fromHSV(((i * 3 + j * 5) % 12) / 12, 0.6, 0.95)
			tile.Text = tostring(i) .. "," .. tostring(j)
			tile.TextScaled = true
			tile.Parent = map
		end
	end
	-- the player's spot: a black dot on the map
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(TX, TY)
	dot.Size = UDim2.fromOffset(10, 10)
	dot.BackgroundColor3 = Color3.new(0, 0, 0)
	dot.ZIndex = 3
	dot.Parent = map
	return map
end

-- A: classic: Pivot (turn) > World positioned so the player's spot is at the centre
local a = circle(160)
local pivotA = frame(a, "Pivot")
pivotA.Rotation = -HEADING
local mapA = testMap(pivotA)
mapA.Position = UDim2.fromScale(0.5 - TX * MAP_W, 0.5 - TY * MAP_H)

-- B: rotation pan: H (turn) > A1 > B1 > A2 > B2 > World, World laid out once with the MAP CENTRE at the circle centre
local b = circle(420)
local h = frame(b, "H")
h.Rotation = -HEADING
local a1 = frame(h, "A1")
local b1 = frame(a1, "B1")
b1.Position = UDim2.fromScale(0.5 + L, 0.5)
local a2 = frame(b1, "A2")
a2.Position = UDim2.fromScale(0.5 - L, 0.5)
local b2 = frame(a2, "B2")
b2.Position = UDim2.fromScale(0.5, 0.5 + L)
local mapB = testMap(b2)
mapB.Position = UDim2.fromScale(0.5 - 0.5 * MAP_W, 0.5 - 0.5 * MAP_H - L)
-- translation needed (circle widths, H-local): bring the player's spot (TX, TY) from its laid-out place to the centre
local tx, ty = (0.5 - TX) * MAP_W, (0.5 - TY) * MAP_H
-- (R(t1) - I)(L, 0) + (R(t2) - I)(0, L) = (tx, ty): solve by fixed-point iteration
local t1, t2 = 0, 0
for _ = 1, 6 do
	t1 = math.asin(math.clamp((ty - L * (math.cos(t2) - 1)) / L, -1, 1))
	t2 = math.asin(math.clamp(-(tx - L * (math.cos(t1) - 1)) / L, -1, 1))
end
a1.Rotation = math.deg(t1)
b1.Rotation = -math.deg(t1)
a2.Rotation = math.deg(t2)
b2.Rotation = -math.deg(t2)
gui.Parent = StarterGui
local rx = L * (math.cos(t1) - 1) - L * math.sin(t2)
local ry = L * math.sin(t1) + L * (math.cos(t2) - 1)
return string.format("t1 %.4f deg t2 %.4f deg; residual %.2e %.2e", math.deg(t1), math.deg(t2), rx - tx, ry - ty)
