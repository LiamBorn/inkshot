--!strict
--[[
	TitleText — the name of a title (titles build, helper B1, 2026-10-12; CONTRACT §3 "TitleText").
	Port of engine.js drawName onto TextLabels: layout from TextService:GetTextBoundsAsync (prefix widths, so kerning
	survives the split into letters), then stacked label layers, back to front:
	  glow copies (thick, mostly transparent UIStroke) -> shadow -> split copies (Glitch) -> stroke (UIStroke only)
	  -> fill (TextColor3 / UIGradient) -> shine (a UIGradient Transparency band)
	The stroke is its own layer under the fill (as engine.js strokes every letter before filling), and a gradient fill
	never tints it. Word mode = one label per layer; PerLetter looks get one label per letter per layer, used only while
	a letter is moved / scaled / faded / swapped (at rest the word labels show; Tracking ~= 0 always uses letters).

	Retained mode: a setter's value stays until it is set again. Setters only store; Flush() (called by TitleRender
	after the look's Draw) writes the properties that changed.

	  N.Width, N.Height, N.Count, N.Chars, N.Ready, N:LetterX(i), N:LetterW(i)        (title px, name centre = 0)
	  N:SetFill(spec)   spec = Color3 | { Stops = { { p, Color3 } }, Rotation = deg (90), Offset = n, Periodic = bool, Shift = n }
	  N:SetStroke(px, colorOrSpec, alpha?)          px <= 0 = none
	  N:SetGlow({ { px, Color3, alpha } })           {} = none
	  N:SetShadow(dx, dy, Color3, alpha)             alpha <= 0 = none
	  N:SetShine(pos, alpha, width, rotationDeg, color?)   pos < 0 = off
	  N:SetTransform(x, y, scale, rot, alpha)        the whole name (rot in radians)
	  N:SetLetters(fn(i) -> { dx, dy, s, r, a, ch, fill }?)   PerLetter looks; nil = all at rest
	  N:SetSplit(dxCyan, dxMagenta, alpha, cyan?, magenta?)   alpha <= 0 = none
	  N:SetSlices({ { y0, y1, dx } }?)               clipped horizontal bands of the name (nil = off)
]]

local TextService = game:GetService("TextService")

local TitleMath = require(script.Parent.TitleMath)

local TitleText = {}
TitleText.__index = TitleText

local UNIT = 100 -- must match TitlePainter.UNIT (render root size in px)
local WHITE = Color3.new(1, 1, 1)
local CENTRE = Vector2.new(0.5, 0.5)
local DEFAULT_CYAN = TitleMath.hex("#00e6ff")
local DEFAULT_MAGENTA = TitleMath.hex("#ff2bd6")
local MAX_SLICES = 8

-- Roblox TextSize is the font's line height (hhea ascent - descent), not its em: TextSize = em * factor. The preview
-- (canvas) sizes are ems, so a title asks for TextSize = size * factor. Measured with GetTextBoundsAsync against the
-- font files' advances (2026-10-12); unknown families use 1.2.
local EM_FACTORS: { [string]: number } = {
	Montserrat = 1.215,
	FredokaOne = 1.205,
	BuilderSans = 1.252,
	BuilderMono = 1.25,
	BuilderExtended = 1.251,
	LuckiestGuy = 0.994,
	Bangers = 1.052,
	Oswald = 1.47,
	Merriweather = 1.2545,
	TitilliumWeb = 1.521,
	DenkOne = 1.239,
	GrenzeGotisch = 1.474,
	Arimo = 1.111,
	PermanentMarker = 1.419,
	Zekton = 1.189,
	Roboto = 1.168,
}

export type FillSpec = any -- Color3 | { Stops: { { any } }, Rotation: number?, Offset: number?, Periodic: boolean?, Shift: number? }
export type LetterState = { dx: number?, dy: number?, s: number?, r: number?, a: number?, ch: string?, fill: FillSpec? }

type Layout = { Width: number, Chars: { string }, X0: { number }, W: { number }, CX: { number } }
type Item = { [string]: any }

local bandMainStyle: (any, any) -> any

-- Layer ids, back to front (also their ZIndex inside the name frame).
local GLOW1, SHADOW, SPLIT_C, SPLIT_M, STROKE, FILL, SHINE = 1, 4, 5, 6, 7, 8, 9
local LAYER_COUNT = 9

