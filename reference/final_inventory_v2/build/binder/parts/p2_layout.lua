
------------------------------------------------------------------------------------------------
-- Layout: InventoryLayout.pages / pagesPopupRow (the lead, CONTRACT §4.4), else the same numbers here (the preview's
-- BOARD / touchGeom). Boxes are { X, Y, W, H }: top-left + size in canvas px.
------------------------------------------------------------------------------------------------

local function bx(x: number, y: number, w: number, h: number): any
	return { X = x, Y = y, W = w, H = h }
end

local REFERENCE = {
	PC = Vector2.new(1920, 1080),
	Wide = Vector2.new(2520, 1080),
	Console = Vector2.new(1920, 1080),
	Tablet = Vector2.new(1067, 800),
	Phone = Vector2.new(1097, 507),
}
local function validSize(v: any): Vector2?
	if typeof(v) == "Vector2" and v.X > 1 and v.Y > 1 then
		return v
	end
	return nil
end

local LocalLayout = {}
function LocalLayout.mode(viewport: Vector2?, device: string?): string
	local v = validSize(viewport) or REFERENCE.PC
	if device == "Touch" then
		return if math.min(v.X, v.Y) < 500 then "Phone" else "Tablet"
	elseif device == "Gamepad" then
		return "Console"
	end
	return if v.X / v.Y > 16 / 9 + 0.01 then "Wide" else "PC"
