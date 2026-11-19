local f = game.ServerStorage:FindFirstChild("ShopV2ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ShopV2ImportStage"; f.Archivable = false; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("ShopLayoutV2")
if not v then v = Instance.new("StringValue"); v.Name = "ShopLayoutV2"; v.Archivable = false; v.Parent = f end
v.Value = v.Value .. [====[	-- the row's top (canvas px, the preview's Y(52)) clear of Roblox's top bar: else the canvas starts higher than the
	-- screen's top by what the bar needs and scales to the height left below it (the bottom edge stays) (v1's rule)
	local rowTop = if mode == "Phone" then 52 else 118 - 10 * 1.3
	local top = 0
	local band = self:_topband()
	self._band, self._cleared = band, false
	if band > 0 and rowTop / k < band - 0.5 then
		k = (H - rowTop) / math.max(view.Y - band, 1)
		top = band - rowTop / k
		self._cleared = true
	end
	local W = view.X * k
	self._boardBox = box(0, top, view.X, H / k)
	local G = ShopLayout.touchGeom(W, H, mode)
	local u = G.u
	local P, D = self._p, self._design
	local minText = ShopLayout.MinTextPt * k
	local minTouch = ShopLayout.MinTouchPt * k
	self._k, self._G, self._W, self._H = k, G, W, H
	self._px = 1 / k
	self._gy = nil
	self._drag = nil

	local function place(part: GuiObject?, b: Box, pw: number, ph: number)
		if part == nil then
			return
		end
		local p, s = udims(part.AnchorPoint, b, pw, ph)
		self:_set(part, p, s)
	end
	-- a one-line label (lines > 1: wrapped, top-aligned) of font fs (>= 14 pt) in the box b, aligned like the label; as
	-- the importer: the line box is the font's factor x fs tall and the box's width x 1.06 + 4 (maxBottom: a grown text
	-- moves up to stay above what sits under it; maxRight: the box ends there at most)
	local function text(label: GuiObject?, b: Box, fs: number, pw: number, ph: number, lines: number?, path: string?, maxBottom: number?, maxRight: number?): Box?
		if label == nil or not label:IsA("TextLabel") then
			if path ~= nil then
				self:_miss(path)
			end
			return nil
		end
		local size = math.max(fs, minText)
		local n = lines or 1
		local h = fontFactor(label :: TextLabel) * size * n
		local w = b.w * 1.06 + 4
		local align = (label :: TextLabel).TextXAlignment
		local x = if align == Enum.TextXAlignment.Left then b.x elseif align == Enum.TextXAlignment.Right then b.x + b.w - w else b.x + (b.w - w) / 2
		local y = if n > 1 then b.y else b.y + b.h / 2 - h / 2
		if maxBottom ~= nil and y + h > maxBottom + 0.5 then
			y = maxBottom - h
		end
		if maxRight ~= nil and x + w > maxRight + 0.5 then
			w = math.max(1, maxRight - x)
		end
		local tb = box(x, y, w, h)
		local p, s = udims(label.AnchorPoint, tb, pw, ph)
		self:_set(label, p, s)
		local rec: Rec? = self._auth[label]
		if rec ~= nil and rec.FitLine then
			self:_fit(label, s)
		end
		table.insert(self._texts, { Path = path or label.Name, Px = size, Pt = size / k, Lines = n })
		return tb
	end
	-- a touch button never under 44 pt (keep = "Top" grows it downwards, else about its centre)
	local function grow(b: Box, keep: string?): Box
		local w, h = math.max(b.w, minTouch), math.max(b.h, minTouch)
		return box(b.x - (w - b.w) / 2, if keep == "Top" then b.y else b.y - (h - b.h) / 2, w, h)
	end
	local function button(path: string, b: Box)
		table.insert(self._buttons, { Path = path, W = b.w / k, H = b.h / k })
	end
	-- a part centred on its touch spot b, its own board box scaled by touch / board (wh = its board w, h)
	local function scaled(part: GuiObject?, b: Box, wh: { number }): Box
		local d = if part ~= nil then D[part] else nil
		if d == nil then
			return b
		end
		return centred(b.x + b.w / 2, b.y + b.h / 2, d.w * b.w / wh[1], d.h * b.h / wh[2])
	end

	-- the Board is the whole canvas (no 16:9 lock), from `top` down to the screen's bottom; the page hides (its corner
	-- splats and its bar are board-only) and the five sections move into the Row
	local board = self.Board
	if self._aspect ~= nil then
		self._aspect.Parent = nil
	end
	do
		local p, s = udims(board.AnchorPoint, self._boardBox, view.X, view.Y)
		self:_set(board, p, s)
	end
	self:_hide(self.Page)
	self:_hide(P.ScrollBar)

	-- the Row: the strip between the counters and BACK (M11)
	local strip = box(0, G.stripY[1], W, G.stripY[2] - G.stripY[1])
	local CW = math.max(G.contentW, W)
	local RH = strip.h
	self._strip, self._CW = strip, CW
	local row = self._row
	do
		local p, s = udims(row.AnchorPoint, strip, W, H)
		row.Position, row.Size = p, s
		self._rest[row] = { p, s }
	end
	-- the canvas is CW x RH canvas px. CanvasSize's Scale counts in the row's PARENT (the Board: W x H canvas px), not
	-- the row (v1's live bug 2026-11-05: Y = 1 drew an 800-tall canvas in a 489-tall row)
	row.CanvasSize = UDim2.fromScale(CW / W, RH / H)
	row.ScrollingEnabled = G.maxScroll > 0
	row.Visible = true
	for _, name in ROW_SECTIONS do
		local part = P[name]
		if part ~= nil then
			part.Parent = row
			self._touched[part] = true
		else
			self:_miss(name)
		end
	end
	local function inRow(b: Box): Box
		return moved(b, 0, -strip.y)
	end

	-- the Featured card: its art scales with the card (x fk on both axes); texts, timer, price and gift take their
	-- touch boxes (the v2 preview's ft)
	local F = G.ft
	local fb = arr(F.box)
	local fw, fh = fb.w, fb.h
	place(P.Featured, inRow(fb), CW, RH)
	for _, t in { { "Featured.FeaturedTag", F.tag }, { "Featured.RarityTag", F.rarity } } do
		local tb = arr(t[2])
		place(P[t[1]], tb, fw, fh)
		text(P[t[1] .. ".Label"], box(0, 0, tb.w, tb.h), t[2][5], tb.w, tb.h, nil, t[1] .. ".Label")
	end
	text(P["Featured.Title"], arr(F.name), F.name[5], fw, fh, nil, "Featured.Title")
	text(P["Featured.Subtitle"], arr(F.sub), F.sub[5], fw, fh, nil, "Featured.Subtitle")
	text(P["Featured.Includes"], arr(F.incl), F.incl[5], fw, fh, 3, "Featured.Includes")
	do -- the timer pill, its clock, ENDS IN
		local pill = arr(F.timer.pill)
		place(P["Featured.Timer"], pill, fw, fh)
		place(P["Featured.Timer.Pill"], box(0, 0, pill.w, pill.h), pill.w, pill.h)
		local clock = P["Featured.Timer.Clock"]
		local d = if clock ~= nil then D[clock] else nil
		if clock ~= nil and d ~= nil then
			local c = F.timer.clock
			local r = c[3] / CLOCK
			place(clock, centred(c[1] + c[3] / 2 - pill.x, c[2] + c[3] / 2 - pill.y, d.w * r, d.h * r), pill.w, pill.h)
		end
		local lab = F.timer.lab
		text(P["Featured.Timer.Label"], box(lab[1] - pill.x, lab[2] - pill.y, lab[3], lab[4]), lab[5], pill.w, pill.h, nil, "Featured.Timer.Label", nil, pill.w)
	end
	do -- the price block: the price, the 1,149 tag on its top-right corner (turned 8°), the -30 % sticker on its top-left
		local buyB = grow(arr(F.buy.box), "Top")
		local old = P["Featured.Price.OldPrice"]
		local od = if old ~= nil then D[old] else nil
		local oldB = if od ~= nil then centred(F.oldTag.c[1], F.oldTag.c[2], od.w * F.oldTag.k, od.h * F.oldTag.k) else buyB
		local discB = scaled(P["Featured.Price.Discount"], arr(F.disc.box), DISC)
		local U = union({ buyB, oldB, discB })
		place(P["Featured.Price"], U, fw, fh)
		local btn = P["Featured.Price.BuyBtn"]
		if btn ~= nil then
			local lb = moved(buyB, -U.x, -U.y)
			place(btn, lb, U.w, U.h)
			button("Featured.Price.BuyBtn", buyB)
			local d = D[btn]
			local splat = P["Featured.Price.BuyBtn.Splat"]
			local sd = if splat ~= nil then D[splat] else nil
			if splat ~= nil and sd ~= nil and d ~= nil and d.h > 0 then
				local r = buyB.h / d.h
				place(splat, box(sd.x * r, sd.y * r, sd.w * r, sd.h * r), buyB.w, buyB.h)
			end
			text(P["Featured.Price.BuyBtn.Label"], box(0, 0, buyB.w, buyB.h), F.buy.fs, buyB.w, buyB.h, nil, "Featured.Price.BuyBtn.Label")
		else
			self:_miss("Featured.Price.BuyBtn")
		end
		if old ~= nil and od ~= nil then
			place(old, moved(oldB, -U.x, -U.y), U.w, U.h) -- its 1,149 and strike scale with it
		end
		place(P["Featured.Price.Discount"], moved(discB, -U.x, -U.y), U.w, U.h)
		text(P["Featured.Price.Discount.Label"], box(0, discB.h / 2 - 13 * u, discB.w, 26 * u), F.disc.fs, discB.w, discB.h, nil, "Featured.Price.Discount.Label")
		local gift = P["Featured.GiftBtn"]
		if gift ~= nil then
			local gb = box(F.gift[1], F.gift[2], F.gift[3], F.gift[3])
			place(gift, gb, fw, fh)
			button("Featured.GiftBtn", gb)
		end
	end

	-- the card sections: header, REFRESH IN (deals), the slots; each slot's card gets its touch layout
	for _, sdef in SECTION_LIST do
		local name = sdef.Frame
		local sec = P[name]
		if sec == nil then
			self:_miss(name)
			continue
		end
		local hd = G.heads[sdef.Id]
		local hb = arr(hd)
		local slots = G.slots[sdef.Id]
		local list = { hb }
		for _, sb in slots do
			table.insert(list, arr(sb))
		end
		local rb = if name == "DailyDeals" then arr(G.refresh) else nil
		if rb ~= nil then
			table.insert(list, rb)
		end
		local U = union(list)
		place(sec, inRow(U), CW, RH)
		place(P[name .. ".Header"], moved(hb, -U.x, -U.y), U.w, U.h)
		text(P[name .. ".Header.Label"], box(0, 0, hb.w, hb.h), hd[5], hb.w, hb.h, nil, name .. ".Header.Label")
		if rb ~= nil then
			text(P[name .. ".Refresh"], moved(rb, -U.x, -U.y), G.refresh[5], U.w, U.h, nil, name .. ".Refresh")
		end
		local cards: { Box } = {}
		for _, sb in slots do
			table.insert(cards, arr(sb))
		end
		local CU = union(cards)
		local cardsFrame = P[name .. ".Cards"]
		place(cardsFrame, moved(CU, -U.x, -U.y), U.w, U.h)
		for i, sb in slots do
			local slot = P[name .. ".Cards.Slot" .. i]
			if slot ~= nil then
				place(slot, moved(arr(sb), -CU.x, -CU.y), CU.w, CU.h)
				for _, child in slot:GetChildren() do
					if child:IsA("GuiObject") and child:GetAttribute(ShopLayout.Attribute) ~= true then
						self:_cardTouch(child, slot:GetAttribute("Wide") == true or i == sdef.Count and sdef.Wide, minText, minTouch, name .. ".Slot" .. i)
					end
				end
			else
				self:_miss(name .. ".Cards.Slot" .. i)
			end
		end
	end

	-- BACK (176 x 58 at the bottom-left)
	local bk = grow(arr(G.back.box), "Centre")
	if P.Left ~= nil then
		place(P.Left, bk, W, H)
		if P["Left.BackBtn"] ~= nil then
			place(P["Left.BackBtn"], box(0, 0, bk.w, bk.h), bk.w, bk.h)
			button("Left.BackBtn", bk)
			text(P["Left.BackBtn.Label"], box(0, 0, bk.w, bk.h), G.back.fs, bk.w, bk.h, nil, "Left.BackBtn.Label")
		end
	else
		self:_miss("Left")
	end

	-- the coins and gems (top right): each part on its touch spot, sized from its own board box; each "+" is a 44 pt
	-- hit box on the screen (its picture keeps its touch size), or keeps its size with a TouchArea behind it (v1)
	local groups: { [string]: any } = {}
	local all: { Box } = {}
	for _, pair in { { "Coins", G.cur.coin }, { "Gems", G.cur.gem } } do
		local name, cur = pair[1], pair[2]
		local base = "Right." .. name
		local ref = COUNTER[name]
		if P[base] ~= nil then
			local icon, holder, plus = P[base .. ".Icon"], P[base .. ".Holder"], P[base .. ".PlusBtn"]
			local ib, hb, nb = scaled(icon, arr(cur.icon), ref.Icon), scaled(holder, arr(cur.hold), ref.Holder), arr(cur.num)
			local vis = scaled(plus, arr(cur.plus), ref.PlusBtn)
			local side = math.max(vis.w, vis.h, minTouch)
			local hit = centred(vis.x + vis.w / 2, vis.y + vis.h / 2, side, side)
			hit.x = math.clamp(hit.x, 0, math.max(0, W - side))
			hit.y = math.clamp(hit.y, 0, math.max(0, H - side))
			local grows = growsItself(plus)
			local boxes = { Icon = ib, Holder = hb, PlusBtn = if grows then hit else vis, Count = nb }
			local gain = P[base .. ".Gain"]
			local gd = if gain ~= nil then D[gain] else nil
			local id = if icon ~= nil then D[icon] else nil
			local hd = if holder ~= nil then D[holder] else nil
			if gd ~= nil and id ~= nil and hd ~= nil and id.w > 0 then
				local r = cur.num[5] / COUNT_FS
				boxes.Gain = box(ib.x + (gd.x - id.x) * ib.w / id.w, hb.y + hb.h + (gd.y - (hd.y + hd.h)) * r, gd.w * r, gd.h * r)
			end
			local list = { ib, hb, nb, vis, hit }
			if boxes.Gain ~= nil then
				table.insert(list, boxes.Gain)
			end
			local U = union(list)
			groups[name] = { Boxes = boxes, U = U, Cur = cur, Plus = plus, Vis = vis, Hit = hit, Grows = grows }
			table.insert(all, U)
		else
			self:_miss(base)
		end
	end
	if P.Right ~= nil and #all > 0 then
		local R = union(all)
		place(P.Right, R, W, H)
		for name, g in groups do
			local base = "Right." .. name
			local U = g.U
			place(P[base], moved(U, -R.x, -R.y), R.w, R.h)
			for child, b in g.Boxes do
				local part = P[base .. "." .. child]
				local lb = moved(b, -U.x, -U.y)
				if child == "Count" then
					text(part, lb, g.Cur.num[5], U.w, U.h, nil, base .. ".Count")
				elseif child == "Gain" then
					text(part, lb, g.Cur.num[5] * 0.9, U.w, U.h, nil, base .. ".Gain")
				else
					place(part, lb, U.w, U.h)
				end
			end
			local plus, hit = g.Plus, g.Hit
			if plus ~= nil and g.Grows then
				local art = plus:FindFirstChild("Art") :: GuiObject
				local ad, pd, v = D[art], D[plus], g.Vis
				if ad ~= nil and pd ~= nil and pd.w > 0 and pd.h > 0 then
					local sx, sy = v.w / pd.w, v.h / pd.h
					place(art, box(v.x + ad.x * sx - hit.x, v.y + ad.y * sy - hit.y, ad.w * sx, ad.h * sy), hit.w, hit.h)
				end
				table.insert(self._buttons, { Path = base .. ".PlusBtn", W = hit.w / k, H = hit.h / k })
			elseif plus ~= nil then
				for area, owner in self._areas do
					if owner == plus then
						local p, s = udims(area.AnchorPoint, moved(hit, -U.x, -U.y), U.w, U.h)
						area.Position, area.Size = p, s
						area.ZIndex = plus.ZIndex
						area.Visible = true
						plus.ZIndex = (self._auth[plus] and self._auth[plus].ZIndex or plus.ZIndex) + 1
						self._touched[plus] = true
						table.insert(self._buttons, { Path = base .. ".TouchArea", W = hit.w / k, H = hit.h / k })
					end
				end
			end
		end
	end

	-- the pop-ups (the preview's openPop: x pk) on the whole canvas; the toast in the bottom band right of BACK
	local pop = P.Pop
	if pop ~= nil then
		place(pop, box(0, 0, W, H), W, H)
		local pk = G.pk
		for name, wh in POP do
			local part = P["Pop." .. name]
			if part ~= nil then
				local w, h = wh[1] * pk, wh[2] * pk
				if name == "Toast" then
					local x0 = bk.x + bk.w + 16 * u
					local room = W - 14 * u - x0
					if w > room and room > 0 then
						h *= room / w
						w = room
					end
					place(part, centred((x0 + W - 14 * u) / 2, bk.y + bk.h / 2, w, h), W, H)
				else
					place(part, centred(W / 2, H / 2, w, h), W, H)
				end
			end
		end
	end
	place(P.FlyLayer, box(0, 0, W, H), W, H)

	-- the soft ends and the row's bar (their alpha / spot follow the scroll in Step)
	local e = self._edgeL
	local p, s = udims(e.AnchorPoint, box(0, strip.y, ShopLayout.EdgeLeft, strip.h), W, H)
	e.Position, e.Size = p, s
	e.Visible = G.maxScroll > 0
	e = self._edgeR
	p, s = udims(e.AnchorPoint, box(W - ShopLayout.EdgeRight, strip.y, ShopLayout.EdgeRight, strip.h), W, H)
	e.Position, e.Size = p, s
	e.Visible = G.maxScroll > 0
	self._bar.Visible = G.maxScroll > 0
	self._edgeA = { -1, -1 }

	self._glide = nil
	self._scroll = math.clamp(self._scroll, 0, G.maxScroll)
	self:_writeCanvas()
end

-- one card's touch layout (in the card's own board units; the card is the board card x k): name, sub, price (+ its
-- splat, gem icon, label), gift square, the item 26 px up; plate / face art / tag / count splat scale with the card
function ShopLayout._cardTouch(self: any, card: GuiObject, wide: boolean, minText: number, minTouch: number, path: string)
	local G = self._G
	if G == nil then
		return
	end
	local T = G.card
	local k = G.k -- canvas px per card unit
	local cw = if wide then CARD_WW else CARD_W
	local ch = CARD_H
	local function cardText(label: GuiObject?, b: { number }, fs: number, pw: number, ph: number, name: string)
		if label == nil or not label:IsA("TextLabel") then
			return
		end
		local size = math.max(fs, minText / k)
		local h = fontFactor(label :: TextLabel) * size
		local tb = box(b[1], b[2] + b[4] / 2 - h / 2, b[3], h)
		local pos, sz = udims(label.AnchorPoint, tb, pw, ph)
		self:_cardWrite(label, pos, sz)
		table.insert(self._texts, { Path = path .. "." .. name, Px = size * k, Pt = size * k / self._k, Lines = 1 })
	end
	cardText(card:FindFirstChild("Name") :: GuiObject?, if wide then T.wide.name else T.name, if wide then T.wide.nameFs else T.nameFs, cw, ch, "Name")
	cardText(card:FindFirstChild("Sub") :: GuiObject?, if wide then T.wide.sub else T.sub, if wide then T.wide.subFs else T.subFs, cw, ch, "Sub")
	-- the item: up itemDy (in the Face's units: the face is the card's 336.88 tall face)
	local face = card:FindFirstChild("Face")
	local item = if face ~= nil then face:FindFirstChild("Item") else nil
	if item ~= nil and item:IsA("GuiObject") then
		local bp, bs = self:_cardBase(item)
		self:_cardWrite(item, bp + UDim2.fromScale(0, T.itemDy / FACE_H), bs)
	end
	-- the price button: 172 x 66.7 at (6.4, 252) (wide (301, 252)); its splat scaled with its height about its corner, the
	-- gem icon kept square (x1.12, the preview's), the label at the touch font
	local buy = card:FindFirstChild("BuyBtn")
	local bb = T.buy.box
	local bx = if wide then T.wide.buy[1] else bb[1]
	local by = if wide then T.wide.buy[2] else bb[2]
	local bw, bh = bb[3], math.max(bb[4], minTouch / k)
	if buy ~= nil and buy:IsA("GuiObject") then
		local pos, sz = udims(buy.AnchorPoint, box(bx, by, bw, bh), cw, ch)
		self:_cardWrite(buy, pos, sz)
		table.insert(self._buttons, { Path = path .. ".BuyBtn", W = bw * k / self._k, H = bh * k / self._k })
		local wk, kk = bw / BTN_W, bh / BTN_H
		local splat = buy:FindFirstChild("Splat")
		if splat ~= nil and splat:IsA("GuiObject") then
			local p0, s0 = self:_cardBase(splat)
			local sb = boxOf(p0, s0, splat.AnchorPoint, BTN_W, BTN_H)
			local pos2, sz2 = udims(splat.AnchorPoint, box(sb.x * kk, sb.y * kk, sb.w * kk, sb.h * kk), bw, bh)
			self:_cardWrite(splat, pos2, sz2)
		end
		local gem = buy:FindFirstChild("GemIcon")
		local gemOn = gem ~= nil and gem:IsA("GuiObject") and gem.Visible
		if gem ~= nil and gem:IsA("GuiObject") then
			local p0, s0 = self:_cardBase(gem)
			local gb = boxOf(p0, s0, gem.AnchorPoint, BTN_W, BTN_H)
			local side = gb.h * kk * 1.12
			local pos2, sz2 = udims(gem.AnchorPoint, box((gb.x - 2) * wk, (gb.y - 2) * kk, side, side), bw, bh)
			self:_cardWrite(gem, pos2, sz2)
		end
		local label = buy:FindFirstChild("Label")
		if label ~= nil and label:IsA("TextLabel") then
			local size = math.max(T.buy.fs, minText / k)
			local h = fontFactor(label) * size
			local lb = if gemOn then box(43.4 * wk, bh / 2 - h / 2, 116.3 * wk, h) else box(0, bh / 2 - h / 2, bw, h)
			local pos2, sz2 = udims(label.AnchorPoint, lb, bw, bh)
			self:_cardWrite(label, pos2, sz2)
			table.insert(self._texts, { Path = path .. ".BuyBtn.Label", Px = size * k, Pt = size * k / self._k, Lines = 1 })
		end
	end
	-- the gift square: 66.7 at (185.4, 252) (wide (480, 252)) = 58 px on the phone
	local gift = card:FindFirstChild("GiftBtn")
	if gift ~= nil and gift:IsA("GuiObject") then
		local gs = math.max(T.gift[3], minTouch / k)
		local gx = if wide then T.wide.gift[1] else T.gift[1]
		local gy = if wide then T.wide.gift[2] else T.gift[2]
		local pos, sz = udims(gift.AnchorPoint, box(gx, gy, gs, gs), cw, ch)
		self:_cardWrite(gift, pos, sz)
		table.insert(self._buttons, { Path = path .. ".GiftBtn", W = gs * k / self._k, H = gs * k / self._k })
	end
end

-- lay one card out for the current mode (the binder calls it after cloning a card into a slot; Apply does every slot)
function ShopLayout.Card(self: any, card: GuiObject)
	if self._destroyed or typeof(card) ~= "Instance" or not card:IsA("GuiObject") then
		return
	end
	if self._G == nil then
		-- board: the binder's own boxes (only where they still hold the layout's last touch write)
		for part, rec in self._cardRec do
			if part:IsDescendantOf(card) and part.Parent ~= nil and part.Position == rec.WP and part.Size == rec.WS then
				part.Position, part.Size = rec.BP, rec.BS
				if part:IsA("TextLabel") and part:GetAttribute("FitLine") == true then
					self:_fit(part, rec.BB or rec.BS)
				end
				self._cardRec[part] = nil
				self._rest[part] = nil
			end
		end
		return
	end
	local slot = card.Parent
	local wide = card.Name == "CardWide" or (slot ~= nil and slot:GetAttribute("Wide") == true)
	local k = self._k :: number
	self:_cardTouch(card, wide, ShopLayout.MinTextPt * k, ShopLayout.MinTouchPt * k, if slot ~= nil then slot.Name else card.Name)
end

-- a card the binder cloned into a slot: snapshot its boxes (the board look the binder gave it), then lay it out
function ShopLayout.Adopt(self: any, card: GuiObject)
	if self._destroyed or typeof(card) ~= "Instance" or not card:IsA("GuiObject") then
		return
	end
	self._cards[card] = true
	for _, d in card:GetDescendants() do
		if d:IsA("GuiObject") and d:GetAttribute(ShopLayout.Attribute) ~= true then
			local rec = self._cardRec[d]
			if rec ~= nil and d.Position == rec.WP and d.Size == rec.WS then
				-- still the layout's touch write: its base is the box the layout remembered (adopting mid-touch)
				if self._cardAuth[d] == nil then
					self._cardAuth[d] = { Position = rec.BP, Size = rec.BS, BaseSize = rec.BB }
				end
			else
				local base = d:GetAttribute("BaseSize")
				self._cardAuth[d] = { Position = d.Position, Size = d.Size, BaseSize = if typeof(base) == "UDim2" then base else nil }
			end
		end
	end
	self:Card(card)
end

-- before the binder destroys a card: forget its records
function ShopLayout.Release(self: any, card: GuiObject)
	if typeof(card) ~= "Instance" then
		return
	end
	self._cards[card] = nil
	for part in self._cardAuth do
		if part == card or part:IsDescendantOf(card) then
			self._cardAuth[part] = nil
		end
	end
	for part in self._cardRec do
		if part == card or part:IsDescendantOf(card) then
			self._cardRec[part] = nil
			self._rest[part] = nil
		end
	end
end

------------------------------------------------------------------------------------------------------- scroll
function ShopLayout._writeCanvas(self: any)
	local row, k = self._row, self._k
	if k == nil then
		return
	end
	row.CanvasPosition = Vector2.new(self._scroll / k, 0)
	self._written = row.CanvasPosition.X
end

-- the board page's scroll: CanvasPosition (GUI px) and the thumb (the 938 px track, the 469 px thumb)
function ShopLayout._writeY(self: any)
	if self._G ~= nil then
		return
	end
	local page = self.Page
	page.CanvasPosition = Vector2.new(0, self._sy * self._px)
	local thumb = self._p["ScrollBar.Thumb"]
	local rec: Rec? = if thumb ~= nil then self._auth[thumb] else nil
	if thumb ~= nil and rec ~= nil then
		local f = if self._maxY > 0 then self._sy / self._maxY else 0
		local h = rec.Size.Y.Scale
		local p = UDim2.new(rec.Position.X.Scale, rec.Position.X.Offset, thumb.AnchorPoint.Y * h + f * (1 - h), 0)
		if thumb.Position ~= p then
			thumb.Position = p
		end
		self._rest[thumb] = { p, rec.Size }
		self._touched[thumb] = true
	end
end

local function setFade(edge: Frame, alpha: number, left: boolean)
	local g = edge:FindFirstChild("Fade")
	if g == nil or not g:IsA("UIGradient") then
		return
	end
	local a = 1 - math.clamp(alpha, 0, 1)
	g.Transparency = if left
		then NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, 1) })
		else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, a) })
end

-- the board page's glide to `to` (design px) over `time` with `spec`'s easing (Cubic Out by default)
function ShopLayout._glideY(self: any, to: number, time: number, s: any): number
]====]
return "ShopLayoutV2 part 3/4: " .. #v.Value
