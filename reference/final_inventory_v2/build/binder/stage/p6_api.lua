
------------------------------------------------------------------------------------------------
-- Entrances: M1 (a fresh open, page 1: D14) and M10 (back from the crate frame)
------------------------------------------------------------------------------------------------

function Binder._startOpen(self: any)
	local t = self._k.t
	self._moment = "Open"
	self._momentAt = t
	self._closing = false
	self._holdCounts = false
	self:_popHideNow()
	self:_sync("Open")
	-- D14: page 1 on every open
	self._target = 0
	self._pos:set(0)
	self._dragX = 0
	self._swipe = nil
	self:_layout()
	local O = PT().Open
	for _, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil then
			rec.S:set(1)
			rec.Hover, rec.Focus = false, false
			rec.Hov:set(0)
			rec.Lift:set(0)
			rec.Sel:set(0)
			rec.SelS:set(1)
			rec.SelOn = false
			rec.PressAt = -1e9
			rec.Dried = false
			local counted = rec.Count ~= nil and rec.Count.Visible
			if rec.Page == 0 then
				-- the shown page drops in slot by slot, 35 ms apart; each count splat stamps in as its card lands (I2)
				local d = Motion.start(O.CardFade, (rec.J or 0) + 1)
				rec.A:set(0)
				rec.DY:set(O.CardDrop.From)
				rec.A:to(1, O.CardFade, d - (O.CardFade.Delay or 0))
				rec.DY:to(0, O.CardDrop, d - (O.CardDrop.Delay or 0))
				rec.CntA:set(0)
				rec.CntS:set(O.CountPop.From)
				rec.CntA:to(1, O.CountFade, d + (O.CountFade.After or 0.10))
				rec.CntS:to(1, O.CountPop, d + (O.CountPop.After or 0.10))
				if rec.CountSplat ~= nil and counted then
					rec.CountSplat.Visible = false
					self:_inkDo("Stamp", rec.CountSplat, { Delay = d + (O.CountSplat.After or 0.08), Drops = 0 })
				end
			else
				-- the other pages wait at rest, out of view
				rec.A:set(1)
				rec.DY:set(0)
				rec.CntA:set(1)
				rec.CntS:set(1)
				if rec.CountSplat ~= nil then
					rec.CountSplat.Visible = counted
				end
			end
		end
	end
	-- coins, gems, BACK, the pager, the empty state
	for i, key in { "Coins", "Gems" } do
		local g = self._g[key]
		g.A:set(0)
		g.DY:set(O.CurDrop.From)
		g.A:to(1, O.CurFade, (O.CurFade.Stagger or 0.05) * (i - 1))
		g.DY:to(0, O.CurDrop, (O.CurDrop.Stagger or 0.05) * (i - 1))
	end
	local back = self._g.Back
	back.A:set(0)
	back.DX:set(O.BackSlide.From)
	back.A:to(1, O.BackFade)
	back.DX:to(0, O.BackSlide)
	local pager = self._g.Pager
	pager.A:set(0)
	pager.DY:set((O.PagerRise and O.PagerRise.From) or 18)
	pager.A:to(1, O.PagerFade or O.BackFade)
	pager.DY:to(0, O.PagerRise or O.BackSlide)
	local empty = self._g.Empty
	empty.On = false
	self:_emptyLook(true)
	self._boardS:set(1)
	-- the ring starts on page 1's first card (D27)
	if self._pad ~= nil and self._inputKind == "Gamepad" then
		local first = self:_call(self._pad, "Default")
		if first ~= nil then
			self:_call(self._pad, "Focus", first)
		end
	end
	self:_applyAll(true)
end

