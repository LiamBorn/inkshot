
----------------------------------------------------------------------------------------------------------- layout
function Binder._refit(self: any)
	self:_layoutCall("Apply")
	if atRest(self._fader) then
		scan(self._fader, self.Gui, nil) -- parts a layout made since (the touch row's ends, the bar): theirs to fade too
	end
	self:_pickerRowSizes()
end

function Binder._px(self: any): number
	local ok, px = self:_layoutCall("Px")
	if ok and type(px) == "number" and px > 0 then
		return px
	end
	local h = self._p.Board.AbsoluteSize.Y
	return if h > 1 then h / DESIGN_H else 1
end

function Binder._touchMode(self: any): boolean
	local ok, mode = self:_layoutCall("Mode")
	return ok and (mode == "Phone" or mode == "Tablet")
end

-- design px -> the parent's Scale (ShopLayout's Px: GUI px per layout px; the parent's drawn size); unlaid (a spec in
-- ServerStorage): the parent's authored design size
function Binder._offset(self: any, m: Mover, dx: number, dy: number): (number, number)
	if dx == 0 and dy == 0 then
		return 0, 0
	end
	local parent = m.Part.Parent
	local w, h = 0, 0
	if parent ~= nil and parent:IsA("ScrollingFrame") then
		local canvas = parent.AbsoluteCanvasSize
		w, h = canvas.X, canvas.Y
	elseif parent ~= nil and parent:IsA("GuiObject") then
		local size = parent.AbsoluteSize
		w, h = size.X, size.Y
	end
	if w > 1 and h > 1 then
		local px = self._pxNow or 1
		return dx * px / w, dy * px / h
	end
	return dx / m.ParentW, dy / m.ParentH
end

function Binder._commit(self: any, m: Mover)
	local part = m.Part
	local pose = m.Pose
	if pose ~= nil and math.abs(m.S - m.LastS) > 1e-4 then
		pose.Scale = m.S
		m.LastS = m.S
	end
	local rot = m.Rot
	if rot ~= nil and math.abs(rot - m.LastRot) > 1e-3 then
		part.Rotation = rot
		m.LastRot = rot
	end
	local moving = m.Dx ~= 0 or m.Dy ~= 0 or m.Sx ~= 1
	if not moving and not m.Wrote then
		return
	end
	local position, size = self:_rest(part)
	if moving then
		local ox, oy = self:_offset(m, m.Dx, m.Dy)
		if m.Sx ~= 1 then
			local rest = size
			size = UDim2.new(rest.X.Scale * m.Sx, rest.X.Offset * m.Sx, rest.Y.Scale, rest.Y.Offset)
			if m.LeftEdge then
				local ax = part.AnchorPoint.X
				ox -= ax * rest.X.Scale * (1 - m.Sx)
				position = position - UDim2.fromOffset(ax * rest.X.Offset * (1 - m.Sx), 0)
			end
		end
		position = position + UDim2.fromScale(ox, oy)
	end
	if part.Position ~= position then
		part.Position = position
	end
	if part.Size ~= size then
		part.Size = size
	end
	m.Wrote = moving
end

----------------------------------------------------------------------------------------------------------- API (V1)
function Binder.Open(self: any, view: any)
	self._serial += 1
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		self:_toRest()
	end
	self._phase = "Shown"
	self:_clearHover()
	self:_bindController()
	self:_refit()
	self:_dataCounters(view, false)
	self:_bindPad(true)
	self:_dirtyLooks()
	self:_render(self._t)
end

function Binder.Refresh(self: any, view: any)
	self:_dataCounters(view, true)
end

