	local key = if card ~= nil then card.Key else nil
	local mode = if card ~= nil and card.Kind == "Title" and pop.PreviewUntil ~= nil then "Overhead" else "Preview"
	if pop.LiveKey == key and pop.LiveMode == mode and (key == nil or pop.Live ~= nil) then
		return
	end
	local old = pop.Live
	pop.Live = nil
	pop.LiveKey = key
	pop.LiveMode = mode
	if old ~= nil then
		if old.Kind == "Title" then
			pcall(function()
				old.Obj:Destroy()
			end)
		end
		if old.Holder ~= nil then
			old.Holder:Destroy()
		end
	end
	if card == nil or P.ArtView == nil or self._artViewBox == nil then
		return
	end
	local av = self._artViewBox
	local b = if card.Kind == "Skin" then SKIN_ART else TITLE_ART
	local k = self._boxK
	local holder = Instance.new("Frame")
	holder.Name = "LiveArt"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.ZIndex = P.ArtView.ZIndex
	mark(holder)
	place(holder, bx(self._boxOff.X + b.X * k, self._boxOff.Y + b.Y * k, b.W * k, b.H * k), av.W, av.H, av.X, av.Y)
	holder.Parent = P.ArtView
	local live: any = { Kind = card.Kind, Holder = holder, Born = self._k.t }
	if card.Kind == "Skin" then
		local WM = weaponModels()
		if WM ~= nil and type(WM.icon) == "function" then
			local ok, viewport = pcall(WM.icon, holder, card.ItemId, card.SkinId or card.Id, InventoryScreenPages.SkinTilt)
			if ok and viewport ~= nil then
				mark(viewport)
				live.Obj = viewport
			end
		end
	elseif card.Kind == "Title" then
		local TR = titleRender()
		if TR ~= nil and type(TR.new) == "function" then
			local fit = Instance.new("UIScale")
			fit.Name = "Fit"
			fit.Parent = holder
			live.Fit = fit
			local ok, render = pcall(TR.new, holder, card.Id, card.Name or card.Id, {
				Size = InventoryScreenPages.PopTitleSize,
				Surface = mode,
			})
			if ok and render ~= nil then
				live.Obj = render
			end
		end
	end
	pop.Live = live
end

-- the pop-up's words, picture, rows and buttons for its card (`fresh`: buttons at rest at their new spots)
function Binder._popData(self: any, fresh: boolean)
	local P = self._p
	local pop = self._pop
	local card = self:_popCard()
	if card == nil then
		return
	end
	local rec = self._cards[card.Key]
	pop.Kind = card.Kind
	setText(P.Title, card.Name or "")
	local stack = card.Kind == "Crate" or card.Kind == "Use"
	if stack then
		local item = self:_stackItem(card)
		P.Art.Image = if type(card.Icon) == "string" then card.Icon else (item.Icon or "")
		pop.ArtFit = artFit(P.Art.Image)
		if fresh then
			pop.Shown = if rec ~= nil then rec.Shown else card.Count
			setText(P.Owned, countText(pop.Shown))
		end
		if card.Kind == "Crate" then
			-- the odds list, only with CONTENTS back on (Pages.Contents = true; removed by the user 11-11)
			if switch("Contents", false) and #P.Rows > 0 then
				local tiers = tiersOf(card.Id, self._state.OwnedSkins)
				for j, row in P.Rows do
					local tier = tiers[j]
					local r = pop.Rows[j]
					r.Used = tier ~= nil
					if tier ~= nil then
						local tierLabel = row:FindFirstChild("Tier")
						setText(tierLabel, tier.Label or string.upper(tier.Tier))
						if tierLabel ~= nil then
							tierLabel.TextColor3 = tier.Color
						end
						setText(row:FindFirstChild("Skins"), tier.SkinsText or "")
						setText(row:FindFirstChild("Chance"), tier.Text or "")
						local bar = row:FindFirstChild("Bar")
						if bar ~= nil then
							bar.BackgroundColor3 = tier.Color
						end
						local fill = find(row, "Track.Fill")
						if fill ~= nil then
							fill.BackgroundColor3 = tier.Color
						end
						r.Share = clamp01(tier.Fill or 0)
					end
				end
			end
		else
			local lines = descOf(item)
			setText(find(P.Desc, "Line1"), lines[1])
			setText(find(P.Desc, "Line2"), lines[2])
		end
		self:_popLive(nil)
	else
		pop.ArtFit = 1
		if P.Rarity ~= nil then
			setText(P.Rarity, rarityLine(card))
			setProp(P.Rarity, "TextColor3", rarityColor(card.Rarity).Face)
		end
		self:_popLive(card)
		local inspect = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
		if inspect ~= nil then
			setText(inspect.Label, if card.Kind == "Title" then "PREVIEW" else "INSPECT")
		end
		local equip = if P.Equip ~= nil then self._btn[P.Equip] else nil
		if equip ~= nil and fresh then
			local worn = card.Equipped == true
			equip.IsDark = worn
			equip.Dark:set(if worn then 1 else 0)
			setText(equip.Label, if worn then "EQUIPPED" else "EQUIP")
		elseif equip ~= nil then
			self:_equipLook(true)
		end
	end
	self:_popAmounts(fresh)
