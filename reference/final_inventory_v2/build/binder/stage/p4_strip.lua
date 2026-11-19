
------------------------------------------------------------------------------------------------
-- Clock, device, layout
------------------------------------------------------------------------------------------------

function Binder._now(self: any): number
	return self._k.t
end
function Binder._at(self: any, delay: number, fn: () -> ())
	table.insert(self._after, { At = self._k.t + delay, Fn = fn })
end
function Binder._shown(self: any): boolean
	return self.Gui.Enabled and self.Gui.Parent ~= nil
end
function Binder._fadeRunning(self: any): boolean
	if Transitions == nil or type(Transitions.IsRunning) ~= "function" then
		return false
	end
	local ok, running = pcall(Transitions.IsRunning, self.Gui)
	return ok and running == true
end
-- (no InputController) the last input type decides the input kind
function Binder._setInputKind(self: any, kind: Enum.UserInputType)
	local name = if kind == Enum.UserInputType.Touch
		then "Touch"
		elseif string.sub(kind.Name, 1, 7) == "Gamepad" then "Gamepad"
		elseif kind == Enum.UserInputType.Keyboard or string.sub(kind.Name, 1, 5) == "Mouse" then "Mouse"
		else self._inputKind
	self:_setInput(name)
end
-- InputController's device ("KeyboardMouse" | "Gamepad" | "Touch") or nil
function Binder._gameDevice(self: any): string?
	local ctl = self._inputCtl
	if ctl == nil then
		return nil
	end
	local ok, device = pcall(ctl.GetDevice, ctl)
	return if ok and INPUT_OF[device] ~= nil then device else nil
end
function Binder._onGameDevice(self: any, device: string?)
	if device == nil or INPUT_OF[device] == nil or self._device ~= nil then
		return
	end
	local wasTouch = self._inputKind == "Touch"
	self:_setInput(INPUT_OF[device])
	if (device == "Touch") ~= wasTouch then
		self._needLayout = true -- touch <-> board layouts
	end
end
-- "Mouse" | "Gamepad" | "Touch": hover on / off, the pad ring on gamepad
function Binder._setInput(self: any, name: string)
	if name == self._inputKind then
		return
	end
	self._inputKind = name
	if self._pad ~= nil then
		self:_call(self._pad, "SetEnabled", name == "Gamepad")
	end
	for _, rec in self._cards do
		if name == "Touch" then
			rec.Hover = false
		end
		self:_cardLook(rec)
	end
	for _, b in self._btn do
		if name == "Touch" then
			b.Hover = false
		end
		self:_btnLook(b)
	end
end
-- the layout's device: SetDevice's override, else InputController's (touch = the touch layouts), else the old rule;
-- the console layout (board x0.92, title-safe) only on a ten-foot screen
function Binder._deviceNow(self: any): string
	if self._device ~= nil then
		return self._device
	end
	local game_ = self:_gameDevice()
	if game_ == "Touch" then
		return "Touch"
	elseif game_ == nil and UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		return "Touch"
	end
	local ok, tenFoot = pcall(function(): boolean
		return GuiService:IsTenFootInterface()
	end)
	if ok and tenFoot then
		return "Gamepad"
	end
	return "Mouse"
end
function Binder._viewport(self: any): Vector2
	if self._viewportOverride ~= nil then
		return self._viewportOverride
	end
	local size = self.Gui.AbsoluteSize
	if size.X > 1 and size.Y > 1 then
		return size
	end
	return Vector2.zero
end
-- screen px per canvas px (0 while nothing is laid out: Edit / ServerStorage)
function Binder._px(self: any): number
	local h = self._p.Board.AbsoluteSize.Y
	local geo = self._geo
	if h <= 0 or geo == nil then
		return 0
	end
	return h / geo.H
end

-- the whole layout for the current viewport and device (instant)
function Binder._layout(self: any)
	local vp = self:_viewport()
	self._vpUsed = if vp.X > 1 then vp else nil
	self._mode = layoutCall("mode", self._vpUsed, self:_deviceNow())
	local raw = layoutCall("pages", self._mode, self._vpUsed)
	if type(raw) ~= "table" or type(raw.Slot) ~= "function" then
		raw = LocalLayout.pages(self._mode, self._vpUsed)
	end
	local old = self._geo
	local geo = normGeo(raw)
	self._geo = geo
	self:_layoutStatic(geo)
	if old ~= nil and (old.Per ~= geo.Per or old.Pitch ~= geo.Pitch or old.W ~= geo.W or old.H ~= geo.H or old.K ~= geo.K) then
		-- another page size: the strip starts again on the page that holds the first card it showed
		local first = old.Per * imod(math.floor(self._target + 0.5), math.max(1, self:_pageCountFor(old.Per)))
		self:_rebuildWells()
		self._target = math.floor(first / geo.Per)
		self._pos:set(self._target)
	end
	self:_placeCards(false)
	self:_cardTexts()
	self:_ensureWells(self:_pageCount())
	self._wellPages = self:_pageCount()
	self._pagesShown = self:_pageCount()
	self:_setCountNow()
	self:_arrowsNow()
	self:_fitLabels()
	self:_padGrid()
	self._needLayout = false
end

-- a part's template box (the bind-time snapshot) in its parent's design px
function Binder._tbox(self: any, obj: any, pw: number, ph: number): any
	local s = self._snap[obj]
	local pos: UDim2 = if s ~= nil then s[1] else obj.Position
	local size: UDim2 = if s ~= nil then s[2] else obj.Size
	local w = size.X.Scale * pw + size.X.Offset
	local h = size.Y.Scale * ph + size.Y.Offset
	local cx = pos.X.Scale * pw + pos.X.Offset
	local cy = pos.Y.Scale * ph + pos.Y.Offset
	return bx(cx - w * obj.AnchorPoint.X, cy - h * obj.AnchorPoint.Y, w, h)
end