-- LobbyController's view: Data.Coins / Data.Gems feed the counters (E7); with ShopController bound its SetCounters own
-- them (they hold a pending purchase's gems / coins until the flight lands: the 11-05 double count fix)
function Binder._dataCounters(self: any, view: any, animate: boolean)
	if animate and self._ctlBound == true then
		return
	end
	local data = if type(view) == "table" then view.Data else nil
	if type(data) ~= "table" then
		return
	end
	local coins = if type(data.Coins) == "number" then data.Coins else nil
	local gems = if type(data.Gems) == "number" then data.Gems else nil
	if animate then
		self:SetCounters(coins, gems)
	else
		self:_setCounter("Coins", coins, false)
		self:_setCounter("Gems", gems, false)
	end
end

function Binder.SelectTab(_self: any, _category: any) end
-- RB / LB (D43): the next / previous section; true when the page moved
function Binder.CycleTab(self: any, direction: any): boolean
	local dir = if (tonumber(direction) or 1) < 0 then -1 else 1
	return self:_jumpSection(dir, true)
end
function Binder.CycleSkin(_self: any): boolean
	return false
end
function Binder.Select(_self: any, _itemId: any, _skinId: any) end
function Binder.GetSelection(_self: any): any
	return nil
end
function Binder.SetInkColor(_self: any, _color: any) end

function Binder.GetDefault(self: any): GuiObject?
	return self._prices.Featured.Button
end

-- everything back at rest at once (a new open after a close, Destroy)
function Binder._toRest(self: any)
	self._introAt = nil
	self._introSerial += 1
	self._closeAt = nil
	self._closeDone = nil
	self._closePlan = nil
	table.clear(self._due)
	self._pointPending = nil
	self._pointAt = nil
	table.clear(self._headerPopAt)
	self._revealArmed = false
	table.clear(self._revealed)
	table.clear(self._revealPlanned)
	self:_closePopNow()
	self._toast = nil
	self._bubble = nil
	for _, node in self._fader.Nodes do
		node.Alpha = 1
	end
	dirtyAll(self._fader)
	for _, c in self._cards do
		if c.FlipAt ~= nil then
			if not c.FlipSwapped and c.FlipView ~= nil then
				self:_fillCard(c, c.FlipView, false)
			end
			c.FlipAt, c.FlipView, c.FlipSwapped = nil, nil, false
		end
		c.BornAt = nil
		animSet(c.Lift, 0)
	end
	for _, rec in self._prices do
		animSet(rec.Hover, 0)
		rec.ShakeAt = -1e9
		rec.PopAt = -1e9
	end
	for _, g in self._gifts do
		g.AppearAt = -1e9
		g.SentAt = -1e9
		animSet(g.Hover, 0)
	end
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil and r.At ~= nil then
			r.At = nil
			setText(r.Label, r.To)
			r.A.Visible = false
			r.B.Visible = false
		end
	end
	animSet(self._ringA, 0)
	self._ringTarget = nil
	self:_inkCall("Clear")
end

----------------------------------------------------------------------------------------------------------- M1 / M9
function Binder.PlayIntro(self: any)
	if self._destroyed then
		return
	end
	local t = self._t
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		self:_toRest()
	end
	-- no wipe (coming back from the Inspect room): UiScreens' Pop still runs; stop it as a "None" show would, and the
	-- background fades in with M1 (T.Open.Background: "only when no wipe covers the open")
	local noWipe = false
	local transitions = self:_transitions()
	if transitions ~= nil then
		local ok, running = pcall(transitions.IsRunning, self.Gui)
		if ok and running == true then
			pcall(transitions.Cancel, self.Gui)
			pcall(transitions.SetVisibility, self.Gui, 1)
			noWipe = true
		end
	end
	self._noWipe = noWipe or self._ctx.NoWipe == true
	self._introSerial += 1
	local serial = self._introSerial
	self._introAt = t
	self._closeAt = nil
	self._closePlan = nil
	self._phase = "Opening"
	self:_closePopNow()
	self._toast = nil
	self._bubble = nil
	self:_clearHover()
	animSet(self._ringA, 0)
	self._ringTarget = nil
	self._followed = nil
	self._lastSection = "Featured"
	-- M14 (★ D33): on the board modes GEM PACKS / COIN PACKS wait to be scrolled into view; the touch row plays them now
	table.clear(self._revealed)
	table.clear(self._revealPlanned)
	self._revealArmed = self:_revealMode()
	self._introLower = not self._revealArmed
	self._introEnd = if self._introLower then INTRO_END_ALL else INTRO_END_FIRST
	self._shineT0 = t + T.Open.Start
	self:_layoutCall("ScrollTo", "Top", 0) -- every open starts at the top of the page
	dirtyAll(self._fader)
	self:_dirtyLooks()
	local start = t + T.Open.Start
	self:_at(start, function()
		if self._introSerial == serial then
			self:_inkCall("Open") -- I1 (+ I12 when RestSelected); its delays count from here
		end
	end)
	if self._p.Discount ~= nil then
		self:_at(start + T.Open.StickerStamp, function()
			if self._introSerial == serial and self:_live() then
				self:_inkCall("Sticker", self._p.Discount) -- I9
			end
		end)
	end
	if switch(self.Gui, "RestSelected") == true then
		local spec = T.Open.RestSelect
		self:_at(start + (spec.FeaturedDelay or 0.36), function()
			if self._introSerial == serial then
				self:_restSelect(self._prices.Featured)
			end
		end)
		for _, c in self._cards do
			local base = T.Open.SectionCardDelays[c.Section.Id] or 0.12
			local cardStart = base + T.Open.CardFade.Stagger * (c.Index - 1)
			self:_at(start + cardStart + (spec.Delay or 0.16), function()
				if self._introSerial == serial then
					self:_restSelect(c.Price)
				end
			end)
		end
	end
	self:_bindPad(true)
	self:_render(t) -- the closed pose this frame: never a frame of the rest look
	self:_note("PlayIntro")
end

-- RestSelected (round 2): the price turns in quietly; ShopInk's Open stamps its splat (I12)
function Binder._restSelect(self: any, rec: any)
	if rec.State == "Owned" then
		return
	end
	local t = self._t
	animTo(rec.Sel, 1, t, T.Open.RestSelect)
	animTo(rec.SelFace, 1, t, T.Select.Face)
	rec.Stamped = true
end

function Binder._transitions(self: any): any
	if self._transitionsModule ~= nil then
		return if self._transitionsModule == false then nil else self._transitionsModule
	end
	local screens = Controllers:FindFirstChild("UiScreens")
	local module = if screens ~= nil then screens:FindFirstChild("Transitions") else nil
	local result: any = false
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, loaded = pcall(require, module)
		if ok and type(loaded) == "table" then
			result = loaded
		end
	end
	self._transitionsModule = result
	return if result == false then nil else result
end

-- the cards on screen fold bottom-first, the Featured last (when it shows), then the screen fades 20 ms x n + 40 ms in
function Binder._planClose(self: any): any
	local folds: { any } = {}
	local unknown = false
	for _, def in SECTIONS do
		local sec = self._sections[def.Id]
		for index = 1, #sec.Slots do
			local c = sec.Cards[index]
			if c ~= nil and (c.Node == nil or c.Node.Eff > 0.5) then
				local seen = self:_inView(c.Frame, 0)
				if seen == nil then
					unknown = true
					seen = not def.Lower -- not drawn, no layout answer: the first screen, as the 11-05 close
				end
				if seen then
					table.insert(folds, c)
				end
			end
		end
	end
	local reversed: { any } = {}
	for i = #folds, 1, -1 do
		table.insert(reversed, folds[i])
	end
	local cap = T.Close.FoldMax or 12
	while #reversed > cap do
		table.remove(reversed, 1)
	end
	local featured = self:_inView(self._p.Featured, 0)
	local withFeatured = featured ~= false
	local K = T.Close
	local count = #reversed + (if withFeatured then 1 else 0)
	local screenStart = K.Fold.Stagger * math.max(count, 1) + K.Gap
	return {
		Folds = reversed,
		Featured = withFeatured,
		ScreenStart = screenStart,
		Total = screenStart + math.max(K.Screen.Time, K.Background.Time),
		Unknown = unknown,
	}
end

function Binder.PlayClose(self: any, onDone: (() -> ())?)
	if self._phase == "Closing" then
		return -- the first close's onDone stands
	end
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		if onDone ~= nil then
			task.defer(onDone)
		end
		return
	end
	local t = self._t
	self._introAt = nil -- an open still under way ends where it is: everything in, then the close
	self._introSerial += 1
	self._phase = "Closing"
	self._closeAt = t
	self._closeDone = onDone
	self._pointPending = nil
	self:_closePopNow()
	self:_clearHover()
	local plan = self:_planClose()
	self._closePlan = plan
	self:_inkCall("Close", plan.Total) -- I11: the ink dries with the screen
	self._serial += 1
	local serial = self._serial
	-- the clock is the screen's Step; a screen that stopped drawing still closes (no stuck Shop)
	task.delay(plan.Total + 0.5, function()
		if self._serial == serial and self._phase == "Closing" and not self._destroyed then
			self:_finishClose()
		end
	end)
	self:_note("PlayClose")
end

function Binder._finishClose(self: any)
	if self._phase ~= "Closing" then
		return
	end
	self._phase = "Closed"
	self:_bindPad(false)
	local done = self._closeDone
	self._closeDone = nil
	if done ~= nil then
		task.defer(function()
			local ok, problem = pcall(done)
			if not ok then
				warn("[ShopPage] the close's onDone failed: " .. tostring(problem))
			end
		end)
	end
end

-- Esc / B / Backspace / BACK: a pop-up closes first (its CANCEL), then the controller's Studio prompt, else M9 and Back
function Binder.HandleBack(self: any): boolean
	if self._phase == "Closing" then
		return true
	end
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		return false
	end
	local pop = self._pop
	if pop ~= nil and pop.CloseAt == nil then
		if pop.Kind == "GemConfirm" then
			self:_closeConfirm(false)
		else
			self:_cancelPicker()
		end
		return true
	end
	local called, handled = self:_ctlCall("OnBack")
	if called and handled == true then
		return true
	end
	self:PlayClose(function()
		local back = self._actions.Back
		if type(back) == "function" then
			back()
		end
	end)
	return true
end

----------------------------------------------------------------------------------------------------------- counters (E7)
function Binder.SetCounters(self: any, coins: any, gems: any)
	self:_setCounter("Coins", coins, true)
	self:_setCounter("Gems", gems, true)
end

function Binder._counterValue(self: any, cn: any, t: number): number
	local to = cn.To or 0
	local spec = cn.Spec
	if spec == nil or cn.From == nil then
		return to
	end
	local u = (t - cn.At) / spec.Time
	if u >= 1 then
		return to
	end
	return math.floor(lerp(cn.From, to, ShopMotion.ease(spec, u)) + 0.5)
end

function Binder._countTo(self: any, cn: any, value: number, spec: any)
	local t = self._t
	cn.From = self:_counterValue(cn, t)
	cn.To = value
	cn.At = t
	cn.Spec = spec
end

function Binder._gain(self: any, cn: any, text: string, spec: any, tint: Color3?)
	local t = self._t
	cn.GainAt = t
	cn.GainText = text
	cn.GainSpec = spec
	cn.GainTint = tint
	setText(cn.Gain, text)
end

function Binder._setCounter(self: any, name: string, value: any, animate: boolean)
	local cn = self._counters[name]
	if cn == nil or type(value) ~= "number" or value ~= value then
		return
	end
	local v = math.max(0, math.floor(value + 0.5))
	if cn.Flying ~= nil then
		cn.Hold = v -- a pack's gems / coins are still flying: they count in; this lands with the last one
		return
	end
	if cn.To == nil or not animate or not self:_live() then
		cn.From, cn.To, cn.Spec = v, v, nil
		self:_writeCount(cn, v)
		return
	end
	if v == cn.To then
		return
	end
	local old = cn.To :: number
	self:_countTo(cn, v, T.Counter or T.Buy.CountStep)
	if v > old then
		cn.BumpAt = self._t
		self:_gain(cn, "+" .. groups(v - old), T.Buy.Gain, nil)
	end
end

function Binder._writeCount(self: any, cn: any, value: number)
	local text = groups(value)
	if cn.Shown ~= text then
		cn.Shown = text
		setText(cn.Count, text)
	end
end

-- E6 / E15: a granted pack's gems / coins fly from its item to the counter; each adds a fifth, bumps, the first floats "+N"
function Binder._fly(self: any, rec: any, which: string, amount: number?)
	local cn = self._counters[which]
	if cn == nil then
		return
	end
	local spec = if which == "Coins" then (T.Buy.Coins or T.Buy.Gems) else T.Buy.Gems
	local count = spec.Count or 5
	local flight = cn.Flying
	if flight == nil then
		flight = { Total = amount, Count = count, Landed = 0, Base = cn.To or 0 }
		cn.Flying = flight
	end
	flight.Total = amount
	local card = rec.Card
	local from = (if card ~= nil then (card.Item or card.Face) else nil) or rec.Button
	local to = cn.Icon or cn.Frame
	local function onEach(i: number, n: number)
		self:_landed(cn, flight, i, n)
	end
	if self._inkReal then
		self:_inkCall(if which == "Coins" then "Coins" else "Gems", from, to, count, onEach)
	else
		for i = 1, count do
			self:_at(self._t + (spec.Stagger or 0.04) * (i - 1) + spec.Time, function()
				onEach(i, count)
			end)
		end
	end
	self:_note(which .. ":" .. rec.Key)
end

function Binder._landed(self: any, cn: any, flight: any, i: number, n: number)
	if cn.Flying ~= flight then
		return
	end
	local count = math.max(1, n or flight.Count)
	flight.Landed = math.max(flight.Landed, i)
	local total = flight.Total
	if type(total) ~= "number" or total <= 0 then
		total = if cn.Hold ~= nil then math.max(0, cn.Hold - flight.Base) else 0
		flight.Total = total
	end
	local target = flight.Base + math.floor(total * math.min(flight.Landed, count) / count + 0.5)
	self:_countTo(cn, target, T.Buy.CountStep)
	cn.BumpAt = self._t
	if i == 1 and total > 0 then
		self:_gain(cn, "+" .. groups(total), T.Buy.Gain, nil)
	end
	if flight.Landed >= count then
		cn.Flying = nil
		local hold = cn.Hold
		cn.Hold = nil
		if hold ~= nil and hold ~= target then
			self:_countTo(cn, hold, T.Counter or T.Buy.CountStep)
		end
	end
end

-- M16 (★ D36): the gems leave the counter for the item: it counts down over 0.4 s with "-600", 5 gems fly counter ->
-- item (E16), the last one lands: the item pops + I17; the price goes flat after 0.75 s (the "x5" splat pops)
function Binder._spend(self: any, rec: any, info: any)
	local t = self._t
	local cost = math.abs(info.Gems)
	local cn = self._counters.Gems
	self._spendAt = t
	animTo(rec.Wait, 0, t, T.Buy.Dim)
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	if cn ~= nil then
		local balance = if type(info.Balance) == "number" then info.Balance else math.max(0, (cn.To or 0) - cost)
		cn.Flying = nil
		cn.Hold = nil
		self:_countTo(cn, math.max(0, math.floor(balance + 0.5)), T.GemSpend.CountDown)
		cn.BumpAt = t
		self:_gain(cn, "−" .. groups(cost), T.GemSpend.Minus, C.Minus)
	end
	local card = rec.Card
	local target = (if card ~= nil then (card.Item or card.Face) else nil) or rec.Button
	local from = if cn ~= nil then (cn.Icon or cn.Frame) else nil
	local spec = T.GemSpend.Fly
	local count = spec.Count or 5
	local function onEach(i: number, n: number)
		if i >= n then
			if card ~= nil then
				card.ItemPopAt = self._t
				card.ItemPop = T.GemSpend.ItemPop
			end
			self:_inkCall("Land", target) -- I17
		end
	end
	if self._inkReal and from ~= nil then
		self:_inkCall("Spend", from, target, count, onEach)
	else
		for i = 1, count do
			self:_at(t + (spec.Stagger or 0.04) * (i - 1) + spec.Time, function()
				onEach(i, count)
			end)
		end
	end
	self:_at(t + (T.GemSpend.Flat or 0.75), function()
		self:_unselect(rec)
		if card ~= nil and card.CountText ~= nil then
			card.CountPopAt = self._t
		end
	end)
	self:_note("Spend:" .. rec.Key)
end

----------------------------------------------------------------------------------------------------------- purchases
function Binder.Purchase(self: any, key: string, phase: string, info: any)
	local rec = self._prices[key]
	if rec == nil or self._destroyed then
		return
	end
	local t = self._t
	local data = if type(info) == "table" then info else {}
	self:_note("Purchase:" .. tostring(phase))
	local open = self._purchase
	if phase == "Prompt" then
		if open ~= nil and open.Key ~= key then
			local other = self._prices[open.Key]
			if other ~= nil then
				self:_unselect(other)
				animTo(other.Wait, 0, t, T.Buy.Undim)
			end
			open = nil
		end
		if open == nil then
			-- opened by the controller itself (its DevBridge, a re-prompt, a gift's prompt): the click's look now
			self:_select(rec)
			animTo(rec.Wait, 1, t, T.Buy.Dim)
			self._purchase = { Key = key, Phase = "Prompt", At = t }
		else
			open.Phase = "Prompt"
			open.At = t
			if rec.Sel.To ~= 1 then
				self:_select(rec)
			end
			animTo(rec.Wait, 1, t, T.Buy.Dim)
		end
		return
	end
	if open ~= nil and open.Key == key then
		self._purchase = nil
	end
	if phase == "Cancelled" then
		self:_unselect(rec)
		animTo(rec.Wait, 0, t, T.Buy.Undim)
	elseif phase == "Failed" then
		self:_unselect(rec)
		animTo(rec.Wait, 0, t, T.Buy.Undim)
		if type(data.Text) == "string" and data.Text ~= "" then
			self:Notice(data.Text, "Error")
		end
	elseif phase == "Soon" then
		self:_unselect(rec)
		animTo(rec.Wait, 0, t, T.Buy.Undim)
		self:_soon(rec)
	elseif phase == "Granted" then
		self:_grant(rec, data)
	end
end

-- M4 granted: I5, then (+0.08 s) ✓ OWNED for an item (D9), the gems' / coins' flight for a pack (back to flat: it sells
-- again); a gem offer (Gems < 0) is M16's spend
function Binder._grant(self: any, rec: any, info: any)
	if type(info.Gems) == "number" and info.Gems < 0 then
		self:_spend(rec, info)
		return
	end
	local t = self._t
	self:_inkCall("Grant", rec.Button)
	animTo(rec.Wait, 0, t, T.Buy.Dim)
	UiFx.PlaySound(UiFx.Sounds.Confirm)
	if type(info.Text) == "string" and info.Text ~= "" then
		self:Notice(info.Text, "Good") -- e.g. owned meanwhile: refunded in gems
	end
	local card = rec.Card
	local kind = rec.Kind
	local isPack = kind == "GemPack" or kind == "CoinPack"
	local gems = if type(info.Gems) == "number" and info.Gems > 0 then info.Gems elseif kind == "GemPack" then rec.Amount else nil
	local coins = if type(info.Coins) == "number" and info.Coins > 0 then info.Coins elseif kind == "CoinPack" then rec.Amount else nil
	local gemsOwed = kind == "GemPack" or gems ~= nil
	local coinsOwed = kind == "CoinPack" or coins ~= nil
	-- the counters hold from now: their flights count the grant in (the 11-05 double count fix)
	for which, owed in { Gems = gemsOwed, Coins = coinsOwed } do
		local cn = self._counters[which]
		if owed and cn ~= nil and cn.Flying == nil then
			local spec = if which == "Coins" then (T.Buy.Coins or T.Buy.Gems) else T.Buy.Gems
			cn.Flying = { Total = if which == "Coins" then coins else gems, Count = spec.Count or 5, Landed = 0, Base = cn.To or 0 }
		end
	end
	if not isPack then
		rec.GrantPending = true
	end
	self:_at(t + T.Buy.After, function()
		local now = self._t
		if isPack then
			if card ~= nil then
				card.ItemPopAt = now
				card.ItemPop = T.Buy.PackItemPop
			end
			if gemsOwed then
				self:_fly(rec, "Gems", gems)
			end
			if coinsOwed then
				self:_fly(rec, "Coins", coins)
			end
			self:_unselect(rec)
		else
			rec.GrantPending = false
			if card ~= nil then
				card.ItemPopAt = now
				card.ItemPop = T.Buy.ItemPop
			end
			rec.State = "Owned"
			rec.StateText = rec.StateText or OWNED_TEXT
			if rec.StateLabel ~= nil and (rec.StateLabel.Text == "" or rec.StateLabel.Text == SOON_TEXT) then
				setText(rec.StateLabel, OWNED_TEXT)
			end
			if rec.StateLabel ~= nil then
				rec.StateLabel.TextColor3 = C.OwnedLabel
			end
			animTo(rec.Dark, 1, now, T.Buy.Owned)
			animTo(rec.Sel, 0, now, T.Buy.OwnedUnturn)
			animTo(rec.SelFace, 0, now, T.Buy.OwnedUnturn)
			if rec.Stamped then
				rec.Stamped = false
				self:_inkCall("Dry", rec.Button, T.Buy.OwnedDry.Time)
			end
			if gemsOwed then
				self:_fly(rec, "Gems", gems)
			end
			if coinsOwed then
				self:_fly(rec, "Coins", coins)
			end
		end
	end)
end

function Binder._stepPurchase(self: any, t: number)
	local p = self._purchase
	if p ~= nil and t - p.At > (T.Buy.PromptTimeout or 60) then
		self:Purchase(p.Key, "Cancelled", { Reason = "Timeout" })
	end
end

----------------------------------------------------------------------------------------------------------- M8
-- the page scrolls to the section (board 0.52 Cubic Out; touch 0.56), its header pops with its splat (I10), its prices
-- bump 50 ms apart; "+" (D44) starts the scroll 0.08 s after its press
function Binder.PointAt(self: any, section: any)
	if self._destroyed then
		return
	end
	local id = if section == "Packs" then "GemPacks" else section
	local sec = if type(id) == "string" then self._sections[id] else nil
	if sec == nil then
		return
	end
	if self._phase == "Opening" then
		self._pointPending = id -- after the open (the controller waits 0.7 s anyway)
		return
	end
	if self._phase ~= "Shown" then
		return
	end
	local t = self._t
	local touch = self:_touchMode()
	local start = if t - self._plusAt < 0.1 then math.max(t, self._plusAt + (T.Point.PlusDelay or 0.08)) else t
	local time = if touch then (T.Point.PageTouchLead or 0.56) else T.PageScroll.Point.Time
	local serial = self._introSerial
	self:_at(start, function()
		if self._introSerial == serial and self:_live() then
			self:_scrollSection(id, time, "Point", self._t)
		end
	end)
	self._lastSection = id
	self._pointSection = id
	local popAt = start + (if touch then (T.Point.PageTouchLead or 0.56) else (T.Point.PageLead or 0.50))
	self._pointAt = popAt
	self:_at(popAt, function()
		if self._introSerial ~= serial then
			return
		end
		self._headerPopAt[id] = self._t
		if sec.Header ~= nil then
			self:_inkCall("Point", sec.Header) -- I10 (its 2.2 s hold and dry are ShopInk's)
		end
	end)
	self:_note("Point:" .. id)
end

function Binder.PointAtPacks(self: any)
	self:PointAt("GemPacks")
end

-- CONTRACT §4.2: forwards to ShopLayout (a section id, "Top", "End", or a GuiObject); a section brings its reveal along
function Binder.ScrollTo(self: any, target: any, time: number?): any
	if type(target) == "string" and self._sections[target] ~= nil then
		self:_scrollSection(target, time or T.PageScroll.Section.Time, "Section", self._t)
		return nil
	end
	local ok, result = self:_layoutCall("ScrollTo", target, time)
	return if ok then result else nil
end
