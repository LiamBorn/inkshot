local f = game.ServerStorage:FindFirstChild("ShopV2ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ShopV2ImportStage"; f.Archivable = false; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("ShopLayoutV2")
if not v then v = Instance.new("StringValue"); v.Name = "ShopLayoutV2"; v.Archivable = false; v.Parent = f end
v.Value = v.Value .. [====[	local goal = math.clamp(to, 0, self._maxY)
	local from = self._sy
	self._drag = nil
	if time <= 0 or math.abs(goal - from) < 0.5 then
		self._gy = nil
		self._sy = goal
		self:_writeY()
		return goal
	end
	self._gy = { From = from, To = goal, T0 = self._t, Time = time, Spec = s }
	return goal
end

-- design px between the window's top and a section's top after ScrollTo(section): T.PageScroll.Margin, else HeadClear
function ShopLayout._margin(self: any): number
	local g = spec(self._motion, "PageScroll")
	return if g ~= nil and type(g.Margin) == "number" then g.Margin else ShopLayout.HeadClear
end

-- the section's top (design px on the page)
function ShopLayout._sectionTop(self: any, id: string): number?
	local frameName = FRAME_OF[id]
	if frameName == nil then
		return nil
	end
	local part = self._p[frameName]
	if part == nil then
		return nil
	end
	local d = self._design[part]
	return if d ~= nil then d.y else nil
end

-- M13 / M11: scripted scrolls (board: T.PageScroll.Section 0.32 s; touch: T.Scroll 0.52 .. 0.70 s by distance)
function ShopLayout.ScrollTo(self: any, target: any, time: number?): number
	if self._destroyed then
		return 0
	end
	local G = self._G
	if G == nil then
		local to: number? = nil
		if type(target) == "number" then
			to = target
		elseif target == "Top" or target == "Start" then
			to = 0
		elseif target == "End" then
			to = self._maxY
		elseif type(target) == "string" then
			local y = self:_sectionTop(target)
			if y ~= nil then
				to = if target == "Featured" then 0 else y - self:_margin()
			end
		elseif typeof(target) == "Instance" and target:IsA("GuiObject") then
			return self:Follow(target, time)
		end
		if to == nil then
			return self._sy
		end
		local s = spec(self._motion, "PageScroll", "Section")
		local t = if type(time) == "number" then time else if s ~= nil and type(s.Time) == "number" then s.Time else 0.32
		return self:_glideY(to :: number, t, s)
	end
	if self._mode ~= "Phone" and self._mode ~= "Tablet" then
		return 0
	end
	local max, u = G.maxScroll, G.u
	local to: number? = nil
	if type(target) == "number" then
		to = target
	elseif target == "Start" or target == "Top" or target == "Featured" then
		to = 0
	elseif target == "End" then
		to = max
	elseif type(target) == "string" then
		local id = if target == "Packs" then "GemPacks" else target
		local hd = G.heads[id]
		if hd ~= nil then
			to = hd[1] - 14 * u
		end
	elseif typeof(target) == "Instance" and target:IsA("GuiObject") then
		local b = self:Box(target)
		if b ~= nil then
			local lo, hi = self._scroll, self._scroll + self._W
			if b.x < lo + ShopLayout.EdgeLeft then
				to = b.x - 14 * u
			elseif b.x + b.w > hi - ShopLayout.EdgeRight then
				to = b.x + b.w + 14 * u - self._W
			else
				to = self._scroll
			end
		end
	end
	if to == nil then
		return self._scroll
	end
	local goal = math.clamp(to :: number, 0, max)
	local from = self._scroll
	local s = spec(self._motion, "Scroll")
	local base = if s ~= nil and type(s.Time) == "number" then s.Time else 0.52
	local longest = if s ~= nil and type(s.MaxTime) == "number" then s.MaxTime else 0.70
	local duration = if type(time) == "number" then time else base + (longest - base) * math.clamp(math.abs(goal - from) / math.max(self._W, 1), 0, 1)
	if math.abs(goal - from) < 0.5 or duration <= 0 then
		self._glide = nil
		self._scroll = goal
		self:_writeCanvas()
		self:Step(0)
		return goal
	end
	self._glide = { From = from, To = goal, T0 = self._t, Time = duration }
	return goal
end

-- scroll by px from the current target (board: design px, T.PageScroll.Section; touch: canvas px)
function ShopLayout.ScrollBy(self: any, px: number, time: number?): number
	if self._G == nil then
		local base = if self._gy ~= nil then self._gy.To else self._sy
		return self:ScrollTo(base + (tonumber(px) or 0), time)
	end
	local base = if self._glide ~= nil then self._glide.To else self._scroll
	return self:ScrollTo(base + (tonumber(px) or 0), time)
end

-- a mouse-wheel notch (+ = down): T.PageScroll.Wheel (180 px, 0.18 s); notches during a glide add up
function ShopLayout.Wheel(self: any, notches: number): number
	if self._destroyed or self._G ~= nil or type(notches) ~= "number" or notches == 0 then
		return if self._gy ~= nil then self._gy.To else self._sy
	end
	local s = spec(self._motion, "PageScroll", "Wheel")
	local step = if s ~= nil and type(s.Step) == "number" then s.Step else ShopLayout.WheelStep
	local t = if s ~= nil and type(s.Time) == "number" then s.Time else 0.18
	local base = if self._gy ~= nil then self._gy.To else self._sy
	return self:_glideY(base + notches * step, t, s)
end

-- the board: scroll just enough that gui's row (the Cards of its section, else gui) is fully in view; touch: ScrollTo
function ShopLayout.Follow(self: any, gui: Instance, time: number?): number
	if self._destroyed or typeof(gui) ~= "Instance" or not gui:IsA("GuiObject") then
		return if self._G == nil then self._sy else self._scroll
	end
	if self._G ~= nil then
		return self:ScrollTo(gui, time)
	end
	local target: Instance = gui
	local node: Instance? = gui
	while node ~= nil and node ~= self.Content do
		if node.Name == "Cards" and node.Parent ~= nil and node.Parent.Parent == self.Content then
			target = node
			break
		end
		node = node.Parent
	end
	local b = self:Box(target)
	if b == nil or not gui:IsDescendantOf(self.Page) then
		return self._sy
	end
	local base = if self._gy ~= nil then self._gy.To else self._sy
	local to = base
	local margin = self:_margin()
	if b.y < base + margin then
		to = b.y - margin
	elseif b.y + b.h > base + DH - ShopLayout.FollowBottom then
		to = b.y + b.h - (DH - ShopLayout.FollowBottom)
	end
	local s = spec(self._motion, "PageScroll", "Section")
	local t = if type(time) == "number" then time else if s ~= nil and type(s.Time) == "number" then s.Time else 0.32
	return self:_glideY(to, t, s)
end

-- the bar's thumb (board modes): Begin at the pointer's GUI y, Move with it (1:1), End
function ShopLayout.Drag(self: any, phase: string, y: number?)
	if self._destroyed or self._G ~= nil then
		self._drag = nil
		return
	end
	if phase == "Begin" and type(y) == "number" then
		self._gy = nil
		self._drag = { Y = y, Sy = self._sy }
	elseif phase == "Move" and type(y) == "number" and self._drag ~= nil then
		local track, thumb = self._p["ScrollBar.Track"], self._p["ScrollBar.Thumb"]
		local td = if track ~= nil then self._design[track] else nil
		local hd = if thumb ~= nil then self._design[thumb] else nil
		local travel = if td ~= nil and hd ~= nil then td.h - hd.h else 469
		local per = self._maxY / math.max(travel, 1) -- page px per thumb px (design)
		self._sy = math.clamp(self._drag.Sy + (y - self._drag.Y) / self._px * per, 0, self._maxY)
		self:_writeY()
	elseif phase == "End" then
		self._drag = nil
	end
end

-- the section whose top is nearest the window's top (+ HeadClear on the board; + 14u on touch)
function ShopLayout.SectionAt(self: any): string
	local best, bestD = "Featured", math.huge
	if self._G == nil then
		local ref = self._sy + self:_margin()
		for _, id in ShopLayout.Sections do
			local y = self:_sectionTop(id)
			if y ~= nil then
				local d = math.abs(y - ref)
				if d < bestD - 1e-6 then
					best, bestD = id, d
				end
			end
		end
		return best
	end
	local G = self._G
	local ref = self._scroll + 14 * G.u
	local fx = G.ft.box[1]
	bestD = math.abs(fx - ref)
	for _, s in SECTION_LIST do
		local d = math.abs(G.heads[s.Id][1] - ref)
		if d < bestD - 1e-6 then
			best, bestD = s.Id, d
		end
	end
	return best
end

-- whether any part of gui is inside the window (shrunk by margin layout px); fixed parts are always in view
function ShopLayout.InView(self: any, gui: Instance, margin: number?): boolean
	if typeof(gui) ~= "Instance" or not gui:IsA("GuiObject") then
		return false
	end
	local m = if type(margin) == "number" then margin else 0
	local b = self:Box(gui)
	if b == nil then
		return false
	end
	if self._G == nil then
		if not gui:IsDescendantOf(self.Page) then
			return true
		end
		return b.y < self._sy + DH - m and b.y + b.h > self._sy + m
	end
	if not gui:IsDescendantOf(self._row) then
		return true
	end
	return b.x < self._scroll + self._W - m and b.x + b.w > self._scroll + m
end

function ShopLayout._ease(self: any, alpha: number, s: any?): number
	local motion = self._motion
	local sp = s or spec(motion, "Scroll")
	if type(motion) == "table" and type(motion.ease) == "function" and sp ~= nil then
		local ok, value = pcall(motion.ease, sp, alpha)
		if ok and type(value) == "number" then
			return value
		end
	end
	return cubicOut(alpha)
end

function ShopLayout.Step(self: any, dt: number?)
	local d = if type(dt) == "number" and dt == dt and dt > 0 then math.min(dt, 0.25) else 0
	self._t += d
	if self._destroyed then
		return
	end
	local G, k = self._G, self._k
	if G == nil or k == nil then
		-- the board page's glide (M13)
		local gy = self._gy
		if gy ~= nil then
			local a = (self._t - gy.T0) / gy.Time
			if a >= 1 then
				self._gy = nil
				self._sy = gy.To
			else
				self._sy = gy.From + (gy.To - gy.From) * self:_ease(a, gy.Spec)
			end
			self:_writeY()
		end
		return
	end
	local row = self._row
	local max = G.maxScroll
	-- the row is drawn (a live screen): read the finger's scroll; Edit previews keep the layout's own value
	local live = row.AbsoluteWindowSize.X > 1
	local glide = self._glide
	if glide ~= nil then
		if live and self._written ~= nil and math.abs(row.CanvasPosition.X - self._written) > 1.5 then
			self._glide = nil -- a finger took over
			self._scroll = math.clamp(row.CanvasPosition.X * k, 0, max)
		else
			local a = (self._t - glide.T0) / glide.Time
			if a >= 1 then
				self._glide = nil
				self._scroll = glide.To
			else
				self._scroll = glide.From + (glide.To - glide.From) * self:_ease(a)
			end
			self:_writeCanvas()
		end
	elseif live then
		self._scroll = math.clamp(row.CanvasPosition.X * k, 0, max)
	end
	-- E8 soft ends: fade in where the row hides cards
	local aL = math.clamp(self._scroll / ShopLayout.EdgeLeft, 0, 1)
	local aR = math.clamp((max - self._scroll) / ShopLayout.EdgeRight, 0, 1)
	if aL ~= self._edgeA[1] and (math.abs(aL - self._edgeA[1]) > 1e-3 or aL == 0 or aL == 1) then
		setFade(self._edgeL, aL, true)
		self._edgeA[1] = aL
	end
	if aR ~= self._edgeA[2] and (math.abs(aR - self._edgeA[2]) > 1e-3 or aR == 0 or aR == 1) then
		setFade(self._edgeR, aR, false)
		self._edgeA[2] = aR
	end
	-- the thin bar under the row (the preview's: 10 px in, max(40, W² / content) - 20 wide, 6u tall)
	if max > 0 then
		local W = self._W
		local ww = math.max(40, W * W / G.contentW) - 20
		local x = 10 + (self._scroll / max) * (W - ww - 20)
		local bar = self._bar
		local p, s = udims(bar.AnchorPoint, box(x, self._strip.y + self._strip.h + 2, ww, 6 * G.u), W, self._H)
		if bar.Position ~= p then
			bar.Position = p
		end
		if bar.Size ~= s then
			bar.Size = s
		end
		self._rest[bar] = { p, s }
	end
end

------------------------------------------------------------------------------------------------------- readers
function ShopLayout.Mode(self: any): string
	return self._mode
end

function ShopLayout.Px(self: any): number
	return self._px
end

function ShopLayout.Rest(self: any, part: Instance): (UDim2, UDim2)
	local r = self._rest[part]
	if r ~= nil then
		return r[1], r[2]
	end
	local a: Rec? = self._auth[part]
	if a ~= nil then
		return a.Position, a.Size
	end
	local c = self._cardAuth[part]
	if c ~= nil then
		return c.Position, c.Size
	end
	if typeof(part) == "Instance" and part:IsA("GuiObject") then
		return part.Position, part.Size
	end
	return UDim2.new(), UDim2.new()
end

-- the part's rest box in layout px: design px on the board modes (the page unscrolled: its canvas is 1920 x 2160),
-- canvas px on touch (the row unscrolled)
function ShopLayout.Box(self: any, part: Instance): Box?
	local chain: { GuiObject } = {}
	local node: Instance? = part
	while node ~= nil and node ~= self.Board do
		if node:IsA("GuiObject") then
			table.insert(chain, 1, node :: GuiObject)
		end
		node = node.Parent
	end
	if node ~= self.Board then
		return nil
	end
	local touch = self._mode == "Phone" or self._mode == "Tablet"
	local cur = box(0, 0, if touch then self._W else DW, if touch then self._H else DH)
	for _, n in chain do
		local parent = cur
		if n.Parent == self._row then
			parent = box(0, self._strip.y, self._CW, self._strip.h) -- the row's canvas, unscrolled
		elseif n.Parent == self.Page then
			parent = box(cur.x, cur.y, DW, PH) -- the page's canvas (design px), unscrolled
		end
		local p, s = self:Rest(n)
		local b = boxOf(p, s, n.AnchorPoint, parent.w, parent.h)
		cur = box(parent.x + b.x, parent.y + b.y, b.w, b.h)
	end
	return cur
end

function ShopLayout.TouchAreas(self: any): { [GuiButton]: GuiButton }
	local out = {}
	for area, plus in self._areas do
		out[area] = plus
	end
	return out
end

function ShopLayout.SetDevice(self: any, device: string?)
	self._forcedDevice = if device ~= nil then ShopLayout.device(device) else nil
	if self._applied > 0 then
		self:Apply()
	end
end

function ShopLayout.SetViewport(self: any, view: Vector2?)
	self._viewOverride = if typeof(view) == "Vector2" then view else nil
	if self._applied > 0 then
		self:Apply()
	end
end

function ShopLayout.Inspect(self: any): { [string]: any }
	local touch = self._mode == "Phone" or self._mode == "Tablet"
	local G = self._G
	local function copy(list: { any }): { any }
		local out = {}
		for i, v in list do
			out[i] = v
		end
		return out
	end
	local areas = 0
	for _ in self._areas do
		areas += 1
	end
	local placed = 0
	for _ in self._rest do
		placed += 1
	end
	local cards = 0
	for _ in self._cardRec do
		cards += 1
	end
	local adopted = 0
	for _ in self._cards do
		adopted += 1
	end
	local scroll = if touch
		then { Axis = "X", Y = self._scroll, Max = if G ~= nil then G.maxScroll else 0, Section = self:SectionAt(), Queue = if self._glide ~= nil then self._glide.To - self._scroll else 0 }
		else { Axis = "Y", Y = self._sy, Max = self._maxY, Section = self:SectionAt(), Queue = if self._gy ~= nil then self._gy.To - self._sy else 0, Dragging = self._drag ~= nil }
	return {
		Mode = self._mode,
		Device = self._deviceKind,
		View = { X = self._view.X, Y = self._view.Y },
		K = self._k,
		Px = self._px,
		Canvas = { W = self._W, H = self._H },
		-- the window / touch canvas on the screen (GUI px), the top bar's band and whether the layout moved below it
		BoardBox = if self._boardBox ~= nil then { x = self._boardBox.x, y = self._boardBox.y, w = self._boardBox.w, h = self._boardBox.h } else nil,
		Band = self._band or 0,
		Cleared = self._cleared == true,
		ContentTop = self._contentTop,
		Scroll = scroll,
		MaxScroll = if touch and G ~= nil then G.maxScroll else 0,
		ContentW = if touch and G ~= nil then G.contentW else nil,
		Strip = if touch then { Top = self._strip.y, Bottom = self._strip.y + self._strip.h } else nil,
		Page = { CanvasH = if touch then 0 else PH * self._px, ScrollingEnabled = self.Page.ScrollingEnabled, Visible = self.Page.Visible },
		Gliding = self._glide ~= nil or self._gy ~= nil,
		Row = self._row.Visible,
		ScrollingEnabled = self._row.ScrollingEnabled,
		Edges = { Left = math.max(self._edgeA[1], 0), Right = math.max(self._edgeA[2], 0) },
		Glyph = self._glyph ~= nil and self._glyph.Visible,
		TouchAreas = areas,
		CardParts = cards,
		Adopted = adopted,
		Texts = copy(self._texts),
		Buttons = copy(self._buttons),
		Missing = copy(self._missing),
		Placed = placed,
		Applied = self._applied,
		Destroyed = self._destroyed,
	}
end

function ShopLayout.Destroy(self: any)
	if self._destroyed then
		return
	end
	self:_restore() -- the sections come out of the row (and the cards get the binder's boxes) before it goes
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for area in self._areas do
		area:Destroy()
	end
	table.clear(self._areas)
	for _, part in { self._row, self._edgeL, self._edgeR, self._bar, self._glyph } do
		if part ~= nil then
			part:Destroy()
		end
	end
	local page, p0 = self.Page, self._page0
	if page.Parent ~= nil then
		page.CanvasSize = p0.CanvasSize
		page.ScrollingEnabled = p0.ScrollingEnabled
		page.CanvasPosition = p0.CanvasPosition
	end
	self._glyph = nil
	self._G, self._k = nil, nil
	self._gy, self._drag = nil, nil
end

return ShopLayout
]====]
return "ShopLayoutV2 part 4/4: " .. #v.Value