-- Roblox centres a label's line box (baseline (ascent - descent) / 2 below the centre); the preview's canvas used
-- textBaseline "middle" (the em box), which sits higher by this many ems. The name frame is raised by it so effect
-- coordinates (drips under the letters, bolts over them) land where engine.js put them. From the font files'
-- hhea metrics, checked against the stills (Montserrat, FredokaOne) and Studio renders (2026-10-12).
local BASELINE_SHIFT: { [string]: number } = {
	Montserrat = 0.064,
	FredokaOne = 0.064,
	BuilderSans = 0.072,
	BuilderMono = 0.072,
	BuilderExtended = 0.072,
	LuckiestGuy = 0,
	Bangers = 0.021,
	Oswald = 0.14,
	Merriweather = 0.073,
	TitilliumWeb = 0.128,
	DenkOne = 0.082,
	GrenzeGotisch = 0.117,
	Arimo = 0,
	PermanentMarker = 0.092,
	Zekton = 0.066,
	Roboto = 0.05,
}

local function familyOf(font: Font): string
	return string.match(font.Family, "([%w_]+)%.json$") or ""
end

function TitleText.EmFactor(font: Font): number
	return EM_FACTORS[familyOf(font)] or 1.2
end

function TitleText.BaselineShift(font: Font): number
	return BASELINE_SHIFT[familyOf(font)] or 0.06
end

-- ---------- layout ----------
local LAYOUTS: { [string]: Layout } = {}

local function splitChars(text: string): { string }
	local chars = {}
	local ok = pcall(function()
		for _, code in utf8.codes(text) do
			table.insert(chars, utf8.char(code))
		end
	end)
	if not ok then
		table.clear(chars)
		for i = 1, #text do
			table.insert(chars, string.sub(text, i, i))
		end
	end
	return chars
end

local function layoutKey(text: string, font: Font, size: number, tracking: number): string
	return table.concat({ text, font.Family, font.Weight.Name, font.Style.Name, tostring(size), tostring(tracking) }, "\0")
end

function TitleText.CachedLayout(text: string, font: Font, size: number, tracking: number): Layout?
	return LAYOUTS[layoutKey(text, font, size, tracking)]
end

-- Yields (TextService). Never errors: a failed measure estimates 0.55 em per character.
function TitleText.Measure(text: string, font: Font, size: number, tracking: number): Layout
	local key = layoutKey(text, font, size, tracking)
	local cached = LAYOUTS[key]
	if cached then
		return cached
	end
	local chars = splitChars(text)
	local n = #chars
	local x0, w = table.create(n), table.create(n)
	local params = Instance.new("GetTextBoundsParams")
	params.Font = font
	params.Size = size
	params.Width = 100000
	local prev = 0
	local failed = false
	for i = 1, n do
		local width = 0
		if not failed then
			params.Text = table.concat(chars, "", 1, i)
			local ok, bounds = pcall(function()
				return TextService:GetTextBoundsAsync(params)
			end)
			if ok then
				width = (bounds :: Vector2).X
			else
				failed = true
			end
		end
		if failed then
			width = i * size * 0.55
		end
		width += tracking * (i - 1)
		x0[i] = prev
		w[i] = math.max(0, width - prev)
		prev = width + tracking
	end
	params:Destroy()
	local total = if n > 0 then prev - tracking else 0
	local cx = table.create(n)
	for i = 1, n do
		cx[i] = x0[i] + w[i] / 2 - total / 2
	end
	local layout: Layout = { Width = total, Chars = chars, X0 = x0, W = w, CX = cx }
	if not failed then
		LAYOUTS[key] = layout
	end
	return layout
end