function Binder._layoutStatic(self: any, geo: any)
	local P = self._p
	local W, H = geo.W, geo.H
	-- the board: the canvas's aspect, x0.92 on a TV (centred)
	if self._aspect ~= nil then
		setProp(self._aspect, "AspectRatio", geo.Aspect)
	end
	local bs = (geo.BoardScale or 1) * self._boardS.V
	setProp(P.Board, "Size", UDim2.fromScale(bs, bs))
	-- the strip's frames cover the canvas: cards and wells are placed in canvas px (no hard clip: they fade, §5)
	place(P.Band, bx(0, 0, W, H), W, H)
	if P.Wells ~= nil then
		place(P.Wells, bx(0, 0, W, H), W, H)
	end
	-- BACK, the bars, the empty state and the pager keep the template's layout (the Figma frame) on a board: on a wide
	-- screen Left / Right slide to the screen's edges; on touch each group is fitted (uniformly) into its touch box
	local pins = geo.Pins or { Left = 0, Right = 0 }
	local leftT = self:_tbox(P.Left, 1920, 1080)
	local rightT = self:_tbox(P.Right, 1920, 1080)
	local emptyT = self:_tbox(P.Empty, 1920, 1080)
	local pagerT = self:_tbox(P.Pager, 1920, 1080)
	local leftB, rightB, emptyB, pagerB = leftT, rightT, emptyT, pagerT
	if geo.Touch then
		if geo.Back ~= nil then
			leftB = fitBox(leftT, geo.Back, "Left")
		end
		local all = curBoxes(geo.Coins)
		for _, b in curBoxes(geo.Gems) do
			table.insert(all, b)
		end
		local bars = union(all)
		if bars ~= nil then
			rightB = fitBox(rightT, bars, "Right")
		end
		local E = geo.Empty
		if E ~= nil then
			local s = E.S or 1
			emptyB = fitBox(emptyT, bx(E.X, E.Y, E.W * s, 190 * s))
		end
		pagerB = bx(geo.Pager.X, geo.Pager.Y, geo.Pager.W, geo.Pager.H)
	else
		leftB = bx(leftT.X + (pins.Left or 0), leftT.Y, leftT.W, leftT.H)
		rightB = bx(rightT.X + (pins.Right or 0), rightT.Y, rightT.W, rightT.H)
	end
	place(P.Left, leftB, W, H)
	place(P.Right, rightB, W, H)
	place(P.Empty, emptyB, W, H)
	place(P.Pager, pagerB, W, H)
	for _, obj in { P.Back, P.Coins.Frame, P.Gems.Frame } do
		local s = self._snap[obj]
		if s ~= nil then
			setProp(obj, "Position", s[1])
			setProp(obj, "Size", s[2])
		end
		rebase(self, obj)
	end
	rebase(self, P.Empty)
	rebase(self, P.Pager)
	self._leftBox, self._rightBox, self._emptyBox, self._pagerBox = leftB, rightB, emptyB, pagerB
	-- the pop-up: its Box at geo.Popup, the whole group x K
	local pk = geo.Popup.K or 1
	local popBox = bx(
		geo.Popup.X - self._boxOff.X * pk / self._boxK,
		geo.Popup.Y - self._boxOff.Y * pk / self._boxK,
		self._popPx.X * pk / self._boxK,
		self._popPx.Y * pk / self._boxK
	)
	place(P.Popup, popBox, W, H)
	rebase(self, P.Popup)
	self._popCentre = Vector2.new(popBox.X + popBox.W / 2, popBox.Y + popBox.H / 2)
	self._popK = pk
	-- the fly layer covers the canvas
	if P.FlyLayer ~= nil then
		place(P.FlyLayer, bx(0, 0, W, H), W, H)
		P.FlyLayer:SetAttribute("DesignHeight", H)
	end
	-- rest positions of what the motion moves
	for _, obj in { P.Title, P.Art, P.Owned, P.Desc, P.Notice, P.Rarity, P.ArtView, P.PageA, P.PageB } do
		if obj ~= nil and self._rest[obj] == nil then
			rebase(self, obj)
		end
	end
	for _, row in P.Rows do
		if self._rest[row] == nil then
			rebase(self, row)
		end
	end
	-- console: the LB / RB glyphs beside the arrows
	for _, a in self._arrows or {} do
		if a.Glyph ~= nil then
			setVisible(a.Glyph, geo.Console)
		end
	end
end

-- FitLine labels whose parent changed size keep their text height (Edit previews; live, UiScale.Attach does it)
function Binder._fitLabels(self: any)
	if UiScaleModule == nil or type(UiScaleModule.FitLine) ~= "function" or self:_px() <= 0 then
		return
	end
	for _, d in self._root:GetDescendants() do
		if d:IsA("TextLabel") and d:GetAttribute("FitLine") == true and not d:IsDescendantOf(self._p.Templates) then
			pcall(UiScaleModule.FitLine, d)
		end
	end
end

------------------------------------------------------------------------------------------------
-- The strip (M16-M18) and the pager (D7-D9, M20)
------------------------------------------------------------------------------------------------

