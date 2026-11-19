--!strict
--[[
	TitlePainter — the immediate-mode, pooled effect painter of a title (titles build, helper B1, 2026-10-12;
	CONTRACT §3 "Painter").

	Every step a look re-issues its draw calls between Begin() and End(); each call takes the next pooled object of its
	kind (ImageLabel / solid Frame + UICorner / ring Frame + UIStroke / line Frame / TextLabel), writes only the
	properties that changed, and End() hides the objects nobody used this step. Pools only grow (to MAX_PER_POOL); in a
	steady state no instance is created.

	Coordinates are title px around the name centre (+y down); rotation in radians; alpha = opacity 0..1;
	z = layer (the name sits at z 10; one decimal is honoured: ZIndex = round(z * 10)).

	  P:Image(key, x, y, w, h, rot, color, alpha, z)        TitleTextures[key] (white art tinted by color)
	  P:Dot(x, y, r, color, alpha, z)                        soft radial glow, diameter 2r (SoftDot)
	  P:Circle(x, y, r, color, alpha, z)                     solid disc
	  P:Ring(x, y, r, width, color, alpha, z)                ring centred on radius r
	  P:Rect(x, y, w, h, rot, color, alpha, z, corner?)      centre-anchored, corner radius in px
	  P:Line(x0, y0, x1, y1, width, color, alpha, z, edge?, edgeColor?, edgeAlpha?)   round-capped; edge = UIStroke px
	  P:Poly(points, width, color, alpha, z, edge?, edgeColor?, edgeAlpha?)           a Line per segment ({ Vector2 })
	  P:Label(text, x, y, size, font, color, alpha, z, stroke?)   stroke = { Width = px, Color = Color3, Alpha = n? }
	  P:Push(x, y, sx?, sy?, rot?, alpha?) / P:Pop()         canvas-style transform (translate, rotate, scale) + alpha
	A texture key that TitleTextures lacks (or "") draws the SoftDot fallback (a round Frame with a UIGradient fade).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TitlePainter = {}
TitlePainter.__index = TitlePainter

local UNIT = 100 -- the render root is UNIT x UNIT px; positions/sizes are written as Scale = px / UNIT (sub-pixel)
TitlePainter.UNIT = UNIT
TitlePainter.MAX_PER_POOL = 128

type Item = { [string]: any }
type Pool = { items: { Item }, used: number, shown: number, make: (Painter) -> Item }

export type Painter = typeof(setmetatable(
	{} :: {
		Root: GuiObject,
		Dropped: number,
		_on: boolean,
		_pools: { [string]: Pool },
		_order: { Pool },
		_depth: number,
		_m: { number },
		_dead: boolean,
	},
	TitlePainter
))

-- ---------- textures ----------
local textureOverride: { [string]: string }? = nil
local loadedTextures: { [string]: string }? = nil

local function textures(): { [string]: string }
	if textureOverride then
		return textureOverride
	end
	if loadedTextures == nil then
		local found: { [string]: string } = {}
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = shared and shared:FindFirstChild("Config")
		local module = config and config:FindFirstChild("TitleTextures")
		if module and module:IsA("ModuleScript") then
			local ok, value = pcall(require, module)
			if ok and type(value) == "table" then
				found = value :: any
			end
		end
		loadedTextures = found
	end
	return loadedTextures :: { [string]: string }
end

-- Tests / previews: force a texture table (nil = back to TitleTextures).
function TitlePainter.SetTextures(map: { [string]: string }?)
	textureOverride = map
end

function TitlePainter.TextureId(key: string): string?
	local id = textures()[key]
	if type(id) == "string" and id ~= "" then
		return id
	end
	return nil
end

-- ---------- pooled object factories ----------
local HALF = UDim.new(0.5, 0)
local CENTRE = Vector2.new(0.5, 0.5)

local function base(inst: GuiObject, root: GuiObject)
	inst.AnchorPoint = CENTRE
	inst.BorderSizePixel = 0
	inst.Visible = false
	inst.Active = false
	inst.Parent = root
end

local function makeImage(self: Painter): Item
	local inst = Instance.new("ImageLabel")
	inst.Name = "FxImage"
	inst.BackgroundTransparency = 1
	inst.ScaleType = Enum.ScaleType.Stretch
	base(inst, self.Root)
	return { I = inst, vis = false }
end

local function makeSolid(self: Painter): Item
	local inst = Instance.new("Frame")
	inst.Name = "FxSolid"
	local corner = Instance.new("UICorner")
	corner.CornerRadius = HALF
	corner.Parent = inst
	base(inst, self.Root)
	return { I = inst, Corner = corner, corner = HALF, vis = false }
end

local function makeSoft(self: Painter): Item
	local inst = Instance.new("Frame")
	inst.Name = "FxSoft"
	local corner = Instance.new("UICorner")
	corner.CornerRadius = HALF
	corner.Parent = inst
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.75),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(0.7, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = inst
	base(inst, self.Root)
	return { I = inst, vis = false }
end

local function makeRing(self: Painter): Item
	local inst = Instance.new("Frame")
	inst.Name = "FxRing"
	inst.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = HALF
	corner.Parent = inst
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = inst
	base(inst, self.Root)
	return { I = inst, Stroke = stroke, vis = false }
end

local function makeLine(self: Painter): Item
	local inst = Instance.new("Frame")
	inst.Name = "FxLine"
	local corner = Instance.new("UICorner")
	corner.CornerRadius = HALF
	corner.Parent = inst
	base(inst, self.Root)
	return { I = inst, vis = false, edge = 0 }
end

local function makeLabel(self: Painter): Item
	local inst = Instance.new("TextLabel")
	inst.Name = "FxLabel"
	inst.BackgroundTransparency = 1
	inst.AutoLocalize = false
	inst.RichText = false
	inst.TextWrapped = false
	inst.TextXAlignment = Enum.TextXAlignment.Center
	inst.TextYAlignment = Enum.TextYAlignment.Center
	base(inst, self.Root)
	return { I = inst, vis = false, sw = 0 }
end

-- ---------- construction ----------
function TitlePainter.new(root: GuiObject): Painter
	local self = setmetatable({
		Root = root,
		Dropped = 0,
		_on = true,
		_pools = {},
		_order = {},
		_depth = 1,
		_m = { 1, 0, 0, 1, 0, 0, 1 }, -- per depth: a, b, c, d, e, f, alpha (7 numbers)
		_dead = false,
	}, TitlePainter)
	local function pool(name: string, make: (Painter) -> Item)
		local p: Pool = { items = {}, used = 0, shown = 0, make = make }
		self._pools[name] = p
		table.insert(self._order, p)
	end
	pool("image", makeImage)
	pool("solid", makeSolid)
	pool("soft", makeSoft)
	pool("ring", makeRing)
	pool("line", makeLine)
	pool("label", makeLabel)
	return self
end

local function take(self: Painter, name: string): Item?
	local pool = self._pools[name]
	local n = pool.used + 1
	local item = pool.items[n]
	if item == nil then
		if n > TitlePainter.MAX_PER_POOL then
			self.Dropped += 1
			return nil
		end
		item = pool.make(self)
		pool.items[n] = item
	end
	pool.used = n
	return item
end

-- Starts a step. enabled = false (Lite LOD) turns every draw call into a no-op; End() then hides everything.
function TitlePainter.Begin(self: Painter, enabled: boolean?)
	self._on = enabled ~= false and not self._dead
	for _, pool in self._order do
		pool.used = 0
	end
	self._depth = 1
	local m = self._m
	m[1], m[2], m[3], m[4], m[5], m[6], m[7] = 1, 0, 0, 1, 0, 0, 1
end

-- Ends a step: hides every pooled object not used since Begin().
function TitlePainter.End(self: Painter)
	for _, pool in self._order do
		for i = pool.used + 1, pool.shown do
			local item = pool.items[i]
			if item.vis then
				item.vis = false
				item.I.Visible = false
			end
		end
		pool.shown = pool.used
	end
end

function TitlePainter.Destroy(self: Painter)
	self._dead = true
	self._on = false
	for _, pool in self._order do
		for _, item in pool.items do
			item.I:Destroy()
		end
		table.clear(pool.items)
		pool.used, pool.shown = 0, 0
	end
end

-- Pool sizes (instances made) and how many were used in the last step.
function TitlePainter.Stats(self: Painter): { Created: number, Used: number, Visible: number, Dropped: number }
	local created, used, visible = 0, 0, 0
	for _, pool in self._order do
		created += #pool.items
		used += pool.used
		for _, item in pool.items do
			if item.vis then
				visible += 1
			end
		end
	end
	return { Created = created, Used = used, Visible = visible, Dropped = self.Dropped }
end

-- ---------- transform stack ----------
function TitlePainter.Push(
	self: Painter,
	x: number,
	y: number,
	sx: number?,
	sy: number?,
	rot: number?,
	alpha: number?
)
	local m = self._m
	local o = (self._depth - 1) * 7
	local a, b, c, d, e, f, al = m[o + 1], m[o + 2], m[o + 3], m[o + 4], m[o + 5], m[o + 6], m[o + 7]
	local scx = sx or 1
	local scy = sy or scx
	local r = rot or 0
	local cs, sn = math.cos(r), math.sin(r)
	local n = o + 7
	m[n + 1] = (a * cs + c * sn) * scx
	m[n + 2] = (b * cs + d * sn) * scx
	m[n + 3] = (-a * sn + c * cs) * scy
	m[n + 4] = (-b * sn + d * cs) * scy
	m[n + 5] = a * x + c * y + e
	m[n + 6] = b * x + d * y + f
	m[n + 7] = al * (alpha or 1)
	self._depth += 1
end

function TitlePainter.Pop(self: Painter)
	if self._depth > 1 then
		self._depth -= 1
	end
end

-- Current transform: point.
local function pt(self: Painter, x: number, y: number): (number, number)
	if self._depth == 1 then
		return x, y
	end
	local m, o = self._m, (self._depth - 1) * 7
	return m[o + 1] * x + m[o + 3] * y + m[o + 5], m[o + 2] * x + m[o + 4] * y + m[o + 6]
end

local function curAlpha(self: Painter): number
	return self._m[(self._depth - 1) * 7 + 7]
end

-- Uniform scale of the current transform (sqrt |det|).
local function curScale(self: Painter): number
	if self._depth == 1 then
		return 1
	end
	local m, o = self._m, (self._depth - 1) * 7
	return math.sqrt(math.abs(m[o + 1] * m[o + 4] - m[o + 2] * m[o + 3]))
end

-- Current transform: an oriented box (centre, size, rotation radians) -> (x, y, w, h, rotation degrees).
local function boxOf(self: Painter, x: number, y: number, w: number, h: number, rot: number)
	if self._depth == 1 then
		return x, y, w, h, math.deg(rot)
	end
	local m, o = self._m, (self._depth - 1) * 7
	local a, b, c, d = m[o + 1], m[o + 2], m[o + 3], m[o + 4]
	local cs, sn = math.cos(rot), math.sin(rot)
	local ux, uy = a * cs + c * sn, b * cs + d * sn
	local vx, vy = -a * sn + c * cs, -b * sn + d * cs
	return a * x + c * y + m[o + 5],
		b * x + d * y + m[o + 6],
		w * math.sqrt(ux * ux + uy * uy),
		h * math.sqrt(vx * vx + vy * vy),
		math.deg(math.atan2(uy, ux))
end

-- ---------- property writers (only on change) ----------
local function zIndexOf(z: number): number
	return math.floor(z * 10 + 0.5)
end

local function place(item: Item, x: number, y: number, w: number, h: number, rotDeg: number, zi: number)
	local inst = item.I
	if item.x ~= x or item.y ~= y then
		item.x, item.y = x, y
		inst.Position = UDim2.fromScale(0.5 + x / UNIT, 0.5 + y / UNIT)
	end
	if item.w ~= w or item.h ~= h then
		item.w, item.h = w, h
		inst.Size = UDim2.fromScale(w / UNIT, h / UNIT)
	end
	if item.r ~= rotDeg then
		item.r = rotDeg
		inst.Rotation = rotDeg
	end
	if item.zi ~= zi then
		item.zi = zi
		inst.ZIndex = zi
	end
	if not item.vis then
		item.vis = true
		inst.Visible = true
	end
end

local function background(item: Item, color: Color3, alpha: number)
	if item.c ~= color then
		item.c = color
		item.I.BackgroundColor3 = color
	end
	if item.a ~= alpha then
		item.a = alpha
		item.I.BackgroundTransparency = 1 - alpha
	end
end

local function cornerOf(item: Item, radius: UDim)
	if item.corner ~= radius then
		item.corner = radius
		item.Corner.CornerRadius = radius
	end
end

-- ---------- draw calls ----------
local function softFallback(
	self: Painter,
	x: number,
	y: number,
	w: number,
	h: number,
	rotDeg: number,
	color: Color3,
	alpha: number,
	zi: number
)
	local item = take(self, "soft")
	if item == nil then
		return
	end
	place(item, x, y, w, h, rotDeg, zi)
	background(item, color, alpha)
end

function TitlePainter.Image(
	self: Painter,
	key: string,
	x: number,
	y: number,
	w: number,
	h: number,
	rot: number,
	color: Color3,
	alpha: number,
	z: number
)
	if not self._on then
		return
	end
	local a = alpha * curAlpha(self)
	if a <= 0.003 or math.abs(w) <= 0.05 or math.abs(h) <= 0.05 then
		return
	end
	local X, Y, W, H, R = boxOf(self, x, y, w, h, rot)
	local id = TitlePainter.TextureId(key)
	if id == nil then
		softFallback(self, X, Y, W, H, R, color, a, zIndexOf(z))
		return
	end
	local item = take(self, "image")
	if item == nil then
		return
	end
	place(item, X, Y, W, H, R, zIndexOf(z))
	local inst = item.I :: ImageLabel
	if item.key ~= id then
		item.key = id
		inst.Image = id
	end
	if item.c ~= color then
		item.c = color
		inst.ImageColor3 = color
	end
	if item.a ~= a then
		item.a = a
		inst.ImageTransparency = 1 - a
	end
end

function TitlePainter.Dot(self: Painter, x: number, y: number, r: number, color: Color3, alpha: number, z: number)
	if r <= 0.05 then
		return
	end
	self:Image("SoftDot", x, y, r * 2, r * 2, 0, color, alpha, z)
end

function TitlePainter.Circle(self: Painter, x: number, y: number, r: number, color: Color3, alpha: number, z: number)
	if not self._on then
		return
	end
	local a = alpha * curAlpha(self)
	if a <= 0.003 or r <= 0.05 then
		return
	end
	local item = take(self, "solid")
	if item == nil then
		return
	end
	local X, Y = pt(self, x, y)
	local d = r * 2 * curScale(self)
	place(item, X, Y, d, d, 0, zIndexOf(z))
	cornerOf(item, HALF)
	background(item, color, a)
end

function TitlePainter.Ring(
	self: Painter,
	x: number,
	y: number,
	r: number,
	width: number,
	color: Color3,
	alpha: number,
	z: number
)
	if not self._on then
		return
	end
	local a = alpha * curAlpha(self)
	if a <= 0.003 or r <= 0.1 or width <= 0.02 then
		return
	end
	local item = take(self, "ring")
	if item == nil then
		return
	end
	local X, Y = pt(self, x, y)
	local s = curScale(self)
	local wpx = width * s
	-- UIStroke draws outside the border: inner edge at r - width/2
	local d = math.max(0.1, (r * s - wpx / 2) * 2)
	place(item, X, Y, d, d, 0, zIndexOf(z))
	local stroke = item.Stroke :: UIStroke
	if item.sw ~= wpx then
		item.sw = wpx
		stroke.Thickness = wpx
	end
	if item.c ~= color then
		item.c = color
		stroke.Color = color
	end
	if item.a ~= a then
		item.a = a
		stroke.Transparency = 1 - a
	end
end

function TitlePainter.Rect(
	self: Painter,
	x: number,
	y: number,
	w: number,
	h: number,
	rot: number,
	color: Color3,
	alpha: number,
	z: number,
	corner: number?
)
	if not self._on then
		return
	end
	local a = alpha * curAlpha(self)
	if a <= 0.003 or w <= 0.02 or h <= 0.02 then
		return
	end
	local item = take(self, "solid")
	if item == nil then
		return
	end
	local X, Y, W, H, R = boxOf(self, x, y, w, h, rot)
	place(item, X, Y, W, H, R, zIndexOf(z))
	local radius = if corner and corner > 0 then UDim.new(0, math.floor(corner * curScale(self) + 0.5)) else UDim.new(0, 0)
	cornerOf(item, radius)
	background(item, color, a)
end

local function lineEdge(item: Item, edge: number, edgeColor: Color3?, edgeAlpha: number)
	if edge > 0.05 and edgeAlpha > 0.003 then
		local stroke = item.Stroke :: UIStroke?
		if stroke == nil then
			local s = Instance.new("UIStroke")
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.LineJoinMode = Enum.LineJoinMode.Round
			s.Parent = item.I
			item.Stroke = s
			stroke = s
		end
		local st = stroke :: UIStroke
		if item.edge ~= edge then
			item.edge = edge
			st.Thickness = edge
		end
		local ec = edgeColor or Color3.new(1, 1, 1)
		if item.ec ~= ec then
			item.ec = ec
			st.Color = ec
		end
		if item.ea ~= edgeAlpha then
			item.ea = edgeAlpha
			st.Transparency = 1 - edgeAlpha
		end
		if not item.eon then
			item.eon = true
			st.Enabled = true
		end
	elseif item.eon then
		item.eon = false
		item.Stroke.Enabled = false
	end
end

function TitlePainter.Line(
	self: Painter,
	x0: number,
	y0: number,
	x1: number,
	y1: number,
	width: number,
	color: Color3,
	alpha: number,
	z: number,
	edge: number?,
	edgeColor: Color3?,
	edgeAlpha: number?
)
	if not self._on then
		return
	end
	local ga = curAlpha(self)
	local a = alpha * ga
	if a <= 0.003 or width <= 0.02 then
		return
	end
	local item = take(self, "line")
	if item == nil then
		return
	end
	local X0, Y0 = pt(self, x0, y0)
	local X1, Y1 = pt(self, x1, y1)
	local s = curScale(self)
	local wpx = width * s
	local dx, dy = X1 - X0, Y1 - Y0
	local len = math.sqrt(dx * dx + dy * dy)
	place(item, (X0 + X1) / 2, (Y0 + Y1) / 2, len + wpx, wpx, math.deg(math.atan2(dy, dx)), zIndexOf(z))
	background(item, color, a)
	lineEdge(item, (edge or 0) * s, edgeColor, (edgeAlpha or alpha) * ga)
end

function TitlePainter.Poly(
	self: Painter,
	points: { Vector2 },
	width: number,
	color: Color3,
	alpha: number,
	z: number,
	edge: number?,
	edgeColor: Color3?,
	edgeAlpha: number?
)
	if not self._on then
		return
	end
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		self:Line(a.X, a.Y, b.X, b.Y, width, color, alpha, z, edge, edgeColor, edgeAlpha)
	end
end

export type LabelStroke = { Width: number, Color: Color3, Alpha: number? }

function TitlePainter.Label(
	self: Painter,
	text: string,
	x: number,
	y: number,
	size: number,
	font: Font,
	color: Color3,
	alpha: number,
	z: number,
	stroke: LabelStroke?
)
	if not self._on then
		return
	end
	local ga = curAlpha(self)
	local a = alpha * ga
	if a <= 0.003 or size <= 0.5 then
		return
	end
	local item = take(self, "label")
	if item == nil then
		return
	end
	local X, Y, _, _, R = boxOf(self, x, y, 1, 1, 0)
	local px = size * curScale(self)
	local textSize = math.clamp(math.floor(px + 0.5), 1, 100)
	local chars = utf8.len(text) or #text
	place(item, X, Y, px * (chars * 0.8 + 1), px * 1.25, R, zIndexOf(z))
	local inst = item.I :: TextLabel
	if item.text ~= text then
		item.text = text
		inst.Text = text
	end
	if item.ts ~= textSize then
		item.ts = textSize
		inst.TextSize = textSize
	end
	if item.font ~= font then
		item.font = font
		inst.FontFace = font
	end
	if item.c ~= color then
		item.c = color
		inst.TextColor3 = color
	end
	if item.a ~= a then
		item.a = a
		inst.TextTransparency = 1 - a
	end
	local sw = if stroke then stroke.Width * curScale(self) else 0
	if sw > 0.05 and stroke then
		local st = item.Stroke :: UIStroke?
		if st == nil then
			local s = Instance.new("UIStroke")
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			s.LineJoinMode = Enum.LineJoinMode.Round
			s.Parent = inst
			item.Stroke = s
			st = s
		end
		local s = st :: UIStroke
		if item.sw ~= sw then
			item.sw = sw
			s.Thickness = sw
		end
		if item.sc ~= stroke.Color then
			item.sc = stroke.Color
			s.Color = stroke.Color
		end
		local sa = (stroke.Alpha or 1) * a
		if item.sa ~= sa then
			item.sa = sa
			s.Transparency = 1 - sa
		end
		if not item.son then
			item.son = true
			s.Enabled = true
		end
	elseif item.son then
		item.son = false
		item.Stroke.Enabled = false
	end
end

return TitlePainter
