local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WL_Binder")
if not v then v = Instance.new("StringValue"); v.Name = "WL_Binder"; v.Archivable = true; v.Parent = f end
v.Value = v.Value .. [====[	------------------------------------------------------------------------------------------------
	local function linkGraph()
		local shown: { GuiObject } = {}
		for i = 1, shownRows do
			shown[i] = rowPool[i].Frame
		end
		local selRow = shown[sel] or shown[1]
		local openSlotButton = P.Slots[slot].Button
		local openTab = P.Tabs[loadoutIndex].Button
		for i, f in shown do
			f.NextSelectionUp = if i > 1 then shown[i - 1] else openSlotButton
			f.NextSelectionDown = if i < #shown then shown[i + 1] else P.Skins
			f.NextSelectionRight = P.Preview
		end
		for i = 1, 3 do
			local b = P.Slots[i].Button
			edit(b, "NextSelectionLeft", if i > 1 then P.Slots[i - 1].Button else nil)
			edit(b, "NextSelectionRight", if i < 3 then P.Slots[i + 1].Button else P.Preview)
			edit(b, "NextSelectionUp", openTab)
			edit(b, "NextSelectionDown", selRow or P.Skins)
		end
		for i = 1, 4 do
			local b = P.Tabs[i].Button
			edit(b, "NextSelectionLeft", if i > 1 then P.Tabs[i - 1].Button else nil)
			edit(b, "NextSelectionRight", if i < 4 then P.Tabs[i + 1].Button else P.Close)
			edit(b, "NextSelectionDown", openSlotButton)
		end
		local favShown = P.Favorite.Visible
		edit(P.Preview, "NextSelectionLeft", selRow or openSlotButton)
		edit(P.Preview, "NextSelectionRight", P.Action)
		edit(P.Preview, "NextSelectionDown", P.Charms)
		edit(P.Preview, "NextSelectionUp", if favShown then P.Favorite else P.Close)
		edit(P.Action, "NextSelectionLeft", P.Preview)
		edit(P.Action, "NextSelectionUp", if favShown then P.Favorite else P.Close)
		edit(P.Action, "NextSelectionDown", P.Wraps)
		edit(P.Favorite, "NextSelectionDown", P.Action)
		edit(P.Favorite, "NextSelectionLeft", P.Preview)
		edit(P.Favorite, "NextSelectionUp", P.Close)
		edit(P.Skins, "NextSelectionRight", P.Charms)
		edit(P.Charms, "NextSelectionLeft", P.Skins)
		edit(P.Charms, "NextSelectionRight", P.Wraps)
		edit(P.Wraps, "NextSelectionLeft", P.Charms)
		edit(P.Wraps, "NextSelectionRight", P.Action)
		for _, b in { P.Skins, P.Charms, P.Wraps } do
			edit(b, "NextSelectionUp", selRow or openSlotButton)
		end
		edit(P.Close, "NextSelectionDown", if favShown then P.Favorite else P.Action)
		edit(P.Close, "NextSelectionLeft", P.Tabs[4].Button)
	end

	------------------------------------------------------------------------------------------------
	-- selection, slots, skins, loadouts (M2 / M3 / M6 / M10)
	------------------------------------------------------------------------------------------------
	local function selectIndex(i: number, how: string)
		local r = rowAt(i)
		if r == nil then
			return
		end
		local instant = how == "instant"
		if i == sel and r.Selected and not instant then
			return
		end
		local old = rowAt(sel)
		if old ~= nil and old ~= r and old.Selected then
			old.Selected = false
			selectRow(old, false, instant)
		end
		sel = i
		r.Selected = true
		selectRow(r, true, instant)
		ensureSelPic(r)
		if not instant then
			bump(r.Node, T.Select.Pop, T.Select.Slide.Time)
			scrollTo(i)
		end
		showInfo(not instant)
		linkGraph()
	end

	pickRow = function(r: any)
		if not interactive() or r.Index > shownRows then
			return
		end
		selectIndex(r.Index, "click")
	end

	-- the rows fold out (fade + X -16, 15 ms apart), then the new list rises (X -40 -> 0, 35 ms apart)
	local function swapRows(preferKey: string?, how: string)
		transition += 1
		local serial = transition
		local function land(animate: boolean)
			pendingSwap = false
			local fresh, kind = buildList()
			list = fresh
			for _, r in rowPool do
				r.Selected = false
				selectRow(r, false, true)
			end
			setRows(list, kind)
			edit(P.Rows, "CanvasPosition", Vector2.zero)
			sel = indexIn(list, kind, preferKey)
			local r = rowAt(sel)
			if r ~= nil then
				r.Selected = true
				selectRow(r, true, true)
				ensureSelPic(r)
			end
			for i = 1, shownRows do
				local row = rowPool[i]
				resetNode(row.Node)
				if animate then
					enter(row.Node, { Dx = T.Rows.Dx, A = 0 }, T.Rows.In, (i - 1) * T.Rows.Stagger)
				end
			end
			showInfo(animate)
			scrollTo(sel)
			linkGraph()
		end
		if how == "instant" or shownRows == 0 then
			land(how ~= "instant")
			return
		end
		pendingSwap = true
		local n = shownRows
		for i = 1, n do
			local row = rowPool[i]
			local d = (i - 1) * 0.015
			tw(row.Node, "A", row.Node.A, 0, S.Fold, d)
			tw(row.Node, "Dx", row.Node.Dx, -16, S.Fold, d)
		end
		local foldEnd = S.Fold.Time + (n - 1) * 0.015
		busyUntil = m.t + foldEnd + 0.12
		m:at(foldEnd, function()
			if serial == transition and not destroyed then
				land(true)
			end
		end, "rowsSwap")
	end

	local function openSlot(i: number, how: string)
		if i < 1 or i > 3 then
			return
		end
		if i == slot and viewName == "Guns" and how ~= "instant" then
			return
		end
		local old = slot
		slot = i
		viewName = "Guns"
		gun = nil
		slotLook(old, false)
		slotLook(i, true)
		if how == "instant" then
			stopRoll(N.Header)
			setText(P.HeaderLabel, Model.SlotLabels[i])
		else
			if old ~= i then
				set(N.SlotSels[i], "S", T.Slot.LookFrom)
				tw(N.SlotSels[i], "S", T.Slot.LookFrom, 1, T.Slot.Look)
			end
			roll(N.Header, function()
				setText(P.HeaderLabel, Model.SlotLabels[i])
			end, S.HeaderOut, S.HeaderIn, 26)
		end
		swapRows(nil, how)
	end

	local function skinsView(on: boolean, how: string?)
		local animate = how ~= "instant"
		if on then
			if viewName == "Skins" then
				return
			end
			local item = itemShown()
			if item == nil then
				return
			end
			if #skinsOf(item.Id) <= 1 then
				shakeNode(N.BarButtons[1])
				playSound("UiError")
				toast("The " .. FinalModel.name(item.Id, ctx) .. " has no skins yet", SHORT_TOAST)
				return
			end
			gun = item
			viewName = "Skins"
			if animate then
				roll(N.Header, function()
					setText(P.HeaderLabel, Model.SkinsLabel)
				end, S.HeaderOut, S.HeaderIn, 26)
			else
				stopRoll(N.Header)
				setText(P.HeaderLabel, Model.SkinsLabel)
			end
			swapRows(nil, if animate then "click" else "instant")
		else
			if viewName ~= "Skins" then
				return
			end
			local back = gun
			viewName = "Guns"
			gun = nil
			if animate then
				roll(N.Header, function()
					setText(P.HeaderLabel, Model.SlotLabels[slot])
				end, S.HeaderOut, S.HeaderIn, 26)
			else
				stopRoll(N.Header)
				setText(P.HeaderLabel, Model.SlotLabels[slot])
			end
			swapRows(if back ~= nil then back.Id else nil, if animate then "click" else "instant")
		end
	end

	-- the profile changed while shown: rows in place (no jumping), the unlock, the check moving, the slots
	local function refreshAll(animate: boolean, skipSlots: boolean?)
		local fresh, kind = buildList()
		local byKey: { [string]: any } = {}
		for _, e in fresh do
			byKey[keyOf(e, kind)] = e
		end
		local same = #fresh == shownRows and kind == listKind
		if same then
			for i = 1, shownRows do
				if byKey[rowPool[i].Key] == nil then
					same = false
					break
				end
			end
		end
		if viewName == "Skins" and gun ~= nil then
			for _, it in itemsOf(slot) do
				if it.Id == gun.Id then
					gun = it
				end
			end
		end
		if not same then
			local keep = if rowAt(sel) ~= nil then rowAt(sel).Key else nil
			list = fresh
			for _, r in rowPool do
				r.Selected = false
				selectRow(r, false, true)
			end
			setRows(list, kind)
			sel = indexIn(list, kind, keep)
			local r = rowAt(sel)
			if r ~= nil then
				r.Selected = true
				selectRow(r, true, true)
				ensureSelPic(r)
			end
			showInfo(false)
		else
			for i = 1, shownRows do
				local r = rowPool[i]
				local e = byKey[r.Key]
				list[i] = e
				if fillRow(r, e, kind, animate) then
					unlockRow(r)
				end
			end
			if viewName == "Skins" and current() ~= nil then
				local entry = current()
				setTitle(Model.skinTitle(entry), animate)
			end
			refreshAction(animate)
			refreshFavorite()
			showStage(if animate then "Swap" else "Instant")
		end
		if not skipSlots then
			for i = 1, 3 do
				local changed, oldId = refreshSlotPicture(i, animate)
				if changed and animate and equipPending ~= nil and equipPending.Slot == i then
					if i == 3 then
						toast(Model.replaceText(Model.slotItem(loadout(), i) or "", oldId, ctx))
					end
					equipPending = nil
				end
			end
		end
		linkGraph()
	end

	-- M2: another loadout tab (the profile's Selected changed)
	local function switchLoadout(index: number, animate: boolean)
		loadoutIndex = index
		for i = 1, 4 do
			tabTo(i, i == index, not animate)
		end
		if animate then
			for i = 1, 3 do
				local n = N.Slots[i]
				tw(n, "A", n.A, 0, S.Fold, (i - 1) * 0.015)
				m:at(0.10, function()
					refreshSlotPicture(i, false)
					enter(n, { Dy = T.Open.SlotsDy, A = 0 }, T.Open.Slots, (i - 1) * T.Open.SlotsStagger)
				end, "slotSwap" .. i)
			end
		else
			for i = 1, 3 do
				refreshSlotPicture(i, false)
			end
		end
		if pendingSwap then
			return -- the rows land with the newest profile
		end
		refreshAll(animate, true)
		if viewName == "Guns" then
			local inSlot = Model.slotItem(loadout(), slot)
			for i = 1, shownRows do
				if rowPool[i].Key == inSlot and i ~= sel then
					selectIndex(i, if animate then "click" else "instant")
					break
				end
			end
		end
	end

	-- the screen as at rest, the slot and selection kept (the first fill, a fresh open)
	local function fill()
		loadoutIndex = loadoutOf(data())
		for i = 1, 4 do
			tabTo(i, i == loadoutIndex, true)
		end
		viewName = "Guns"
		gun = nil
		slot = 1
		for i = 1, 3 do
			slotLook(i, i == 1)
			refreshSlotPicture(i, false)
		end
		stopRoll(N.Header)
		setText(P.HeaderLabel, Model.SlotLabels[1])
		transition += 1
		pendingSwap = false
		busyUntil = 0
		local fresh, kind = buildList()
		list = fresh
		for _, r in rowPool do
			r.Selected = false
			selectRow(r, false, true)
		end
		setRows(list, kind)
		edit(P.Rows, "CanvasPosition", Vector2.zero)
		sel = indexIn(list, kind, nil)
		local r = rowAt(sel)
		if r ~= nil then
			r.Selected = true
			selectRow(r, true, true)
			ensureSelPic(r)
		end
		showInfo(false)
		scrollTo(sel)
		linkGraph()
	end

	------------------------------------------------------------------------------------------------
	-- presses
	------------------------------------------------------------------------------------------------
	local function pressBuy(item: any)
		local purchase = if view ~= nil then view.Purchase else nil
		if type(purchase) == "table" and purchase.Phase == "Pending" then
			return
		end
		local short = FinalModel.need(item.Id, data(), ctx)
		if short > 0 then
			shakeNode(N.Action)
			playSound("UiError")
			toast(FinalModel.toast("Poor", { Need = short }), SHORT_TOAST)
			return
		end
		playSound("UiConfirm")
		local entry = { ItemId = item.Id, SkinId = Model.DefaultSkin }
		-- ShopModel's two phases in one press: the first call arms (Confirm), the second sends (Pending)
		safe(actions.Buy, entry)
		safe(actions.Buy, entry)
	end

	local function pressAction()
		if not interactive() then
			return
		end
		local a = actionState
		local item = itemShown()
		if a == nil or item == nil or a.State == "None" then
			return
		end
		if a.Inert then
			return
		end
		if a.State == "Equip" then
			playSound("UiConfirm")
			equipPending = { ItemId = item.Id, Slot = slot, At = m.t }
			safe(actions.Equip, item.Id)
		elseif a.State == "Buy" then
			pressBuy(item)
		elseif a.State == "Wear" then
			local skin = current()
			if skin == nil then
				return
			end
			if item.Locked then
				shakeNode(N.Action)
				playSound("UiError")
				toast(FinalModel.toast("BuyFirst", { Name = FinalModel.name(item.Id, ctx) }), SHORT_TOAST)
				return
			end
			playSound("UiConfirm")
			wornOverlay[item.Id] = { Skin = skin.SkinId, Until = m.t + Binder.WornHold }
			safe(actions.WearSkin, item.Id, skin.SkinId)
			refreshAll(true)
			toast(FinalModel.toast("Worn", { Name = FinalModel.name(item.Id, ctx), SkinName = skin.Name }), SHORT_TOAST)
		elseif a.State == "InCrates" then
			shakeNode(N.Action)
			playSound("UiError")
			toast(Model.skinLine(current(), FinalModel.name(item.Id, ctx)), SHORT_TOAST)
		end
	end

	local function pressFavorite()
		if not interactive() then
			return
		end
		local item = itemShown()
		if item == nil or viewName ~= "Guns" or not item.Owned then
			return
		end
		local on = not favoriteOf(item.Id)
		favOverlay[item.Id] = { On = on, Until = m.t + Binder.FavoriteHold }
		safe(actions.Favorite, item.Id, on)
		refreshFavorite()
		bump(N.Fav, T.Favorite.Pop, T.Favorite.PopTime)
	end

	local function pressPreview()
		if destroyed or openState == "Closing" or openState == "Closed" then
			return
		end
		local item = itemShown()
		if item == nil then
			return
		end
		local skin: string? = nil
		if viewName == "Skins" then
			local e = current()
			skin = if e ~= nil then e.SkinId else nil
		else
			skin = wornOf(item.Id)
		end
		if skin == Model.DefaultSkin then
			skin = nil
		end
		local id = item.Id
		m:at(0.12, function()
			if destroyed then
				return
			end
			if type(actions.Preview) == "function" then
				safe(actions.Preview, id, skin)
			else
				safe(actions.Soon, P.Preview, "Preview")
			end
		end, "preview")
	end

	local function pressSkins()
		if not interactive() then
			return
		end
		skinsView(viewName ~= "Skins")
	end

	local function pressSlot(i: number)
		if not interactive() then
			return
		end
		openSlot(i, "click")
	end

	local function pressLoadout(i: number)
		if not interactive() then
			return
		end
		safe(actions.SelectLoadout, i)
	end

	-- M11: the close (X, B, Backspace): the rows fold up bottom-first, then everything fades; then Back
	local startClose: () -> ()
	local function restoreShown()
		openState = "Shown"
		closedAt = nil
		m:clear()
		screenAlpha = 1
		for _, n in nodes do
			resetNode(n)
		end
		transition += 1
		pendingSwap = false
		busyUntil = 0
		hideToast()
		hideSoon()
		edit(P.Stage, "Visible", true)
		for i, r in rowPool do
			local shown = i <= shownRows
			r.Selected = shown and i == sel
			selectRow(r, r.Selected, true)
			set(r.CheckN, "S", if shown and r.Equipped then 1 else 0)
			r.Lock.Visible = r.Locked == true
		end
		for i = 1, 4 do
			tabTo(i, i == loadoutIndex, true)
		end
		stageShown.Id, stageShown.Skin = nil, nil
		showInfo(false)
		if gui.Enabled then
			setBlur(nil, T.Open.BlurSize)
		end
	end
	startClose = function()
		if openState == "Closing" or openState == "Closed" then
			return
		end
		openState = "Closing"
		transition += 1
		pendingSwap = false
		local n = shownRows
		for i = 1, n do
			local r = rowPool[i]
			local d = T.Close.RowsStagger * (n - i)
			tw(r.Node, "A", r.Node.A, 0, T.Close.Rows, d)
			tw(r.Node, "Dy", r.Node.Dy, T.Close.RowsDy, T.Close.Rows, d)
		end
		local d = T.Close.RowsStagger * n + T.Close.Rows.Time
		m:tween("screenA", nil, function(_: any, v: number)
			screenAlpha = v
		end, screenAlpha, 0, T.Close.All, d)
		blurTo(0, T.Close.Blur, d)
		m:at(d, function()
			safe(function()
				stage:Show(nil, nil, { Kind = "Gun" }, "Swap")
			end)
			stageShown.Id, stageShown.Skin = nil, nil
		end)
		m:at(d + T.Close.Blur.Time + 0.01, function()
			if destroyed or openState ~= "Closing" then
				return
			end
			openState = "Closed"
			closedAt = m.t
			safe(actions.Back)
		end, "closeBack")
	end

	pressers.Close = function()
		startClose()
	end
	pressers.Preview = pressPreview
	pressers.Action = pressAction
	pressers.Skins = pressSkins
	pressers.Charms = function()
		soon("Charms")
	end
	pressers.Wraps = function()
		soon("Wraps")
	end
	pressers.Favorite = pressFavorite
	for i = 1, 4 do
		pressers["Tab" .. i] = function()
			pressLoadout(i)
		end
	end
	for i = 1, 3 do
		pressers["Slot" .. i] = function()
			pressSlot(i)
		end
	end

	wire(P.Close, pressers.Close)
	wire(P.Preview, pressers.Preview)
	wire(P.Action, pressers.Action, { Sound = false }) -- its own sounds: UiConfirm / UiError
	wire(P.Skins, pressers.Skins)
	wire(P.Charms, pressers.Charms)
	wire(P.Wraps, pressers.Wraps)
	wire(P.Favorite, pressers.Favorite)
	for i = 1, 4 do
		wire(P.Tabs[i].Button, pressers["Tab" .. i])
	end
	for i = 1, 3 do
]====]
return "WL_Binder part 4/6: " .. #v.Value