end

-- the row for the card the pop-up shows: the amounts you can use (D8) centred (a crate: no CONTENTS since 11-11), a
-- boost's Desc first, a skin's / title's INSPECT (PREVIEW) + EQUIP. `fresh` = at once (an open), else M12's re-lay
-- (labels roll, gone ones shrink out, the row slides, new ones pop in)
function Binder._popAmounts(self: any, fresh: boolean)
	local P = self._p
	local pop = self._pop
	local card = self:_popCard()
	if card == nil then
		return
	end
	local stack = card.Kind == "Crate" or card.Kind == "Use"
	local have = pop.Shown or 0
	local amounts, dark = {}, false
	if stack then
		amounts, dark = amountsOf(self:_stackItem(card), have, self._state)
	end
	pop.Amounts = amounts
	local row = popupRow(card.Kind, amounts)
	pop.Row = row
	local contents = if P.Contents ~= nil then self._btn[P.Contents] else nil
	if contents ~= nil then
		local on = card.Kind == "Crate" and switch("Contents", false) and row.Contents ~= nil and #P.Rows > 0
		if on then
			if fresh then
				contents.X:set(row.Contents.X)
			else
				contents.X:to(row.Contents.X, T.Arrive.Slide)
			end
		end
		contents.Shown = on
		if fresh then
			contents.A:set(if on then 1 else 0)
		end
	end
	if row.Desc ~= nil then
		pop.DescX = row.Desc
	end
	if fresh then
		pop.DescA:set(if card.Kind == "Use" then 1 else 0)
	end
	for _, pair in { { P.Inspect, row.Inspect }, { P.Equip, row.Equip } } do
		local obj, box = pair[1], pair[2]
		local b = if obj ~= nil then self._btn[obj] else nil
		if b ~= nil then
			b.Shown = not stack and box ~= nil
			b.Box = box or b.Box
			if box ~= nil then
				b.X:set(box.X)
			end
			if fresh then
				b.A:set(if b.Shown then 1 else 0)
				b.S:set(1)
			end
		end
	end
	for j, b in self._openBtns do
		local box = row.Open[j]
		local show = stack and box ~= nil
		local label = "x" .. tostring(amounts[j] or 0)
		b.IsDark = dark and show and (amounts[j] or 0) > have
		if fresh then
			b.Shown = show
			b.Amount = amounts[j]
			b.A:set(if show then 1 else 0)
			b.S:set(1)
			if show then
				b.X:set(box.X)
				b.Box = box
				setText(b.Label, label)
			end
		elseif show and b.Shown then
			if b.Amount ~= amounts[j] then
				local old = if b.Label ~= nil then b.Label.Text else label
				b.Amount = amounts[j]
				if b.Label ~= nil and old ~= label then
					self:_fxDo("Roll", b.Label, old, label)
					setText(b.Label, label)
				end
			end
			b.Box = box
			b.X:to(box.X, T.Arrive.Slide)
		elseif show and not b.Shown then
			-- a new amount pops up (UIScale 0 -> 1, 0.28 Back Out)
			b.Shown = true
			b.Amount = amounts[j]
			b.Box = box
			setText(b.Label, label)
			b.X:set(box.X)
			b.S:set(T.Arrive.Pop.From or 0)
			b.A:set(0)
			b.S:to(1, T.Arrive.Pop, T.Arrive.PopDelay)
			b.A:to(1, T.Arrive.PopFade, T.Arrive.PopDelay)
		elseif not show and b.Shown then
			-- one you can no longer use shrinks out
			b.Shown = false
			b.Amount = nil
			b.S:to(T.Arrive.Shrink.To, T.Arrive.Shrink)
			b.A:to(0, T.Arrive.Shrink)
			b.Sel:to(0, T.Select.TurnBack)
			b.Hov:to(0, T.Select.TurnBack)
		end
	end
	if self._pad ~= nil and pop.Open then
		-- (the Final look's lesson, 2026-11-05) write the row's Visible before the pad focuses (Roblox won't select a
		-- hidden button)
		for _, b in self._btn do
			if b.Kind == "Open" or b.Kind == "Contents" or b.Kind == "Inspect" or b.Kind == "Equip" then
				setVisible(b.Obj, b.Shown or b.A.V > 0.001)
			end
		end
		self:_padPopup(false)
	end
end

-- the pop-up's "xN": the new number at once with a pop, then the buttons re-lay (M10 / M12)
function Binder._popOwned(self: any, n: number, animate: boolean)
	local pop = self._pop
	local old = pop.Shown
	pop.Shown = n
	if animate and old ~= n then
		pop.OwnedPopAt = self._k.t
		pop.OwnedPopSpec = if self._moment == "Return" then T.Return.OwnedPop else (T.Arrive.OwnedPop or T.Return.OwnedPop)
	end
	setText(self._p.Owned, countText(n))
	self:_popAmounts(not animate)
end

-- M5: the pop-up grows out of its card, lands on two splats in the card's rarity colours (I1)
function Binder._popOpen(self: any, key: string, animate: boolean): boolean
	local rec = self._cards[key]
	local card = self._byKey[key] or (if rec ~= nil then rec.Data else nil)
	if card == nil then
		return false
	end
	local P = self._p
	local pop = self._pop
	local previous = pop.Key
	pop.Key = key
	pop.Open = true
	pop.Closing = false
	pop.HidesAt = nil
	pop.ListOn = false
	pop.PreviewUntil = nil
	pop.PreviewS:set(1)
	P.Popup.Visible = true
	self._catcher.Visible = true
	for _, b in self._btn do
		if b.Kind == "Contents" or b.Kind == "Open" or b.Kind == "Inspect" or b.Kind == "Equip" then
			b.Sel:set(0)
			b.Hov:set(0)
			b.Hover, b.Focus = false, false
			b.PressAt = -1e9
			if b.Wait then
				self:_spin(b, false)
			end
		end
	end
	self:_popData(true)
	if previous ~= nil and previous ~= key and self._cards[previous] ~= nil then
		self:_cardLook(self._cards[previous])
	end
	if rec ~= nil then
		self:_cardLook(rec)
	end
	local t0 = 0
	local stack = card.Kind == "Crate" or card.Kind == "Use"
	if animate then
		pop.A:set(0)
		pop.A:to(1, T.Popup.Fade)
		if Motion.PopFrom ~= "Centre" and rec ~= nil then
			local from = self:_cardCentre(rec) - self._popCentre
			pop.DX:set(from.X)
			pop.DY:set(from.Y)
			pop.S:set(T.Popup.Grow.From)
			pop.DX:to(0, T.Popup.Grow)
			pop.DY:to(0, T.Popup.Grow)
			pop.S:to(1, T.Popup.Grow)
		else
			pop.DX:set(0)
			pop.DY:set(T.Popup.CentreDrop.From)
			pop.S:set(T.Popup.CentreDrop.Scale or 0.94)
			pop.DY:to(0, T.Popup.CentreDrop)
			pop.S:to(1, T.Popup.CentreDrop)
		end
		-- the insides stack in: title, the picture, its count / rarity line, then the buttons 35 ms apart
		pop.TitleA:set(0)
		pop.TitleDY:set(T.Popup.TitleDrop.From)
		pop.TitleA:to(1, T.Popup.TitleFade)
		pop.TitleDY:to(0, T.Popup.TitleDrop)
		pop.OwnedA:set(0)
		pop.OwnedDY:set(T.Popup.OwnedDrop.From)
		pop.OwnedA:to(1, T.Popup.OwnedFade)
		pop.OwnedDY:to(0, T.Popup.OwnedDrop)
		pop.ArtA:set(0)
		pop.ArtS:set(T.Popup.ArtPop.From)
		pop.ArtA:to(1, T.Popup.ArtFade)
		pop.ArtS:to(1, T.Popup.ArtPop)
		pop.Show:set(1)
		local jj = 0
		local function popIn(b: any)
			local stagger = (T.Popup.BtnFade.Stagger or 0.035) * jj
			b.A:set(0)
			b.S:set(T.Popup.BtnPop.From)
			b.A:to(1, T.Popup.BtnFade, stagger)
			b.S:to(1, T.Popup.BtnPop, stagger)
			jj += 1
		end
		if card.Kind == "Use" then
			pop.DescA:set(0)
			pop.DescS:set(T.Popup.DescPop.From)
			pop.DescA:to(1, T.Popup.DescFade)
			pop.DescS:to(1, T.Popup.DescPop)
			jj = 1
		else
			pop.DescA:set(0)
		end
		local contents = if P.Contents ~= nil then self._btn[P.Contents] else nil
		if contents ~= nil and contents.Shown then
			popIn(contents)
		end
		if stack then
			for _, b in self._openBtns do
				if b.Shown then
					popIn(b)
				end
			end
		else
			for _, obj in { P.Inspect, P.Equip } do
				local b = if obj ~= nil then self._btn[obj] else nil
				if b ~= nil and b.Shown then
					popIn(b)
				end
			end
		end
		for _, r in pop.Rows do
			r.A:set(0)
			r.Fill:set(0)
		end
		-- I1: it lands on two splats in the card's rarity colours (plate, then face); I5: the X stamps in
		local color = if rec ~= nil then rec.Color else rarityColor(card.Rarity)
		if P.Flash ~= nil then
			self:_inkDo("OpenFlash", P.Box, color.Plate, color.Face, P.Flash)
		end
		local xs = find(P.Close, "Splat")
		if xs ~= nil then
			self:_inkDo("Stamp", xs, { Drops = T.Popup.XStamp.Drops, Delay = T.Popup.XStamp.Delay, Color = C.X })
		end
		t0 = T.Popup.Grow.Time
	else
		pop.A:set(1)
		pop.S:set(1)
		pop.DX:set(0)
		pop.DY:set(0)
		pop.TitleA:set(1)
		pop.TitleDY:set(0)
		pop.OwnedA:set(1)
		pop.OwnedDY:set(0)
		pop.ArtA:set(1)
		pop.ArtS:set(1)
		pop.Show:set(1)
		pop.DescS:set(1)
		for _, r in pop.Rows do
			r.A:set(0)
			r.Fill:set(0)
		end
	end
	pop.NoticeA:set(0)
	pop.NoticeUntil = -1e9
	-- NEW is seen once its pop-up opens (stacks: Seen; skins / titles: MarkNew, and it no longer needs its shine)
	if card.New == true then
		if stack then
			if self._actions.Seen ~= nil then
				safeCall(self._actions.Seen, card.Id)
			end
		elseif type(card.SeenKey) == "string" then
			self._shone[key] = true
			self:_markNew({ card.SeenKey })
		end
	end
	-- the pad: the ring moves to x1 / EQUIP (D27), the cards and the bars step out of the selection
	self:_padPopup(true)
	self._popOpenedFor = t0
	return true
end

-- shows the pop-up at rest on `key` (the return, M10, after the screen was away)
function Binder._popOpenNow(self: any, key: string)
	if not self._pop.Open or self._pop.Key ~= key then
		self:_popOpen(key, false)
	end
end

-- M8: X (its splat re-lands), B / Backspace / CloseCard, a tap outside, or a stack that ran out
function Binder._closePop(self: any, how: string)
	local P = self._p
	local pop = self._pop
	if not pop.Open then
		return
	end
	local rec = self._cards[pop.Key]
	local after = 0
	if how == "X" then
		local close = self._btn[P.Close]
		close.PressAt = self._k.t
		self:_inkDo("Press", P.Close, C.X, { Drops = T.Close.XDrops })
		after = T.Close.After
	end
	pop.Open = false
	pop.Closing = true
	pop.PreviewUntil = nil
	self._catcher.Visible = false
	for _, b in self._btn do
		if b.Kind == "Contents" or b.Kind == "Open" or b.Kind == "Inspect" or b.Kind == "Equip" then
			b.Hover, b.Focus = false, false
			self:_btnLook(b)
		end
	end
	if Motion.PopFrom ~= "Centre" and rec ~= nil and not rec.Leaving and rec.Btn.Parent ~= nil then
		local to = self:_cardCentre(rec) - self._popCentre
		pop.DX:to(to.X, T.Close.Shrink, after)
		pop.DY:to(to.Y, T.Close.Shrink, after)
		pop.S:to(T.Close.Shrink.To, T.Close.Shrink, after)
	else
		pop.DY:to(T.Close.CentreUp.To, T.Close.CentreUp, after)
		pop.S:to(T.Close.CentreUp.Scale or 0.96, T.Close.CentreUp, after)
	end
	pop.A:to(0, T.Close.Fade, after)
	if P.Flash ~= nil then
		self:_inkDo("Dry", P.Flash)
	end
	pop.HidesAt = self._k.t + after + T.Close.Fade.Time
	if rec ~= nil then
		self:_cardLook(rec)
	end
	if self._pad ~= nil then
		self:_call(self._pad, "Popup", nil)
		if rec ~= nil and not rec.Leaving and self._inputKind == "Gamepad" and rec.Page == self:_curPage() then
			self:_call(self._pad, "Focus", rec.Btn)
		end
	end
end

-- the pop-up gone at once (a fresh open, Reset)
function Binder._popHideNow(self: any)
	local pop = self._pop
	local wasOpen = pop.Open
	pop.Open = false
	pop.Closing = false
	pop.HidesAt = nil
	pop.ListOn = false
	pop.PreviewUntil = nil
	pop.A:set(0)
	self._p.Popup.Visible = false
	self._catcher.Visible = false
	local rec = if pop.Key ~= nil then self._cards[pop.Key] else nil
	pop.Key = nil
	self:_popLive(nil)
	if rec ~= nil then
		self:_cardLook(rec)
	end
	if wasOpen and self._pad ~= nil then
		self:_call(self._pad, "Popup", nil)
	end
end

-- M7 (only with Pages.Contents = true): CONTENTS toggles the crate for its odds and back
function Binder._contents(self: any): boolean
	local P = self._p
	local pop = self._pop
	local b = if P.Contents ~= nil then self._btn[P.Contents] else nil
	if b == nil or not pop.Open or not b.Shown or pop.Kind ~= "Crate" then
		return false
	end
	b.PressAt = self._k.t
	self:_inkDo("Press", P.Contents, C.Contents)
	pop.ListOn = not pop.ListOn
	if pop.ListOn then
		pop.Show:to(0, T.Contents.ArtOut)
		local j = 0
		for _, r in pop.Rows do
			if r.Used then
				r.A:set(0)
				r.DY:set(T.Contents.RowDrop.From)
				r.Fill:set(0)
				r.A:to(1, T.Contents.RowFade, (T.Contents.RowFade.Stagger or 0.035) * j)
				r.DY:to(0, T.Contents.RowDrop, (T.Contents.RowDrop.Stagger or 0.035) * j)
				r.Fill:to(1, T.Contents.Fill, (T.Contents.Fill.Stagger or 0.035) * j)
				j += 1
			end
		end
	else
		for _, r in pop.Rows do
			r.A:to(0, T.Contents.RowsOut)
		end
		pop.Show:to(1, T.Contents.ArtBack)
		pop.ArtS:set(T.Contents.ArtPop.From)
		pop.ArtS:to(1, T.Contents.ArtPop)
	end
	self:_btnLook(b)
	return true
end

-- M9: an amount (Open xN for a crate, USE xN for a consumable)
function Binder._amount(self: any, j: number): boolean
	local pop = self._pop
	local b = self._openBtns[j]
	local card = self:_popCard()
	if not pop.Open or card == nil or not b.Shown or b.Amount == nil then
		return false
	end
	if card.Kind ~= "Crate" and card.Kind ~= "Use" then
		return false -- never RequestUseItem for a skin or a title (CONTRACT §4.2)
	end
	b.PressAt = self._k.t
	if self._sending ~= nil or self._use ~= nil then
		return false -- one request at a time (its spinner is up)
	end
	local n = b.Amount :: number
	local isCrate = card.Kind == "Crate"
	if b.IsDark then
		self:_deny(b, "You need " .. tostring(n - (pop.Shown or 0)) .. " more.")
		return false
	end
	if isCrate and self._busy then
		self:_deny(b, "Wait for your crates to finish.")
		return false
	end
	-- I6: its green splat lands with 10 drops and holds through the hand-off; the spinner shows
	self:_inkDo("Press", b.Obj, C.Buy, { Held = true, Drops = T.OpenN.Drops })
	self:_at(T.OpenN.SpinnerIn.Delay or 0.06, function()
		local sending = self._sending or self._use
		if sending ~= nil and sending.Button == j then
			self:_spin(b, true)
		end
	end)
	if isCrate then
		self._sending = { Kind = "Open", Id = card.Id, N = n, Button = j, At = self._k.t }
		safeCall(self._actions.Open, card.Id, n)
	else
		-- a xN use = N RequestUseItem calls, each after the last one landed
		self._use = { Id = card.Id, N = n, Done = 0, Sent = 1, Button = j, At = self._k.t, LastAt = self._k.t, NextAt = nil }
		safeCall(self._actions.Use, card.Id, nil)
	end
	return true
end

-- INSPECT (a skin: the try-out room through actions.Inspect) / PREVIEW (a title: client only, its Overhead look x1.3
-- for 3 s in the pop-up; again = restarts). Its blue splat lands at its LEFT end.
function Binder._inspectPress(self: any): boolean
	local P = self._p
	local pop = self._pop
	local card = self:_popCard()
	local b = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
	if b == nil or not pop.Open or card == nil or not b.Shown or (card.Kind ~= "Skin" and card.Kind ~= "Title") then
		return false
	end
	b.PressAt = self._k.t
	self:_inkDo("Press", P.Inspect, b.Color)
	if card.Kind == "Title" then
		local PV = PT().Preview
		pop.PreviewUntil = self._k.t + (PV.Hold or 3)
		pop.PreviewS:set(PV.In.From or 0.85)
		pop.PreviewS:to(1, PV.In)
		self:_popLive(card)
		self:_btnLook(b)
		return true
	end
	local action = self._actions.Inspect
	if type(action) == "function" then
		safeCall(action, "Skin", card.SkinId or card.Id)
	else
		self:_fxDo("Soon", P.Inspect)
	end
	return true
end

-- M19 EQUIP: the splat, the label rolls to EQUIPPED as it darkens, the cards' subtitles follow, all at once
-- (optimistic); actions.Equip asks the server; Feedback("EquipRefused") rolls it back. EQUIPPED takes no press.
function Binder._equipPress(self: any): boolean
	local P = self._p
	local pop = self._pop
	local card = self:_popCard()
	local b = if P.Equip ~= nil then self._btn[P.Equip] else nil
	if b == nil or not pop.Open or card == nil or not b.Shown or (card.Kind ~= "Skin" and card.Kind ~= "Title") then
		return false
	end
	if card.Equipped == true or b.IsDark then
		return false -- EQUIPPED is a state, not a button
	end
	local action = self._actions.Equip
	b.PressAt = self._k.t
	self:_inkDo("Press", P.Equip, b.Color)
	if type(action) ~= "function" then
		self:_fxDo("Soon", P.Equip)
		return true
	end
	-- the one it replaces (the same gun's skin / the worn title), for a refusal's rollback
	local prev: any = nil
	for _, c in self._list do
		if c.Kind == card.Kind and c.Equipped == true and c.Key ~= card.Key and (card.Kind == "Title" or c.ItemId == card.ItemId) then
			prev = c.Key
		end
	end
	self._equip = { Key = card.Key, Kind = card.Kind, Id = card.Id, ItemId = card.ItemId, Prev = prev, At = self._k.t, Confirmed = false }
	self:_applyModel()
	self:_rewords()
	self:_equipLook(true)
	safeCall(action, card.Kind, if card.Kind == "Skin" then (card.SkinId or card.Id) else card.Id)
	return true
end

-- EQUIP / EQUIPPED on the open pop-up follows its card: the label rolls, the button darkens (or back)
function Binder._equipLook(self: any, animate: boolean)
	local P = self._p
	local card = self:_popCard()
	local b = if P.Equip ~= nil then self._btn[P.Equip] else nil
	if b == nil or card == nil or (card.Kind ~= "Skin" and card.Kind ~= "Title") then
		return
	end
	local worn = card.Equipped == true
	if worn == b.IsDark then
		return
	end
	b.IsDark = worn
	local EQ = PT().Equip
	local from = if worn then "EQUIP" else "EQUIPPED"
	local to = if worn then "EQUIPPED" else "EQUIP"
	if animate and b.Label ~= nil then
		self:_fxDo("Roll", b.Label, from, to)
	end
	setText(b.Label, to)
	if animate then
		b.Dark:to(if worn then 1 else 0, if worn then EQ.Darken else EQ.Undo)
	else
		b.Dark:set(if worn then 1 else 0)
	end
	if worn then
		b.Sel:to(0, T.Select.TurnBack)
		b.Hov:to(0, T.Select.TurnBack)
	end
	self:_btnLook(b)
	if self._pad ~= nil and self._pop.Open then
		self:_padPopup(false)
	end
end

-- "+" (coins / gems) and the empty state's SHOP: the Shop at its packs (D22); a missing action = "Soon!"
function Binder._shopPress(self: any, b: any, where: string): boolean
	if self._closing then
		return false
	end
	b.PressAt = self._k.t
	self:_inkDo("Press", b.Obj, b.Color)
	local action = self._actions.Shop
	if type(action) == "function" then
		safeCall(action, where)
	else
		self:_fxDo("Soon", b.Obj)
	end
	return true
end

-- a pager arrow: M3 + its pink splat CENTRED on the square (I11: lands, holds 0.35, dries), then the turn (M16)
function Binder._arrowClick(self: any, dir: number): boolean
	local a = self._arrows[if dir > 0 then 2 else 1]
	if a == nil or not a.On or self._pop.Open or self._closing then
		return false
	end
	a.PressAt = self._k.t
	local splat = a.Splat
	if splat ~= nil then
		local SPL = PT().Arrow.Splat or {}
		self:_inkDo("Stamp", splat, { Drops = SPL.Drops or 6, Color = a.Color })
		a.SplatSeq = (a.SplatSeq or 0) + 1
		local seq = a.SplatSeq
		self:_at(SPL.Hold or T.Press.Hold, function()
			if a.SplatSeq == seq then
				self:_inkDo("Dry", splat, { Time = T.Press.Dry.Time, Style = T.Press.Dry.Style, Dir = T.Press.Dry.Dir, To = 0.85 })
			end
		end)
	end
	return self:_turn(dir, "click")
end

function Binder._spin(self: any, b: any, on: boolean)
	if b.Wait == on then
		return
	end
	b.Wait = on
	if b.Spinner ~= nil then
		self:_fxDo("Spin", b.Spinner, on)
	end
	if not on and b.LabelParts ~= nil then
		for _, part in b.LabelParts do
			part.L = -1
		end
	end
end

-- frees the pressed amount (its spinner, its held splat)
function Binder._free(self: any, j: number?, now: boolean?)
	local b = if j ~= nil then self._openBtns[j] else nil
	if b == nil then
		return
	end
	self:_spin(b, false)
	self:_inkDo("Release", b.Obj, if now then { Now = true } else nil)
end

-- E5: a refused press shakes, flicks grey and says why under the buttons
function Binder._deny(self: any, b: any, text: string?)
	self:_fxDo("Deny", b.Obj)
	if text ~= nil then
		self:_notice(text)
	end
end

function Binder._notice(self: any, text: string)
	local P = self._p
	if P.Notice == nil then
		return
	end
	setText(P.Notice, text)
	local pop = self._pop
	pop.NoticeUntil = self._k.t + (T.Deny.NoticeFor or 3)
	pop.NoticeA:to(1, T.Popup.TitleFade, -(T.Popup.TitleFade.Delay or 0))
end

function Binder._touchPress(self: any, b: any)
	b.TouchAt = self._k.t
	b.PressAt = self._k.t
end

-- M6 on the pop-up's buttons (turn, halftone, +5 %); M2-style grow on BACK / X / "+" / SHOP / the arrows. No ink.
function Binder._btnLook(self: any, b: any)
	local pointer = (b.Hover and self._inputKind ~= "Touch") or (b.Focus and self._inputKind == "Gamepad")
	local sel = 0
	if b.Kind == "Contents" then
		sel = if (pointer or self._pop.ListOn) and b.Shown then 1 else 0
	elseif b.Kind == "Open" or b.Kind == "Equip" then
		sel = if pointer and b.Shown and not b.IsDark then 1 else 0
	elseif b.Kind == "Inspect" then
		sel = if (pointer or self._pop.PreviewUntil ~= nil) and b.Shown then 1 else 0
	end
	local hov = if pointer and not (b.Kind == "Equip" and b.IsDark) then 1 else 0
	if b.Sel.B ~= sel then
		b.Sel:to(sel, if sel == 1 then T.Select.Turn else T.Select.TurnBack)
	end
	if b.Hov.B ~= hov then
		local grow = if b.Kind == "Arrow" then PT().Arrow.Hover else T.Select.Grow
		b.Hov:to(hov, if hov == 1 then grow else T.Select.TurnBack)
	end
end

------------------------------------------------------------------------------------------------
-- BACK (M13) and the pad (D27)
------------------------------------------------------------------------------------------------

function Binder._back(self: any): boolean
	if self._closing then
		return false
	end
	if self._pop.Open then
		self:_closePop("Outside")
		return true
	end
	self._closing = true
	self._moment = "Close"
	self._momentAt = self._k.t
	local back = self._g.Back
	back.PressAt = self._k.t
	self:_inkDo("Press", self._p.Back, C.Back)
	-- this page's cards fold up bottom-first, then UiScreens fades the screen (its transition owns transparency)
	local n = 0
	local sp = T.CloseScreen.CardFold
	local page = self:_curPage()
	for i = #self._order, 1, -1 do
		local rec = self._cards[self._order[i]]
		if rec ~= nil and rec.Page == page then
			local delay = (sp.Stagger or 0.02) * n
			rec.A:to(0, sp, delay)
			rec.DY:to(sp.To, sp, delay)
			n += 1
		end
	end
	local d = (sp.Stagger or 0.02) * n + (T.CloseScreen.AllAfter or 0.04)
	self:_at(d, function()
		if not self._closing then
			return
		end
		self:_inkDo("Close", T.CloseScreen.All.Time + (T.CloseScreen.AllAfter or 0.04))
		safeCall(self._actions.Back)
	end)
	-- nothing took the screen away (a lobby that refused): bring the cards back
	self:_at(d + 0.8, function()
		if self._closing and self._entered then
			self._closing = false
			self:_startOpen()
		end
	end)
	return true
end

-- Esc / B / Backspace from LobbyController once its CloseCard found no card open: M13 plays and the binder goes Back
-- itself when the fold ends. true = handled; false = not shown (LobbyController goes Back).
function Binder.HandleBack(self: any): boolean
	if self._closing then
		return true
	end
	if not self:_shown() then
		return false
	end
	return self:_back()
end

-- the shown page's cards, in slot order (the pad's grid, D27)
function Binder._pageCards(self: any, page: number): { any }
	local out = {}
	for _, key in self._order do
		local rec = self._cards[key]
		if rec ~= nil and not rec.Leaving and rec.Page == page then
			table.insert(out, rec)
		end
	end
	table.sort(out, function(a: any, b: any): boolean
		return a.Slot < b.Slot
	end)
	return out
end

function Binder._padGrid(self: any)
	local pad = self._pad
	if pad == nil or self._geo == nil then
		return
	end
	local list = {}
	for _, rec in self:_pageCards(self:_curPage()) do
		table.insert(list, rec.Btn)
	end
	local opts: any = nil
	if self:_pageCount() >= 2 then
		opts = {
			OnEdge = function(dir: number, row: number, _col: number): any
				return self:_padEdge(dir, row)
			end,
			Glide = PT().RingTurn.Time,
		}
	end
	self:_call(pad, "Grid", list, self._geo.Cols, opts)
end

-- ▶ from a row's last card / ◀ from its first: the page turns and the ring lands on the same row's first / last card
-- of the new page (or its last card when that row is empty), riding the slide (M15)
function Binder._padEdge(self: any, dir: number, row: number): any
	if not self:_turn(dir, "pad") then
		return nil
	end
	local cols = self._geo.Cols
	local cards = self:_pageCards(self:_curPage())
	local want: any = nil
	for _, rec in cards do
		local r = rec.J // cols
		if r == row then
			if dir > 0 then
				want = want or rec
			else
				want = rec
			end
		end
	end
	want = want or cards[#cards]
	return if want ~= nil then want.Btn else nil
end

function Binder._padPopup(self: any, focus: boolean)
	local pad = self._pad
	if pad == nil then
		return
	end
	local P = self._p
	local row = {}
	local first: any = nil
	local contents = if P.Contents ~= nil then self._btn[P.Contents] else nil
	if contents ~= nil and contents.Shown then
		table.insert(row, contents.Obj)
	end
	for _, b in self._openBtns do
		if b.Shown then
			table.insert(row, b.Obj)
			first = first or b.Obj
		end
	end
	local inspect = if P.Inspect ~= nil then self._btn[P.Inspect] else nil
	local equip = if P.Equip ~= nil then self._btn[P.Equip] else nil
	local x: any = nil
	if inspect ~= nil and inspect.Shown then
		table.insert(row, inspect.Obj)
		x = inspect.Obj
	end
	if equip ~= nil and equip.Shown then
		table.insert(row, equip.Obj)
		-- D27: the ring on EQUIP (on INSPECT / PREVIEW when it is already worn)
		first = first or (if equip.IsDark then (if x ~= nil then x else equip.Obj) else equip.Obj)
	end
	local rec = if self._pop.Key ~= nil then self._cards[self._pop.Key] else nil
	local card = if rec ~= nil then rec.Btn else nil
	local opts: any = { Card = card, X = x, OnX = function(btn: any)
		self:_padX(btn)
	end }
	if focus then
		opts.Focus = first or row[1]
	end
	self:_call(pad, "Popup", row, opts)
end

-- the pad's X (CONTRACT §4.5): INSPECT / PREVIEW on a skin / title pop-up; CONTENTS when it is back on
function Binder._padX(self: any, btn: any)
	local P = self._p
	if btn ~= nil and btn == P.Contents then
		self:_contents()
	else
		self:_inspectPress()
	end
end

-- the pad's focus moved (gamepad): M2 on a card, M6 on a pop-up button
function Binder._padFocus(self: any, obj: any, kind: string, _index: number?)
	for _, rec in self._cards do
		local on = kind == "Card" and rec.Btn == obj
		if rec.Focus ~= on then
			rec.Focus = on
			self:_cardLook(rec)
		end
	end
	for _, b in self._btn do
		local on = (kind == "Button" or kind == "Back" or kind == "Plus" or kind == "Shop") and b.Obj == obj
		if b.Focus ~= on then
			b.Focus = on
			self:_btnLook(b)
		end
	end
end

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
