-- Edit-mode probe (throwaway, Archivable = false, destroyed after): the round minimap's native shapes at 1x and 4x
-- on a Sibling ScreenGui (CanvasGroups only render as groups under ZIndexBehavior Sibling).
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
local bg = Instance.new("Frame")
bg.Size = UDim2.fromOffset(1180, 420)
bg.Position = UDim2.fromOffset(20, 20)
bg.BackgroundColor3 = Color3.fromRGB(142, 220, 18)
bg.BorderSizePixel = 0
bg.Parent = gui
local half = Instance.new("Frame")
half.Size = UDim2.fromScale(0.5, 1)
half.BackgroundColor3 = Color3.fromRGB(217, 60, 198)
half.BorderSizePixel = 0
half.Parent = bg

local INK = Color3.fromRGB(10, 7, 18)
local WHITE = Color3.new(1, 1, 1)

-- edge mask: the part of a w x h box on `inside`'s side of the line a -> b (box px, y down), soft px wide
local function edge(w: number, h: number, a: Vector2, b: Vector2, inside: Vector2, soft: number): UIGradient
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
	local e = soft / (hi - lo) / 2
	local t1, t2 = math.clamp(t0 - e, 0.001, 0.997), math.clamp(t0 + e, 0.002, 0.998)
	local g = Instance.new("UIGradient")
	g.Rotation = math.deg(math.atan2(n.Y, n.X))
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(t1, 1),
		NumberSequenceKeypoint.new(t2, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	return g
end

-- a triangle (p1, p2, p3 in px) inside its bounding box: a CanvasGroup masked by one edge holding a Frame masked by
-- another; the third edge must lie on the box (a side), which every triangle here has
local function triangle(parent: Instance, p: { Vector2 }, color: Color3, alpha: number, soft: number, scale: number, origin: Vector2)
	local minX, minY = math.min(p[1].X, p[2].X, p[3].X), math.min(p[1].Y, p[2].Y, p[3].Y)
	local maxX, maxY = math.max(p[1].X, p[2].X, p[3].X), math.max(p[1].Y, p[2].Y, p[3].Y)
	local w, h = (maxX - minX) * scale, (maxY - minY) * scale
	local q = {}
	for i = 1, 3 do
		q[i] = (p[i] - Vector2.new(minX, minY)) * scale
	end
	local centre = (q[1] + q[2] + q[3]) / 3
	-- the two edges that are not a box side
	local edges = {}
	for i = 1, 3 do
		local a, b = q[i], q[i % 3 + 1]
		local onSide = (math.abs(a.X - b.X) < 1e-3 and (math.abs(a.X) < 1e-3 or math.abs(a.X - w) < 1e-3))
			or (math.abs(a.Y - b.Y) < 1e-3 and (math.abs(a.Y) < 1e-3 or math.abs(a.Y - h) < 1e-3))
		if not onSide then
			table.insert(edges, { a, b })
		end
	end
	local group = Instance.new("CanvasGroup")
	group.BackgroundTransparency = 1
	group.Position = UDim2.fromOffset(origin.X + minX * scale, origin.Y + minY * scale)
	group.Size = UDim2.fromOffset(w, h)
	group.GroupTransparency = 1 - alpha
	group.Parent = parent
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = color
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = group
	if edges[1] then
		edge(w, h, edges[1][1], edges[1][2], centre, soft * scale).Parent = group
	end
	if edges[2] then
		edge(w, h, edges[2][1], edges[2][2], centre, soft * scale).Parent = fill
	end
	return group
end

-- the outward (d > 0) / inward (d < 0) offset of a closed polygon given clockwise on screen (y down)
local function offset(poly: { Vector2 }, d: number): { Vector2 }
	local n = #poly
	local out = {}
	for i = 1, n do
		local prev, cur, nxt = poly[(i - 2) % n + 1], poly[i], poly[i % n + 1]
		local e1, e2 = (cur - prev).Unit, (nxt - cur).Unit
		local n1, n2 = Vector2.new(e1.Y, -e1.X), Vector2.new(e2.Y, -e2.X) -- outward for a clockwise polygon on screen (y down)
		-- intersection of the two offset lines
		local p1, p2 = prev + n1 * d, cur + n2 * d
		local cross = e1.X * e2.Y - e1.Y * e2.X
		if math.abs(cross) < 1e-6 then
			out[i] = cur + n1 * d
		else
			local t = ((p2 - p1).X * e2.Y - (p2 - p1).Y * e2.X) / cross
			out[i] = p1 + e1 * t
		end
	end
	return out
end

local function drawSet(origin: Vector2, s: number)
	-- the Figma map frame's coordinates (circle 224.6, centre 112.3)
	local tip, right, notch, left = Vector2.new(112.3, 102.7), Vector2.new(120.94, 121.9), Vector2.new(112.3, 117.1), Vector2.new(103.66, 121.9)
	local o = origin - Vector2.new(70, 60) * s
	triangle(bg, { Vector2.new(112.3, 110.4), Vector2.new(81.6, 68.2), Vector2.new(143, 68.2) }, WHITE, 0.16, 1, s, o)
	local dart = { tip, right, notch, left } -- clockwise on screen
	local outer, inner = offset(dart, 1), offset(dart, -1)
	for _, layer in { { outer, INK }, { inner, WHITE } } do
		local poly, color = layer[1], layer[2]
		triangle(bg, { poly[1], poly[2], poly[3] }, color, 1, 0.9, s, o)
		triangle(bg, { poly[1], poly[3], poly[4] }, color, 1, 0.9, s, o)
	end
end
drawSet(Vector2.new(60, 40), 1)
drawSet(Vector2.new(180, 40), 4)
drawSet(Vector2.new(660, 40), 4)
gui.Parent = StarterGui
return "ok"