function Binder._pageCountFor(self: any, per: number): number
	return math.max(1, math.ceil(#self._order / math.max(1, per)))
end
function Binder._pageCount(self: any): number
	return self:_pageCountFor(if self._geo ~= nil then self._geo.Per else 15)
end
-- the page turned to (0-based)
function Binder._curPage(self: any): number
	return imod(math.floor(self._target + 0.5), self:_pageCount())
end
-- where page p sits, in pages from the strip's place (wraps with 2+ pages, D11)
function Binder._relOf(self: any, p: number): number
	local geo = self._geo
	local pitch = if geo ~= nil then geo.Pitch else 1200
	local r = p - (self._pos.V - self._dragX / pitch)
	local n = self:_pageCount()
	if n > 1 and wrapOn() then
		r = imod(r, n)
		if r >= n / 2 then
			r -= n
		end
	end
	return r
end
-- a card's (or well's) visibility from its centre x on the canvas (smoothstep in the layout's fade zone, §5)
function Binder._fadeX(self: any, cx: number): number
	local z = self._geo.Fade
	if cx <= z.L0 or cx >= z.R0 then
		return 0
	elseif cx < z.L1 then
		return smooth((cx - z.L0) / (z.L1 - z.L0))
	elseif cx > z.R1 then
		return smooth((z.R0 - cx) / (z.R0 - z.R1))
	end
	return 1
end
function Binder._stripMoving(self: any): boolean
	return self._pos:moving() or self._dragX ~= 0 or (self._swipe ~= nil and self._swipe.Dragging == true)
end

-- the strip rebased into [0, n) (so `_target` stays small) and moved off a page that closed (M11 / M20)
function Binder._rebaseStrip(self: any, nOld: number, nNew: number, animate: boolean)
	if nOld >= 1 then
		local k = math.floor(self._target / nOld)
		if k ~= 0 then
			local c = k * nOld
			self._target -= c
			local v = self._pos
			v.V -= c
			v.A -= c
			v.B -= c
		end
	end
	if self._target > nNew - 1 then
		local to = math.max(0, nNew - 1)
		local from = self._target
		self._target = to
		if animate then
			self._pos:to(to, PT().Turn)
		else
			self._pos:set(to)
		end
		return from - to
	end
	return 0
end

-- M16: one page by `dir` (‹ › / Q E / LB RB / the wheel / the pad's edge); false = nothing to turn to (the pill bumps)
function Binder._turn(self: any, dir: number, via: string): boolean
	if self._destroyed or self._geo == nil then
		return false
	end
	local n = self:_pageCount()
	local cur = self:_curPage()
	if n < 2 or (not wrapOn() and (cur + dir < 0 or cur + dir > n - 1)) then
		self._pillBumpAt = self._k.t
		return false
	end
	self._target += dir
	self._pos:to(self._target, PT().Turn)
	self:_pageChanged(dir, via)
	return true
end

-- after a turn: the count rolls, the arrow lights (keys / bumpers / wheel / pad), the pad's grid follows the page
function Binder._pageChanged(self: any, dir: number, via: string)
	local n = self:_pageCount()
	self:_rollCount(self:_curPage() + 1, n, dir)
	if via == "key" or via == "wheel" or via == "pad" then
		self:_lightArrow(dir)
	end
	self._turnedAt = self._k.t
	self:_padGrid()
end

-- a page by number (1-based); `now` = no slide (the strip jumps there)
function Binder._goPage(self: any, page: number, now: boolean?): boolean
	local n = self:_pageCount()
	local want = math.clamp(math.floor(page) - 1, 0, n - 1)
	local cur = self:_curPage()
	local d = imod(want - cur, n)
	if d == 0 then
		return true
	end
	if now then
		self._target += d
		self._pos:set(self._target)
		self:_setCountNow()
		self:_padGrid()
		return true
	end
	local step = if wrapOn() and d > n / 2 then d - n elseif not wrapOn() then want - cur else d
	if step == 0 then
		return true
	end
	self._target += step
	self._pos:to(self._target, PT().Turn)
	self:_pageChanged(if step > 0 then 1 else -1, "api")
	return true
end

-- M17: one notch = one page (z < 0 = toward you = next), at most one per Wheel.Gap, never under a pop-up
function Binder._wheel(self: any, z: number): boolean
	if self._destroyed or self._pop.Open or self._closing or z == 0 then
		return false
	end
	local t = self._k.t
	local gap = (PM().Wheel and PM().Wheel.Gap) or 0.18
	if t - self._lastWheel < gap then
		return false
	end
	self._lastWheel = t
	return self:_turn(if z < 0 then 1 else -1, "wheel")
end

-- M18: the strip follows a finger 1 : 1 (canvas px), only with 2+ pages and no pop-up
function Binder._canSwipe(self: any): boolean
	return not self._destroyed and not self._pop.Open and not self._closing and self:_pageCount() >= 2
end
function Binder._dragTo(self: any, dx: number)
	self._dragX = dx
end
-- let go at `vx` canvas px / s: past Swipe.Threshold of a page (or a flick) turns from where it is (0.26 s), else it
-- springs back (0.22 s); returns the direction turned (0 = back)
function Binder._releaseDrag(self: any, vx: number): number
	local geo = self._geo
	if geo == nil then
		return 0
	end
	local pitch = geo.Pitch
	local moved = -self._dragX / pitch
	local p0 = self._pos.V + moved
	self._dragX = 0
	self._pos:set(p0)
	local sw = PM().Swipe or FALLBACK_PAGES.Swipe
	local dir = 0
	if math.abs(vx) >= (sw.Flick or 600) then
		dir = if vx < 0 then 1 else -1
	elseif math.abs(moved) > (sw.Threshold or 0.18) then
		dir = if moved > 0 then 1 else -1
	end
	local n = self:_pageCount()
	local cur = self:_curPage()
	if dir ~= 0 and n >= 2 and (wrapOn() or (cur + dir >= 0 and cur + dir <= n - 1)) then
		self._target += dir
		self._pos:to(self._target, PT().Flick)
		self:_pageChanged(dir, "swipe")
		return dir
	end
	self._pos:to(self._target, PT().SpringBack)
	return 0
end

-- the band's rows on screen (a swipe starts there)
function Binder._inBand(self: any, p: Vector2): boolean
	local geo = self._geo
	local px = self:_px()
	if geo == nil or px <= 0 then
		return false
	end
	local _, y0 = geo.Slot(0)
	local _, yl = geo.Slot(geo.Per - 1)
	local top = self._p.Board.AbsolutePosition.Y + (y0 - 48 * geo.K) * px
	local bottom = self._p.Board.AbsolutePosition.Y + (yl + geo.CH + 48 * geo.K) * px
	return p.Y >= top and p.Y <= bottom
end
function Binder._touchBegan(self: any, input: InputObject)
	if not self:_shown() or not self._entered or not self:_canSwipe() then
		return
	end
	local p = Vector2.new(input.Position.X, input.Position.Y)
	if not self:_inBand(p) then
		return
	end
	self._swipe = { Input = input, X0 = p.X, Dragging = false, Samples = { { os.clock(), p.X } } }
end
function Binder._touchMoved(self: any, input: InputObject)
	local sw = self._swipe
	if sw == nil or sw.Input ~= input then
		return
	end
	local px = self:_px()
	if px <= 0 then
		return
	end
	local x = input.Position.X
	local dx = (x - sw.X0) / px
	if not sw.Dragging then
		local slop = (PM().Swipe and PM().Swipe.Slop) or 10
		if math.abs(dx) < slop or not self:_canSwipe() then
			return
		end
		sw.Dragging = true
		sw.X0 = x -- the strip starts following from here (no jump)
		dx = 0
		-- the press that started on a card is a swipe now, not a tap
		for _, rec in self._cards do
			rec.PressAt = -1e9
			rec.TouchAt = -1e9
		end
	end
	local now = os.clock()
	table.insert(sw.Samples, { now, x })
	while #sw.Samples > 2 and now - sw.Samples[1][1] > 0.1 do
		table.remove(sw.Samples, 1)
	end
	self:_dragTo(dx)
end
function Binder._touchEnded(self: any, input: InputObject)
	local sw = self._swipe
	if sw == nil or sw.Input ~= input then
		return
	end
	self._swipe = nil
	if not sw.Dragging then
		return
	end
	local px = self:_px()
	local first, last = sw.Samples[1], sw.Samples[#sw.Samples]
	local dt = last[1] - first[1]
	local vx = if dt > 1e-3 and px > 0 then (last[2] - first[2]) / px / dt else 0
	self:_releaseDrag(vx)
	self._dragUntil = self._k.t + 0.15 -- the tap a drag ends with never opens a card
end

-- the page count's label (D7 "page / pages"): at once, or rolling (E6: up for next, down for previous)
function Binder._setCountNow(self: any)
	local text = tostring(self:_curPage() + 1) .. "/" .. tostring(self._pagesShown)
	local roll = self._roll
	roll.Seq += 1
	roll.Text = text
	roll.R:set(0)
	setText(self._p.PageA, text)
	if self._p.PageB ~= nil then
		setText(self._p.PageB, "")
	end
end
function Binder._rollCount(self: any, page: number, n: number, dir: number)
	local text = tostring(page) .. "/" .. tostring(n)
	local roll = self._roll
	if text == roll.Text then
		return
	end
	roll.Text = text
	roll.Dir = if dir >= 0 then 1 else -1
	roll.Seq += 1
	local seq = roll.Seq
	local P = self._p
	if P.PageB == nil then
		setText(P.PageA, text)
		return
	end
	setText(P.PageB, text)
	roll.R:set(0)
	roll.R:to(1, PT().Count.Roll)
	self:_at(PT().Count.RollSwap or 0.20, function()
		if roll.Seq == seq then
			setText(P.PageA, text)
			setText(P.PageB, "")
			roll.R:set(0)
		end
	end)
end

-- the arrows show only when there is somewhere to go (D9): one page = "1/1" alone
function Binder._arrowsWanted(self: any): boolean
	return switch("PagerArrows", true) and self._pagesShown > 1
end
function Binder._arrowsNow(self: any)
	local on = self:_arrowsWanted()
	for _, a in self._arrows do
		a.On = on
		a.A:set(if on then 1 else 0)
		a.Pop:set(if on then 1 else 0.6)
	end
end
function Binder._arrowsPop(self: any, on: boolean, delay: number)
	local CT = PT().Count
	for j, a in self._arrows do
		if on == a.On then
			continue
		end
		a.On = on
		if on then
			local stagger = (CT.ArrowsIn.Stagger or 0.04) * (j - 1)
			a.Pop:set(CT.ArrowsIn.From or 0)
			a.A:set(0)
			a.Pop:to(1, CT.ArrowsIn, delay + stagger)
			a.A:to(1, CT.ArrowsInFade or CT.ArrowsIn, delay + stagger)
		else
			a.Pop:to(CT.ArrowsOut.To or 0.6, CT.ArrowsOut, delay)
			a.A:to(0, CT.ArrowsOut, delay)
			a.Hover, a.Focus = false, false
			self:_btnLook(a)
		end
	end
end
-- a key / bumper / wheel / pad turn lights that arrow to full for a moment (M16)
function Binder._lightArrow(self: any, dir: number)
	local a = self._arrows[if dir > 0 then 2 else 1]
	if a == nil or not a.On then
		return
	end
	local AR = PT().Arrow
	a.Light:to(1, AR.LightUp)
	a.LightSeq = (a.LightSeq or 0) + 1
	local seq = a.LightSeq
	self:_at(AR.LightHold or 0.22, function()
		if a.LightSeq == seq then
			a.Light:to(0, AR.LightDown)
		end
	end)
end

-- M20: the number of pages changed (cards came or went): wells follow at once, the pager after `delay`
function Binder._refreshPages(self: any, delay: number)
	local n = self:_pageCount()
	self:_ensureWells(n)
	local was = self._pagesShown
	if n == was then
		self._wellPages = n
		return
	end
	local moved = self:_rebaseStrip(was, n, true)
	self._pagesShown = n
	-- a page that closed keeps its wells only while the strip slides off it (it was the page shown); else they go at
	-- once (with fewer pages it would wrap onto the page shown)
	self._wellPages = if moved > 0 then math.max(was, n) else n
	self:_at(PT().Turn.Time + 0.05, function()
		self._wellPages = self:_pageCount()
	end)
	local function go()
		local nowN = self._pagesShown
		self:_rollCount(self:_curPage() + 1, nowN, if moved > 0 then -1 elseif nowN > was then 1 else -1)
		self._pillBumpAt = self._k.t
		if nowN > 1 and was <= 1 then
			self:_arrowsPop(true, 0.12)
		elseif nowN <= 1 and was > 1 then
			self:_arrowsPop(false, 0)
		end
		self:_padGrid()
	end
	if delay > 0 then
		self:_at(delay, go)
	else
		go()
	end
end

-- the wells (D20): the Empty Slot silhouette under every slot of every page there is
function Binder._ensureWells(self: any, n: number)
	local P = self._p
	if P.WellTemplate == nil or P.Wells == nil or self._geo == nil then
		return
	end
	local geo = self._geo
	for p = 0, n - 1 do
		if self._wells[p] == nil then
			local list = {}
			for j = 0, geo.Per - 1 do
				local w = P.WellTemplate:Clone()
				w.Name = "Well_" .. (p + 1) .. "_" .. (j + 1)
				mark(w)
				w.Visible = false
				local x, y = geo.Slot(j)
				w.Size = UDim2.fromScale(geo.CW / geo.W, geo.CH / geo.H)
				local parts = cloneParts(self._wellParts, P.WellTemplate, w)
				for _, part in parts do
					local inst: any = part.I
					inst[part.P] = part.B
				end
				w.Parent = P.Wells
				table.insert(list, { Obj = w, X = x, Y = y, Parts = parts })
			end
			self._wells[p] = list
		end
	end
end
function Binder._rebuildWells(self: any)
	for _, list in self._wells do
		for _, w in list do
			w.Obj:Destroy()
		end
	end
	table.clear(self._wells)
	self._wellPages = 0
end

------------------------------------------------------------------------------------------------
-- State
------------------------------------------------------------------------------------------------

function Binder.SetState(self: any, state: any)
	if self._destroyed then
		return
	end
	local s = if type(state) == "table" then state else {}
	self._state = s
	self._busy = s.Busy == true
	local stacks = {}
	for _, item in InventoryModel.items(s) do
		stacks[item.Id] = item
	end
	self._stacks = stacks
	self._modelList = pagesCards(s)
	self:_applyModel()
	-- data now; what the screen shows changes only on screen (M12), at the next entrance (M1 / M10) otherwise
	local live = self._entered and self._entrance == nil and not self._holdCounts
	self:_sync(if live then "Live" elseif self._everShown then "Hidden" else "Rest")
	if self._pop.Open then
		self:_popData(false)
	end
end

-- the model's cards with an optimistic EQUIP on top (M19): the one pressed is worn, the one it replaces is not
function Binder._applyModel(self: any)
	local eq = self._equip
	local list = {}
	local byKey = {}
	for _, card in self._modelList or {} do
		local c = card
		if eq ~= nil and card.Kind == eq.Kind and (eq.Kind == "Title" or card.ItemId == eq.ItemId) then
			local worn = card.Key == eq.Key
			if worn ~= (card.Equipped == true) then
				c = table.clone(card)
				c.Equipped = worn
				c.Subtitle = wornSubtitle(card, worn)
			end
			-- the state now says what we said: the answer is in
			if worn and card.Equipped == true and eq.Confirmed then
				self._equip = nil
			end
		end
		table.insert(list, c)
		byKey[c.Key] = c
	end
	self._list = list
	self._byKey = byKey
end

-- reconciles the cards with the list. kind:
--   "Rest"   never shown yet: everything at its value at once
--   "Hidden" off screen: new cards wait at rest in their slots (D18: already in place for the return), cards that ran
--            out stay (the return rolls them to x0 and lets them leave), the shown counts / coins stay
--   "Open"   M1: what ran out goes at once, every count / coin shows its value
--   "Live" / "Return"   on screen (M12): counts roll, new cards pop in, cards that ran out leave (M11)
function Binder._sync(self: any, kind: string)
	local byKey = self._byKey
	local animate = kind == "Live" or kind == "Return"
	local structural = false
	local arrived = {}
	for _, card in self._list do
		local rec = self._cards[card.Key]
		if rec == nil then
			rec = self:_makeCard(card)
			self._cards[card.Key] = rec
			structural = true
			if animate then
				table.insert(arrived, rec)
			end
		elseif rec.Leaving then
			rec.Leaving = false
			rec.A:to(1, PT().Arrive.PopFade)
			rec.S:to(1, PT().Arrive.Pop)
			structural = true
		end
		rec.Data = card
		rec.Gone = false
	end
	for key, rec in self._cards do
		if byKey[key] == nil and not rec.Leaving then
			if not rec.Gone then
				rec.Gone = true
				rec.Data = table.clone(rec.Data)
				rec.Data.Count = 0
			end
			if kind == "Rest" or kind == "Open" then
				self:_dropCard(rec)
				structural = true
			elseif animate then
				self:_runOut(rec)
			end
		end
	end
	if structural then
		self:_reorder(animate)
	end
	-- the new cards pop in at their slots (M12; the later ones have slid one slot on)
	for _, rec in arrived do
		local AR = PT().Arrive
		rec.A:set(0)
		rec.S:set(AR.Pop.From or 0)
		rec.S:to(1, AR.Pop, T.Arrive.PopDelay or 0.16)
		rec.A:to(1, AR.PopFade, T.Arrive.PopDelay or 0.16)
	end
	-- words that follow the data (EQUIP's subtitles, M19)
	for _, rec in self._cards do
		if not rec.Leaving then
			self:_cardWords(rec)
		end
	end
	-- counts and coins
	local s = self._state
	local coins = if type(s.Coins) == "number" then s.Coins else 0
	local gems = if type(s.Gems) == "number" then s.Gems else 0
	if kind == "Rest" or kind == "Open" or self._coinsShown == nil then
		for _, rec in self._cards do
			self:_showCount(rec, rec.Data.Count, false)
		end
		self:_showCoins(coins, gems, false)
	elseif animate then
		for _, rec in self._cards do
			if not rec.Leaving and rec.Shown ~= rec.Data.Count then
				self:_showCount(rec, rec.Data.Count, true)
			end
		end
		if kind == "Return" then
			self:_at(T.Return.CoinsAfter or 0.10, function()
				local now = self._state
				self:_showCoins(if type(now.Coins) == "number" then now.Coins else 0, if type(now.Gems) == "number" then now.Gems else 0, true)
			end)
		else
			self:_showCoins(coins, gems, true)
		end
	end
	self:_emptyLook(animate)
end

function Binder._reorder(self: any, animate: boolean)
	local order = {}
	local placed: { [string]: boolean } = {}
	for _, card in self._list do
		local rec = self._cards[card.Key]
		if rec ~= nil and not rec.Leaving then
			table.insert(order, card.Key)
			placed[card.Key] = true
		end
	end
	-- cards that ran out while hidden keep their slot until the return rolls them out
	for _, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil and rec.Gone and not rec.Leaving and not placed[key] then
			local at = math.min(#order + 1, table.find(self._order, key) or (#order + 1))
			table.insert(order, at, key)
			placed[key] = true
		end
	end
	local changed = #order ~= #self._order
	if not changed then
		for i, key in order do
			if self._order[i] ~= key then
				changed = true
				break
			end
		end
	end
	self._order = order
	if changed then
		self:_placeCards(animate, PT().Arrive.Slide)
		if animate then
			self:_refreshPages(0.25)
		else
			self:_ensureWells(self:_pageCount())
			if not self._everShown then
				-- never shown yet: the pager says it at once (an entrance re-lays it anyway)
				self._wellPages = self:_pageCount()
				self._pagesShown = self:_pageCount()
				self:_setCountNow()
				self:_arrowsNow()
			end
		end
		self:_padGrid()
	end
end

------------------------------------------------------------------------------------------------
-- Cards
------------------------------------------------------------------------------------------------

function Binder._makeCard(self: any, card: any): any
	local P = self._p
	local template = P.CardTemplate
	local btn = template:Clone()
	btn.Name = "Card_" .. card.Key
	mark(btn)
	for _, d in btn:GetDescendants() do
		if d.Name == "UiFxHitArea" then
			d:Destroy()
		end
	end
	btn.Visible = false
	btn.AutoButtonColor = false
	btn.Selectable = true
	local count = btn:FindFirstChild("Count")
	local rec: any = {
		Key = card.Key,
		Data = card,
		Btn = btn,
		Pose = poseOf(btn),
		Body = btn:FindFirstChild("Body"),
		Selected = btn:FindFirstChild("SelectedArt") or btn:FindFirstChild("Selected"), -- a child "Selected" = GuiObject.Selected
		Shine = btn:FindFirstChild("Shine"),
		Item = btn:FindFirstChild("Item"),
		Wide = btn:FindFirstChild("ItemWide"),
		NameL = btn:FindFirstChild("ItemName"),
		SubL = btn:FindFirstChild("Subtitle"),
		Count = count,
		CountSplat = find(count, "Splat"),
		Clip = find(count, "Clip"),
		LabelA = find(count, "Clip.LabelA"),
		LabelB = find(count, "Clip.LabelB"),
		A = newVal(self._k, 1),
		DY = newVal(self._k, 0),
		S = newVal(self._k, 1),
		X = newVal(self._k, 0),
		Y = newVal(self._k, 0),
		Hov = newVal(self._k, 0),
		Lift = newVal(self._k, 0),
		Sel = newVal(self._k, 0),
		SelS = newVal(self._k, 1),
		CntA = newVal(self._k, 1),
		CntS = newVal(self._k, 1),
		Roll = newVal(self._k, 0),
		RollSeq = 0,
		SelOn = false,
		PressAt = -1e9,
		TouchAt = -1e9,
		BumpAt = -1e9,
		ShineAt = -1e9,
		Phase = phaseOf(card.Key),
		Shown = card.Count,
		Hover = false,
		Focus = false,
		Gone = false,
		Leaving = false,
		Dried = false,
		Placed = false,
		Page = 0,
		Slot = 0,
		Fade = 0,
		Alpha = 0,
	}
	rec.SelPose = if rec.Selected ~= nil then rec.Selected:FindFirstChildOfClass("UIScale") else nil
	rec.BodyParts = cloneParts(self._cardBody, template, btn)
	rec.LabelParts = cloneParts(self._cardLabel, template, btn)
	rec.LabelBParts = if rec.LabelA ~= nil then mirrorParts(rec.LabelParts, rec.LabelA, rec.LabelB) else {}
	rec.SplatParts = cloneParts(self._cardSplat, template, btn)
	-- authored transparencies, whatever a screen fade left on the template
	for _, list in { rec.BodyParts, rec.LabelParts, rec.SplatParts } do
		for _, part in list do
			local inst: any = part.I
			inst[part.P] = part.B
			part.L = part.B
		end
	end
	if rec.Selected ~= nil then
		rec.Selected.ImageTransparency = 1
		rec.Selected.Visible = false
	end
	if rec.LabelB ~= nil then
		rec.LabelB.TextTransparency = 1
		setText(rec.LabelB, "")
	end
	rec.ItemRest = if rec.Item ~= nil then rec.Item.Position else nil
	rec.WideRest = if rec.Wide ~= nil then rec.Wide.Position else nil
	rec.ClipRest = if rec.Clip ~= nil then rec.Clip.Size else nil
	rec.LabelARest = if rec.LabelA ~= nil then rec.LabelA.Position else nil
	rec.LabelBRest = if rec.LabelB ~= nil then rec.LabelB.Position else nil
	rec.SplatRest = if rec.CountSplat ~= nil then rec.CountSplat.Size else nil
	rec.NameRest = if rec.NameL ~= nil then { P = rec.NameL.Position, S = rec.NameL.Size } else nil
	-- the rarity card (D4): its body and Selected pictures from the template's attributes
	local rarity = RARITY_CARD[card.Rarity or ""] or "Common"
	rec.Rarity = rarity
	rec.Color = rarityColor(rarity)
	local body = template:GetAttribute("Body_" .. rarity)
	local sel = template:GetAttribute("Sel_" .. rarity)
	if rec.Body ~= nil and type(body) == "string" and body ~= "" then
		rec.Body.Image = body
	end
	if rec.Selected ~= nil and type(sel) == "string" and sel ~= "" then
		rec.Selected.Image = sel
	end
	-- the picture: a crate / boost picture, or the live art (a skin's gun, a title) on the shown page only (D23)
	local stack = card.Kind == "Crate" or card.Kind == "Use"
	if rec.Item ~= nil then
		rec.Item.Image = if stack and type(card.Icon) == "string" then card.Icon else ""
		rec.Item.Visible = stack
	end
	if rec.Wide ~= nil then
		rec.Wide.Visible = not stack
	end
	-- the CardShine band (M21 / M22): a white face with the moving gradient, in the template's Shine frame
	if rec.Shine ~= nil then
		local band = Instance.new("Frame")
		band.Name = "ShineBand"
		band.AnchorPoint = Vector2.new(0.5, 0.5)
		band.Position = UDim2.fromScale(0.5, 0.5)
		band.Size = UDim2.fromScale(1, 1)
		band.BorderSizePixel = 0
		band.BackgroundColor3 = Color3.new(1, 1, 1)
		band.BackgroundTransparency = 1 - (PT().Shine.Alpha or 0.9)
		band.Visible = false
		band.ZIndex = rec.Shine.ZIndex
		mark(band)
		pcall(CardShine.attach, band)
		band.Parent = rec.Shine
		rec.Band = band
	end
	self:_cardWords(rec)
	setText(rec.LabelA, countText(card.Count))
	btn.Parent = P.Band
	-- input: a click / tap opens its pop-up (M5); hover / pad focus = M2
	self:_wire(btn, function()
		self:_cardClick(rec)
	end, {
		OnHover = function(on: boolean)
			rec.Hover = on
			self:_cardLook(rec)
		end,
		OnTouchDown = function()
			rec.TouchAt = self._k.t
			rec.PressAt = self._k.t
		end,
	})
	return rec
end

-- the card's name, subtitle ("Equipped" in green, M19) and whether its count splat shows (D5: on every card)
function Binder._cardWords(self: any, rec: any)
	local card = rec.Data
	setText(rec.NameL, card.Name or "")
	if rec.SubL ~= nil then
		local worn = card.Equipped == true
		setText(rec.SubL, if worn then "Equipped" else (card.Subtitle or ""))
		setProp(rec.SubL, "TextColor3", if worn then pc("EquippedText", C.Green) else pc("Sub", C.Sub))
	end
	if rec.Count ~= nil then
		local stack = card.Kind == "Crate" or card.Kind == "Use"
		setVisible(rec.Count, stack or switch("CountOnAll", true))
	end
end

-- the card's text for the layout (touch: names on up to two lines at the layout's size, no subtitles; D15)
function Binder._cardText(self: any, rec: any)
	local geo = self._geo
	if geo == nil then
		return
	end
	if rec.SubL ~= nil then
		setVisible(rec.SubL, geo.Subtitles)
	end
	local name = rec.NameL
	if name == nil or rec.NameRest == nil then
		return
	end
	local constraint = name:FindFirstChild("PagesNameSize")
	if geo.NameLines > 1 then
		local h = geo.Text.Name * 2.1 / geo.K -- card px (the preview: nameFs x 2.1 canvas px)
		place(name, bx(9, 176, 176.4, h), CARD_W, CARD_H)
		name.TextWrapped = true
		local px = self:_px()
		if px > 0 then
			if constraint == nil then
				constraint = Instance.new("UITextSizeConstraint")
				constraint.Name = "PagesNameSize"
				mark(constraint)
				constraint.Parent = name
			end
			constraint.MaxTextSize = math.clamp(math.floor(geo.Text.Name * 1.155 * px + 0.5), 1, 100)
		end
	else
		setProp(name, "Position", rec.NameRest.P)
		setProp(name, "Size", rec.NameRest.S)
		if constraint ~= nil then
			constraint:Destroy()
		end
	end
end
-- every card's data and words again from the list (an EQUIP flipped, its answer came, or its wait ran out)
function Binder._rewords(self: any)
	for _, rec in self._cards do
		local card = self._byKey[rec.Key]
		if card ~= nil then
			rec.Data = card
		end
		if not rec.Leaving then
			self:_cardWords(rec)
		end
	end
end
function Binder._cardTexts(self: any)
	for _, rec in self._cards do
		self:_cardText(rec)
	end
end

function Binder._dropCard(self: any, rec: any)
	if self._cards[rec.Key] == rec then
		self._cards[rec.Key] = nil
	end
	local idx = table.find(self._order, rec.Key)
	if idx ~= nil then
		table.remove(self._order, idx)
	end
	if self._pop.Key == rec.Key and not self._pop.Open then
		self._pop.Key = nil
	end
	self:_liveOff(rec)
	if rec.Btn.Parent ~= nil then
		rec.Btn:Destroy()
	end
end

-- every card at its slot: page = slot // PerPage, place = slot % PerPage (animate: M11 / M12 slides, 30 ms apart; a
-- card crossing pages is first re-expressed on its new page, so it slides in from the strip's edge)
function Binder._placeCards(self: any, animate: boolean, slide: any?)
	local geo = self._geo
	if geo == nil then
		return
	end
	local sp = slide or PT().Reflow.Slide
	local order = 0
	for i, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil then
			local s = i - 1
			local page = s // geo.Per
			local j = s % geo.Per
			local x, y = geo.Slot(j)
			if animate and rec.Placed and (rec.Page ~= page or math.abs(rec.X.B - x) > 0.5 or math.abs(rec.Y.B - y) > 0.5) then
				if rec.Page ~= page then
					-- it stays where it shows now, re-expressed on its new page (the strip as it is now: a page count that
					-- changed may have wrapped that page to the other side), then slides to its slot
					local c = if rec.LastX ~= nil
						then rec.LastX - self:_relOf(page) * geo.Pitch - rec.X.V
						else (rec.Page - page) * geo.Pitch
					rec.X.V += c
					rec.X.A += c
					rec.X.B += c
					rec.Page = page
				end
				order += 1
				local delay = (sp.Stagger or 0.03) * (order - 1)
				rec.X:to(x, sp, delay)
				rec.Y:to(y, sp, delay)
			elseif not animate or not rec.Placed then
				rec.X:set(x)
				rec.Y:set(y)
				rec.Page = page
			end
			rec.Placed = true
			rec.Slot = s
			rec.J = j
		end
	end
	self._slid = order
end

function Binder._showCount(self: any, rec: any, n: number, animate: boolean)
	local old = rec.Shown
	rec.Shown = n
	if rec.LabelA == nil then
		return
	end
	local text = countText(n)
	if animate and old ~= nil and old ~= n and rec.LabelB ~= nil then
		-- E6: the old number slides up and out, the new one in; the splat bumps; arrivals drop a green dot (I7)
		rec.RollSeq += 1
		local seq = rec.RollSeq
		setText(rec.LabelB, text)
		rec.Roll:set(0)
		rec.Roll:to(1, T.Arrive.Roll)
		self:_at(T.Arrive.RollSwap or 0.20, function()
			if rec.RollSeq == seq then
				setText(rec.LabelA, text)
				setText(rec.LabelB, "")
				rec.Roll:set(0)
			end
		end)
		rec.BumpAt = self._k.t
		local dotOn = rec.CountSplat or rec.Count
		if n > old and dotOn ~= nil then
			self:_inkDo("Dot", dotOn, C.Green, T.Arrive.Drops)
		end
	else
		rec.RollSeq += 1
		setText(rec.LabelA, text)
		if rec.LabelB ~= nil then
			setText(rec.LabelB, "")
		end
		rec.Roll:set(0)
	end
	if self._pop.Key == rec.Key and self._pop.Open then
		self:_popOwned(n, animate and old ~= n)
	end
end

function Binder._showCoins(self: any, coins: number, gems: number, animate: boolean)
	local P = self._p
	local oldCoins, oldGems = self._coinsShown, self._gemsShown
	self._coinsShown, self._gemsShown = coins, gems
	if not animate or oldCoins == nil then
		setText(P.Coins.Amount, commas(coins))
	elseif oldCoins ~= coins then
		-- E7: count up (0.60 Cubic Out), "+N" rises, the icon bumps twice, a gold dot (I9)
		self:_fxDo("CountUp", P.Coins.Amount, oldCoins, coins, { Icon = P.Coins.Icon })
		if coins > oldCoins then
			if P.Coins.Gain ~= nil then
				self:_fxDo("Gain", P.Coins.Gain, "+" .. commas(coins - oldCoins))
			end
			if P.Coins.Icon ~= nil then
				self:_inkDo("Dot", P.Coins.Icon, C.Gold, T.Coins.Drops)
			end
		end
	end
	if not animate or oldGems == nil then
		setText(P.Gems.Amount, commas(gems))
	elseif oldGems ~= gems then
		self:_fxDo("CountUp", P.Gems.Amount, oldGems, gems, { Icon = P.Gems.Icon })
		if gems > oldGems and P.Gems.Gain ~= nil then
			self:_fxDo("Gain", P.Gems.Gain, "+" .. commas(gems - oldGems))
		end
	end
end

-- M2: hover / focus = grow 4 %, the item lifts 8 px, the Selected picture POPS UP (0.85 -> 1, 0.22 s Back Out); leaving
-- = it fades (0.10) while it shrinks to 0.95. The card whose pop-up is open keeps it. No ink.
function Binder._cardLook(self: any, rec: any)
	local pointer = (rec.Hover and self._inputKind ~= "Touch") or (rec.Focus and self._inputKind == "Gamepad")
	local popOn = self._pop.Open and self._pop.Key == rec.Key
	local hov = if pointer and not rec.Leaving then 1 else 0
	local sel = (pointer or popOn) and not rec.Leaving
	local H_ = PT().Hover
	if rec.Hov.B ~= hov then
		rec.Hov:to(hov, if hov == 1 then H_.Grow else H_.Leave)
	end
	if rec.Lift.B ~= hov then
		rec.Lift:to(hov, if hov == 1 then H_.Lift else H_.LiftBack)
	end
	if sel ~= rec.SelOn then
		rec.SelOn = sel
		local SP = PT().SelectPop
		if switch("SelectPop", true) then
			if sel then
				rec.SelS:set(SP.Pop.From or 0.85)
				rec.SelS:to(1, SP.Pop)
				rec.Sel:set(0)
				rec.Sel:to(1, SP.FadeIn)
			else
				rec.Sel:to(0, SP.FadeOut)
				rec.SelS:to(SP.Shrink.To or 0.95, SP.Shrink)
			end
		else
			rec.SelS:set(1)
			rec.Sel:to(if sel then 1 else 0, SP.CrossFade)
		end
	end
end

function Binder._cardClick(self: any, rec: any)
	if self._closing or rec.Leaving or rec.Gone then
		return
	end
	if self._k.t < self._dragUntil or (self._swipe ~= nil and self._swipe.Dragging) then
		return -- the tap a swipe ended with
	end
	if self._pop.Open then
		self:_closePop("Outside")
		return
	end
	if rec.Fade < 0.5 then
		return -- a card sliding out of view
	end
	if self._k.t - rec.TouchAt > 0.3 then
		rec.PressAt = self._k.t
	end
	self:_popOpen(rec.Key, true)
end

-- M11: a stack ran out on screen (the pop-up on it closes first)
function Binder._runOut(self: any, rec: any)
	if rec.Leaving or rec.RunOut then
		return
	end
	rec.RunOut = true
	local onPop = self._pop.Open and self._pop.Key == rec.Key
	local closeAt = T.Return.EmptyClose - T.Return.CountsAt
	local leaveAt = T.Return.EmptyLeave - T.Return.CountsAt
	if onPop then
		self:_at(closeAt, function()
			if self._pop.Open and self._pop.Key == rec.Key then
				self:_closePop("Empty")
			end
		end)
	end
	self:_at(if onPop then leaveAt else T.Arrive.Roll.Time + 0.05, function()
		self:_leave(rec)
	end)
end

function Binder._leave(self: any, rec: any)
	if rec.Leaving or self._cards[rec.Key] ~= rec then
		return
	end
	rec.Leaving = true
	rec.Hover, rec.Focus = false, false
	-- the card shrinks and fades, its count fades, its splat dries (I8)
	rec.S:to(T.Leave.Card.To, T.Leave.Card)
	rec.A:to(0, T.Leave.Card)
	rec.CntA:to(0, T.Leave.CountFade)
	if rec.CountSplat ~= nil and rec.CountSplat.Visible then
		rec.Dried = true
		self:_inkDo("Dry", rec.CountSplat)
	end
	self:_cardLook(rec)
	-- everything after it moves back one slot, across pages (the next page's first card slides in from the edge)
	local idx = table.find(self._order, rec.Key)
	if idx ~= nil then
		table.remove(self._order, idx)
	end
	self:_placeCards(true, PT().Reflow.Slide)
	self:_padGrid()
	self:_emptyLook(true)
	self:_refreshPages(PT().Count.LeaveAfter or 0.30)
	local slide = PT().Reflow.Slide
	self:_at(math.max(T.Leave.Card.Time, (slide.Delay or 0) + slide.Time) + 0.05, function()
		if self._cards[rec.Key] == rec and rec.Leaving then
			self._cards[rec.Key] = nil
			self:_liveOff(rec)
			rec.Btn:Destroy()
		end
	end)
end

function Binder._emptyLook(self: any, animate: boolean)
	local empty = #self._order == 0
	local g = self._g.Empty
	local O = PT().Open
	if empty and not g.On then
		g.On = true
		if animate then
			g.A:set(0)
			g.DY:set(O.EmptyDrop.From)
			g.A:to(1, O.EmptyFade)
			g.DY:to(0, O.EmptyDrop)
		else
			g.A:set(1)
			g.DY:set(0)
		end
	elseif not empty and g.On then
		g.On = false
		g.A:set(0)
	end
end

-- skins and titles draw live only on the shown page (+ the one sliding in or out): D23
function Binder._updateLive(self: any)
	local want: { [number]: boolean } = {}
	if self._everShown and self._geo ~= nil then
		local n = self:_pageCount()
		want[self:_curPage()] = true
		if self:_stripMoving() then
			local p = self._pos.V - self._dragX / self._geo.Pitch
			want[imod(math.floor(p), n)] = true
			want[imod(math.ceil(p), n)] = true
		end
	end
	for _, rec in self._cards do
		local kind = rec.Data.Kind
		if kind == "Skin" or kind == "Title" then
			local on = want[rec.Page] == true and not rec.Leaving
			if on and rec.Live == nil then
				self:_liveOn(rec)
			elseif not on and rec.Live ~= nil then
				self:_liveOff(rec)
			end
		end
	end
end
function Binder._liveOn(self: any, rec: any)
	local card = rec.Data
	local holder = rec.Wide
	rec.Live = { Kind = "None" }
	if holder == nil then
		return
	end
	if card.Kind == "Skin" then
		local WM = weaponModels()
		if WM ~= nil and type(WM.icon) == "function" then
			local ok, viewport = pcall(WM.icon, holder, card.ItemId, card.SkinId or card.Id, InventoryScreenPages.SkinTilt)
			if ok and viewport ~= nil then
				mark(viewport)
				viewport.ImageTransparency = 1
				rec.Live = { Kind = "Skin", Obj = viewport, L = -1 }
			elseif not ok then
				warnOnce("skin:" .. tostring(card.Id), "WeaponModels.icon failed: " .. tostring(viewport))
			end
		end
	elseif card.Kind == "Title" then
		local TR = titleRender()
		if TR ~= nil and type(TR.new) == "function" then
			local frame = Instance.new("Frame")
			frame.Name = "TitleHolder"
			frame.BackgroundTransparency = 1
			frame.BorderSizePixel = 0
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.Position = UDim2.fromScale(0.5, 0.5)
			frame.Size = UDim2.fromScale(1, 1)
			frame.ZIndex = holder.ZIndex
			mark(frame)
			local fit = Instance.new("UIScale")
			fit.Name = "Fit"
			fit.Parent = frame
			frame.Parent = holder
			local ok, render = pcall(TR.new, frame, card.Id, card.Name or card.Id, { Size = InventoryScreenPages.TitleSize, Surface = "Preview" })
			if ok and render ~= nil then
				rec.Live = { Kind = "Title", Obj = render, Holder = frame, Fit = fit, Born = self._k.t }
			else
				frame:Destroy()
				warnOnce("title:" .. tostring(card.Id), "TitleRender.new failed: " .. tostring(render))
			end
		end
	end
end
function Binder._liveOff(self: any, rec: any)
	local live = rec.Live
	rec.Live = nil
	if live == nil then
		return
	end
	if live.Kind == "Skin" and live.Obj ~= nil then
		live.Obj:Destroy()
	elseif live.Kind == "Title" then
		pcall(function()
			live.Obj:Destroy()
		end)
		if live.Holder ~= nil then
			live.Holder:Destroy()
		end
	end
end

-- M21: a NEW card shines once, the first time it is on the shown page with no pop-up over it (80 ms apart); then the
-- server hears it was seen (actions.MarkNew)
function Binder._checkShine(self: any)
	if not switch("NewShine", true) or not self._entered or self._closing or self._entrance ~= nil then
		return
	end
	if self._pop.Open or self._pop.Closing or self:_stripMoving() then
		return
	end
	local t = self._k.t
	if self._moment == "Open" and t - self._momentAt < 0.75 then
		return -- page 1 is still landing
	end
	local page = self:_curPage()
	local fresh = {}
	for _, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil and rec.Page == page and not rec.Leaving and not rec.Gone and rec.Data.New == true and not self._shone[key] then
			table.insert(fresh, rec)
		end
	end
	if #fresh == 0 then
		return
	end
	local gap = PT().Shine.Gap or 0.08
	local keys = {}
	for j, rec in fresh do
		self._shone[rec.Key] = true
		rec.ShineAt = t + gap * (j - 1)
		if type(rec.Data.SeenKey) == "string" then
			table.insert(keys, rec.Data.SeenKey)
		end
	end
	self:_markNew(keys)
end
function Binder._markNew(self: any, keys: { string })
	local out = {}
	for _, key in keys do
		if not self._marked[key] then
			self._marked[key] = true
			table.insert(out, key)
		end
	end
	if #out > 0 and type(self._actions.MarkNew) == "function" then
		safeCall(self._actions.MarkNew, out)
	end
end
