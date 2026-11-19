
----------------------------------------------------------------------------------------------------------- render
-- `since`: the clock the state changes seen now were made at (from Step: the last Step's clock), so a hover, pad focus
-- or device change starts its anim at the event, not a frame later (M2 / M12 take their whole 0.10-0.12 s from it)
function Binder._render(self: any, t: number, since: number?)
	local t0 = if since ~= nil and since <= t then since else t
	local p = self._p
	local nodes = self._nodes
	local mv = self._mv
	self._pxNow = self:_px()
	for _, m in self._movers do
		m.Dx, m.Dy, m.S, m.Sx, m.Rot = 0, 0, 1, 1, m.RestRot
	end
	for _, node in self._fader.Nodes do
		node.Alpha = 1
	end
	local function alpha(node: FadeNode?, value: number)
		if node ~= nil then
			node.Alpha *= value
		end
	end
	local function move(m: Mover?, dx: number, dy: number)
		if m ~= nil then
			m.Dx += dx
			m.Dy += dy
		end
	end
	local function scale(m: Mover?, s: number)
		if m ~= nil then
			m.S *= s
		end
	end
	local O = T.Open
	-- a card's entrance `e` s after its section's start: fade + rise 35 ms apart, the face settles, its parts pop in
	local function cardIn(c: any, e: number, base: number)
		local index = c.Index
		local cardStart = base + O.CardFade.Stagger * (index - 1)
		alpha(c.Node, at(O.CardFade, e, index, base))
		move(c.Mover, 0, O.CardRise.From * (1 - at(O.CardRise, e, index, base)))
		local settle = O.FaceSettle.From * (1 - at(O.FaceSettle, e, 1, cardStart))
		move(c.FaceMover, settle, settle)
		alpha(c.ItemNode, at(O.ItemFade, e, 1, cardStart))
		scale(c.ItemMover, lerp(O.ItemScale.From, 1, at(O.ItemScale, e, 1, cardStart)))
		alpha(c.TagNode, at(O.CardTagFade, e, 1, cardStart))
		scale(c.TagMover, lerp(O.CardTagScale.From, 1, at(O.CardTagScale, e, 1, cardStart)))
		alpha(c.CountNode, at(O.CountFade, e, 1, cardStart))
		scale(c.CountMover, lerp(O.CountScale.From, 1, at(O.CountScale, e, 1, cardStart)))
		scale(c.Price.Mover, lerp(O.CardPriceScale.From, 1, at(O.CardPriceScale, e, 1, cardStart)))
		if c.Gift ~= nil then
			scale(c.Gift.Mover, lerp(O.CardGiftScale.From, 1, at(O.CardGiftScale, e, 1, cardStart)))
		end
	end

	-- the open (M1)
	local introAt = self._introAt
	local e = if introAt ~= nil then t - introAt - O.Start else math.huge
	if introAt ~= nil and e >= self._introEnd then
		self._introAt = nil
		e = math.huge
		if self._phase == "Opening" then
			self._phase = "Shown"
			dirtyAll(self._fader) -- one exact write of the rest values (whatever else wrote meanwhile)
			self:_dirtyLooks()
			local pending = self._pointPending
			if pending ~= nil then
				self._pointPending = nil
				self:PointAt(pending)
			end
		end
	end
	local opening = e < math.huge
	local ringGate = if opening then e >= (O.FocusRing.Delay or 0.36) else true
	if opening then
		alpha(nodes.Featured, at(O.FeaturedFade, e))
		move(mv.Featured, O.FeaturedSlide.From * (1 - at(O.FeaturedSlide, e)), 0)
		-- FEATURED, then LEGENDARY (the same three specs at RarityDelay)
		for _, which in { "FTag", "Rarity" } do
			local extra = if which == "Rarity" then O.RarityDelay - (O.TagFade.Delay or 0) else 0
			alpha(nodes[which], at(O.TagFade, e, 1, extra))
			move(mv[which], 0, O.TagRise.From * (1 - at(O.TagRise, e, 1, extra)))
			scale(mv[which], lerp(O.TagScale.From, 1, at(O.TagScale, e, 1, extra)))
		end
		for name, delay in O.TextDelays do
			local key = if name == "OldPrice" then "Old" else name
			alpha(nodes[key], at(O.TextFade, e, 1, delay))
			move(mv[key], 0, O.TextRise.From * (1 - at(O.TextRise, e, 1, delay)))
		end
		if mv.Old ~= nil then
			mv.Old.Rot = (mv.Old.RestRot or 0) * at(O.OldTilt, e) -- E13: 0 -> -OldPriceTilt, Back Out
		end
		if mv.Strike ~= nil then
			mv.Strike.Sx = math.max(at(O.Strike, e), 0) -- E4: draws across from the left
		end
		alpha(nodes.FBuy, at(O.PriceFade, e))
		scale(self._prices.Featured.Mover, lerp(O.PriceScale.From, 1, at(O.PriceScale, e)))
		alpha(nodes.Discount, at(O.StickerFade, e))
		scale(mv.Discount, lerp(O.StickerScale.From, 1, at(O.StickerScale, e)))
		-- the two Koi skins pop (+0.12 / +0.18: 0.85 -> 1, 0.26 Back Out, with a 0.14 fade)
		for i, name in { "KoiAK", "KoiPistol" } do
			alpha(nodes[name], at(O.SkinFade, e, i))
			scale(mv[name], lerp(O.SkinScale.From, 1, at(O.SkinScale, e, i)))
		end
		local fg = self._gifts.Featured
		if fg ~= nil then
			alpha(fg.Node, at(O.FeaturedGiftFade, e))
			scale(fg.Mover, lerp(O.FeaturedGiftScale.From, 1, at(O.FeaturedGiftScale, e)))
		end
		-- the sections: headers slide in, the cards drop in 35 ms apart (the lower two only where they don't wait, M14)
		for _, def in SECTIONS do
			if def.Lower and not self._introLower then
				continue
			end
			local sec = self._sections[def.Id]
			local hd = O.SectionHeaderDelays[def.Id] or 0.08
			alpha(sec.HeaderNode, at(O.HeaderFade, e, 1, hd))
			move(sec.HeaderMover, O.HeaderSlide.From * (1 - at(O.HeaderSlide, e, 1, hd)), 0)
			local base = O.SectionCardDelays[def.Id] or 0.12
			for _, c in sec.Cards do
				cardIn(c, e, base)
			end
		end
		alpha(self._sections.Deals.RefreshNode, at(O.RefreshFade, e))
		local i = 0
		for _, name in { "Coins", "Gems" } do
			local cn = self._counters[name]
			i += 1
			if cn ~= nil then
				alpha(cn.Node, at(O.CounterFade, e, i, O.CounterDelay))
				move(cn.Mover, 0, O.CounterRise.From * (1 - at(O.CounterRise, e, i, O.CounterDelay)))
			end
		end
		alpha(nodes.Back, at(O.BackFade, e))
		move(mv.Back, O.BackSlide.From * (1 - at(O.BackSlide, e)), 0)
		if self._noWipe then
			alpha(nodes.Background, at(O.Background, e))
			alpha(nodes.Behind, at(O.Background, e))
		end
	end

	-- M14 (★ D33): on the board modes GEM PACKS / COIN PACKS wait for their first time in view, then drop in
	if self._revealArmed and not (opening and self._introLower) then
		local R = T.Reveal
		for _, def in SECTIONS do
			if not def.Lower then
				continue
			end
			local sec = self._sections[def.Id]
			local revealedAt = self._revealed[def.Id]
			local er = if revealedAt ~= nil then t - revealedAt else -1
			if er < 0 or er < (R.CardDelay or 0.06) + CARD_IN_END then
				alpha(sec.HeaderNode, at(R.HeaderFade, er))
				move(sec.HeaderMover, R.HeaderSlide.From * (1 - at(R.HeaderSlide, er)), 0)
				for _, c in sec.Cards do
					cardIn(c, er, R.CardDelay or 0.06)
				end
			end
		end
	end
	-- a card that arrived while the Shop shows drops in on its own
	for _, c in self._cards do
		local born = c.BornAt
		if born ~= nil then
			local eb = t - born
			if eb >= CARD_IN_END then
				c.BornAt = nil
			else
				cardIn(c, eb, 0)
			end
		end
	end

	-- the close (M9): the cards on screen fold up bottom-first, the Featured last; then the screen fades and shrinks
	local K = T.Close
	local closeAt = self._closeAt
	local plan = self._closePlan
	if closeAt ~= nil and plan ~= nil and (self._phase == "Closing" or self._phase == "Closed") then
		local ec = if self._phase == "Closed" then plan.Total + 1 else t - closeAt
		for index, c in plan.Folds do
			local u = at(K.Fold, ec, index)
			alpha(c.Node, 1 - u)
			move(c.Mover, 0, K.Fold.To * u)
		end
		if plan.Featured then
			local uf = at(K.Fold, ec, #plan.Folds + 1)
			alpha(nodes.Featured, 1 - uf)
			move(mv.Featured, 0, K.Fold.To * uf)
		end
		local us = at(K.Screen, ec, 1, plan.ScreenStart)
		alpha(nodes.Board, 1 - us)
		scale(mv.Board, lerp(1, K.Screen.To, us))
		local ub = at(K.Background, ec, 1, plan.ScreenStart)
		alpha(nodes.Background, 1 - ub)
		if self._phase == "Closing" and ec >= plan.Total then
			self:_finishClose()
		end
	end

	-- hover / pad focus (M2), presses (M3), the click rule (D7), shakes (M5 / M17), pops
	local live = self:_live()
	local popUp = self:_popUp()
	local touch = self._device == "Touch"
	local focusKey = if self._device == "Gamepad" then self:_focusKey() else nil
	local H, Pr = T.Hover, T.Press
	for _, rec in self._prices do
		local c = rec.Card
		local hot = live and not popUp and not touch and (rec.Hot or (c ~= nil and c.PointerIn) or focusKey == rec.Key)
		local owned = rec.State == "Owned"
		local wantLift = hot and not owned
		animTo(rec.Hover, if wantLift then 1 else 0, t0, H.Price)
		if c ~= nil then
			animTo(c.Lift, if wantLift then 1 else 0, t0, if wantLift then H.Face else H.Leave)
		end
		local hov = animGet(rec.Hover, t)
		local pr = pressAmount(rec.Press, t, Pr.Down, Pr.Up)
		local s = 1 + (H.Price.Peak - 1) * hov - (1 - Pr.Down.To) * pr
		if rec.PopAt > -1e8 then
			s += pop(T.Point.Prices, t - rec.PopAt, rec.PopExtra) - 1
		end
		scale(rec.Mover, s)
		local dark = clamp01(animGet(rec.Dark, t))
		local sel = animGet(rec.Sel, t)
		rec.Mover.Rot = rec.TurnTo * sel * (1 - dark)
		local spec = rec.ShakeSpec or T.Soon
		local shake = (t - rec.ShakeAt) / spec.Time
		if shake >= 0 and shake < 1 then
			move(rec.Mover, (spec.Amplitude or 7) * math.sin(2 * math.pi * (spec.Swings or 3) * shake) * (1 - shake), 0)
		end
	end
	-- M8: the pointed section's prices bump 50 ms apart after its header
	local pointAt = self._pointAt
	local pointSec = if self._pointSection ~= nil then self._sections[self._pointSection] else nil
	if pointAt ~= nil and pointSec ~= nil then
		local n = 0
		for index = 1, #pointSec.Slots do
			local c = pointSec.Cards[index]
			if c ~= nil then
				n += 1
				c.Price.PopAt = pointAt
				c.Price.PopExtra = (T.Point.Prices.Stagger or 0.05) * (n - 1)
			end
		end
		if t - pointAt > (T.Point.Prices.Delay or 0) + (T.Point.Prices.Stagger or 0) * math.max(n - 1, 0) + T.Point.Prices.Time then
			self._pointAt = nil
			for _, c in pointSec.Cards do
				c.Price.PopAt = -1e9
			end
		end
	end
	for id, sec in self._sections do
		local popAt = self._headerPopAt[id]
		if popAt ~= nil then
			scale(sec.HeaderMover, pop(T.Point.Header, t - popAt))
		end
	end

	-- the cards: the face lifts / presses (D25 / D26), the item rises and squashes, pops, the daily flip (M7)
	for _, c in self._cards do
		local lift = animGet(c.Lift, t)
		local liftOff = (H.Face.To or -3) * lift
		local pf = pressAmount(c.Press, t, Pr.Face, Pr.FaceUp)
		local faceOff = liftOff + ((Pr.Face.To or 3) - liftOff) * pf
		move(c.FaceMover, faceOff, faceOff)
		local pi = pressAmount(c.Press, t, Pr.Down, Pr.Up)
		move(c.ItemMover, 0, (H.Item.Rise or -6) * lift)
		local itemS = 1 + ((H.Item.Peak or 1.04) - 1) * lift - (1 - Pr.Down.To) * pi
		if c.ItemPopAt > -1e8 then
			itemS += pop(c.ItemPop or T.Buy.ItemPop, t - c.ItemPopAt) - 1
		end
		scale(c.ItemMover, itemS)
		if c.TagPopAt > -1e8 then
			scale(c.TagMover, pop(T.Refresh.TagPop, t - c.TagPopAt))
		end
		if c.CountPopAt > -1e8 then
			scale(c.CountMover, pop(T.GemSpend.CountPop, t - c.CountPopAt))
		end
		local flipAt = c.FlipAt
		if flipAt ~= nil then
			local ef = t - flipAt
			local out, back = T.Refresh.FlipOut, T.Refresh.FlipIn
			if ef >= 0 and ef < out.Time then
				c.Mover.Sx = 1 - ShopMotion.ease(out, ef / out.Time)
			elseif ef >= out.Time then
				if not c.FlipSwapped then
					self:_flipMidpoint(c)
				end
				local u = (ef - out.Time) / back.Time
				if u >= 1 then
					c.FlipAt, c.FlipView, c.FlipSwapped = nil, nil, false
				else
					c.Mover.Sx = math.max(ShopMotion.ease(back, u), 0)
				end
			end
		end
	end
	-- the gift squares (M2 x1.08, M3, the hide-until-usable pop-in, M15's sent pop)
	for _, g in self._gifts do
		if g.Shown then
			local hot = live and not popUp and not touch and g.Hot
			animTo(g.Hover, if hot then 1 else 0, t0, H.Gift or H.Button)
			local s = 1 + (((H.Gift or H.Button).Peak or 1.08) - 1) * animGet(g.Hover, t) - (1 - Pr.Down.To) * pressAmount(g.Press, t, Pr.Down, Pr.Up)
			if g.AppearAt > -1e8 then
				s *= lerp(T.Gift.Appear.From or 0, 1, at(T.Gift.Appear, t - g.AppearAt))
			end
			if g.SentAt > -1e8 then
				s *= pop(T.Gift.Sent, t - g.SentAt)
			end
			scale(g.Mover, s)
		end
	end

	-- BACK and the "+" buttons: hover x1.05 and the press
	do
		local b = self._back
		animTo(b.Hover, if live and not popUp and (b.Hot and not touch or focusKey == "Back") then 1 else 0, t0, H.Button)
		scale(mv.Back, 1 + (H.Button.Peak - 1) * animGet(b.Hover, t) - (1 - Pr.Down.To) * pressAmount(b.Press, t, Pr.Down, Pr.Up))
	end
	for name, cn in self._counters do
		animTo(cn.Hover, if live and not popUp and (cn.Hot and not touch or focusKey == name) then 1 else 0, t0, H.Button)
		scale(cn.PlusMover, 1 + (H.Button.Peak - 1) * animGet(cn.Hover, t) - (1 - Pr.Down.To) * pressAmount(cn.Press, t, Pr.Down, Pr.Up))
		if cn.To ~= nil then
			self:_writeCount(cn, self:_counterValue(cn, t))
		end
		scale(cn.IconMover, pop(T.Buy.IconBump, t - cn.BumpAt))
		scale(cn.CountMover, pop(T.Buy.NumberBump, t - cn.BumpAt))
	end

	-- the timers' rolls (M6)
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil and r.At ~= nil then
			local u = at(T.Timer, t - r.At)
			local dist = (T.Timer.Distance or 26) / r.H
			r.A.Position = UDim2.fromScale(0.5, 0.5 - dist * u)
			r.B.Position = UDim2.fromScale(0.5, 0.5 + dist * (1 - u))
			local label = r.Label
			for _, copy in { r.A, r.B } do
				copy.TextSize = label.TextSize
				copy.TextScaled = label.TextScaled
				copy.TextColor3 = label.TextColor3
				copy.FontFace = label.FontFace
			end
			r.U = u
			if t - r.At >= T.Timer.Time then
				r.At = nil
				setText(label, r.To)
				r.A.Visible = false
				r.B.Visible = false
			end
		end
	end

	-- the game's pop-ups (T.Pop: fade 0.14 + UIScale 0.9 -> 1 Back Out; close 0.12 Quad In), the dim, the picker's rows
	local P = T.Pop
	local open = self._pop
	if open ~= nil then
		local a: number
		local s: number
		local shownFor = (open.CloseAt or t) - open.OpenAt
		if open.CloseAt ~= nil then
			local u = at(P.Close, t - open.CloseAt)
			a = at(P.Fade, shownFor) * (1 - u)
			s = lerp(lerp(P.Open.From or 0.9, 1, at(P.Open, shownFor)), P.Close.To or 0.96, u)
		else
			a = at(P.Fade, shownFor)
			s = lerp(P.Open.From or 0.9, 1, at(P.Open, shownFor))
		end
		local node = if open.Kind == "GemConfirm" then nodes.Confirm else nodes.Picker
		alpha(node, a)
		scale(if open.Kind == "GemConfirm" then mv.Confirm else mv.Picker, s)
		local dim = p.Dim
		if dim ~= nil and dim:IsA("GuiObject") then
			local value = 1 - (P.Dim or 0.45) * a * (if nodes.Board ~= nil then nodes.Board.Alpha else 1)
			if math.abs(dim.BackgroundTransparency - value) > 1e-4 then
				dim.BackgroundTransparency = value
			end
		end
		if open.Kind == "GiftPicker" then
			for index, row in open.Rows do
				animTo(row.HotA, if open.Hot == index and open.CloseAt == nil and not row.Owned then 1 else 0, t0, T.Gift.RowHot)
				local h = animGet(row.HotA, t) * a
				row.Hot.BackgroundTransparency = 1 - 0.16 * h
				row.Stroke.Transparency = 1 - 0.7 * h
				if row.Owned then
					alpha(row.Node, 0.5) -- D41: dimmed
				end
			end
		end
		if open.CloseAt ~= nil and t - open.CloseAt >= P.Close.Time then
			self:_closePopNow()
		end
	end
	-- the toast (E17 / E18): rises 30 px (0.22 Back Out) over a 0.16 fade, holds, leaves 16 px down (0.20 Quad In)
	local toast = self._toast
	local tf = gui(p.Toast)
	if tf ~= nil then
		if toast ~= nil then
			local Tt = T.Toast
			local leaveAt = toast.LeaveAt or (toast.At + toast.Hold)
			local a: number
			local dy: number
			if t < leaveAt then
				local age = t - toast.At
				a = at(Tt.Fade, age)
				dy = (Tt.Rise.From or TOAST_DY) * (1 - at(Tt.Rise, age))
			else
				local u = at(Tt.Leave, t - leaveAt)
				a = at(Tt.Fade, leaveAt - toast.At) * (1 - u)
				dy = (Tt.Leave.To or 16) * u
				if u >= 1 then
					self._toast = nil
					a = 0
					tf.Visible = false
				end
			end
			alpha(nodes.Toast, a)
			move(mv.Toast, 0, dy)
		elseif tf.Visible then
			tf.Visible = false
		end
	end
	-- the bubble (M17): pops 0.20 Back Out from 0.8, holds 1.4 s, fades 0.16
	local bubble = self._bubble
	local bf = gui(p.Bubble)
	if bf ~= nil then
		if bubble ~= nil then
			local D = T.Deny
			local age = t - bubble.At
			local a, s = 0, D.Bubble.From or 0.8
			if age >= 0 and age < D.Hold then
				a = at(D.BubbleFade, age)
				s = lerp(D.Bubble.From or 0.8, 1, at(D.Bubble, age))
			elseif age >= D.Hold then
				local u = at(D.BubbleOut, age - D.Hold)
				a, s = 1 - u, 1
				if u >= 1 then
					self._bubble = nil
				end
			end
			setVisible(bf, self._bubble ~= nil and age >= 0)
			alpha(nodes.Bubble, a)
			scale(mv.Bubble, s)
		elseif bf.Visible then
			bf.Visible = false
		end
	end
	setVisible(p.Pop, self._pop ~= nil or self._toast ~= nil or self._bubble ~= nil)

	-- the movers, then the fades
	for _, m in self._movers do
		self:_commit(m)
	end
	fadeWrite(self._fader)

	-- the binder's own looks, each times its branch's alpha
	local textures = switch(self.Gui, "Textures") ~= false
	for _, rec in self._prices do
		local eff = if rec.Node ~= nil then rec.Node.Eff else 1
		local dark = clamp01(animGet(rec.Dark, t))
		local wait = clamp01(animGet(rec.Wait, t))
		local selFace = clamp01(animGet(rec.SelFace, t))
		local labelA = eff * (1 - dark) * lerp(1, T.Buy.Dim.To, wait)
		setLook(rec.Face, eff * (1 - dark))
		setLook(rec.SelectedFace, eff * (if textures then selFace else 0) * (1 - dark))
		setLook(rec.OwnedFace, eff * dark)
		setLook(rec.LabelLook, labelA)
		setLook(rec.GemLook, if rec.Currency == "Gems" then labelA else 0)
		setLook(rec.StateLook, eff * dark)
	end
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil and r.A.Visible then
			local owner = self._fader.ByRoot[r.Label] or (if r == self._rollEnds then nodes.Timer else self._sections.Deals.RefreshNode)
			local eff = if owner ~= nil then owner.Eff else 1
			local u = r.U or 0
			setLook(r.LookA, eff * (1 - u))
			setLook(r.LookB, eff * u)
		end
	end
	local boardEff = if nodes.Board ~= nil then nodes.Board.Eff else 1
	for _, cn in self._counters do
		local gain = gui(cn.Gain)
		if gain ~= nil then
			local spec = cn.GainSpec or T.Buy.Gain
			local q = (t - cn.GainAt) / spec.Time
			if q > 0 and q < 1 then
				-- the preview's "+N" / "-N": in over the first sixth, out over the last 40 %, rising 22 px (Cubic Out)
				local a = math.min(1, q * 6) * (1 - math.max(0, (q - 0.6) / 0.4))
				gain.Visible = true
				local label = textOf(gain)
				local tint = cn.GainTint or cn.GainColor
				if label ~= nil and tint ~= nil and label.TextColor3 ~= tint then
					label.TextColor3 = tint
				end
				setLook(cn.GainLook, a * (if cn.Node ~= nil then cn.Node.Eff else boardEff))
				if cn.GainMover ~= nil then
					cn.GainMover.Dy = (spec.Rise or -22) * outCubic(q)
					self:_commit(cn.GainMover)
				end
			elseif gain.Visible then
				gain.Visible = false
				setLook(cn.GainLook, 0)
				if cn.GainMover ~= nil then
					cn.GainMover.Dy = 0
					self:_commit(cn.GainMover)
				end
			end
		end
	end
	-- E14 (★ D38): the Legendary shine on the orange cards and the Featured panel, staggered 0.12 s
	local cs = cardShine()
	if cs ~= nil then
		local on = live and switch(self.Gui, "CardShine") ~= false
		local base = t - self._shineT0
		for _, c in self._cards do
			if c.ShineObj ~= nil then
				local shown = on and c.Shine and (c.Node == nil or c.Node.Eff > 0.05)
				pcall(cs.step, c.ShineObj, base - (T.Shine.Stagger or 0.12) * c.ShineIx, shown)
			end
		end
		local fs = self._featuredShine
		if fs ~= nil then
			pcall(cs.step, fs, base - (T.Shine.FeaturedPhase or 0.3), on and (nodes.Featured == nil or nodes.Featured.Eff > 0.05))
		end
	end
	self:_renderRing(t, boardEff, ringGate and live, t0)
end

-- M12 / E9: the white ring + glow glides 0.12 s to the focused button (gamepad only)
function Binder._renderRing(self: any, t: number, eff: number, allowed: boolean, since: number?)
	local t0 = since or t
	local ring = gui(self._p.Ring)
	local target = self:_focusButton()
	local show = allowed and target ~= nil and self._device == "Gamepad" and self._phase ~= "Closing" and self._phase ~= "Closed"
	animTo(self._ringA, if show then 1 else 0, t0, T.Focus)
	local a = clamp01(animGet(self._ringA, t))
	if target ~= self._ringTarget then
		self._ringFrom = if a > 0.05 then self._ringBox else nil
		self._ringAt = t0
		self._ringTarget = target
	end
	if ring == nil then
		return
	end
	local board = self._p.Board
	local bs = board.AbsoluteSize
	if target ~= nil and bs.X > 1 and bs.Y > 1 then
		local pose = target:FindFirstChild("Pose")
		local k = if pose ~= nil and pose:IsA("UIScale") and pose.Scale > 0 then pose.Scale else 1
		local size = target.AbsoluteSize / k
		local centre = target.AbsolutePosition + target.AbsoluteSize / 2
		local px = self._pxNow or 1
		local pad = RING_PAD * px
		local box = {
			(centre.X - board.AbsolutePosition.X) / bs.X,
			(centre.Y - board.AbsolutePosition.Y) / bs.Y,
			(size.X + 2 * pad) / bs.X,
			(size.Y + 2 * pad) / bs.Y,
		}
		local from = self._ringFrom
		local u = if from ~= nil then ShopMotion.ease(T.Focus, (t - self._ringAt) / T.Focus.Time) else 1
		local cur = if from ~= nil
			then { lerp(from[1], box[1], u), lerp(from[2], box[2], u), lerp(from[3], box[3], u), lerp(from[4], box[4], u) }
			else box
		self._ringBox = cur
		local position = UDim2.fromScale(cur[1], cur[2])
		local size2 = UDim2.fromScale(cur[3], cur[4])
		if ring.Position ~= position then
			ring.Position = position
		end
		if ring.Size ~= size2 then
			ring.Size = size2
		end
	end
	local visible = a > 0.001
	if ring.Visible ~= visible then
		ring.Visible = visible
	end
	for _, l in self._ringLooks do
		setLook(l, a * eff)
	end
end

----------------------------------------------------------------------------------------------------------- Inspect
function Binder.Inspect(self: any): { [string]: any }
	local t = self._t
	local prices: { [string]: string } = {}
	local looks: { [string]: any } = {}
	local gifts: { [string]: boolean } = {}
	local selected: string? = nil
	for key, rec in self._prices do
		prices[key] = rec.State
		local sel = animGet(rec.Sel, t)
		if rec.Sel.To > 0.5 and (selected == nil or key < selected) then
			selected = key
		end
		looks[key] = {
			State = rec.State,
			Currency = rec.Currency,
			Text = Common.labelText(rec.Label),
			StateText = Common.labelText(rec.StateLabel),
			GemIcon = rec.GemIcon ~= nil and rec.GemIcon.Visible,
			Selected = rec.Sel.To > 0.5,
			Turn = rec.Button.Rotation,
			Sel = sel,
			SelectedFace = if rec.SelectedFace ~= nil then (rec.SelectedFace.Object :: any).ImageTransparency else nil,
			Dark = animGet(rec.Dark, t),
			Wait = animGet(rec.Wait, t),
			LabelTransparency = if rec.Label ~= nil then rec.Label.TextTransparency else nil,
			Scale = if rec.Mover.Pose ~= nil then rec.Mover.Pose.Scale else 1,
			Hover = animGet(rec.Hover, t),
			Stamped = rec.Stamped,
			Shaking = t - rec.ShakeAt < (rec.ShakeSpec or T.Soon).Time,
		}
	end
	for key, g in self._gifts do
		gifts[key] = g.Shown and g.Button.Visible
	end
	local cards: { [string]: any } = {}
	local sections: { [string]: any } = {}
	for _, def in SECTIONS do
		local sec = self._sections[def.Id]
		local keys: { string } = {}
		local shownSlots = 0
		for index, slot in sec.Slots do
			if slot.Visible then
				shownSlots += 1
			end
			local c = sec.Cards[index]
			if c ~= nil then
				table.insert(keys, c.Key)
				local item = c.Item
				cards[c.Key] = {
					Key = c.Key,
					Kind = c.Kind,
					Id = c.Id,
					Section = def.Id,
					Slot = index,
					Wide = c.Wide,
					Name = Common.labelText(c.NameLabel),
					Sub = Common.labelText(c.Sub),
					Tag = if gui(c.Tag) ~= nil and c.Tag.Visible then Common.labelText(c.TagLabel) else nil,
					Rarity = c.Rarity,
					Count = if gui(c.Count) ~= nil and c.Count.Visible then Common.labelText(c.CountLabel) else nil,
					Item = c.ItemKey,
					ItemImage = if item ~= nil and item:IsA("ImageLabel") then item.Image else nil,
					Render = c.ItemExtra ~= nil and c.ItemExtra.Name == "ItemRender",
					Shine = c.Shine,
					Shining = c.ShineObj ~= nil,
					Gift = c.Gift ~= nil and c.Gift.Shown,
					Price = c.Price.State,
					Text = Common.labelText(c.Price.Label),
					Alpha = if c.Node ~= nil then c.Node.Eff else 1,
					Lift = animGet(c.Lift, t),
					Flipping = c.FlipAt ~= nil,
					Born = c.BornAt ~= nil,
					Frame = c.Frame,
				}
			end
		end
		sections[def.Id] = {
			Cards = #keys,
			Keys = keys,
			Slots = #sec.Slots,
			SlotsShown = shownSlots,
			Title = Common.labelText(sec.HeaderLabel),
			Revealed = not def.Lower or not self._revealArmed or self._revealed[def.Id] ~= nil,
			HeaderAlpha = if sec.HeaderNode ~= nil then sec.HeaderNode.Eff else 1,
		}
	end
	local counters = {}
	for name, cn in self._counters do
		local spec = cn.GainSpec or T.Buy.Gain
		counters[name] = {
			Text = Common.labelText(cn.Count),
			Target = cn.To,
			Flying = cn.Flying ~= nil,
			Hold = cn.Hold,
			Gain = if t - cn.GainAt >= 0 and t - cn.GainAt < spec.Time then cn.GainText else nil,
		}
	end
	local p = self._p
	local nodes = self._nodes
	local purchase = self._purchase
	local okLayout, layoutInfo = self:_layoutCall("Inspect")
	local okInk = false
	local inkInfo: any = nil
	if type(self._ink.Inspect) == "function" then
		okInk, inkInfo = pcall(self._ink.Inspect, self._ink)
	end
	local runtime = 0
	for _, d in self.Gui:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true then
			runtime += 1
		end
	end
	local pop = self._pop
	local popInfo: any = nil
	if pop ~= nil then
		local rows = {}
		for index, row in pop.Rows do
			table.insert(rows, if row.Odds then { Rarity = row.Rarity, Percent = row.Percent } else {
				Name = row.Name,
				Display = row.Display,
				UserId = row.UserId,
				Owned = row.Owned,
				Selectable = row.Button:IsA("GuiObject") and (row.Button :: any).Selectable,
				Hot = pop.Hot == index,
				Alpha = if row.Node ~= nil then row.Node.Eff else nil,
			})
		end
		local cp = self._confirmParts
		popInfo = {
			Kind = pop.Kind,
			Key = pop.Key,
			Closing = pop.CloseAt ~= nil,
			Rows = rows,
			Name = if pop.Kind == "GemConfirm" then Common.labelText(cp.Name) else nil,
			Price = if pop.Kind == "GemConfirm" then Common.labelText(cp.PriceLabel) else nil,
			Buy = if pop.Kind == "GemConfirm" then Common.labelText(cp.BuyLabel) else nil,
			Odds = if pop.Kind == "GemConfirm" then (gui(cp.Odds) ~= nil and cp.Odds.Visible) else nil,
			Compact = if pop.Kind == "GemConfirm" then cp.Compact == true else nil,
			Status = if pop.Kind == "GiftPicker" and gui(self._pickerParts.Status) ~= nil and self._pickerParts.Status.Visible then Common.labelText(self._pickerParts.Status) else nil,
			Search = pop.Search,
			Alpha = (function(): number?
				local node = if pop.Kind == "GemConfirm" then nodes.Confirm else nodes.Picker
				return if node ~= nil then node.Eff else nil
			end)(),
			Dim = if gui(p.Dim) ~= nil then p.Dim.BackgroundTransparency else nil,
		}
	end
	local toast = self._toast
	local tp = self._toastParts
	local scroll: any = nil
	if okLayout and type(layoutInfo) == "table" and type(layoutInfo.Scroll) == "table" then
		scroll = table.clone(layoutInfo.Scroll)
	elseif okLayout and type(layoutInfo) == "table" and type(layoutInfo.Scroll) == "number" then
		scroll = { Y = layoutInfo.Scroll, Max = layoutInfo.MaxScroll }
	else
		scroll = {}
	end
	scroll.Section = self:_currentSection()
	local revealed: { [string]: boolean } = {}
	for _, def in SECTIONS do
		if def.Lower then
			revealed[def.Id] = not self._revealArmed or self._revealed[def.Id] ~= nil
		end
	end
	local plan = self._closePlan
	return {
		Design = ShopPage.Design,
		Version = self.Gui:GetAttribute("Version"),
		StandIn = self.Gui:GetAttribute("StandIn") == true,
		Shown = self._phase == "Shown" or self._phase == "Opening",
		Phase = self._phase,
		Clock = t,
		Device = self._device,
		Selected = selected,
		Purchase = if purchase ~= nil then { Key = purchase.Key, Phase = purchase.Phase } else nil,
		Prices = prices,
		Looks = looks,
		Gifts = gifts,
		Cards = cards,
		Sections = sections,
		Featured = {
			Title = Common.labelText(p.Title),
			Subtitle = Common.labelText(p.Subtitle),
			Rarity = Common.labelText(find(p.Rarity, "Label")),
			Includes = Common.labelText(p.Includes),
			Ends = if self._rollEnds ~= nil then self._rollEnds.To else Common.labelText(p.TimerLabel),
			OldPrice = Common.labelText(p.OldLabel),
			Discount = Common.labelText(find(p.Discount, "Label")),
			OldRotation = if gui(p.Old) ~= nil then p.Old.Rotation else nil,
			StrikeScale = if gui(p.Strike) ~= nil then p.Strike.Size.X.Scale else nil,
			Gift = gifts.Featured == true,
			Shine = self._featuredShine ~= nil,
		},
		Day = self._day,
		Restricted = self._restricted,
		Refresh = if self._rollRefresh ~= nil then self._rollRefresh.To else nil,
		Rolling = {
			Ends = self._rollEnds ~= nil and self._rollEnds.At ~= nil,
			Refresh = self._rollRefresh ~= nil and self._rollRefresh.At ~= nil,
		},
		Counters = counters,
		Coins = counters.Coins and counters.Coins.Text,
		Gems = counters.Gems and counters.Gems.Text,
		Toast = if toast ~= nil then Common.labelText(tp.Line1) else nil,
		ToastView = if toast ~= nil
			then {
				Line1 = Common.labelText(tp.Line1),
				Line2 = Common.labelText(tp.Line2),
				Action = if gui(tp.Action) ~= nil and tp.Action.Visible then Common.labelText(tp.ActionLabel) else nil,
				Icon = if tp.Icon ~= nil and tp.Icon:IsA("ImageLabel") then tp.Icon.Image else nil,
				Leaving = toast.LeaveAt ~= nil or t >= toast.At + toast.Hold,
				Alpha = if nodes.Toast ~= nil then nodes.Toast.Eff else nil,
			}
			else nil,
		Bubble = if self._bubble ~= nil then { Key = self._bubble.Key, Text = Common.labelText(self._bubbleLabel), Shown = gui(p.Bubble) ~= nil and p.Bubble.Visible } else nil,
		Pop = if pop ~= nil and pop.CloseAt == nil then pop.Kind else nil,
		PopView = popInfo,
		Scroll = scroll,
		Focus = self:_focusKey(),
		Ring = { Visible = gui(p.Ring) ~= nil and p.Ring.Visible, Alpha = animGet(self._ringA, t) },
		Intro = {
			Playing = self._introAt ~= nil,
			Elapsed = if self._introAt ~= nil then t - self._introAt - T.Open.Start else nil,
			End = self._introEnd,
			NoWipe = self._noWipe,
			Lower = self._introLower,
		},
		Reveal = { Armed = self._revealArmed == true, Revealed = revealed, Mode = self:_revealMode() },
		Close = {
			Closing = self._phase == "Closing",
			Elapsed = if self._closeAt ~= nil then t - self._closeAt else nil,
			Total = if plan ~= nil then plan.Total else T.Close.Total,
			Folds = if plan ~= nil then #plan.Folds else nil,
		},
		Alphas = {
			Board = if nodes.Board ~= nil then nodes.Board.Eff else nil,
			Background = if nodes.Background ~= nil then nodes.Background.Eff else nil,
			Featured = if nodes.Featured ~= nil then nodes.Featured.Eff else nil,
		},
		BoardScale = if self._mv.Board ~= nil and self._mv.Board.Pose ~= nil then self._mv.Board.Pose.Scale else 1,
		PointPending = self._pointPending,
		Point = { Section = self._pointSection, At = self._pointAt },
		Spend = { At = self._spendAt },
		Controller = self._ctlBound == true,
		Actions = (function(): { string }
			local names = {}
			for name in self._ctl do
				table.insert(names, name)
			end
			table.sort(names)
			return names
		end)(),
		Calls = table.clone(self._calls),
		Layout = if okLayout then layoutInfo else nil,
		LayoutReal = self._layoutReal,
		Ink = if okInk then inkInfo else nil,
		InkReal = self._inkReal,
		Runtime = runtime,
		Pad = self._padBound,
	}
end

----------------------------------------------------------------------------------------------------------- specs
-- Test hooks: the same functions a click, a focus move, a key or a pad press reach (the specs use them)
function Binder._activate(self: any, key: string)
	local rec = self._prices[key]
	if rec ~= nil then
		self:_activatePrice(rec, false)
	elseif key == "Back" then
		self:_activateBack()
	elseif key == "Coins" or key == "Gems" then
		self:_activatePlus(key, false)
	elseif string.sub(key, 1, 5) == "Gift:" then
		local g = self._gifts[string.sub(key, 6)]
		if g ~= nil then
			self:_activateGift(g, false)
		end
	end
end

function Binder._hover(self: any, key: string, on: boolean)
	if string.sub(key, 1, 5) == "Gift:" then
		local g = self._gifts[string.sub(key, 6)]
		if g ~= nil then
			g.Hot = on
		end
		return
	end
	local rec = self._prices[key]
	if rec ~= nil then
		rec.Hot = on
	end
end

function Binder._focus(self: any, target: any)
	if typeof(target) == "Instance" then
		self._focusOverride = target
		return
	end
	if target == nil then
		self._focusOverride = nil
		return
	end
	for button, key in self._focusKeys do
		if key == target then
			self._focusOverride = button
			return
		end
	end
end

-- follows the pad graph's NextSelection<dir> from the focused button (the D-pad), returns the new focus key
function Binder._move(self: any, dir: string): string?
	local from = self:_focusButton()
	if from == nil then
		return nil
	end
	local nextButton = (from :: any)["NextSelection" .. dir]
	if nextButton ~= nil then
		self._focusOverride = nextButton
	end
	return self:_focusKey()
end

function Binder._inspectArt(self: any, key: string)
	self:_inspect(key)
end

function Binder._key(self: any, code: Enum.KeyCode): boolean
	return self:_padKey(code)
end

function Binder._confirm(self: any, ok: boolean)
	self:_closeConfirm(ok)
end

function Binder._search(self: any, text: string)
	self:_onSearchText(text)
end

function Binder._hot(self: any, index: number?)
	local pop = self._pop
	if pop ~= nil then
		pop.Hot = index
	end
end

----------------------------------------------------------------------------------------------------------- Destroy
function Binder.Destroy(self: any)
	if self._destroyed then
		return
	end
	self:_bindPad(false)
	self:_closePopNow()
	self._destroyed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, c in self._cards do
		for _, connection in c.Connections or {} do
			connection:Disconnect()
		end
	end
	table.clear(self._due)
	pcall(self._ink.Destroy, self._ink)
	-- everything back as authored: the fades' rest values, the poses, the rotations, the rest positions
	for _, node in self._fader.Nodes do
		node.Alpha = 1
	end
	dirtyAll(self._fader)
	fadeWrite(self._fader)
	for _, m in self._movers do
		if m.Pose ~= nil then
			m.Pose.Scale = 1
		end
		m.Dx, m.Dy, m.Sx = 0, 0, 1
		m.Wrote = true
		self:_commit(m)
		if m.RestRot ~= nil then
			m.Part.Rotation = m.RestRot
		end
	end
	local featured = self._prices.Featured
	if featured ~= nil and featured.Label ~= nil and featured.LabelRest ~= nil then
		featured.Label.Position = featured.LabelRest[1]
		featured.Label.Size = featured.LabelRest[2]
	end
	pcall(self._layout.Destroy, self._layout)
	for frame in self._clones do
		frame:Destroy()
	end
	table.clear(self._clones)
	for _, instance in self._runtime do
		instance:Destroy()
	end
	table.clear(self._runtime)
	for _, d in self.Gui:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true and not d:IsA("UIScale") then
			d:Destroy()
		end
	end
	for _, sec in self._sections do
		for _, slot in sec.Slots do
			slot.Visible = true
		end
	end
end

return table.freeze(ShopPage)
