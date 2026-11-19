local f = game.ServerStorage:FindFirstChild("ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ImportStage"; f.Archivable = true; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("WL_Binder")
if not v then v = Instance.new("StringValue"); v.Name = "WL_Binder"; v.Archivable = true; v.Parent = f end
v.Value = v.Value .. [====[			skin = nil
		end
		local shown = slotShown[i]
		if shown ~= nil and shown.Id == id and shown.Skin == skin then
			return false, nil
		end
		local oldId = if shown ~= nil then shown.Id else nil
		slotShown[i] = { Id = id, Skin = skin }
		setPicture(slotPics[i], P.Slots[i].Pic, id, skin, nil, N.Slots[i])
		if animate then
			bump(N.Slots[i], T.Equip.SlotBump, T.Equip.SlotBumpTime)
		end
		return true, oldId
	end

	------------------------------------------------------------------------------------------------
	-- wiring (UiFx: activation, hover / press scale, sounds, the pad ring, touch hit areas)
	------------------------------------------------------------------------------------------------
	local wires: { any } = {}
	local pressers: { [string]: () -> () } = {}
	local function wire(button: GuiButton, fn: () -> (), opts: { [string]: any }?): any
		local o = opts or {}
		local handle: any = nil
		if UiFx ~= nil then
			handle = safe(UiFx.Button, button, {
				HoverScale = o.HoverScale or 1.06,
				PressScale = o.PressScale or 0.94,
				SelectionRing = true,
				Sound = if o.Sound == nil then "UiClick" else o.Sound,
				DripSound = false,
				Drips = false,
			})
		end
		local run = function()
			if not destroyed then
				fn()
			end
		end
		local conns: { any } = {}
		if handle ~= nil and handle.Activated ~= nil then
			table.insert(conns, handle.Activated:Connect(run))
		else
			table.insert(conns, button.Activated:Connect(run))
		end
		local record = { Button = button, Handle = handle, Connections = conns }
		table.insert(wires, record)
		return record
	end

	------------------------------------------------------------------------------------------------
	-- rows
	------------------------------------------------------------------------------------------------
	local pickRow: (any) -> ()
	local selectRow: (any, boolean, boolean) -> ()

	local function layoutRows()
		local R = rowsSpec
		if R == nil then
			return
		end
		local n = shownRows
		local contentH = R.TopPad + R.BottomPad + math.max(n - 1, 0) * R.Pitch + R.RowH
		local effH = math.max(contentH, R.DesignH)
		rowsEffH = effH
		local scrolls = contentH > R.DesignH + 0.5
		local lw = boxSize(P.List)
		edit(P.Rows, "CanvasSize", UDim2.fromScale(R.DesignW / lw, effH / math.max(R.ParentH, 1)))
		edit(P.Rows, "ScrollingEnabled", scrolls)
		edit(P.Rows, "ScrollBarThickness", if scrolls then 6 else 0)
		if not scrolls then
			edit(P.Rows, "CanvasPosition", Vector2.zero)
		end
		for i = 1, n do
			local nd = rowPool[i].Node
			local cy = R.TopPad + (i - 1) * R.Pitch + R.RowH / 2
			nd.BasePos = UDim2.fromScale((R.RowLeft + R.RowW / 2) / R.DesignW, cy / effH)
			nd.BaseSize = UDim2.fromScale(R.RowW / R.DesignW, R.RowH / effH)
			nd.PW, nd.PH = R.DesignW, effH
			nd.Dirty = true
		end
	end

	local function scrollTo(i: number)
		local R = rowsSpec
		if R == nil or not P.Rows.ScrollingEnabled then
			return
		end
		local window = P.Rows.AbsoluteSize.Y
		if window <= 1 then
			return
		end
		local k = window / R.DesignH -- px per design px
		local top = (R.TopPad + (i - 1) * R.Pitch) * k
		local bottom = top + R.RowH * k
		local y = P.Rows.CanvasPosition.Y
		if top - R.TopPad * k < y then
			y = top - R.TopPad * k
		elseif bottom + R.BottomPad * k > y + window then
			y = bottom + R.BottomPad * k - window
		end
		local maxY = math.max(0, rowsEffH * k - window)
		edit(P.Rows, "CanvasPosition", Vector2.new(0, math.clamp(y, 0, maxY)))
	end

	local function makeRow(i: number): any
		local f = P.RowTemplate:Clone()
		f.Name = "Row" .. i
		for _, d in f:GetDescendants() do
			if d.Name == "UiFxHitArea" then
				d:Destroy()
			end
		end
		mark(f)
		f.Visible = false
		f.Parent = P.Rows
		local R = rowsSpec or { RowW = 332.1, RowH = 74.9, DesignW = 456.8, DesignH = 521.2 }
		local r: any = {
			Index = i,
			Frame = f,
			Rest = need(f, "Rest"),
			Sel = need(f, "Sel"),
			Check = need(f, "Check"),
			Fill = need(f, "Rest.Card.Fill"),
			Art = need(f, "Rest.Card.Art"),
			RestLabel = need(f, "Rest.Label"),
			SelLabel = need(f, "Sel.Label"),
			Lock = need(f, "Rest.Lock"),
			SelPicHost = need(f, "Sel.Pic"),
			SelP = 0,
			Selected = false,
		}
		need(f, "Sel.Static").Visible = false
		r.Check.Visible = true
		r.Sel.Visible = false
		r.Rest.Visible = true
		r.Gradient = r.Fill:FindFirstChildOfClass("UIGradient")
		r.Node = node(f, N.List, { PW = R.DesignW, PH = R.DesignH, Fixed = true })
		r.RestN = node(r.Rest, r.Node, { PW = R.RowW, PH = R.RowH, Fixed = true })
		r.SelN = node(r.Sel, r.Node, { PW = R.RowW, PH = R.RowH, Fixed = true })
		r.CheckN = node(r.Check, r.Node, { PW = R.RowW, PH = R.RowH, Fixed = true })
		r.LockN = node(r.Lock, r.RestN, { PW = R.RowW, PH = R.RowH, Fixed = true })
		set(r.CheckN, "S", 0)
		r.SelN.A = 0
		r.ArtPic = safe(LoadoutStage.picture, r.Art, nil, nil)
		wire(f, function()
			pickRow(r)
		end, { HoverScale = 1.03 })
		rowPool[i] = r
		return r
	end

	local function ensureSelPic(r: any)
		if r.SelPic == nil then
			r.SelPic = safe(LoadoutStage.picture, r.SelPicHost, nil, nil)
		end
		if r.SelPic ~= nil and (r.SelPicId ~= r.PicId or r.SelPicSkin ~= r.PicSkin or not r.SelPicSet) then
			r.SelPicId, r.SelPicSkin, r.SelPicSet = r.PicId, r.PicSkin, true
			setPicture(r.SelPic, r.SelPicHost, r.PicId, r.PicSkin, nil, r.SelN)
		end
	end

	local function paintSel(r: any)
		local p = r.SelP
		local a = math.clamp(p, 0, 1)
		r.RestN.A = 1 - a
		r.RestN.Dx = 20.3 * p
		r.RestN.Dirty = true
		r.SelN.A = a
		r.SelN.Dx = -58 * (1 - p)
		r.SelN.Dirty = true
		r.Rest.Visible = a < 0.999
		r.Sel.Visible = a > 0.001
	end
	local function setSelP(r: any, v: number)
		r.SelP = v
		paintSel(r)
	end
	selectRow = function(r: any, on: boolean, instant: boolean)
		local key = "sel" .. r.Index
		if instant then
			m:cancel(key)
			setSelP(r, if on then 1 else 0)
			return
		end
		m:tween(key, r, setSelP, r.SelP, if on then 1 else 0, if on then T.Select.Slide else T.Select.Old)
	end

	-- one row's words, colours, padlock, check and picture; true = it just became yours (the unlock plays)
	local function fillRow(r: any, entry: any, kind: string, animate: boolean): boolean
		local key = keyOf(entry, kind)
		local same = r.Key == key and r.Kind == kind
		r.Entry, r.Kind, r.Key = entry, kind, key
		local colors = Model.rarityColors(entry.Rarity)
		if r.Gradient ~= nil then
			r.Gradient.Color = ColorSequence.new(colors.Top, colors.Bottom)
		end
		local name = if kind == "Skin" then Model.skinTitle(entry) else Model.rowName(entry.Id, ctx)
		setText(r.RestLabel, name)
		setText(r.SelLabel, name)
		local locked = if kind == "Skin" then entry.Owned ~= true else entry.Locked == true
		local unlocking = animate and same and kind == "Item" and r.Locked == true and not locked
		r.Locked = locked
		if not unlocking then
			labelColor(r.RestLabel, if locked then C.RowName else WHITE)
			r.Lock.Visible = locked
			set(r.LockN, "S", 1)
			set(r.LockN, "Dy", 0)
			set(r.LockN, "A", 1)
		end
		local equipped = if kind == "Skin" then entry.Worn == true else entry.InLoadout == true
		if animate and same then
			-- M8: the check leaves the old row and pops on the new one
			if equipped and not r.Equipped then
				set(r.CheckN, "S", 0)
				tw(r.CheckN, "S", 0, 1, T.Equip.CheckIn, T.Equip.CheckDelay)
			elseif r.Equipped and not equipped then
				tw(r.CheckN, "S", r.CheckN.S, 0, T.Equip.CheckOut)
			end
		else
			set(r.CheckN, "S", if equipped then 1 else 0)
		end
		r.Equipped = equipped
		local id = if kind == "Skin" then (if gun ~= nil then gun.Id else nil) else entry.Id
		local skin = if kind == "Skin" then entry.SkinId else wornOf(entry.Id)
		if skin == Model.DefaultSkin then
			skin = nil
		end
		if r.PicId ~= id or r.PicSkin ~= skin or r.PicTint ~= colors.Bottom or not r.PicSet then
			r.PicId, r.PicSkin, r.PicTint, r.PicSet = id, skin, colors.Bottom, true
			setPicture(r.ArtPic, r.Art, id, skin, colors.Bottom, r.RestN)
		end
		if r.Selected then
			ensureSelPic(r)
		end
		return unlocking
	end

	local function setRows(l: { any }, kind: string)
		for i, entry in l do
			local r = rowPool[i] or makeRow(i)
			r.Frame.Visible = true
			fillRow(r, entry, kind, false)
		end
		for i = #l + 1, #rowPool do
			local r = rowPool[i]
			r.Frame.Visible = false
			r.Selected = false
			selectRow(r, false, true)
		end
		shownRows = #l
		listKind = kind
		layoutRows()
	end

	-- M9: the padlock pops off, the name turns white, then the toast
	local function unlockRow(r: any)
		lastUnlockAt = m.t
		local B = T.Buy
		r.Lock.Visible = true
		set(r.LockN, "S", 1)
		set(r.LockN, "Dy", 0)
		set(r.LockN, "A", 1)
		tw(r.LockN, "S", 1, B.LockTo, B.Lock, B.LockDelay)
		tw(r.LockN, "Dy", 0, B.LockDy, B.Lock, B.LockDelay)
		tw(r.LockN, "A", 1, 0, B.Lock, B.LockDelay)
		m:at(B.LockDelay, function()
			labelColor(r.RestLabel, WHITE)
		end)
		m:at(B.LockDelay + B.Lock.Time, function()
			if not r.Locked then
				r.Lock.Visible = false
				set(r.LockN, "S", 1)
				set(r.LockN, "Dy", 0)
				set(r.LockN, "A", 1)
			end
		end)
		local words = if pendingBought ~= nil then pendingBought.Words else string.upper(FinalModel.name(r.Key, ctx)) .. " IS YOURS"
		pendingBought = nil
		m:cancel("boughtFallback")
		m:at(B.ToastDelay, function()
			toast(words)
		end, "boughtToast")
	end

	------------------------------------------------------------------------------------------------
	-- the info panel (M6 / M7)
	------------------------------------------------------------------------------------------------
	local function setTitle(text: string, animate: boolean)
		if animate and text == nameText then
			return
		end
		nameText = text
		if animate then
			roll(N.Name, function()
				setText(P.Name, text)
			end, S.NameOut, S.NameIn, 58)
		else
			stopRoll(N.Name)
			setText(P.Name, text)
		end
	end
	local function setDescription(text: string, animate: boolean)
		if animate and text == descText then
			return
		end
		descText = text
		setText(P.Description, text)
		if animate then
			tw(N.Desc, "A", 0, 1, T.Select.Fade)
		else
			set(N.Desc, "A", 1)
		end
	end

	local function showMastery(item: any, animate: boolean, delay: number, arcSpec: any, countSpec: any)
		local kills = 0
		if item ~= nil then
			kills = tonumber(item.Kills) or FinalModel.kills(item.Id, data())
		end
		local ms = Model.mastery(kills)
		masteryFor = if item ~= nil then item.Id else nil
		setText(P.Tier, tostring(ms.Tier))
		setText(P.KillsGoal, if ms.Goal ~= nil then FinalModel.fmt(ms.Goal) else "MAX")
		countTo(killsRec, FinalModel.fmt(ms.Now), ms.Now, "", animate, 0, countSpec, delay)
		if animate then
			setArc(nil, 0)
			m:tween("arc", nil, setArc, 0, ms.Frac, arcSpec, delay)
		else
			m:cancel("arc")
			setArc(nil, ms.Frac)
		end
	end

	local function showStats(item: any, animate: boolean, delay: number, s: any, fromOld: boolean)
		statsFor = if item ~= nil then item.Id else nil
		local rows = if item ~= nil then Model.stats(item.Id, data(), ctx) else {}
		for j = 1, 5 do
			local st = rows[j]
			setText(P.Stat[j].Label, if st ~= nil then st.Label else "")
			local value = if st ~= nil then st.Value else "–"
			local number = if st ~= nil then st.Number else nil
			local rec = statRecs[j]
			local from = if fromOld and rec.To ~= nil then rec.V else 0
			local d = delay + (j - 1) * T.Select.CountStagger
			countTo(rec, value, number, if st ~= nil then st.Suffix else "", animate and number ~= nil, from, s, d)
			if animate and number ~= nil and fromOld then
				m:at(d, function()
					bump(N.Values[j], T.Select.Bump, T.Select.BumpTime)
				end)
			end
		end
	end

	local function actionFor(): any
		local item = itemShown()
		if item == nil then
			return { State = "None", Text = "", Color = WHITE, Inert = true }
		end
		if viewName == "Skins" then
			return Model.action("Skins", item, current())
		end
		return Model.action("Guns", item)
	end
	local function refreshAction(animate: boolean)
		local a = table.clone(actionFor())
		local item = itemShown()
		local purchase = if view ~= nil then view.Purchase else nil
		if a.State == "Buy" and type(purchase) == "table" and purchase.Phase == "Pending" and item ~= nil and purchase.ItemId == item.Id then
			a.Inert = true -- sent: the answer is on its way
		end
		local old = actionState
		actionState = a
		edit(P.Action, "Visible", a.State ~= "None")
		if old == nil or not animate then
			stopRoll(N.ActionLabel)
			setText(P.ActionLabel, a.Text)
			m:cancel("actionColor")
			edit(P.ActionFace, "ImageColor3", a.Color)
		else
			if old.Text ~= a.Text then
				roll(N.ActionLabel, function()
					setText(P.ActionLabel, a.Text)
				end, S.ActionOut, S.ActionIn, 30)
			end
			if old.Color ~= a.Color then
				m:tween("actionColor", nil, function(_: any, c: Color3)
					edit(P.ActionFace, "ImageColor3", c)
				end, P.ActionFace.ImageColor3, a.Color, T.Action.Color)
			end
			if old.State ~= a.State then
				bump(N.Action, T.Action.Bump, T.Action.BumpTime)
			end
		end
		if UiFx ~= nil and actionInert ~= a.Inert then
			actionInert = a.Inert
			safe(UiFx.Button, P.Action, { HoverScale = if a.Inert then 1 else 1.06, PressScale = if a.Inert then 1 else 0.94 })
		end
	end

	local function refreshFavorite()
		local item = itemShown()
		local shown = item ~= nil and viewName == "Guns" and item.Owned == true
		edit(P.Favorite, "Visible", shown)
		favLit = shown and favoriteOf(item.Id)
		edit(P.FavoriteFill, "Visible", favLit)
	end

	local function showStage(how: string)
		local item = itemShown()
		local id: string?, skin: string? = nil, nil
		local state: any = { Kind = "Gun" }
		if item ~= nil then
			id = item.Id
			if viewName == "Skins" then
				local e = current()
				skin = if e ~= nil then e.SkinId else nil
			else
				skin = wornOf(item.Id)
			end
			if skin == Model.DefaultSkin then
				skin = nil
			end
			state = { Locked = false, Soon = false, Kind = FinalModel.kindOf(item.Id, ctx) }
		end
		if stageShown.Id == id and stageShown.Skin == skin then
			return
		end
		stageShown.Id, stageShown.Skin = id, skin
		safe(function()
			stage:Show(id, skin, state, how)
		end)
		self.Preview = stage.Preview
		for _, d in P.Stage:GetChildren() do
			if not template[d] and d:GetAttribute(RUNTIME) == nil then
				mark(d)
			end
		end
		if how == "Swap" then
			tw(N.Stage, "S", N.Stage.S, 0.9, S.StageOut)
			m:at(S.StageOut.Time, function()
				set(N.Stage, "S", T.Open.GunFrom)
				set(N.Stage, "Rot", -6)
				tw(N.Stage, "S", T.Open.GunFrom, 1, T.Open.Gun)
				tw(N.Stage, "Rot", -6, 0, T.Open.Gun)
			end, "stageIn")
		end
	end

	local function markSeen(id: string)
		local keys = safe(WeaponsModel.newKeys, id, data(), ctx)
		if type(keys) ~= "table" or #keys == 0 then
			return
		end
		local fresh = {}
		for _, k in keys do
			if not seenSent[k] then
				seenSent[k] = true
				table.insert(fresh, k)
			end
		end
		if #fresh > 0 then
			safe(actions.MarkSeen, fresh)
		end
	end

	local function showInfo(animate: boolean)
		local item = itemShown()
		if item == nil then
			setTitle("", false)
			setDescription("", false)
			showMastery(nil, false, 0, T.Select.Arc, T.Select.Count)
			showStats(nil, false, 0, T.Select.Count, false)
		else
			local entry = current()
			if viewName == "Skins" then
				setTitle(Model.skinTitle(entry), animate)
				setDescription(Model.skinLine(entry, FinalModel.name(item.Id, ctx)), animate)
			else
				setTitle(Model.title(item.Id, ctx), animate)
				setDescription(Model.description(item.Id), animate)
			end
			if masteryFor ~= item.Id or not animate then
				showMastery(item, animate, 0, T.Select.Arc, T.Select.Count)
			end
			if statsFor ~= item.Id or not animate then
				showStats(item, animate, 0, T.Select.Count, true)
			end
		end
		refreshAction(animate)
		refreshFavorite()
		showStage(if animate then "Swap" else "Instant")
		if item ~= nil and viewName == "Guns" then
			local id = item.Id
			m:at(0.05, function()
				markSeen(id)
			end, "seen")
		end
	end

	------------------------------------------------------------------------------------------------
	-- the pad graph (PLAN §6)
]====]
return "WL_Binder part 3/6: " .. #v.Value