function Binder._startReturn(self: any, key: string)
	local t = self._k.t
	self._moment = "Return"
	self._momentAt = t
	self._closing = false
	self._dragX = 0
	self._swipe = nil
	-- the screen as it was: no drop-in, the pop-up at rest on that crate (D11 / D18); UiScreens' fade brings it in
	for _, rec in self._cards do
		if not rec.Leaving then
			rec.A:set(1)
			rec.DY:set(0)
			rec.S:set(1)
			rec.CntA:set(1)
			rec.CntS:set(1)
			if rec.CountSplat ~= nil and not rec.Dried and rec.Count ~= nil and rec.Count.Visible then
				rec.CountSplat.Visible = true
			end
		end
	end
	for _, name in { "Coins", "Gems", "Empty", "Pager" } do
		local g = self._g[name]
		g.A:set(if name == "Empty" and not g.On then 0 else 1)
		g.DY:set(0)
	end
	self._g.Back.A:set(1)
	self._g.Back.DX:set(0)
	local rec = self._cards[key]
	if rec ~= nil then
		if rec.Page ~= self:_curPage() then
			self:_goPage(rec.Page + 1, true)
		end
		self:_popOpenNow(key)
	end
	-- the board settles 0.985 -> 1 (position / scale only: the fade is UiScreens')
	self._boardS:set(T.Return.Scale.From)
	self._boardS:to(1, T.Return.Scale)
	-- +0.25: the counts roll, the buttons re-lay, a refund counts up (+0.10); a stack that ran out leaves (M11); +0.40
	-- the pager follows a page that opened (M20). Until then a SetState only updates the data.
	self._holdCounts = true
	self:_at(T.Return.CountsAt, function()
		self._holdCounts = false
		if self._moment ~= "Return" then
			return
		end
		self:_sync("Return")
	end)
	self:_at(PT().Count.ReturnAfter or 0.40, function()
		if self._moment == "Return" then
			self:_refreshPages(0)
		end
	end)
	self:_applyAll(true)
end

------------------------------------------------------------------------------------------------
-- The controller's API
------------------------------------------------------------------------------------------------

function Binder.PlayEntrance(self: any)
	if self._destroyed then
		return
	end
	if self._resetPending then
		self:_applyReset()
	end
	self._entered = true
	self._everShown = true
	self._entrance = { At = self._k.t, Punch = nil }
end

function Binder.PunchCount(self: any, itemId: string)
	if self._destroyed then
		return
	end
	local entrance = self._entrance
	if entrance ~= nil then
		entrance.Punch = keyIn(self._cards, itemId) or itemId -- the return (M10): the next Step plays it
		return
	end
	if self._entered then
		self:_sync("Live")
	end
end

function Binder.Throw(self: any, _itemId: string): number
	-- an opening was accepted: the crate frame takes over; the button keeps its splat
	self._sending = nil
	return 0
end

function Binder.Feedback(self: any, kind: string, itemId: string, text: string?)
	if self._destroyed then
		return
	end
	if kind == "OpenRefused" then
		local sending = self._sending
		local j = if sending ~= nil then sending.Button else self:_firstAmount()
		self._sending = nil
		self:_free(j, true)
		local b = if j ~= nil then self._openBtns[j] else nil
		if b ~= nil then
			self:_deny(b, text or "Couldn't open it. Try again.")
		elseif text ~= nil then
			self:_notice(text)
		end
	elseif kind == "UseRefused" then
		local use = self._use
		local j = if use ~= nil then use.Button else self:_firstAmount()
		self._use = nil
		self:_free(j, true)
		local b = if j ~= nil then self._openBtns[j] else nil
		if b ~= nil then
			self:_deny(b, text or "Couldn't use it. Try again.")
		elseif text ~= nil then
			self:_notice(text)
		end
	elseif kind == "Used" then
		local use = self._use
		if use == nil or (use.Id ~= itemId and "Use:" .. use.Id ~= itemId) then
			return
		end
		use.Done += 1
		if use.Done >= use.N then
			self._use = nil
			self:_free(use.Button, false)
			self:_usedNotice(use.Id, use.N)
		else
			-- the next call: at once for the first three, then 1.05 s apart (the server's burst of 3 at 1 / s)
			local now = self._k.t
			use.NextAt = if use.Sent >= 3 then math.max(now, use.LastAt + InventoryScreenPages.UseGap) else now
		end
	elseif kind == "Equipped" then
		local eq = self._equip
		if eq ~= nil and (itemId == nil or itemId == eq.Key or itemId == eq.Id) then
			-- the server said yes: the look stays; the state takes over as soon as it says the same
			eq.Confirmed = true
			self:_applyModel()
		end
	elseif kind == "EquipRefused" then
		local eq = self._equip
		if eq ~= nil and (itemId == nil or itemId == eq.Key or itemId == eq.Id) then
			self._equip = nil
			self:_applyModel()
			self:_rewords()
			self:_equipLook(true)
			local P = self._p
			local b = if P.Equip ~= nil then self._btn[P.Equip] else nil
			if b ~= nil and self._pop.Open and self._pop.Key == eq.Key then
				self:_deny(b, text or "Couldn't equip it. Try again.")
			elseif text ~= nil and self._pop.Open then
				self:_notice(text)
			end
		end
	elseif kind == "InspectRefused" then
		-- the try-out room could not open: INSPECT denies and says why (nothing to roll back)
		local P = self._p
		local b = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
		if b ~= nil and self._pop.Open then
			self:_deny(b, text or "Couldn't open the try-out room. Try again.")
		elseif text ~= nil and self._pop.Open then
			self:_notice(text)
		end
	elseif kind == "ShopRefused" then
		-- the Shop could not open there: "Soon!" on the button that asked
		local P = self._p
		local obj = if itemId == "Coins" then P.Coins.Plus elseif self._g.Empty.On and P.Shop ~= nil then P.Shop else P.Gems.Plus
		if obj ~= nil then
			self:_fxDo("Soon", obj)
		end
	end
end

function Binder._usedNotice(self: any, itemId: string, n: number)
	local item = self._stacks[itemId]
	if item == nil then
		return
	end
	if item.Boost ~= nil then
		self:_notice(item.Name .. " on: +" .. tostring((item.Minutes or 30) * n) .. " min")
	else
		self:_notice("Quest swapped for a new one")
	end
end

function Binder._firstAmount(self: any): number?
	for j, b in self._openBtns do
		if b.Shown then
			return j
		end
	end
	return nil
end

-- a card's pop-up by its key ("Crate:KoiCrate", "Skin:<SkinId>") or a stack's id ("KoiCrate"); its page shows first
function Binder.OpenCard(self: any, itemId: string): boolean
	if self._destroyed then
		return false
	end
	local key = keyIn(self._cards, itemId)
	local rec = if key ~= nil then self._cards[key] else nil
	if key == nil or rec == nil or rec.Gone or rec.Leaving then
		return false
	end
	if self._entrance ~= nil then
		-- PlayEntrance + OpenCard in one frame (back from the try-out room): the entrance comes back on this card's
		-- page with its pop-up at rest, as the return from the crate frame does (M10)
		self._entrance.Open = key
		return true
	end
	if self._pop.Open and self._pop.Key == key then
		return true
	end
	if self._pop.Open then
		self:_popHideNow()
	end
	if rec.Page ~= self:_curPage() then
		self:_goPage(rec.Page + 1, true)
	end
	return self:_popOpen(key, self._entered)
end

function Binder.CloseCard(self: any)
	if self._pop.Open then
		self:_closePop("Key")
	end
end

function Binder.IsCardOpen(self: any): boolean
	return self._pop.Open == true
end

function Binder.CardItem(self: any): string?
	return if self._pop.Open then self._pop.Key else nil
end

function Binder.SetTab(_self: any, _tab: any) end

-- Q / E, LB / RB (InputRouting -> LobbyController -> InventoryController:CycleTab): a page turn (M16, D13)
function Binder.CycleTab(self: any, direction: number)
	if self._destroyed or self._pop.Open or self._closing then
		return
	end
	self:_turn(if direction < 0 then -1 else 1, "key")
end

function Binder.TurnPage(self: any, direction: number): boolean
	if self._destroyed or self._pop.Open or self._closing then
		return false
	end
	return self:_turn(if direction < 0 then -1 else 1, "key")
end

function Binder.GoPage(self: any, page: number, now: boolean?): boolean
	if self._destroyed then
		return false
	end
	return self:_goPage(page, now)
end

function Binder.Page(self: any): number
	return self:_curPage() + 1
end

function Binder.PageCount(self: any): number
	return self:_pageCount()
end

function Binder.Refit(self: any)
	if self._destroyed then
		return
	end
	self:_layout()
	self:_applyAll(true)
end

function Binder.SetDevice(self: any, device: string?)
	self._device = if device == "Mouse" or device == "Gamepad" or device == "Touch" then device else nil
	if self._device ~= nil then
		self:_setInput(self._device)
	else
		local game_ = self:_gameDevice()
		if game_ ~= nil then
			self:_setInput(INPUT_OF[game_])
		end
	end
	self:Refit()
end

-- test hook (specs, previews): lay out as if the screen were `size` GUI px (nil = the gui's own size)
function Binder.SetViewport(self: any, size: Vector2?)
	self._viewportOverride = if typeof(size) == "Vector2" and size.X > 1 and size.Y > 1 then size else nil
	self:Refit()
end

function Binder.GetDefault(self: any): GuiObject?
	local P = self._p
	if self._pop.Open then
		for _, b in self._openBtns do
			if b.Shown then
				return b.Obj
			end
		end
		local equip = if P.Equip ~= nil then self._btn[P.Equip] else nil
		local inspect = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
		if equip ~= nil and equip.Shown and not equip.IsDark then
			return equip.Obj
		elseif inspect ~= nil and inspect.Shown then
			return inspect.Obj
		end
		return P.Close
	end
	if self._pad ~= nil then
		local d = self:_call(self._pad, "Default")
		if d ~= nil then
			return d
		end
	end
	local cards = self:_pageCards(self:_curPage())
	if cards[1] ~= nil then
		return cards[1].Btn
	end
	if P.Shop ~= nil and self._g.Empty.On then
		return P.Shop
	end
	return P.Back
end

function Binder.Reset(self: any)
	if self._destroyed then
		return
	end
	-- the screen is going away (UiScreens' fade-out has just started): keep the look until it is over
	self._entered = false
	self._entrance = nil
	self._resetPending = true
	if not self:_shown() or not self:_fadeRunning() then
		self:_applyReset()
	end
end

-- after the fade-out: the request waits end, every look back at rest, the pop-up kept on its card for the return
function Binder._applyReset(self: any)
	self._resetPending = false
	table.clear(self._after)
	self._holdCounts = false
	self._closing = false
	self._sending = nil
	self._use = nil
	for j in self._openBtns do
		self:_free(j, true)
	end
	self:_inkDo("Clear")
	self:_fxDo("Clear")
	self._swipe = nil
	self._dragX = 0
	self._pos:set(self._target)
	local pop = self._pop
	if pop.Closing then
		self:_popHideNow()
	end
	for _, rec in self._cards do
		rec.Hover, rec.Focus = false, false
		rec.PressAt = -1e9
		rec.Hov:set(0)
		rec.Lift:set(0)
		local keep = pop.Open and pop.Key == rec.Key
		rec.SelOn = keep
		rec.Sel:set(if keep then 1 else 0)
		rec.SelS:set(1)
		rec.RollSeq += 1
		rec.Roll:set(0)
		if rec.LabelA ~= nil then
			setText(rec.LabelA, countText(rec.Shown or 0))
		end
		if rec.LabelB ~= nil then
			setText(rec.LabelB, "")
		end
		if rec.Leaving then
			self._cards[rec.Key] = nil
			self:_liveOff(rec)
			rec.Btn:Destroy()
		else
			rec.A:set(1)
			rec.DY:set(0)
			rec.S:set(1)
			rec.CntA:set(1)
			rec.CntS:set(1)
		end
	end
	for _, b in self._btn do
		b.Hover, b.Focus = false, false
		b.PressAt = -1e9
		b.Sel:set(0)
		b.Hov:set(0)
		if b.Kind == "Arrow" then
			b.Light:set(0)
		end
	end
	if pop.Open then
		-- back to the card's view at rest (the return shows its count roll there)
		pop.ListOn = false
		pop.PreviewUntil = nil
		pop.PreviewS:set(1)
		pop.Show:set(1)
		pop.ArtS:set(1)
		pop.ArtA:set(1)
		pop.TitleA:set(1)
		pop.OwnedA:set(1)
		pop.TitleDY:set(0)
		pop.OwnedDY:set(0)
		pop.A:set(1)
		pop.S:set(1)
		pop.DX:set(0)
		pop.DY:set(0)
		for _, r in pop.Rows do
			r.A:set(0)
		end
		for _, b in self._btn do
			if b.Kind == "Open" or b.Kind == "Inspect" or b.Kind == "Equip" or b.Kind == "Contents" then
				b.A:set(if b.Shown then 1 else 0)
				b.S:set(1)
			end
		end
		self:_popLive(self:_popCard())
	end
	pop.NoticeA:set(0)
	pop.NoticeUntil = -1e9
	local pager = self._g.Pager
	pager.A:set(1)
	pager.DY:set(0)
	self._roll.Seq += 1
	self._roll.R:set(0)
	setText(self._p.PageA, self._roll.Text)
	if self._p.PageB ~= nil then
		setText(self._p.PageB, "")
	end
	self._boardS:set(1)
	self._moment = "Rest"
	if self._pad ~= nil then
		self:_call(self._pad, "Focus", nil)
	end
	self:_applyAll(true)
end

------------------------------------------------------------------------------------------------
-- Step: the clock, scheduled moments, then every look
------------------------------------------------------------------------------------------------

function Binder.Step(self: any, dt: number)
	if self._destroyed then
		return
	end
	local d = if type(dt) == "number" and dt == dt then math.clamp(dt, 0, 0.25) else 0
	local clock = self._k
	clock.t += d
	local t = clock.t
	if self._needLayout then
		self:_layout()
	end
	-- an armed entrance plays now: M10 when PunchCount came with it, else M1
	local entrance = self._entrance
	if entrance ~= nil then
		self._entrance = nil
		local punch = entrance.Punch or entrance.Open
		if punch ~= nil and self._cards[punch] ~= nil then
			self:_startReturn(punch)
		else
			self:_startOpen()
		end
	end
	for v in clock.live do
		if not v:step(t) then
			clock.live[v] = nil
		end
	end
	-- scheduled moments (in order)
	if #self._after > 0 then
		local due = {}
		local keep = {}
		for _, a in self._after do
			if t >= a.At then
				table.insert(due, a)
			else
				table.insert(keep, a)
			end
		end
		if #due > 0 then
			self._after = keep
			table.sort(due, function(x: any, y: any): boolean
				return x.At < y.At
			end)
			for _, a in due do
				local ok, err = pcall(a.Fn)
				if not ok then
					warnOnce("after:" .. tostring(err), "a scheduled moment failed: " .. tostring(err))
				end
			end
		end
	end
	-- requests: the Open spinner times out; a USE chain sends its next call
	local sending = self._sending
	if sending ~= nil and t - sending.At > T.OpenN.Timeout then
		self._sending = nil
		self:_free(sending.Button, false)
	end
	local use = self._use
	if use ~= nil then
		if use.NextAt ~= nil and t >= use.NextAt then
			use.NextAt = nil
			local item = self._stacks[use.Id]
			if item ~= nil and item.Count > 0 then
				use.Sent += 1
				use.LastAt = t
				use.At = t
				safeCall(self._actions.Use, use.Id, nil)
			else
				self._use = nil
				self:_free(use.Button, false)
			end
		elseif use.NextAt == nil and t - use.At > T.OpenN.Timeout then
			self._use = nil
			self:_free(use.Button, false)
		end
	end
	-- an EQUIP that never got its answer: the state decides again
	local eq = self._equip
	if eq ~= nil and t - eq.At > InventoryScreenPages.EquipWait then
		self._equip = nil
		self:_applyModel()
		self:_rewords()
		self:_equipLook(true)
	end
	-- the notice line fades after its time; a closed pop-up hides; PREVIEW ends
	local pop = self._pop
	if pop.NoticeUntil > 0 and t >= pop.NoticeUntil and pop.NoticeA.B > 0 then
		pop.NoticeA:to(0, T.Close.Fade)
		pop.NoticeUntil = -1e9
	end
	if pop.HidesAt ~= nil and t >= pop.HidesAt then
		pop.HidesAt = nil
		pop.Closing = false
		if not pop.Open then
			self._p.Popup.Visible = false
			pop.Key = nil
			self:_popLive(nil)
		end
	end
	if pop.PreviewUntil ~= nil and t >= pop.PreviewUntil then
		pop.PreviewUntil = nil
		if pop.Open then
			self:_popLive(self:_popCard())
		end
		local inspect = if self._p.Inspect ~= nil then self._btn[self._p.Inspect] else nil
		if inspect ~= nil then
			self:_btnLook(inspect)
		end
	end
	self:_updateLive()
	self:_checkShine()
	-- a fade that just ended may have written back old values: everything once more
	local fading = self:_fadeRunning()
	local force = self._fading and not fading
	self._fading = fading
	self:_applyAll(force)
	self:_stepTitles(d)
	self:_fxDo("Step", d)
	if self._pad ~= nil then
		self:_call(self._pad, "Step", d)
	end
	self:_inkDo("Step", d)
end

-- titles draw only while their card shows (D23), their pop-up's while it shows
function Binder._stepTitles(self: any, d: number)
	local t = self._k.t
	for _, rec in self._cards do
		local live = rec.Live
		if live ~= nil and live.Kind == "Title" and live.Obj ~= nil then
			local vis = rec.Btn.Visible and rec.Alpha > 0.5
			pcall(live.Obj.Step, live.Obj, if vis then t - live.Born else -1, d, if vis then "Full" else "Off")
		end
	end
	local pl = self._pop.Live
	if pl ~= nil and pl.Kind == "Title" and pl.Obj ~= nil then
		local vis = self._p.Popup.Visible and self._pop.A.V > 0.3
		pcall(pl.Obj.Step, pl.Obj, if vis then t - pl.Born else -1, d, if vis then "Full" else "Off")
	end
end

-- writes every look of the current values (`force`: every transparency too, not just the changed ones)
function Binder._applyAll(self: any, force: boolean?)
	local t = self._k.t
	local P = self._p
	local geo = self._geo
	if geo == nil then
		return
	end
	local W, H = geo.W, geo.H
	local bs = (geo.BoardScale or 1) * self._boardS.V
	setProp(P.Board, "Size", UDim2.fromScale(bs, bs))
	-- a forced re-write waits while UiScreens fades the screen (it would flash full strength for a frame)
	if force and self:_fadeRunning() then
		force = false
		self._fading = true
	end
	self:_applyCards(t, force)
	self:_applyWells(force)
	-- BACK, coins, gems, the empty state (M1)
	local back = self._g.Back
	local backRest = rest(self, P.Back)
	local leftW = if self._leftBox ~= nil then math.max(self._leftBox.W, 1) else W
	setProp(P.Back, "Position", backRest.P + UDim2.fromScale(back.DX.V / leftW, 0))
	fade(self._backParts, back.A.V, force)
	self:_applyButton(back, t, 1, force)
	local rightH = if self._rightBox ~= nil then math.max(self._rightBox.H, 1) else H
	for _, key in { "Coins", "Gems" } do
		local g = self._g[key]
		local r = rest(self, g.Frame)
		setProp(g.Frame, "Position", r.P + UDim2.fromScale(0, g.DY.V / rightH))
		fade(g.Parts, g.A.V, force)
	end
	for _, b in self._btn do
		if b.Kind == "Plus" or b.Kind == "Shop" then
			self:_applyButton(b, t, 1, force)
		end
	end
	local empty = self._g.Empty
	setVisible(P.Empty, empty.On or empty.A.V > 0.001)
	if P.Empty.Visible then
		local r = rest(self, P.Empty)
		setProp(P.Empty, "Position", r.P + UDim2.fromScale(0, empty.DY.V / H))
		fade(empty.Parts, empty.A.V, force)
	end
	self:_applyPager(t, force)
	self:_applyPop(t, force)
end

function Binder._applyCards(self: any, t: number, force: boolean?)
	local geo = self._geo
	local W, H = geo.W, geo.H
	local pitch = geo.Pitch
	local cw, ch = geo.CW, geo.CH
	local px = self:_px()
	local shine = PT().Shine
	local grow = (PT().Hover.Grow.Peak or 1.04) - 1
	local liftTo = PT().Hover.Lift.To or -8
	for _, rec in self._cards do
		local cx = self:_relOf(rec.Page) * pitch + rec.X.V
		local cy = rec.Y.V + rec.DY.V
		rec.LastX = cx -- where it shows (a re-flow across pages starts from here)
		local f = self:_fadeX(cx + cw / 2)
		local a = clamp01(rec.A.V) * f
		rec.Fade = f
		rec.Alpha = a
		local vis = a > 0.002
		setVisible(rec.Btn, vis)
		if vis then
			setProp(rec.Btn, "Position", UDim2.fromScale((cx + cw / 2) / W, (cy + ch / 2) / H))
			setProp(rec.Btn, "Size", UDim2.fromScale(cw / W, ch / H))
			local s = rec.S.V * (1 + grow * rec.Hov.V) * pressScale(t - rec.PressAt, T.Press.CardTo)
			if rec.Pose ~= nil then
				setProp(rec.Pose, "Scale", math.max(0, s))
			end
			local lift = UDim2.fromScale(0, liftTo * rec.Lift.V / CARD_H)
			if rec.Item ~= nil and rec.ItemRest ~= nil then
				setProp(rec.Item, "Position", rec.ItemRest + lift)
			end
			if rec.Wide ~= nil and rec.WideRest ~= nil then
				setProp(rec.Wide, "Position", rec.WideRest + lift)
			end
			fade(rec.BodyParts, a, force)
			-- the Selected picture (M2: it pops up)
			if rec.Selected ~= nil then
				local sv = clamp01(rec.Sel.V)
				setVisible(rec.Selected, sv > 0.001)
				if sv > 0.001 then
					setProp(rec.Selected, "ImageTransparency", 1 - sv * a)
					if rec.SelPose ~= nil then
						setProp(rec.SelPose, "Scale", math.max(0, rec.SelS.V))
					end
				end
			end
			-- the count (D5): its two labels roll (E6), its splat bumps (M12)
			if rec.Count ~= nil and rec.Count.Visible then
				local ca = a * clamp01(rec.CntA.V)
				local r = clamp01(rec.Roll.V)
				fade(rec.LabelParts, ca * (1 - r), force)
				fade(rec.LabelBParts, ca * r, force)
				if rec.LabelA ~= nil and rec.LabelARest ~= nil then
					setProp(rec.LabelA, "Position", rec.LabelARest - UDim2.fromScale(0, r * CARD_ROLL))
				end
				if rec.LabelB ~= nil and rec.LabelBRest ~= nil then
					setProp(rec.LabelB, "Position", rec.LabelBRest + UDim2.fromScale(0, (1 - r) * CARD_ROLL))
				end
				if rec.Clip ~= nil and rec.ClipRest ~= nil then
					local cs = rec.CntS.V
					local cr = rec.ClipRest
					setProp(rec.Clip, "Size", UDim2.new(cr.X.Scale * cs, cr.X.Offset * cs, cr.Y.Scale * cs, cr.Y.Offset * cs))
				end
				if not rec.Dried then
					fade(rec.SplatParts, a, force)
				end
				if rec.CountSplat ~= nil and rec.SplatRest ~= nil then
					local b = 1 + popAt(T.Arrive.Bump, t - rec.BumpAt)
					local sr = rec.SplatRest
					setProp(rec.CountSplat, "Size", UDim2.new(sr.X.Scale * b, sr.X.Offset * b, sr.Y.Scale * b, sr.Y.Offset * b))
				end
			end
			-- the shine band (M21 once for a NEW card, M22 every 2 s on a Legendary card)
			if rec.Band ~= nil then
				local since: number? = nil
				local once = t - rec.ShineAt
				if once >= 0 and once < (shine.Time or 0.8) then
					since = once
				elseif rec.Rarity == "Legendary" then
					since = t + rec.Phase
				end
				local on = since ~= nil and a > 0.01
				pcall(CardShine.step, rec.Band, since or 0, on)
				if on then
					setProp(rec.Band, "BackgroundTransparency", 1 - (shine.Alpha or 0.9) * a)
				end
			end
			-- the live art fades with its card (a title shows from half way, D23)
			local live = rec.Live
			if live ~= nil then
				if live.Kind == "Skin" and live.Obj ~= nil then
					setProp(live.Obj, "ImageTransparency", 1 - a)
				elseif live.Kind == "Title" and live.Fit ~= nil then
					setProp(live.Fit, "Scale", geo.K * (if px > 0 then px else 1))
				end
			end
		end
	end
end

function Binder._applyWells(self: any, force: boolean?)
	local geo = self._geo
	local W, H = geo.W, geo.H
	for p, list in self._wells do
		local on = p < self._wellPages
		local rel = if on then self:_relOf(p) else 0
		for _, w in list do
			local f = 0
			local x = 0
			if on then
				x = rel * geo.Pitch + w.X
				f = self:_fadeX(x + geo.CW / 2)
			end
			local vis = f > 0.003
			setVisible(w.Obj, vis)
			if vis then
				setProp(w.Obj, "Position", UDim2.fromScale((x + geo.CW / 2) / W, (w.Y + geo.CH / 2) / H))
				fade(w.Parts, f, force)
			end
		end
	end
end

-- the pager (D7-D9): its parts at their 35 % look; an arrow lights to full + 6 % (hover, a key turn), pops in / out
-- (M20); the count rolls (E6); the pill bumps when the number of pages changes
function Binder._applyPager(self: any, t: number, force: boolean?)
	local P = self._p
	local g = self._g.Pager
	local pr = rest(self, P.Pager)
	setProp(P.Pager, "Position", pr.P + UDim2.fromScale(0, g.DY.V / self._geo.H))
	local a = clamp01(g.A.V)
	local grow = (PT().Arrow.Hover.Peak or 1.06) - 1
	for _, ar in self._arrows do
		local aa = a * clamp01(ar.A.V)
		local on = aa > 0.001
		setVisible(ar.Obj, on)
		if on then
			local light = math.max(clamp01(ar.Hov.V), clamp01(ar.Light.V))
			local s = ar.Pop.V * (1 + grow * light) * pressScale(t - ar.PressAt, T.Press.Down.To or 0.94)
			if ar.Pose ~= nil then
				setProp(ar.Pose, "Scale", math.max(0, s))
			end
			fadeLit(ar.Parts, aa, light, force)
			if ar.Glyph ~= nil then
				fade(ar.GlyphParts, aa, force)
			end
		end
	end
	setProp(self._countPose, "Scale", 1 + popAt(PT().Count.PillBump, t - self._pillBumpAt))
	fade(self._pillParts, a, force)
	local roll = self._roll
	local r = clamp01(roll.R.V)
	local ra = rest(self, P.PageA)
	setProp(P.PageA, "Position", ra.P - UDim2.fromScale(0, roll.Dir * r * PILL_ROLL))
	fade(self._pageAParts, a * (1 - r), force)
	if P.PageB ~= nil then
		local rb = rest(self, P.PageB)
		setProp(P.PageB, "Position", rb.P + UDim2.fromScale(0, roll.Dir * (1 - r) * PILL_ROLL))
		fade(self._pageBParts, a * r, force)
	end
end

-- a button's scale (press x hover grow x its own pop), turn and halftone (M3, M6); EQUIPPED's dark look (M19)
function Binder._applyButton(self: any, b: any, t: number, popA: number, force: boolean?)
	local s = b.S.V * (1 + 0.05 * b.Hov.V) * pressScale(t - b.PressAt, T.Press.Down.To or 0.94)
	if b.Pose ~= nil then
		setProp(b.Pose, "Scale", math.max(0, s))
	end
	local kind = b.Kind
	if kind == "Contents" or kind == "Open" or kind == "Inspect" or kind == "Equip" then
		local dark = if kind == "Equip" then clamp01(b.Dark.V) elseif b.IsDark then 1 else 0
		local turn = (T.Select.Turn.To or -2) * b.Sel.V * (1 - dark)
		setProp(b.Obj, "Rotation", turn)
		if b.Texture ~= nil then
			local on = switch("Textures", Motion.Textures ~= false)
			local v = if on then 1 - 0.25 * clamp01(b.Sel.V) * (1 - dark) * clamp01(popA * b.A.V) else 1
			setProp(b.Texture, "ImageTransparency", v)
		end
		if kind == "Open" and b.Art ~= nil and b.DarkApplied ~= b.IsDark then
			b.DarkApplied = b.IsDark
			b.Art.ImageColor3 = if b.IsDark then C.Owned else (b.ArtColor or b.Color)
		elseif kind == "Equip" then
			if b.Art ~= nil and b.ArtColor ~= nil then
				setProp(b.Art, "ImageColor3", b.ArtColor:Lerp(pc("Equipped", Color3.fromHex("2e2e2e")), dark))
			end
			if b.Label ~= nil and b.LabelColor ~= nil then
				setProp(b.Label, "TextColor3", b.LabelColor:Lerp(EQUIPPED_TEXT, dark))
			end
		end
	end
end

-- places `obj` at a box only when the box differs from the one this binder wrote last (not the live value), so an
-- effect that offsets it meanwhile (InventoryFx's Deny shake) is not undone every frame
function Binder._placeOwn(self: any, obj: any, b: any, pw: number, ph: number, force: boolean?)
	local pos, size = udim(b, pw, ph)
	local last = self._own[obj]
	if force or last == nil or last[1] ~= pos or last[2] ~= size then
		self._own[obj] = { pos, size }
		obj.Position = pos
		obj.Size = size
	end
end

function Binder._applyPop(self: any, t: number, force: boolean?)
	local P = self._p
	local pop = self._pop
	local geo = self._geo
	local visible = pop.Open or pop.Closing
	setVisible(P.Popup, visible)
	setVisible(self._catcher, pop.Open)
	if not visible then
		return
	end
	local W, H = geo.W, geo.H
	local popRest = rest(self, P.Popup)
	setProp(P.Popup, "Position", popRest.P + UDim2.fromScale(pop.DX.V / W, pop.DY.V / H))
	if P.PopPose ~= nil then
		setProp(P.PopPose, "Scale", math.max(0, pop.S.V))
	end
	local a = pop.A.V
	local pw, ph = self._popPx.X, self._popPx.Y
	local k = self._boxK
	fade(self._popBody, a, force)
	local stack = pop.Kind == "Crate" or pop.Kind == "Use"
	local show = clamp01(pop.Show.V)
	local tr = rest(self, P.Title)
	setProp(P.Title, "Position", tr.P + UDim2.fromScale(0, pop.TitleDY.V * k / ph))
	fade(self._popTitle, a * pop.TitleA.V, force)
	-- the count (stacks) or the rarity line (skins, titles) rides the count line's motion
	setVisible(P.Owned, stack)
	if stack then
		local orr = rest(self, P.Owned)
		setProp(P.Owned, "Position", orr.P + UDim2.fromScale(0, (pop.OwnedDY.V * k + OWNED_DROP) / ph))
		local ownedPop = 1 + popAt(pop.OwnedPopSpec or T.Return.OwnedPop, t - pop.OwnedPopAt)
		setProp(P.Owned, "Size", UDim2.new(orr.S.X.Scale * ownedPop, orr.S.X.Offset, orr.S.Y.Scale * ownedPop, orr.S.Y.Offset))
		fade(self._popOwnedParts, a * pop.OwnedA.V * show, force)
	end
	if P.Rarity ~= nil then
		setVisible(P.Rarity, not stack)
		if not stack then
			local rr = rest(self, P.Rarity)
			setProp(P.Rarity, "Position", rr.P + UDim2.fromScale(0, pop.OwnedDY.V * k / ph))
			fade(self._popRarity, a * pop.OwnedA.V, force)
		end
	end
	-- the picture: a stack's (drawn to end above its count) or the live art (a skin's gun, a title)
	setVisible(P.Art, stack)
	if stack then
		local ar = rest(self, P.Art)
		local fit = pop.ArtFit or 1
		local artS = pop.ArtS.V * fit
		setProp(P.Art, "Size", UDim2.new(ar.S.X.Scale * artS, ar.S.X.Offset, ar.S.Y.Scale * artS, ar.S.Y.Offset))
		setProp(P.Art, "Position", ar.P - UDim2.new(0, 0, ar.S.Y.Scale * (1 - fit) / 2, ar.S.Y.Offset * (1 - fit) / 2))
		fade(self._popArt, a * pop.ArtA.V * show, force)
	end
	if P.ArtView ~= nil then
		setVisible(P.ArtView, not stack)
		if not stack then
			local avr = rest(self, P.ArtView)
			local s = pop.ArtS.V
			setProp(P.ArtView, "Size", UDim2.new(avr.S.X.Scale * s, avr.S.X.Offset, avr.S.Y.Scale * s, avr.S.Y.Offset))
			local live = pop.Live
			if live ~= nil then
				local la = clamp01(a * pop.ArtA.V)
				if live.Kind == "Skin" and live.Obj ~= nil then
					setProp(live.Obj, "ImageTransparency", 1 - la)
				elseif live.Kind == "Title" and live.Fit ~= nil then
					local px = self:_px()
					local base = (self._popK or 1) * (if px > 0 then px else 1)
					local pv = if pop.PreviewUntil ~= nil then (PT().Preview.Scale or 1.3) * pop.PreviewS.V else 1
					setProp(live.Fit, "Scale", base * pv)
				end
			end
		end
	end
	-- the odds list (Pages.Contents = true only)
	local listOn = false
	for j, row in P.Rows do
		local r = pop.Rows[j]
		local rowA = if r ~= nil and r.Used then r.A.V else 0
		if rowA > 0.001 then
			listOn = true
		end
		setVisible(row, rowA > 0.001)
		if rowA > 0.001 then
			local rr = rest(self, row)
			setProp(row, "Position", rr.P + UDim2.fromScale(0, r.DY.V * k / ph))
			local fill = find(row, "Track.Fill")
			if fill ~= nil then
				local share = r.Share * clamp01(r.Fill.V)
				local fr = rest(self, fill)
				setProp(fill, "Size", UDim2.new(share, 0, fr.S.Y.Scale, fr.S.Y.Offset))
				setProp(fill, "Position", UDim2.new(share / 2, 0, fr.P.Y.Scale, fr.P.Y.Offset))
			end
		end
		fade(self._popRows[j], a * rowA, force)
	end
	if P.List ~= nil then
		setVisible(P.List, listOn)
	end
	-- the row (Box px from popupRow, x the Box's scale in the frame)
	local function placeRowBox(obj: any, x: number, box: any, s: number?)
		local sc = s or 1
		local w, h = box.W * k * sc, box.H * k * sc
		local cx = self._boxOff.X + (x + box.W / 2) * k
		local cy = self._boxOff.Y + (box.Y + box.H / 2) * k
		self:_placeOwn(obj, bx(cx - w / 2, cy - h / 2, w, h), pw, ph, force)
	end
	local row = pop.Row
	local contents = if P.Contents ~= nil then self._btn[P.Contents] else nil
	if contents ~= nil then
		if contents.Shown and row ~= nil and row.Contents ~= nil then
			placeRowBox(P.Contents, contents.X.V, row.Contents)
		end
		setVisible(P.Contents, contents.Shown or contents.A.V > 0.001)
		fade(contents.Body, a * contents.A.V, force)
		fade(contents.LabelParts, a * contents.A.V, force)
		self:_applyButton(contents, t, a, force)
	end
	-- a boost's description where CONTENTS was (D3), 64 px before its amounts; it pops in (0.8 -> 1)
	local isDesc = pop.Kind == "Use"
	setVisible(P.Desc, isDesc and pop.DescA.V > 0.001)
	if isDesc then
		local box = if row ~= nil then row.Desc else nil
		if box ~= nil then
			placeRowBox(P.Desc, box.X, box, math.max(0, pop.DescS.V))
		end
		fade(self._popDesc, a * pop.DescA.V, force)
	end
	for _, b in self._btn do
		if b.Kind == "Open" or b.Kind == "Inspect" or b.Kind == "Equip" then
			local on = b.Shown or b.A.V > 0.001
			setVisible(b.Obj, on)
			if on then
				local box = b.Box
				if box ~= nil then
					placeRowBox(b.Obj, b.X.V, box)
				end
				fade(b.Body, a * b.A.V, force)
				if not b.Wait then
					fade(b.LabelParts, a * b.A.V, force)
				end
				self:_applyButton(b, t, a, force)
			end
		end
	end
	self:_applyButton(self._btn[P.Close], t, a, force)
	if P.Notice ~= nil then
		setVisible(P.Notice, pop.NoticeA.V > 0.001)
		fade(self._popNotice, a * pop.NoticeA.V, force)
	end
end

------------------------------------------------------------------------------------------------
-- Geometry lookups
------------------------------------------------------------------------------------------------

-- a card's centre in canvas px (with the strip, its slide and its drop)
function Binder._cardCentre(self: any, rec: any): Vector2
	local geo = self._geo
	local x = self:_relOf(rec.Page) * geo.Pitch + rec.X.V + geo.CW / 2
	local y = rec.Y.V + rec.DY.V + geo.CH / 2
	return Vector2.new(x, y)
end

------------------------------------------------------------------------------------------------
-- Test hooks (specs, previews): exactly what a click / a hover / the wheel / a finger does; false for a hidden or
-- unusable part
------------------------------------------------------------------------------------------------

function Binder._press(self: any, name: string): boolean
	local P = self._p
	local pop = self._pop
	if string.sub(name, 1, 5) == "Card_" then
		local rec = self._cards[string.sub(name, 6)]
		if rec == nil or rec.Leaving or rec.Gone or pop.Open or rec.Fade < 0.5 or not rec.Btn.Visible then
			return false
		end
		self:_cardClick(rec)
		return pop.Open
	elseif name == "Contents" then
		return self:_contents()
	elseif string.sub(name, 1, 4) == "Open" then
		local j = tonumber(string.sub(name, 5))
		if j == nil or self._openBtns[j] == nil then
			return false
		end
		return self:_amount(j)
	elseif name == "Inspect" then
		return self:_inspectPress()
	elseif name == "Equip" then
		return self:_equipPress()
	elseif name == "Close" then
		if not pop.Open then
			return false
		end
		self:_closePop("X")
		return true
	elseif name == "Outside" then
		if not pop.Open then
			return false
		end
		self:_closePop("Outside")
		return true
	elseif name == "Back" then
		if pop.Open then
			return false -- the catcher covers it: a tap there is "Outside"
		end
		return self:_back()
	elseif name == "CoinsPlus" or name == "GemsPlus" then
		local cur = if name == "CoinsPlus" then P.Coins else P.Gems
		local b = if cur.Plus ~= nil then self._btn[cur.Plus] else nil
		if b == nil or pop.Open then
			return false
		end
		return self:_shopPress(b, if name == "CoinsPlus" then "Coins" else "Gems")
	elseif name == "Shop" then
		local b = if P.Shop ~= nil then self._btn[P.Shop] else nil
		if b == nil or not self._g.Empty.On or pop.Open then
			return false
		end
		return self:_shopPress(b, "Gems")
	elseif name == "Prev" or name == "Next" then
		return self:_arrowClick(if name == "Next" then 1 else -1)
	end
	return false
end

function Binder._hover(self: any, name: string, on: boolean): boolean
	local P = self._p
	if string.sub(name, 1, 5) == "Card_" then
		local rec = self._cards[string.sub(name, 6)]
		if rec == nil or rec.Leaving or not rec.Btn.Visible then
			return false
		end
		rec.Hover = on
		self:_cardLook(rec)
		return true
	end
	local obj = if name == "Contents" then P.Contents
		elseif string.sub(name, 1, 4) == "Open" then P.Open[tonumber(string.sub(name, 5)) or 0]
		elseif name == "Inspect" then P.Inspect
		elseif name == "Equip" then P.Equip
		elseif name == "Close" then P.Close
		elseif name == "Back" then P.Back
		elseif name == "CoinsPlus" then P.Coins.Plus
		elseif name == "GemsPlus" then P.Gems.Plus
		elseif name == "Shop" then P.Shop
		elseif name == "Prev" then P.Prev
		elseif name == "Next" then P.Next
		else nil
	local b = if obj ~= nil then self._btn[obj] else nil
	if b == nil then
		return false
	end
	local inRow = b.Kind == "Open" or b.Kind == "Contents" or b.Kind == "Inspect" or b.Kind == "Equip"
	if inRow and not (self._pop.Open and b.Shown) then
		return false
	end
	if b.Kind == "Arrow" and not b.On then
		return false
	end
	b.Hover = on
	self:_btnLook(b)
	return true
end

-- a finger `dx` canvas px from where it went down (M18); false when there is nothing to swipe
function Binder._drag(self: any, dx: number): boolean
	if not self:_canSwipe() then
		return false
	end
	if self._swipe == nil then
		self._swipe = { Hook = true, Dragging = true, Samples = {} }
	end
	self._swipe.Dragging = true
	self:_dragTo(dx)
	return true
end
-- the finger lets go at `vx` canvas px / s: the direction turned (0 = sprang back)
function Binder._release(self: any, vx: number?): number
	if self._swipe == nil then
		return 0
	end
	self._swipe = nil
	local dir = self:_releaseDrag(tonumber(vx) or 0)
	self._dragUntil = self._k.t + 0.15
	return dir
end

------------------------------------------------------------------------------------------------
-- Inspect / Destroy
------------------------------------------------------------------------------------------------

local function boxOf(b: any): any
	if b == nil then
		return nil
	end
	return { X = b.X, Y = b.Y, W = b.W, H = b.H }
end

function Binder.Inspect(self: any): { [string]: any }
	local P = self._p
	local pop = self._pop
	local geo = self._geo
	local cards = {}
	for i, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil then
			local cx = self:_relOf(rec.Page) * geo.Pitch + rec.X.V
			table.insert(cards, {
				Key = key,
				Kind = rec.Data.Kind,
				Id = rec.Data.Id,
				Count = if rec.LabelA ~= nil then rec.LabelA.Text else nil,
				CountShown = rec.Count ~= nil and rec.Count.Visible,
				Shown = rec.Shown,
				Rarity = rec.Rarity,
				Name = if rec.NameL ~= nil then rec.NameL.Text else nil,
				Subtitle = if rec.SubL ~= nil then rec.SubL.Text else nil,
				SubtitleShown = rec.SubL ~= nil and rec.SubL.Visible,
				Equipped = rec.Data.Equipped == true,
				New = rec.Data.New == true,
				Page = rec.Page + 1,
				Slot = i - 1,
				Place = rec.J,
				Box = { X = cx, Y = rec.Y.V + rec.DY.V, W = geo.CW, H = geo.CH },
				Fade = rec.Fade,
				Alpha = rec.Alpha,
				Visible = rec.Btn.Visible,
				Scale = if rec.Pose ~= nil then rec.Pose.Scale else nil,
				Selected = rec.SelOn == true,
				SelectScale = rec.SelS.V,
				SelectAlpha = rec.Sel.V,
				Live = if rec.Live ~= nil then rec.Live.Kind else nil,
				Shining = rec.Band ~= nil and rec.Band.Visible,
				ShineAt = rec.ShineAt,
				Body = if rec.Body ~= nil then rec.Body.Image else nil,
				Gone = rec.Gone,
			})
		end
	end
	local leaving = 0
	for _, rec in self._cards do
		if rec.Leaving then
			leaving += 1
		end
	end
	local wellsShown = 0
	for _, list in self._wells do
		for _, w in list do
			if w.Obj.Visible then
				wellsShown += 1
			end
		end
	end
	local amounts = {}
	for _, b in self._openBtns do
		if b.Shown then
			table.insert(amounts, {
				Text = if b.Label ~= nil then b.Label.Text else "",
				Amount = b.Amount,
				Dark = b.IsDark,
				Selected = b.Sel.B > 0.5,
				Waiting = b.Wait,
				X = b.X.B,
				W = if b.Box ~= nil then b.Box.W else nil,
			})
		end
	end
	local buttons = {}
	for _, obj in { P.Contents, P.Inspect, P.Equip, P.Open[1], P.Open[2], P.Open[3] } do
		local b = if obj ~= nil then self._btn[obj] else nil
		if b ~= nil and b.Shown then
			table.insert(buttons, {
				Name = obj.Name,
				Kind = b.Kind,
				Text = if b.Label ~= nil then b.Label.Text else "",
				Dark = if b.Kind == "Equip" then b.IsDark else b.IsDark == true,
				Selected = b.Sel.B > 0.5,
				X = b.X.B,
				W = if b.Box ~= nil then b.Box.W else nil,
			})
		end
	end
	local rows = {}
	for j, row in P.Rows do
		local r = pop.Rows[j]
		if r ~= nil and r.Used then
			table.insert(rows, {
				Tier = find(row, "Tier") and find(row, "Tier").Text or nil,
				Chance = find(row, "Chance") and find(row, "Chance").Text or nil,
				Shown = row.Visible,
			})
		end
	end
	local arrows = {}
	for j, a in self._arrows do
		arrows[j] = { On = a.On, Visible = a.Obj.Visible, Scale = if a.Pose ~= nil then a.Pose.Scale else nil, Light = math.max(a.Hov.V, a.Light.V) }
	end
	local stack = pop.Kind == "Crate" or pop.Kind == "Use"
	local focus = GuiService.SelectedObject
	local moving = 0
	for _ in self._k.live do
		moving += 1
	end
	return {
		Design = "Pages",
		Version = InventoryScreenPages.Version,
		Mode = self._mode,
		Device = self:_deviceNow(),
		Input = self._inputKind,
		Canvas = { W = geo.W, H = geo.H },
		Page = self:_curPage() + 1,
		Pages = self:_pageCount(),
		PagesShown = self._pagesShown,
		PerPage = geo.Per,
		Pitch = geo.Pitch,
		Fade = { L0 = geo.Fade.L0, L1 = geo.Fade.L1, R1 = geo.Fade.R1, R0 = geo.Fade.R0 },
		Strip = { Pos = self._pos.V, Target = self._target, Moving = self:_stripMoving(), Drag = self._dragX },
		Cards = cards,
		Order = table.clone(self._order),
		Leaving = leaving,
		Wells = { Pages = self._wellPages, Shown = wellsShown },
		Pager = {
			Text = P.PageA.Text,
			Rolling = self._roll.R.V > 0,
			Arrows = self._arrows[1].On and self._arrows[2].On,
			ArrowList = arrows,
			Alpha = self._g.Pager.A.V,
			Bump = self._countPose.Scale,
		},
		Popup = {
			Open = pop.Open,
			Closing = pop.Closing,
			Visible = P.Popup.Visible,
			Key = pop.Key,
			Kind = pop.Kind,
			Title = P.Title.Text,
			Owned = if stack then P.Owned.Text else nil,
			Rarity = if not stack and P.Rarity ~= nil and pop.Kind ~= nil then P.Rarity.Text else nil,
			Buttons = buttons,
			Amounts = amounts,
			ContentsShown = P.Contents ~= nil and self._btn[P.Contents].Shown,
			Contents = pop.ListOn,
			Rows = rows,
			Desc = if pop.Kind == "Use"
				then { find(P.Desc, "Line1") and find(P.Desc, "Line1").Text or "", find(P.Desc, "Line2") and find(P.Desc, "Line2").Text or "" }
				else nil,
			DescBox = if pop.Kind == "Use" and pop.Row ~= nil then boxOf(pop.Row.Desc) else nil,
			Notice = if P.Notice ~= nil and pop.NoticeA.B > 0 then P.Notice.Text else nil,
			Live = if pop.Live ~= nil then pop.Live.Kind else nil,
			LiveMode = pop.LiveMode,
			Preview = pop.PreviewUntil ~= nil,
			Scale = pop.S.V,
			Alpha = pop.A.V,
			BoxMeasured = boxOf(self._boxMeasured),
		},
		Catcher = self._catcher.Visible,
		Empty = if self._g.Empty.On
			then {
				Title = find(P.Empty, "Title") and find(P.Empty, "Title").Visible and find(P.Empty, "Title").Text or nil,
				Sub = find(P.Empty, "Sub") and find(P.Empty, "Sub").Text or nil,
				Shop = P.Shop ~= nil,
			}
			else nil,
		Coins = P.Coins.Amount.Text,
		Gems = P.Gems.Amount.Text,
		CoinsShown = self._coinsShown,
		Busy = self._busy,
		Sending = if self._sending ~= nil then self._sending.Kind elseif self._use ~= nil then "Use" else nil,
		Use = if self._use ~= nil then { Id = self._use.Id, N = self._use.N, Done = self._use.Done, Sent = self._use.Sent } else nil,
		Equip = if self._equip ~= nil then { Key = self._equip.Key, Prev = self._equip.Prev, Confirmed = self._equip.Confirmed } else nil,
		Focus = if focus ~= nil and focus:IsDescendantOf(self._root) then focus.Name else nil,
		Pad = if self._pad ~= nil then self:_call(self._pad, "Inspect") else nil,
		Moment = self._moment,
		MomentAge = self._k.t - self._momentAt,
		Entered = self._entered,
		ResetPending = self._resetPending,
		Closing = self._closing,
		Ink = { Real = self._inkReal, Count = self:_call(self._ink, "Count") },
		Fx = { Real = getmetatable(self._fx) ~= LocalFx, Count = self:_call(self._fx, "Count") },
		Helpers = {
			Layout = LayoutModule ~= nil and type(LayoutModule.pages) == "function",
			Pad = self._pad ~= nil,
			Ink = self._inkReal,
			Fx = getmetatable(self._fx) ~= LocalFx,
			Model = type(InventoryModel.pagesCards) == "function",
			Motion = type(Motion.Pages) == "table",
		},
		Moving = moving,
		ScreenHidden = (function()
			for _, name in { "Screen", "Minimal", "Final" } do
				local look = self.Gui:FindFirstChild(name)
				if look ~= nil and look:IsA("GuiObject") and look.Visible then
					return false
				end
			end
			return true
		end)(),
		BoardScale = self._boardS.V,
		Clock = self._k.t,
	}
end

function Binder.Destroy(self: any)
	if self._destroyed then
		return
	end
	self._destroyed = true
	for _, c in self._conns do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(self._conns)
	table.clear(self._after)
	self:_popLive(nil)
	for _, rec in self._cards do
		self:_liveOff(rec)
	end
	self:_call(self._ink, "Destroy")
	self:_call(self._fx, "Destroy")
	self:_call(self._pad, "Destroy")
	for _, rec in self._cards do
		if rec.Btn.Parent ~= nil then
			rec.Btn:Destroy()
		end
	end
	table.clear(self._cards)
	self:_rebuildWells()
	-- the template as it was: transparencies, boxes, words, z-order
	for _, list in {
		self._popBody, self._popTitle, self._popArt, self._popOwnedParts, self._popDesc, self._popNotice, self._popRarity,
		self._backParts, self._coinParts, self._gemParts, self._emptyParts,
		self._prevParts, self._nextParts, self._prevGlyph, self._nextGlyph, self._pillParts, self._pageAParts,
	} do
		restoreParts(list)
	end
	for _, list in self._popRows do
		restoreParts(list)
	end
	for _, pair in self._btnParts do
		restoreParts(pair[1])
		restoreParts(pair[2])
	end
	-- the page count's second label is authored invisible: its mirrored parts go back to 1
	for _, part in self._pageBParts do
		local inst: any = part.I
		if inst.Parent ~= nil then
			inst[part.P] = 1
		end
	end
	for _, d in self._root:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true then
			d:Destroy()
		end
	end
	for obj, s in self._snap do
		if obj.Parent ~= nil then
			obj.Position, obj.Size, obj.Rotation, obj.Visible, obj.ZIndex = s[1], s[2], s[3], s[4], s[5]
		end
	end
	for label, text in self._snapText do
		if label.Parent ~= nil then
			label.Text = text
			label.TextColor3 = self._snapColor[label] or label.TextColor3
		end
	end
	for _, b in self._btn do
		if b.Art ~= nil and b.ArtColor ~= nil and b.Art.Parent ~= nil then
			b.Art.ImageColor3 = b.ArtColor
		end
		if b.Pose ~= nil and b.Pose.Parent ~= nil then
			b.Pose.Scale = 1
		end
	end
	for obj, z in self._zWas do
		if obj.Parent ~= nil then
			obj.ZIndex = z
		end
	end
	if self._aspect ~= nil and self._aspectWas ~= nil then
		self._aspect.AspectRatio = self._aspectWas
	end
	if self._p.FlyLayer ~= nil then
		self._p.FlyLayer:SetAttribute("DesignHeight", self._flyHeightWas)
	end
	if self._p.PopPose ~= nil and self._p.PopPose.Parent ~= nil then
		self._p.PopPose.Scale = 1
	end
	if self._root.Parent ~= nil then
		self._root.Visible = false
	end
	for look, visible in self._oldLooks do
		if look.Parent ~= nil then
			look.Visible = visible
		end
	end
end

return table.freeze(InventoryScreenPages)