end
function LocalLayout.pages(mode: string, viewport: Vector2?): any
	local m = if REFERENCE[mode] ~= nil then mode else "PC"
	local vp = validSize(viewport) or REFERENCE[m]
	local touch = m == "Phone" or m == "Tablet"
	local W, H = 1920, 1080
	if touch then
		H = if m == "Phone" then 507 else 800
		W = math.max(H * vp.X / vp.Y, if m == "Phone" then 900 else 1067)
	end
	local boardScale = if m == "Console" then 0.92 else 1
	local fit = math.min(vp.X / W, vp.Y / H)
	local ext = if m == "Wide" then math.max(0, (vp.X / fit - 1920) / 2) else 0
	local g: any = {
		Mode = m,
		Touch = touch,
		Board = not touch,
		Canvas = { W = W, H = H },
		BoardScale = boardScale,
		Scale = fit * boardScale,
		Pins = { Left = -ext, Right = ext },
		Console = m == "Console",
	}
	local k, cols, rows, x0, y0, sx, sy
	if m == "Phone" then
		k, cols, rows = 0.95, 5, 1
		sx, sy = 211.68 * k, 0
		x0, y0 = (W - (CARD_W * k + 4 * sx)) / 2, 96
		g.Pitch = W + 63
		g.Fade = { L0 = -60, L1 = 30, R1 = W - 30, R0 = W + 60 }
		g.Text = { Name = 18.4, Sub = 0, Count = 20.5 }
		g.NameLines, g.Subtitles = 2, false
		g.Pager = { X = (W - PAGER_W * 0.78) / 2, Y = y0 + CARD_H * k + 26, K = 0.78 }
		g.Popup = { K = 1.14, X = (W - BOX_W * 1.14) / 2, Y = 110 }
		g.Back = bx(14, H - 70, 176, 58)
		g.Empty = { X = (W - 754 * 0.8) / 2, Y = 150, W = 754, S = 0.8 }
	elseif m == "Tablet" then
		k, cols, rows = 0.9, 5, 2
		sx, sy = 211.68 * k, 274.32 * k
		x0, y0 = (W - (CARD_W * k + 4 * sx)) / 2, 112
		g.Pitch = W + 33
		g.Fade = { L0 = -50, L1 = 40, R1 = W - 40, R0 = W + 50 }
		g.Text = { Name = 15.4, Sub = 0, Count = 19.4 }
		g.NameLines, g.Subtitles = 2, false
		g.Pager = { X = (W - PAGER_W * 0.85) / 2, Y = y0 + sy + CARD_H * k + 34, K = 0.85 }
		g.Popup = { K = 1.1, X = (W - BOX_W * 1.1) / 2, Y = (H - BOX_H * 1.1) / 2 + 6 }
		g.Back = bx(14 * 1.3, H - 70 * 1.3, 176 * 1.3, 58 * 1.3)
		g.Empty = { X = (W - 754) / 2, Y = 250, W = 754, S = 1 }
	else
		k, cols, rows = 1, 5, 3
		sx, sy = 211.68, 274.32
		x0, y0 = 439.4, 148
		g.Pitch = 1200
		g.Fade = { L0 = 360, L1 = 470, R1 = 1450, R0 = 1560 }
		g.Text = { Name = 14.832, Sub = 10.872, Count = 21.6 }
		g.NameLines, g.Subtitles = 1, true
		g.Pager = { X = 785, Y = 972, K = 1 }
		g.Popup = { K = 1, X = 656, Y = 395 }
		g.Back = bx(17, 970, 265.29, 83.47)
		g.Empty = { X = 606, Y = 424, W = 754, S = 1 }
	end
	if touch then
		-- the coin / gem bars at the top right (touchGeom's cur)
		local phone = m == "Phone"
		local u = if phone then 1 else 1.3
		local cs = (if phone then 36 else 44) / 43
		local curH = if phone then 36 else 44
		local gemR = W - 10 * u
		local gemL = gemR - 180 * cs
		local coinR = gemL - 30 * u
		local coinL = coinR - 236 * cs
		local cy0 = if phone then 8 else 12
		g.Coins = { Hold = bx(coinL + 24 * cs, cy0, 212 * cs, curH), Icon = bx(coinL, cy0 - 2 * cs, 50 * cs, 50 * cs) }
		g.Gems = { Hold = bx(gemL + 26 * cs, cy0, 154 * cs, curH), Icon = bx(gemL - 12 * cs, cy0 - 10 * cs, 61 * cs, 61 * cs) }
	end
	g.K, g.Cols, g.Rows, g.PerPage = k, cols, rows, cols * rows
	g.Slot = function(j: number): (number, number)
		return x0 + sx * (j % cols), y0 + sy * math.floor(j / cols)
	end
	g.CardSize = { W = CARD_W * k, H = CARD_H * k }
	return g
end

local function layoutCall(name: string, ...: any): any
	local module = LayoutModule
	if module ~= nil and type(module[name]) == "function" then
		local ok, result = pcall(module[name], ...)
		if ok and result ~= nil then
			return result
		end
		warnOnce("layout:" .. name, "InventoryLayout." .. name .. " failed: " .. tostring(result))
	end
	local fn = (LocalLayout :: any)[name]
	return if fn ~= nil then fn(...) else nil
end

-- the lead's PagesGeo in one shape (Canvas / CardSize as { W, H } or Vector2; Slot a function)
local function normGeo(g: any): any
	local canvas = g.Canvas
	local W = if typeof(canvas) == "Vector2" then canvas.X else (canvas and canvas.W) or 1920
	local H = if typeof(canvas) == "Vector2" then canvas.Y else (canvas and canvas.H) or 1080
	local size = g.CardSize
	local k = g.K or 1
	local cw = if typeof(size) == "Vector2" then size.X else (size and (size.W or size.X)) or CARD_W * k
	local ch = if typeof(size) == "Vector2" then size.Y else (size and (size.H or size.Y)) or CARD_H * k
	local fadeZone = g.Fade or {}
	local pager = g.Pager or { X = 785, Y = 972, K = 1 }
	local text = g.Text or g.TextSize or {}
	return {
		Mode = g.Mode or "PC",
		Touch = g.Touch == true or g.Board == false,
		Board = g.Board ~= false,
		W = W,
		H = H,
		Aspect = W / H,
		BoardScale = g.BoardScale or (if g.Console then 0.92 else 1),
		Pins = g.Pins or { Left = 0, Right = 0 },
		K = k,
		Cols = g.Cols or 5,
		Rows = g.Rows or 3,
		Per = math.max(1, g.PerPage or ((g.Cols or 5) * (g.Rows or 3))),
		Pitch = g.Pitch or 1200,
		Fade = {
			L0 = fadeZone.L0 or fadeZone[1] or 360,
			L1 = fadeZone.L1 or fadeZone[2] or 470,
			R1 = fadeZone.R1 or fadeZone[3] or 1450,
			R0 = fadeZone.R0 or fadeZone[4] or 1560,
		},
		Slot = g.Slot,
		CW = cw,
		CH = ch,
		Pager = { X = pager.X, Y = pager.Y, K = pager.K or 1, W = pager.W or PAGER_W * (pager.K or 1), H = pager.H or PAGER_H * (pager.K or 1) },
		Popup = g.Popup or { X = 656, Y = 395, K = 1 },
		Back = g.Back,
		Coins = g.Coins,
		Gems = g.Gems,
		Empty = g.Empty,
		Text = { Name = text.Name or 14.832, Sub = text.Sub or 10.872, Count = text.Count or 21.6 },
		NameLines = g.NameLines or 1,
		Subtitles = g.Subtitles ~= false,
		Console = g.Console == true or g.Mode == "Console",
	}
end

-- the pop-up's row in Box px at k = 1: { Open = { box... }, Desc?, Contents?, Inspect?, Equip? }
local function localRow(kind: string, amounts: { number }): any
	local out: any = { Open = {} }
	local n = #amounts
	if kind == "Skin" or kind == "Title" then
		local x0 = 304 - (2 * 159 + 64) / 2
		out.Inspect = bx(x0, ROW_Y, 159, ROW_H)
		out.Equip = bx(x0 + 159 + 64, ROW_Y, 159, ROW_H)
		return out
	end
	if kind == "Use" or kind == "Contents" then
		local total = 159 + (if n > 0 then 64 + n * 75 + (n - 1) * 24 else 0)
		local x0 = 304 - total / 2
		if kind == "Use" then
			out.Desc = bx(x0, ROW_Y, 159, ROW_H)
		else
			out.Contents = bx(x0, ROW_Y, 159, ROW_H)
		end
		for j = 1, n do
			out.Open[j] = bx(x0 + 159 + 64 + (j - 1) * 99, ROW_Y, 75, ROW_H)
		end
		return out
	end
	local total = if n > 0 then n * 75 + (n - 1) * 24 else 0
	local x0 = 304 - total / 2
	for j = 1, n do
		out.Open[j] = bx(x0 + (j - 1) * 99, ROW_Y, 75, ROW_H)
	end
	return out
end
local function popupRow(kind: string, amounts: { number }): any
	-- a crate with CONTENTS back on (Pages.Contents = true) uses the 11-04 row: CONTENTS, then the amounts
	local wantKind = if kind == "Crate" and switch("Contents", false) then "Contents" else kind
	if wantKind == "Contents" then
		return localRow("Contents", amounts)
	end
	local module = LayoutModule
	if module ~= nil and type(module.pagesPopupRow) == "function" then
		local ok, r = pcall(module.pagesPopupRow, kind, amounts)
		if ok and type(r) == "table" then
			local out: any = { Open = {}, Desc = r.Desc, Inspect = r.Inspect or r.InspectBtn, Equip = r.Equip or r.EquipBtn }
			for j = 1, #amounts do
				out.Open[j] = r["Open" .. j] or (if type(r.Open) == "table" then r.Open[j] else nil)
			end
			return out
		end
		warnOnce("pagesPopupRow", "InventoryLayout.pagesPopupRow failed: " .. tostring(r))
	end
	return localRow(kind, amounts)
end

-- a box (canvas px) as an AnchorPoint 0.5 child's Position + Size in a parent of pw x ph px whose top-left is (ox, oy)
local function udim(b: any, pw: number, ph: number, ox: number?, oy: number?): (UDim2, UDim2)
	local x = b.X - (ox or 0)
	local y = b.Y - (oy or 0)
	return UDim2.fromScale((x + b.W / 2) / pw, (y + b.H / 2) / ph), UDim2.fromScale(b.W / pw, b.H / ph)
end
local function place(obj: any, b: any, pw: number, ph: number, ox: number?, oy: number?)
	if obj == nil or b == nil then
		return
	end
	local pos, size = udim(b, pw, ph, ox, oy)
	setProp(obj, "Position", pos)
	setProp(obj, "Size", size)
end
local function union(boxes: { any }): any
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, b in boxes do
		if type(b) == "table" and b.W ~= nil then
			x0, y0 = math.min(x0, b.X), math.min(y0, b.Y)
			x1, y1 = math.max(x1, b.X + b.W), math.max(y1, b.Y + b.H)
		end
	end
	if x0 == math.huge then
		return nil
	end
	return bx(x0, y0, x1 - x0, y1 - y0)
end
-- every box a currency table holds (Hold, Plus, Amount, Icon, ... whatever the layout names them)
local function curBoxes(cur: any): { any }
	local out = {}
	if type(cur) == "table" then
		for _, b in cur do
			if type(b) == "table" and b.W ~= nil and b.H ~= nil then
				table.insert(out, b)
			end
		end
	end
	return out
end
-- `tb` scaled uniformly to fit `gb` (centred, or against its left / right side)
local function fitBox(tb: any, gb: any, align: string?): any
	local s = math.min(gb.W / math.max(tb.W, 1e-3), gb.H / math.max(tb.H, 1e-3))
	local w, h = tb.W * s, tb.H * s
	local x = if align == "Right" then gb.X + gb.W - w elseif align == "Left" then gb.X else gb.X + (gb.W - w) / 2
	return bx(x, gb.Y + (gb.H - h) / 2, w, h)
end

------------------------------------------------------------------------------------------------
-- Values on the binder's own clock (deterministic: tweens never move in Edit)
------------------------------------------------------------------------------------------------

local Val = {}
Val.__index = Val

local function newVal(clock: any, v: number): any
	return setmetatable({ V = v, A = v, B = v, T0 = 0, D = 0, St = "Linear", Dr = "Out", K = clock }, Val)
end
function Val.set(self: any, v: number)
	self.V, self.A, self.B, self.D = v, v, v, 0
	self.K.live[self] = nil
end
-- to `v` with `spec`'s Time / Style / Dir, starting spec.Delay + `delay` s from now (from wherever it is: a retarget)
function Val.to(self: any, v: number, sp: any, delay: number?)
	local clock = self.K
	self.A = self.V
	self.B = v
	self.T0 = clock.t + (sp.Delay or 0) + (delay or 0)
	self.D = math.max(sp.Time or 0, 1e-3)
	self.St = sp.Style or "Linear"
	self.Dr = sp.Dir or "Out"
	clock.live[self] = true
end
function Val.step(self: any, t: number): boolean
	if t < self.T0 then
		self.V = self.A
		return true
	end
	local u = (t - self.T0) / self.D
	if u >= 1 then
		self.V = self.B
		return false
	end
	self.V = self.A + (self.B - self.A) * ease(self.St, self.Dr, u)
	return true
end
function Val.moving(self: any): boolean
	return self.K.live[self] == true
end

------------------------------------------------------------------------------------------------
-- Fading (no CanvasGroups): every part's authored transparency x the alpha of its group
------------------------------------------------------------------------------------------------

local FADE_PROPS: { [string]: { string } } = {
	Frame = { "BackgroundTransparency" },
	ScrollingFrame = { "BackgroundTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	UIStroke = { "Transparency" },
}

-- every fadable property under `root` (root included) authored below 1; `skip(inst)` leaves a subtree out
local function capture(root: Instance, skip: ((Instance) -> boolean)?): { any }
	local parts: { any } = {}
	local function visit(inst: Instance)
		if skip ~= nil and inst ~= root and skip(inst) then
			return
		end
		if inst:GetAttribute(RUNTIME) == true and inst ~= root then
			return
		end
		local props = FADE_PROPS[inst.ClassName]
		if props ~= nil then
			local any_: any = inst
			for _, p in props do
				local v = any_[p]
				if type(v) == "number" and v < 1 then
					table.insert(parts, { I = inst, P = p, B = v, L = -1 })
				end
			end
		end
		for _, child in inst:GetChildren() do
			visit(child)
		end
	end
	visit(root)
	return parts
end

local function fade(parts: { any }?, alpha: number, force: boolean?)
	if parts == nil then
		return
	end
	local a = clamp01(alpha)
	for _, part in parts do
		local v = 1 - (1 - part.B) * a
		if force or math.abs(v - part.L) > 1e-4 then
			part.L = v
			local inst: any = part.I
			inst[part.P] = v
		end
	end
end

-- the pager's arrows: their authored 35 % look at light 0, full strength at light 1, x alpha
local function fadeLit(parts: { any }?, alpha: number, light: number, force: boolean?)
	if parts == nil then
		return
	end
	local a = clamp01(alpha)
	local l = clamp01(light)
	for _, part in parts do
		local v = 1 - (1 - part.B * (1 - l)) * a
		if force or math.abs(v - part.L) > 1e-4 then
			part.L = v
			local inst: any = part.I
			inst[part.P] = v
		end
	end
end

local function restoreParts(parts: { any }?)
	if parts == nil then
		return
	end
	for _, part in parts do
		local inst: any = part.I
		if inst.Parent ~= nil then
			inst[part.P] = part.B
		end
		part.L = part.B
	end
end

-- a clone's parts from the template's (the clone may have been made while a screen fade dimmed the template)
local function cloneParts(templateParts: { any }, template: Instance, clone: Instance): { any }
	local map: { [Instance]: Instance } = { [template] = clone }
	local a, b = template:GetDescendants(), clone:GetDescendants()
	for i, inst in a do
		local other = b[i]
		if other ~= nil and other.ClassName == inst.ClassName and other.Name == inst.Name then
			map[inst] = other
		end
	end
	local out = {}
	for _, part in templateParts do
		local inst = map[part.I]
		if inst ~= nil then
			table.insert(out, { I = inst, P = part.P, B = part.B, L = -1 })
		end
	end
	return out
end

-- a roll's second label (authored invisible) fades with the first label's authored look
local function mirrorParts(partsA: { any }, labelA: Instance, labelB: Instance?): { any }
	if labelB == nil then
		return {}
	end
	local map: { [Instance]: Instance } = { [labelA] = labelB }
	local a, b = labelA:GetDescendants(), labelB:GetDescendants()
	for i, inst in a do
		local other = b[i]
		if other ~= nil and other.ClassName == inst.ClassName and other.Name == inst.Name then
			map[inst] = other
		end
	end
	local out = {}
	for _, part in partsA do
		local inst = map[part.I]
		if inst ~= nil then
			table.insert(out, { I = inst, P = part.P, B = part.B, L = -1 })
		end
	end
	return out
end

local function within(inst: Instance, root: Instance?): boolean
	return root ~= nil and (inst == root or inst:IsDescendantOf(root))
end