-- ---------- sequences ----------
local function colorSeq(stops: { { any } }): ColorSequence
	local n = math.min(#stops, 20)
	if n == 0 then
		return ColorSequence.new(WHITE)
	end
	if n == 1 then
		return ColorSequence.new(stops[1][2])
	end
	local kps = table.create(n + 2)
	local last = -1
	local function add(p: number, c: Color3)
		p = math.clamp(p, 0, 1)
		if p <= last then
			p = last + 1e-4
		end
		if p > 1 or #kps >= 20 then
			return
		end
		last = p
		table.insert(kps, ColorSequenceKeypoint.new(p, c))
	end
	if stops[1][1] > 0 then
		add(0, stops[1][2])
	end
	for i = 1, n do
		add(stops[i][1], stops[i][2])
	end
	if last < 1 then
		local c = stops[n][2]
		if #kps >= 20 then
			kps[#kps] = ColorSequenceKeypoint.new(1, kps[#kps].Value)
		else
			table.insert(kps, ColorSequenceKeypoint.new(1, c))
		end
	end
	if kps[1].Time ~= 0 then
		kps[1] = ColorSequenceKeypoint.new(0, kps[1].Value)
	end
	return ColorSequence.new(kps)
end

-- The word gradient restricted to [p0, p1] (a letter's share of a horizontal word gradient), 8 samples.
local function subSeq(stops: { { any } }, p0: number, p1: number, offset: number, flip: boolean): ColorSequence
	local kps = table.create(8)
	for i = 0, 7 do
		local q = i / 7
		local p = p0 + (p1 - p0) * q
		if flip then
			p = 1 - p
		end
		kps[i + 1] = ColorSequenceKeypoint.new(q, TitleMath.sampleSeq(stops, p - offset))
	end
	return ColorSequence.new(kps)
end

-- Shine band transparency over [p0, p1] of the word: opaque peak `alpha` at pos, fading to 0 at pos +- width.
local function bandSeq(pos: number, width: number, alpha: number, p0: number, p1: number): NumberSequence
	local function f(p: number): number
		local d = math.abs(p - pos)
		if d >= width then
			return 0
		end
		return alpha * (1 - d / width)
	end
	local pts = { 0, 1 }
	for _, p in { pos - width, pos, pos + width } do
		local q = (p - p0) / (p1 - p0)
		if q > 0 and q < 1 then
			table.insert(pts, q)
		end
	end
	table.sort(pts)
	local kps = table.create(#pts)
	local last = -1
	for _, q in pts do
		if q > last + 1e-4 then
			last = q
			table.insert(kps, NumberSequenceKeypoint.new(q, 1 - f(p0 + (p1 - p0) * q)))
		end
	end
	if kps[#kps].Time < 1 then
		kps[#kps] = NumberSequenceKeypoint.new(1, kps[#kps].Value)
	end
	return NumberSequence.new(kps)
end

local function isHorizontal(rotation: number): boolean
	return math.abs(math.cos(math.rad(rotation))) > 0.7
end

-- ---------- labels ----------
local function newLabel(parent: Instance, zIndex: number): Item
	local inst = Instance.new("TextLabel")
	inst.Name = "L"
	inst.BackgroundTransparency = 1
	inst.AnchorPoint = CENTRE
	inst.BorderSizePixel = 0
	inst.AutoLocalize = false
	inst.RichText = false
	inst.TextWrapped = false
	inst.TextScaled = false
	inst.TextXAlignment = Enum.TextXAlignment.Center
	inst.TextYAlignment = Enum.TextYAlignment.Center
	inst.TextColor3 = WHITE
	inst.ZIndex = zIndex
	inst.Visible = false
	inst.Active = false
	inst.Parent = parent
	return { I = inst, vis = false }
end

local function setVisible(item: Item, on: boolean)
	if item.vis ~= on then
		item.vis = on
		item.I.Visible = on
	end
end

local function setBox(item: Item, px: number, py: number, sx: number, sy: number)
	if item.px ~= px or item.py ~= py then
		item.px, item.py = px, py
		item.I.Position = UDim2.fromScale(px, py)
	end
	if item.sx ~= sx or item.sy ~= sy then
		item.sx, item.sy = sx, sy
		item.I.Size = UDim2.fromScale(sx, sy)
	end
end

local function setRot(item: Item, deg: number)
	if item.rot ~= deg then
		item.rot = deg
		item.I.Rotation = deg
	end
end

local function setScale(item: Item, s: number)
	if item.s == s then
		return
	end
	item.s = s
	local sc = item.Scale :: UIScale?
	if sc == nil then
		if s == 1 then
			return
		end
		local new = Instance.new("UIScale")
		new.Parent = item.I
		item.Scale = new
		sc = new
	end
	(sc :: UIScale).Scale = math.max(0.001, s)
end

local function setText(item: Item, text: string)
	if item.text ~= text then
		item.text = text
		item.I.Text = text
	end
end

local function setTextStyle(item: Item, font: Font, size: number)
	if item.font ~= font then
		item.font = font
		item.I.FontFace = font
	end
	if item.size ~= size then
		item.size = size
		item.I.TextSize = size
	end
end

local function setTextColor(item: Item, color: Color3, alpha: number)
	if item.tc ~= color then
		item.tc = color
		item.I.TextColor3 = color
	end
	local t = 1 - alpha
	if item.tt ~= t then
		item.tt = t
		item.I.TextTransparency = t
	end
end

-- UIStroke on a label (px <= 0 disables it).
local function setStroke(item: Item, px: number, color: Color3, alpha: number)
	local st = item.Stroke :: UIStroke?
	if px <= 0.02 or alpha <= 0.003 then
		if st and item.son then
			item.son = false
			st.Enabled = false
		end
		return
	end
	if st == nil then
		local new = Instance.new("UIStroke")
		new.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		new.LineJoinMode = Enum.LineJoinMode.Round
		new.Parent = item.I
		item.Stroke = new
		st = new
	end
	local s = st :: UIStroke
	if not item.son then
		item.son = true
		s.Enabled = true
	end
	if item.spx ~= px then
		item.spx = px
		s.Thickness = px
	end
	if item.scol ~= color then
		item.scol = color
		s.Color = color
	end
	local t = 1 - alpha
	if item.st ~= t then
		item.st = t
		s.Transparency = t
	end
end

local function gradientOf(owner: Item, field: string, parent: Instance): UIGradient
	local g = owner[field] :: UIGradient?
	if g == nil then
		local new = Instance.new("UIGradient")
		new.Parent = parent
		owner[field] = new
		g = new
	end
	return g :: UIGradient
end

local function disableGradient(owner: Item, field: string, flag: string)
	if owner[flag] then
		owner[flag] = false
		(owner[field] :: UIGradient).Enabled = false
	end
end

-- Applies a fill spec to a gradient slot. Returns the colour the owner's base colour must take (white under a gradient).
-- p0/p1 = the letter's share of the word (0, 1 for word labels).
local function applySpec(
	owner: Item,
	field: string,
	flag: string,
	parent: Instance,
	spec: FillSpec,
	p0: number,
	p1: number,
	em: number,
	baseShift: number
): Color3
	if typeof(spec) == "Color3" then
		disableGradient(owner, field, flag)
		return spec
	end
	local g = gradientOf(owner, field, parent)
	if not owner[flag] then
		owner[flag] = true
		g.Enabled = true
	end
	local rotation = spec.Rotation or 90
	local offset = spec.Offset or 0
	local shift = spec.Shift or 0
	local periodic = spec.Periodic == true
	local keyField = field .. "Key"
	local key = owner[keyField]
	if
		key == nil
		or key.spec ~= spec
		or key.rotation ~= rotation
		or key.offset ~= offset
		or key.shift ~= shift
		or key.periodic ~= periodic
		or key.p0 ~= p0
		or key.p1 ~= p1
		or key.base ~= baseShift
	then
		owner[keyField] =
			{ spec = spec, rotation = rotation, offset = offset, shift = shift, periodic = periodic, p0 = p0, p1 = p1, base = baseShift }
		local stops = if periodic then TitleMath.periodic(spec.Stops, shift) else spec.Stops
		local sub = (p0 ~= 0 or p1 ~= 1) and isHorizontal(rotation)
		if sub then
			local flip = math.cos(math.rad(rotation)) < 0
			g.Color = subSeq(stops, p0, p1, offset, flip)
			g.Rotation = 0
			g.Offset = Vector2.zero
		else
			local r = math.rad(rotation)
			-- the label is `em` ems tall and its centre sits `shift` em above the canvas em middle, but the preview's
			-- gradient box is one em tall around that middle: map the stops along the vertical part of the axis
			-- (continuous in the rotation, so a spinning gradient doesn't jump)
			local sn = math.sin(r)
			local k = 1 + (em - 1) * sn * sn
			local d = baseShift * sn
			if math.abs(k - 1) > 1e-3 or math.abs(d) > 1e-4 then
				local mapped = table.create(#stops)
				for i, stop in stops do
					mapped[i] = { 0.5 + (stop[1] - 0.5 + d) / k, stop[2] }
				end
				stops = mapped
			end
			g.Color = colorSeq(stops)
			g.Rotation = rotation
			g.Offset = Vector2.new(math.cos(r) * offset / k, math.sin(r) * offset / k)
		end
	end
	return WHITE
end

-- ---------- construction ----------
export type Options = {
	Font: Font,
	TextSize: number, -- integer 1..100 (the layout size)
	Scale: number?, -- extra scale on top (sizes > 100 px or fractional sizes)
	Tracking: number?, -- extra px between letters at TextSize
	PerLetter: boolean?,
	ZIndex: number?,
	Em: number?, -- TextSize per em of the font (TitleText.EmFactor); maps vertical gradients onto the em box
	YShift: number?, -- title px added to the name frame's y (TitleText.BaselineShift, negative = up)
	ShiftEm: number?, -- the same raise in ems (vertical gradients are mapped back onto the canvas em box)
	OnReady: (() -> ())?,
}

function TitleText.new(root: GuiObject, text: string, opts: Options)
	local frame = Instance.new("Frame")
	frame.Name = "Name"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.AnchorPoint = CENTRE
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(0, 0)
	frame.ZIndex = opts.ZIndex or 100
	frame.Active = false
	frame.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	frame.Parent = root

	local self = setmetatable({
		Text = text,
		Font = opts.Font,
		TextSize = math.clamp(math.floor(opts.TextSize + 0.5), 1, 100),
		Tracking = opts.Tracking or 0,
		PerLetter = opts.PerLetter == true,
		Ready = false,
		Width = 0,
		Height = 0,
		Count = 0,
		Chars = {} :: { string },
		Frame = frame,
		_uiScale = scale,
		_baseScale = opts.Scale or 1,
		_em = opts.Em or 1,
		_yShift = opts.YShift or 0,
		_shiftEm = opts.ShiftEm or 0,
		_layout = nil :: Layout?,
		_dead = false,
		-- desired state
		_fill = WHITE :: FillSpec,
		_stroke = { px = 0, spec = WHITE :: FillSpec, alpha = 1 },
		_glow = {} :: { { any } },
		_shadow = { dx = 0, dy = 0, color = WHITE, alpha = 0 },
		_shine = { pos = -1, alpha = 0, width = 0.16, rotation = 20, color = WHITE },
		_xf = { x = 0, y = 0, s = 1, r = 0, a = 1 },
		_letters = nil :: ((number) -> LetterState?)?,
		_split = { dc = 0, dm = 0, alpha = 0, cc = DEFAULT_CYAN, cm = DEFAULT_MAGENTA },
		_slices = nil :: { { number } }?,
		-- written state
		_words = {} :: { [number]: Item },
		_perLetter = {} :: { [number]: { Item } },
		_bands = {} :: { Item },
		_states = {} :: { LetterState? },
		_frameState = {} :: Item,
		_styles = nil :: { LayerStyle }?,
		_bandStyle = nil :: LayerStyle?,
		_constSpecs = {} :: { [Color3]: any },
	}, TitleText)

	local function finish(layout: Layout)
		if self._dead then
			return
		end
		self._layout = layout
		self.Chars = layout.Chars
		self.Count = #layout.Chars
		self.Width = layout.Width * self._baseScale
		self.Height = self.TextSize * self._baseScale
		frame.Size = UDim2.fromScale(math.max(layout.Width, 1) / UNIT, self.TextSize / UNIT)
		self.Ready = true
		if opts.OnReady then
			opts.OnReady()
		end
	end
	local cached = TitleText.CachedLayout(text, opts.Font, self.TextSize, self.Tracking)
	if cached then
		finish(cached)
	else
		task.spawn(function()
			finish(TitleText.Measure(text, opts.Font, self.TextSize, self.Tracking))
		end)
	end
	return self
end

export type TitleText = typeof(TitleText.new(Instance.new("Frame"), "", { Font = Font.fromEnum(Enum.Font.SourceSans), TextSize = 1 }))

-- Centre x of letter i (title px, name centre = 0) and its advance width.
function TitleText.LetterX(self: TitleText, i: number): number
	local layout = self._layout
	if layout == nil or layout.CX[i] == nil then
		return 0
	end
	return layout.CX[i] * self._baseScale
end

function TitleText.LetterW(self: TitleText, i: number): number
	local layout = self._layout
	if layout == nil or layout.W[i] == nil then
		return 0
	end
	return layout.W[i] * self._baseScale
end

-- ---------- setters (store only) ----------
function TitleText.SetFill(self: TitleText, spec: FillSpec)
	self._fill = spec
end

function TitleText.SetStroke(self: TitleText, px: number, colorOrSpec: FillSpec, alpha: number?)
	local s = self._stroke
	s.px, s.spec, s.alpha = px, colorOrSpec, alpha or 1
end

function TitleText.SetGlow(self: TitleText, list: { { any } }?)
	self._glow = list or {}
end

function TitleText.SetShadow(self: TitleText, dx: number, dy: number, color: Color3, alpha: number)
	local s = self._shadow
	s.dx, s.dy, s.color, s.alpha = dx, dy, color, alpha
end

function TitleText.SetShine(
	self: TitleText,
	pos: number,
	alpha: number,
	width: number?,
	rotationDeg: number?,
	color: Color3?
)
	local s = self._shine
	s.pos, s.alpha, s.width, s.rotation, s.color = pos, alpha, width or 0.16, rotationDeg or 20, color or WHITE
end

function TitleText.SetTransform(self: TitleText, x: number, y: number, scale: number, rot: number, alpha: number)
	local s = self._xf
	s.x, s.y, s.s, s.r, s.a = x, y, scale, rot, alpha
end

function TitleText.SetLetters(self: TitleText, fn: ((number) -> LetterState?)?)
	self._letters = fn
end

function TitleText.SetSplit(
	self: TitleText,
	dxCyan: number,
	dxMagenta: number,
	alpha: number,
	cyan: Color3?,
	magenta: Color3?
)
	local s = self._split
	s.dc, s.dm, s.alpha, s.cc, s.cm = dxCyan, dxMagenta, alpha, cyan or DEFAULT_CYAN, magenta or DEFAULT_MAGENTA
end

function TitleText.SetSlices(self: TitleText, slices: { { number } }?)
	self._slices = if slices and #slices > 0 then slices else nil
end

-- ---------- flush ----------
type LayerStyle = {
	on: boolean,
	color: Color3,
	alpha: number,
	fill: FillSpec?, -- gradient/colour of the text (fill layer)
	strokePx: number,
	strokeSpec: FillSpec?,
	strokeAlpha: number,
	dx: number,
	dy: number,
	shine: boolean,
}

local function layerStyles(self: TitleText): { LayerStyle }
	local styles = self._styles
	if styles == nil then
		styles = {}
		for i = 1, LAYER_COUNT do
			styles[i] = {
				on = false,
				color = WHITE,
				alpha = 1,
				fill = nil,
				strokePx = 0,
				strokeSpec = nil,
				strokeAlpha = 1,
				dx = 0,
				dy = 0,
				shine = false,
			}
		end
		self._styles = styles
	end
	local st = styles :: { LayerStyle }
	for i = 1, LAYER_COUNT do
		st[i].on = false
	end
	-- glows (up to 3)
	for k, g in self._glow do
		if k > 3 then
			break
		end
		local s = st[GLOW1 + k - 1]
		local px, color, alpha = g[1] :: number, g[2] :: Color3, g[3] :: number
		if px > 0 and alpha > 0.003 then
			s.on, s.color, s.alpha, s.fill = true, color, alpha, nil
			s.strokePx, s.strokeSpec, s.strokeAlpha, s.dx, s.dy, s.shine = px, color, alpha, 0, 0, false
		end
	end
	local stroke = self._stroke
	local sh = self._shadow
	if sh.alpha > 0.003 then
		local s = st[SHADOW]
		s.on, s.color, s.alpha, s.fill = true, sh.color, sh.alpha, nil
		s.strokePx, s.strokeSpec, s.strokeAlpha = stroke.px, sh.color, sh.alpha
		s.dx, s.dy, s.shine = sh.dx, sh.dy, false
	end
	local sp = self._split
	if sp.alpha > 0.003 then
		local c, m = st[SPLIT_C], st[SPLIT_M]
		c.on, c.color, c.alpha, c.fill, c.strokePx, c.dx, c.dy, c.shine = true, sp.cc, sp.alpha, nil, 0, sp.dc, 0, false
		m.on, m.color, m.alpha, m.fill, m.strokePx, m.dx, m.dy, m.shine = true, sp.cm, sp.alpha, nil, 0, sp.dm, 0, false
	end
	if stroke.px > 0.02 and stroke.alpha > 0.003 then
		local s = st[STROKE]
		s.on, s.color, s.alpha, s.fill = true, WHITE, 0, nil
		s.strokePx, s.strokeSpec, s.strokeAlpha, s.dx, s.dy, s.shine = stroke.px, stroke.spec, stroke.alpha, 0, 0, false
	end
	local f = st[FILL]
	f.on, f.color, f.alpha, f.fill, f.strokePx, f.dx, f.dy, f.shine = true, WHITE, 1, self._fill, 0, 0, 0, false
	local shine = self._shine
	if shine.pos >= 0 and shine.alpha > 0.003 then
		local s = st[SHINE]
		s.on, s.color, s.alpha, s.fill, s.strokePx, s.dx, s.dy, s.shine = true, shine.color, 1, nil, 0, 0, 0, true
	end
	return st
end

-- Writes one label of a layer. p0/p1 = the letter's share of the word; la = letter alpha; ch = text.
local function writeLabel(
	self: TitleText,
	item: Item,
	style: LayerStyle,
	alpha: number,
	p0: number,
	p1: number,
	fillOverride: FillSpec?
)
	local inst = item.I :: TextLabel
	setTextStyle(item, self.Font, self.TextSize)
	-- text colour / fill
	if style.shine then
		local shine = self._shine
		setTextColor(item, style.color, alpha)
		local g = gradientOf(item, "Grad", inst)
		if not item.gon then
			item.gon = true
			g.Enabled = true
			g.Color = ColorSequence.new(WHITE)
		end
		local key = item.shineKey
		if
			key == nil
			or key.pos ~= shine.pos
			or key.alpha ~= shine.alpha
			or key.width ~= shine.width
			or key.rotation ~= shine.rotation
			or key.p0 ~= p0
			or key.p1 ~= p1
		then
			item.shineKey =
				{ pos = shine.pos, alpha = shine.alpha, width = shine.width, rotation = shine.rotation, p0 = p0, p1 = p1 }
			local sub = (p0 ~= 0 or p1 ~= 1) and isHorizontal(shine.rotation)
			g.Transparency = if sub
				then bandSeq(shine.pos, shine.width, math.min(1, shine.alpha), p0, p1)
				else bandSeq(shine.pos, shine.width, math.min(1, shine.alpha), 0, 1)
			g.Rotation = shine.rotation
		end
		setStroke(item, 0, WHITE, 0)
		return
	end
	if style.fill ~= nil or fillOverride ~= nil then
		local base = applySpec(item, "Grad", "gon", inst, fillOverride or style.fill, p0, p1, self._em, self._shiftEm)
		setTextColor(item, base, alpha * style.alpha)
	else
		disableGradient(item, "Grad", "gon")
		setTextColor(item, style.color, alpha * style.alpha)
	end
	-- stroke (UIScale on the name frame scales UIStroke too: px are title px, the frame is in layout units)
	local spec = style.strokeSpec
	local spx = style.strokePx / self._baseScale
	if spx > 0.02 and spec ~= nil then
		if typeof(spec) == "Color3" then
			setStroke(item, spx, spec, alpha * style.strokeAlpha)
			disableGradient(item, "SGrad", "sgon")
		else
			setStroke(item, spx, WHITE, alpha * style.strokeAlpha)
			if item.Stroke then
				applySpec(item, "SGrad", "sgon", item.Stroke, spec, p0, p1, self._em, self._shiftEm)
			end
		end
	else
		setStroke(item, 0, WHITE, 0)
	end
end

local function wordItem(self: TitleText, layer: number): Item
	local item = self._words[layer]
	if item == nil then
		item = newLabel(self.Frame, layer)
		self._words[layer] = item
	end
	return item
end

local function letterItems(self: TitleText, layer: number): { Item }
	local list = self._perLetter[layer]
	if list == nil then
		list = {}
		for _ = 1, self.Count do
			table.insert(list, newLabel(self.Frame, layer))
		end
		self._perLetter[layer] = list
	end
	return list
end

local function hideLayer(self: TitleText, layer: number)
	local w = self._words[layer]
	if w then
		setVisible(w, false)
	end
	local list = self._perLetter[layer]
	if list then
		for _, item in list do
			setVisible(item, false)
		end
	end
end

local function hideBands(self: TitleText)
	for _, band in self._bands do
		setVisible(band, false)
	end
end

local function composedText(self: TitleText): string
	local states = self._states
	local parts = table.create(self.Count)
	for i, ch in self.Chars do
		local st = states[i]
		parts[i] = if st and st.ch then st.ch else ch
	end
	return table.concat(parts)
end

local BAND_LAYERS = { SPLIT_C, SPLIT_M, FILL }

-- The fill style with the stroke folded in (slice bands draw fill + stroke on one label).
function bandMainStyle(self: TitleText, styles: { LayerStyle }): LayerStyle
	local fill, stroke = styles[FILL], styles[STROKE]
	local m = self._bandStyle
	if m == nil then
		m = table.clone(fill)
		self._bandStyle = m
	end
	local style = m :: LayerStyle
	for k, v in fill :: any do
		(style :: any)[k] = v
	end
	if stroke.on and stroke.strokeSpec ~= nil then
		local spec = stroke.strokeSpec
		if typeof(spec) == "Color3" then
			local cache = self._constSpecs
			local c = cache[spec]
			if c == nil then
				c = { Stops = { { 0, spec }, { 1, spec } }, Rotation = 0 }
				cache[spec] = c
			end
			spec = c
		end
		style.strokePx, style.strokeSpec, style.strokeAlpha = stroke.strokePx, spec, stroke.strokeAlpha
	else
		style.strokePx = 0
	end
	return style
end

local function writeBands(self: TitleText, styles: { LayerStyle }, nameAlpha: number)
	local layout = self._layout :: Layout
	local W, H = math.max(layout.Width, 1), self.TextSize
	local slices = self._slices :: { { number } }
	local text = composedText(self)
	local bandW = W + H * 4
	for k = 1, MAX_SLICES do
		local band = self._bands[k]
		local slice = slices[k]
		if slice == nil then
			if band then
				setVisible(band, false)
			end
			continue
		end
		if band == nil then
			local f = Instance.new("Frame")
			f.Name = "Slice"
			f.BackgroundTransparency = 1
			f.BorderSizePixel = 0
			f.AnchorPoint = CENTRE
			f.ClipsDescendants = true
			f.ZIndex = SPLIT_C
			f.Visible = false
			f.Parent = self.Frame
			band = { I = f, vis = false, labels = {} }
			self._bands[k] = band
		end
		local b = band :: Item
		local k = self._baseScale -- title px -> layout units
		local y0, y1, dx = slice[1] / k, slice[2] / k, slice[3] / k
		local bh = math.max(0.5, y1 - y0)
		local yc = (y0 + y1) / 2
		setBox(b, 0.5, 0.5 + yc / H, bandW / W, bh / H)
		setVisible(b, true)
		-- split cyan, split magenta, main (fill + stroke on one label; a Color3 stroke becomes a constant gradient on
		-- the UIStroke so the fill gradient can't tint it)
		for j, layer in BAND_LAYERS do
			local style = if layer == FILL then bandMainStyle(self, styles) else styles[layer]
			local item = b.labels[j]
			if item == nil then
				item = newLabel(b.I, j)
				b.labels[j] = item
			end
			if not style.on then
				setVisible(item, false)
				continue
			end
			setText(item, text)
			setBox(item, 0.5 + (dx + style.dx / k) / bandW, 0.5 - yc / bh, W / bandW, H / bh)
			writeLabel(self, item, style, nameAlpha, 0, 1, nil)
			setVisible(item, true)
		end
	end
end

local IDENTITY: LetterState = {}

-- Writes every changed property. Called once per step by TitleRender (after the look's Draw).
function TitleText.Flush(self: TitleText)
	if self._dead or not self.Ready then
		return
	end
	local layout = self._layout :: Layout
	local frame = self.Frame
	local fs = self._frameState
	local xf = self._xf
	local nameAlpha = math.clamp(xf.a, 0, 1)
	local visible = nameAlpha > 0.003 and xf.s > 0.001 and self.Count > 0
	if fs.vis ~= visible then
		fs.vis = visible
		frame.Visible = visible
	end
	if not visible then
		return
	end
	local fy = xf.y + self._yShift * xf.s
	if fs.x ~= xf.x or fs.y ~= fy then
		fs.x, fs.y = xf.x, fy
		frame.Position = UDim2.fromScale(0.5 + xf.x / UNIT, 0.5 + fy / UNIT)
	end
	local deg = math.deg(xf.r)
	if fs.r ~= deg then
		fs.r = deg
		frame.Rotation = deg
	end
	local scale = xf.s * self._baseScale
	if fs.s ~= scale then
		fs.s = scale
		self._uiScale.Scale = scale
	end

	local styles = layerStyles(self)
	local n = self.Count
	local k = self._baseScale -- title px -> layout units
	local W, H = math.max(layout.Width, 1), self.TextSize

	-- letter states
	local states = self._states
	local moved = self.Tracking ~= 0
	local fn = self._letters
	for i = 1, n do
		local st: LetterState? = nil
		if fn and self.PerLetter then
			st = fn(i)
		end
		states[i] = st
		if st and not moved then
			if
				(st.dx and st.dx ~= 0)
				or (st.dy and st.dy ~= 0)
				or (st.s and st.s ~= 1)
				or (st.r and st.r ~= 0)
				or (st.a and st.a ~= 1)
				or st.ch
				or st.fill
			then
				moved = true
			end
		end
	end
	local useLetters = self.PerLetter and moved

	-- slices replace the shadow / split / stroke / fill / shine layers
	local sliced = self._slices ~= nil
	if sliced then
		writeBands(self, styles, nameAlpha)
	else
		hideBands(self)
	end

	for layer = 1, LAYER_COUNT do
		local style = styles[layer]
		if not style.on or (sliced and layer >= SHADOW) then
			hideLayer(self, layer)
			continue
		end
		if not useLetters then
			local list = self._perLetter[layer]
			if list then
				for _, item in list do
					setVisible(item, false)
				end
			end
			local item = wordItem(self, layer)
			setText(item, self.Text)
			setBox(item, 0.5 + style.dx / k / W, 0.5 + style.dy / k / H, 1, 1)
			setRot(item, 0)
			writeLabel(self, item, style, nameAlpha, 0, 1, nil)
			setVisible(item, true)
		else
			local w = self._words[layer]
			if w then
				setVisible(w, false)
			end
			local list = letterItems(self, layer)
			for i = 1, n do
				local item = list[i]
				local st = states[i] or IDENTITY
				local a = st.a or 1
				local s = st.s or 1
				if a <= 0.003 or s <= 0.003 then
					setVisible(item, false)
					continue
				end
				local r = st.r or 0
				-- layer offsets (shadow / split) turn and scale with the letter, like engine.js
				local ox, oy = style.dx / k, style.dy / k
				if (ox ~= 0 or oy ~= 0) and (r ~= 0 or s ~= 1) then
					local c, sn = math.cos(r), math.sin(r)
					ox, oy = (ox * c - oy * sn) * s, (ox * sn + oy * c) * s
				end
				local cx = layout.CX[i] + (st.dx or 0) / k + ox
				local cy = (st.dy or 0) / k + oy
				local lw = math.max(layout.W[i], 0.5)
				setText(item, st.ch or self.Chars[i])
				setBox(item, 0.5 + cx / W, 0.5 + cy / H, lw / W, 1)
				setRot(item, math.deg(r))
				setScale(item, s)
				local p0 = layout.X0[i] / W
				local p1 = (layout.X0[i] + layout.W[i]) / W
				writeLabel(self, item, style, nameAlpha * math.min(1, a), p0, p1, if layer == FILL then st.fill else nil)
				setVisible(item, true)
			end
		end
	end
end

-- Instances under the name frame (for budgets / specs).
function TitleText.InstanceCount(self: TitleText): number
	return #self.Frame:GetDescendants()
end

function TitleText.Destroy(self: TitleText)
	self._dead = true
	self.Ready = false
	self.Frame:Destroy()
	table.clear(self._words)
	table.clear(self._perLetter)
	table.clear(self._bands)
end

return TitleText
