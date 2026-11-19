
----------------------------------------------------------------------------------------------------------- the cards
-- a part's rest: a clone's authored box until the layout adopts its card (then the layout's), else the layout's
function Binder._rest(self: any, part: GuiObject): (UDim2, UDim2)
	local own = self._own[part]
	if own ~= nil and not own.Adopted then
		return own.Position, own.Size
	end
	local layout = self._layout
	local ok, position, size = pcall(layout.Rest, layout, part)
	if ok and typeof(position) == "UDim2" and typeof(size) == "UDim2" then
		return position, size
	end
	if own ~= nil then
		return own.Position, own.Size
	end
	return part.Position, part.Size
end

-- CONTRACT §4.2: a card is a clone of Templates.Card / CardWide in its section's slot, named Card_<Key> (attributes
-- ShopCard, Key, Wide); a wide card in a small slot (or the reverse) keeps its own shape from the slot's left edge
function Binder._makeCard(self: any, sec: any, index: number, wide: boolean, key: string): any
	local p = self._p
	local slot = sec.Slots[index]
	local source = if wide then p.TCardWide else p.TCard
	local frame = source:Clone() :: GuiObject
	frame.Name = "Card_" .. key
	frame.Visible = true
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	local slotWide = slot:GetAttribute("Wide") == true
	if wide == slotWide or source == p.TCardWide and p.TCardWide == p.TCard then
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromScale(1, 1)
	else
		local k = if wide then 552.4 / 258.39 else 258.39 / 552.4
		frame.Size = UDim2.fromScale(k, 1)
		frame.Position = UDim2.fromScale(k / 2, 0.5)
	end
	frame.Rotation = 0
	for _, d in frame:GetDescendants() do
		if d.Name == "UiFxHitArea" then
			d:Destroy() -- UiFx makes its own
		end
	end
	mark(frame)
	frame:SetAttribute("ShopCard", true)
	frame:SetAttribute("Key", key)
	frame:SetAttribute("Wide", wide)
	self._own[frame] = { Position = frame.Position, Size = frame.Size, Adopted = false }
	for _, d in frame:GetDescendants() do
		if d:IsA("GuiObject") then
			self._own[d] = { Position = d.Position, Size = d.Size, Adopted = false }
		end
	end
	frame.Parent = slot
	setVisible(slot, true)
	self._clones[frame] = true

	local face = find(frame, "Face")
	local c: any = {
		Key = key,
		Kind = sec.Def.Kind,
		Id = nil,
		Section = sec,
		Index = index,
		Slot = slot,
		Wide = wide,
		Frame = frame,
		Face = face,
		FaceArt = find(face, "Art"),
		Plate = find(frame, "Plate"),
		Item = find(face, "Item"),
		Tag = find(frame, "Tag"),
		TagShape = find(frame, "Tag.Shape"),
		TagLabel = find(frame, "Tag.Label"),
		NameLabel = frame:FindFirstChild("Name"), -- a child named "Name" (never frame.Name: that's the string)
		Sub = find(frame, "Sub"),
		Button = need(frame, "BuyBtn"),
		Count = find(frame, "CountSplat"),
		CountLabel = find(frame, "CountSplat.Label"),
		PointerIn = false,
		Lift = anim(0),
		Press = press(),
		ItemPopAt = -1e9,
		ItemPop = T.Buy.ItemPop,
		TagPopAt = -1e9,
		CountPopAt = -1e9,
		FlipAt = nil,
		FlipView = nil,
		FlipSwapped = false,
		BornAt = nil :: number?,
		ItemKey = nil :: string?,
		ItemExtra = nil :: Instance?,
		Rarity = nil :: string?,
		Shine = false,
		ShineObj = nil :: GuiObject?,
		ShineIx = 0,
		View = nil :: any,
		Ident = nil :: string?,
	}
	setVisible(c.Tag, false)
	setVisible(c.Count, false)
	c.Mover = self:_mover(frame)
	c.FaceMover = self:_mover(face)
	c.ItemMover = self:_mover(c.Item)
	c.TagMover = self:_mover(c.Tag)
	c.CountMover = self:_mover(c.Count)
	local rec = self:_newPrice(key, c.Kind, c.Button, c)
	self:_priceParts(rec)
	self:_newGift(key, find(frame, "GiftBtn"), c)
	if c.Kind == "Deal" then
		c.ArtHit = self:_artHit(face, key, false)
		self._artHits[key] = c.ArtHit
	end
	-- its fade branch (taken at rest: a fresh clone)
	local F = self._fader
	skipPrice(F, rec)
	c.Node = addNode(F, key, frame, self._nodes.Board)
	c.ItemNode = addNode(F, key .. ".Item", c.Item, c.Node)
	c.TagNode = addNode(F, key .. ".Tag", c.Tag, c.Node)
	c.CountNode = addNode(F, key .. ".Count", c.Count, c.Node)
	rec.Node = addNode(F, key .. ".Price", c.Button, c.Node)
	if c.Gift ~= nil then
		c.Gift.Node = addNode(F, key .. ".Gift", c.Gift.Button, c.Node)
	end
	scan(F, frame, c.Node)
	for _, node in F.Nodes do
		node.Dirty = true
	end
	self._cards[key] = c
	self:_wireCard(c)
	-- the layout places it for the device (touch rows) and owns its rest from now (CONTRACT §4.4, shop2-import)
	local layout = self._layout
	if type(layout.Adopt) == "function" then
		local ok, problem = pcall(layout.Adopt, layout, frame)
		if ok then
			for part, own in self._own do
				if part == frame or part:IsDescendantOf(frame) then
					own.Adopted = true
				end
			end
		elseif not self._failed.LayoutAdopt then
			self._failed.LayoutAdopt = true
			warn("[ShopPage] ShopLayout:Adopt failed: " .. tostring(problem))
		end
	end
	self:_note("Card")
	return c
end

-- a card that leaves (fewer cards, another shape): its layout, movers, fade branch, price, gift and clone go
function Binder._dropCard(self: any, c: any)
	local frame = c.Frame
	if self._cards[c.Key] == c then
		self._cards[c.Key] = nil
	end
	local layout = self._layout
	if type(layout.Release) == "function" then
		pcall(layout.Release, layout, frame)
	end
	for _, part in { frame, c.Face, c.Item, c.Tag, c.Count, c.Button, if c.Gift ~= nil then c.Gift.Button else nil } do
		self:_dropMover(part)
	end
	forgetNodes(self._fader, { [frame] = true })
	if self._prices[c.Key] == c.Price then
		self._prices[c.Key] = nil
	end
	if c.Gift ~= nil and self._gifts[c.Key] == c.Gift then
		self._gifts[c.Key] = nil
	end
	if self._artHits[c.Key] == c.ArtHit then
		self._artHits[c.Key] = nil
	end
	local open = self._purchase
	if open ~= nil and open.Key == c.Key then
		self._purchase = nil
	end
	for part in self._own do
		if part == frame or part:IsDescendantOf(frame) then
			self._own[part] = nil
		end
	end
	if self._guards ~= nil then
		for button in self._guards do
			if button:IsDescendantOf(frame) then
				self._guards[button] = nil
			end
		end
	end
	self._clones[frame] = nil
	frame:Destroy()
	pruneProps(self._fader)
	self:_note("Drop")
end

-- one section from its SectionView: cards into the slots from the left (diff by Key .. Id; a new Day flips the deals)
function Binder._syncSection(self: any, sec: any, sv: any, live: boolean, dayChanged: boolean): boolean
	local views = if type(sv) == "table" and type(sv.Cards) == "table" then sv.Cards else {}
	if type(sv) == "table" and type(sv.Title) == "string" then
		setText(sec.HeaderLabel, sv.Title)
	end
	if sec.Id == "Deals" and type(sv) == "table" and type(sv.Refresh) == "string" then
		self:_rollText(self._rollRefresh, sv.Refresh, live)
	end
	local changed = false
	local used: { [number]: boolean } = {}
	local slotIndex = 1
	for _, d in views do
		if type(d) ~= "table" or type(d.Key) ~= "string" then
			continue
		end
		local slot = sec.Slots[slotIndex]
		if slot == nil then
			break -- more cards than slots: the rest isn't drawn
		end
		local wide = d.Wide == true
		local c = sec.Cards[slotIndex]
		if c ~= nil and (c.Wide ~= wide or c.Key ~= d.Key) then
			self:_dropCard(c)
			sec.Cards[slotIndex] = nil
			c = nil
		end
		local fresh = false
		if c == nil then
			c = self:_makeCard(sec, slotIndex, wide, d.Key)
			sec.Cards[slotIndex] = c
			fresh = true
			changed = true
			if live then
				c.BornAt = self._t -- arriving while shown: it drops in on its own
			end
		end
		used[slotIndex] = true
		local ident = d.Key .. "|" .. tostring(d.Id)
		if not fresh and dayChanged and sec.Id == "Deals" and c.Ident ~= ident then
			self:_flip(c, d, slotIndex)
		elseif not fresh and c.FlipAt ~= nil and not c.FlipSwapped then
			c.FlipView = d -- mid-flip: the newest content lands at the midpoint
		else
			self:_fillCard(c, d, live and not fresh and c.Ident == ident)
		end
		-- a wide card in a small slot covers the next one too
		local span = if wide and slot:GetAttribute("Wide") ~= true then 2 else 1
		for k = 1, span - 1 do
			used[slotIndex + k] = true
			local covered = sec.Cards[slotIndex + k]
			if covered ~= nil then
				self:_dropCard(covered)
				sec.Cards[slotIndex + k] = nil
			end
			setVisible(sec.Slots[slotIndex + k], false)
		end
		slotIndex += span
	end
	for index, c in sec.Cards do
		if not used[index] or c.Slot ~= sec.Slots[index] then
			self:_dropCard(c)
			sec.Cards[index] = nil
			changed = true
		end
	end
	for index, slot in sec.Slots do
		if sec.Cards[index] == nil then
			setVisible(slot, false)
		end
	end
	return changed
end

function Binder._fillCard(self: any, c: any, d: any, live: boolean)
	c.View = d
	c.Id = d.Id
	c.Ident = tostring(d.Key) .. "|" .. tostring(d.Id)
	if type(d.Kind) == "string" then
		c.Kind = d.Kind
		c.Price.Kind = d.Kind
	end
	self:_setRarity(c, d.Rarity)
	self:_setTag(c, d.Tag)
	setText(c.NameLabel, d.Name)
	setText(c.Sub, d.Sub)
	self:_setItem(c, d.Item)
	local count = if type(d.Count) == "string" and d.Count ~= "" then d.Count elseif type(d.Count) == "number" then "x" .. tostring(d.Count) else nil
	setVisible(c.Count, count ~= nil)
	if count ~= nil then
		setText(c.CountLabel, count)
	end
	c.CountText = count
	if type(d.Amount) == "number" then
		c.Price.Amount = d.Amount
	end
	if type(d.Price) == "table" then
		self:_setPrice(c.Price, d.Price, live)
	end
	self:_setGift(c.Gift, d.Gift, live)
	c.Shine = d.Shine == true
	self:_setShine(c)
	c.Frame:SetAttribute("Id", if d.Id ~= nil then tostring(d.Id) else nil)
end

-- D47: the card's colour by rarity (Templates.Rarities' pictures; without them the five colour pairs tint the template)
function Binder._setRarity(self: any, c: any, rarity: any)
	local r = if type(rarity) == "string" and rarity ~= "" then rarity else "Common"
	if c.Rarity == r then
		return
	end
	c.Rarity = r
	c.Frame:SetAttribute("Rarity", r)
	local look = self._rarities[r]
	if look ~= nil and (look.Plate ~= nil or look.Face ~= nil) then
		paint(c.Plate, if c.Wide then (look.PlateWide or look.Plate) else look.Plate)
		paint(c.FaceArt, if c.Wide then (look.FaceWide or look.Face) else look.Face)
		return
	end
	local pair = C.Rarity[r] or C.Rarity.Common
	for _, part in { c.Plate, c.FaceArt } do
		if part ~= nil and (part:IsA("ImageLabel") or part:IsA("ImageButton")) then
			(part :: any).ImageColor3 = if part == c.Plate then pair.Back else pair.Main
		end
	end
end

function Binder._setTag(self: any, c: any, tag: any)
	local frame = gui(c.Tag)
	if frame == nil then
		return
	end
	if type(tag) ~= "string" or tag == "" then
		frame.Visible = false
		c.TagText = nil
		return
	end
	frame.Visible = true
	c.TagText = tag
	setText(c.TagLabel, tag)
	local look = self._tagLooks[tag]
	if look ~= nil then
		local label = textOf(c.TagLabel)
		if label ~= nil and look.TextColor3 ~= nil then
			label.TextColor3 = look.TextColor3
		end
		paint(c.TagShape, look.Picture)
	end
end

-- a picture in the card's Item: an image, a pile / item from Templates (with its own box on the face when the picture has
-- FaceBox = true), or a weapon skin rendered in a ViewportFrame (WeaponModels.icon); nothing = the template's own look
function Binder._setItem(self: any, c: any, item: any)
	local holder = c.Item
	if holder == nil or not holder:IsA("GuiObject") then
		return
	end
	local p = self._p
	local it = if type(item) == "table" then item else {}
	local kind, key, source = "None", "", nil :: Instance?
	if type(it.WeaponId) == "string" and it.WeaponId ~= "" then
		kind, key = "Weapon", it.WeaponId .. "/" .. tostring(it.SkinId)
	elseif type(it.Pile) == "string" and find(p.TPiles, it.Pile) ~= nil then
		kind, key, source = "Pile", it.Pile, find(p.TPiles, it.Pile)
	elseif type(it.Template) == "string" and find(p.TItems, it.Template) ~= nil then
		kind, key, source = "Template", it.Template, find(p.TItems, it.Template)
	elseif type(it.Image) == "string" and it.Image ~= "" then
		kind, key = "Image", it.Image
	end
	local id = kind .. ":" .. key
	if c.ItemKey == id then
		return
	end
	c.ItemKey = id
	if c.ItemExtra ~= nil then
		c.ItemExtra:Destroy()
		c.ItemExtra = nil
		pruneProps(self._fader)
	end
	local isPicture = holder:IsA("ImageLabel") or holder:IsA("ImageButton")
	if isPicture and c.ItemBase == nil then
		c.ItemBase = pictureOf(holder) -- the template's own placeholder look
	end
	local function child(className: string, name: string, position: UDim2, size: UDim2): any
		local made = Instance.new(className) :: any
		made.Name = name
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = position
		made.Size = size
		made.ZIndex = holder.ZIndex
		made.Active = false
		mark(made)
		made.Parent = holder
		c.ItemExtra = made
		return made
	end
	if kind == "Image" then
		if isPicture then
			paint(holder, c.ItemBase);
			(holder :: any).Image = key
		end
	elseif (kind == "Pile" or kind == "Template") and source ~= nil then
		local look = pictureOf(source)
		if source:GetAttribute("FaceBox") == true and source:IsA("GuiObject") then
			if isPicture then
				(holder :: any).Image = ""
			end
			local position, size = boxInItem(holder, source.Position, source.Size)
			local pic = child("ImageLabel", "ItemPicture", position, size)
			paint(pic, look)
			pic.Rotation = source.Rotation
		elseif isPicture then
			paint(holder, look)
		end
	elseif kind == "Weapon" then
		if isPicture then
			(holder :: any).Image = ""
		end
		local position, size = boxInItem(holder, UDim2.fromScale(WEAPON_BOX[1], WEAPON_BOX[2]), UDim2.fromScale(WEAPON_BOX[3], WEAPON_BOX[4]))
		local box = child("Frame", "ItemRender", position, size)
		local wm = weaponModels()
		if wm ~= nil and type(wm.icon) == "function" then
			local ok, problem = pcall(wm.icon, box, it.WeaponId, it.SkinId)
			if not ok and not self._failed.WeaponIcon then
				self._failed.WeaponIcon = true
				warn("[ShopPage] WeaponModels.icon failed: " .. tostring(problem))
			end
		end
	elseif isPicture then
		paint(holder, c.ItemBase) -- a placeholder deal ({}): the template's art stays (D28)
	end
	if c.ItemExtra ~= nil and c.ItemNode ~= nil then
		scan(self._fader, c.ItemExtra, c.ItemNode)
		c.ItemNode.Dirty = true
	end
end

-- E14 / D38: a card with Shine wears CardShine's band (Templates.Rarities.Legendary's white Shine silhouette, else a
-- white panel just inside its face)
function Binder._setShine(self: any, c: any)
	local on = c.Shine == true and switch(self.Gui, "CardShine") ~= false
	if not on then
		if c.ShineObj ~= nil then
			c.ShineObj.Visible = false
		end
		return
	end
	if c.ShineObj ~= nil then
		return
	end
	local cs = cardShine()
	local face = c.Face
	if cs == nil or face == nil then
		return
	end
	local look = self._rarities.Legendary or {}
	local silhouette = if c.Wide then (look.ShineWide or look.Shine) else look.Shine
	local art = c.FaceArt
	local obj: GuiObject
	if silhouette ~= nil and silhouette:IsA("GuiObject") then
		obj = silhouette:Clone()
		obj.Name = "Shine"
		for _, d in obj:GetChildren() do
			if d:IsA("UIGradient") then
				d:Destroy()
			end
		end
	else
		local white = Instance.new("Frame")
		white.Name = "Shine"
		white.BackgroundColor3 = Color3.new(1, 1, 1)
		white.BackgroundTransparency = 1 - ((cs :: any).Strength or 0.9)
		white.BorderSizePixel = 0
		obj = white
	end
	obj.AnchorPoint = Vector2.new(0.5, 0.5)
	if art ~= nil and art:IsA("GuiObject") then
		local fd = designSize(face, self._p.Board, self._design, self._pageH)
		local px, py = DIM_PAD / math.max(fd.X, 1), DIM_PAD / math.max(fd.Y, 1)
		obj.Position = art.Position
		obj.Size = UDim2.new(art.Size.X.Scale - (if silhouette ~= nil then 0 else 2 * px), art.Size.X.Offset, art.Size.Y.Scale - (if silhouette ~= nil then 0 else 2 * py), art.Size.Y.Offset)
		obj.ZIndex = art.ZIndex + 1
	else
		obj.Position = UDim2.fromScale(0.5, 0.5)
		obj.Size = UDim2.fromScale(1, 1)
	end
	obj.Visible = false
	mark(obj)
	pcall(cs.attach, obj)
	obj.Parent = face
	c.ShineObj = obj
	if c.Node ~= nil then
		scan(self._fader, obj, c.Node)
		c.Node.Dirty = true
	end
end

-- D34 + the 11-04 rule: a gift square shows only while its item can be gifted (pops in when it becomes giftable)
function Binder._setGift(self: any, g: any, gv: any, live: boolean)
	if g == nil then
		return
	end
	local want = type(gv) == "table" and gv.State == "Ready" and switch(self.Gui, "Gifts") ~= false
	g.State = if want then "Ready" else "Hidden"
	if want == g.Shown then
		return
	end
	g.Shown = want
	g.Button.Visible = want
	g.AppearAt = if want and live then self._t else -1e9
	if not want then
		g.Hot = false
		animSet(g.Hover, 0)
	end
end

-- a PriceView { Text, State = "Buy" | "Owned" | "Soon" | "Wait", Currency = "Robux" | "Gems", Gems? }
function Binder._setPrice(self: any, rec: any, pv: any, live: boolean)
	local t = self._t
	local currency = if pv.Currency == "Gems" then "Gems" else "Robux"
	if currency ~= rec.Currency then
		rec.Currency = currency
		self:_priceCurrency(rec)
	end
	if type(pv.Gems) == "number" then
		rec.Gems = pv.Gems
	end
	local state = if type(pv.State) == "string" then pv.State else "Buy"
	local text = if type(pv.Text) == "string" then pv.Text else nil
	local was = rec.State
	if state == "Buy" or state == "Wait" then
		if text ~= nil then
			rec.PriceText = text
			setText(rec.Label, text)
		end
		if was == "Owned" or was == "Soon" then
			if live then
				animTo(rec.Dark, 0, t, T.Buy.Owned)
			else
				animSet(rec.Dark, 0)
			end
		end
		local mine = self._purchase ~= nil and self._purchase.Key == rec.Key
		if state == "Wait" then
			if live then
				animTo(rec.Wait, 1, t, T.Buy.Dim)
			else
				animSet(rec.Wait, 1)
			end
		elseif not mine and rec.Wait.To ~= 0 then
			if live then
				animTo(rec.Wait, 0, t, T.Buy.Undim)
			else
				animSet(rec.Wait, 0)
			end
		end
	elseif state == "Owned" or state == "Soon" then
		local stateText = text or (if state == "Owned" then OWNED_TEXT else SOON_TEXT)
		rec.StateText = stateText
		setText(rec.StateLabel, stateText)
		local label = rec.StateLabel
		if label ~= nil then
			label.TextColor3 = if state == "Owned" then C.OwnedLabel else (C.SoonLabel or C.OwnedLabel)
		end
		if rec.GrantPending then
			rec.State = state -- the grant's own step (+0.08 s) turns it dark
			return
		end
		if live then
			animTo(rec.Dark, 1, t, T.Buy.Owned)
		else
			animSet(rec.Dark, 1)
		end
		if state == "Owned" and (rec.Sel.To ~= 0 or rec.Stamped) then
			animTo(rec.Sel, 0, t, T.Buy.OwnedUnturn)
			animTo(rec.SelFace, 0, t, T.Buy.OwnedUnturn)
			if rec.Stamped then
				rec.Stamped = false
				self:_inkCall("Dry", rec.Button, T.Buy.OwnedDry.Time)
			end
		end
		if rec.Wait.To ~= 0 then
			if live then
				animTo(rec.Wait, 0, t, T.Buy.Dim)
			else
				animSet(rec.Wait, 0)
			end
		end
	end
	rec.State = state
end

-- a gem price (D31): the GemIcon shows and the number sits right of it (the Label's GemPosition / GemSize attributes,
-- else the frame's box); a Robux price: the label's own box
function Binder._priceCurrency(self: any, rec: any)
	local gems = rec.Currency == "Gems"
	setVisible(rec.GemIcon, gems)
	local label = rec.Label
	if label == nil or rec.LabelRest == nil then
		return
	end
	if gems and rec.GemIcon ~= nil then
		local position = label:GetAttribute("GemPosition")
		local size = label:GetAttribute("GemSize")
		label.Position = if typeof(position) == "UDim2" then position else GEM_LABEL_POSITION
		label.Size = if typeof(size) == "UDim2" then size else GEM_LABEL_SIZE
	else
		label.Position = rec.LabelRest[1]
		label.Size = rec.LabelRest[2]
	end
	if rec.LabelLook ~= nil then
		rec.LabelLook.Last = -1
	end
	if rec.GemLook ~= nil then
		rec.GemLook.Last = -1
	end
end

-- M6: a timer's text rolls (old up and out, new from below, 0.18 s Cubic Out); hidden or the first fill: at once
function Binder._rollText(self: any, r: any, text: string, live: boolean)
	if r == nil then
		return
	end
	if r.At ~= nil then
		r.At = nil
		setText(r.Label, r.To)
		r.A.Visible = false
		r.B.Visible = false
	end
	local current = r.Label.Text
	if current == text then
		r.To = text
		return
	end
	if not live then
		r.To = text
		setText(r.Label, text)
		return
	end
	r.A.Text = current
	r.B.Text = text
	r.To = text
	r.At = self._t
	setText(r.Label, "")
	r.A.Visible = true
	r.B.Visible = true
	self:_note("Roll")
end

-- M7: a new day: each deal flips (ScaleX 1 -> 0, the new content, 0 -> 1), 60 ms apart
function Binder._flip(self: any, c: any, d: any, index: number)
	c.FlipAt = self._t + (T.Refresh.FlipOut.Stagger or 0.06) * (index - 1)
	c.FlipView = d
	c.FlipSwapped = false
	self:_note("Flip")
end

function Binder._flipMidpoint(self: any, c: any)
	c.FlipSwapped = true
	local view = c.FlipView
	local rec = c.Price
	if rec.Stamped or rec.Sel.To ~= 0 then
		rec.Stamped = false
		animSet(rec.Sel, 0)
		animSet(rec.SelFace, 0)
		self:_inkCall("Dry", rec.Button, T.Select.Dry.Time)
	end
	if view ~= nil then
		self:_fillCard(c, view, false)
	end
	local t = self._t
	if c.NameLabel ~= nil then
		self:_inkCall("Dot", c.NameLabel, C.Green, T.Refresh.DotDrops, 0.9) -- I8
	end
	c.TagPopAt = t
	c.ItemPopAt = t
	c.ItemPop = T.Refresh.ItemPop
end

----------------------------------------------------------------------------------------------------------- the data
-- CONTRACT §5.2: the PageView. Diff-aware: a changed Day flips the deals (M7), a changed timer rolls (M6), a price's
-- state changes its look; cards come and go by Key .. Id
function Binder.SetShop(self: any, view: any)
	if type(view) ~= "table" or self._destroyed then
		return
	end
	local live = self:_live() and self._shopSet
	self._shopSet = true
	self._restricted = view.Restricted == true
	if type(view.Featured) == "table" then
		self:_fillFeatured(view.Featured, live)
	end
	if type(view.RefreshText) == "string" then
		self:_rollText(self._rollRefresh, view.RefreshText, live)
	end
	local dayChanged = live and type(view.Day) == "number" and self._day ~= nil and view.Day ~= self._day
	if type(view.Day) == "number" then
		self._day = view.Day
	end
	local byId: { [string]: any } = {}
	if type(view.Sections) == "table" then
		for _, sv in view.Sections do
			if type(sv) == "table" and type(sv.Id) == "string" then
				byId[sv.Id] = sv
			end
		end
	end
	local changed = false
	for _, def in SECTIONS do
		local sv = byId[def.Id]
		if sv ~= nil then
			if self:_syncSection(self._sections[def.Id], sv, live, dayChanged) then
				changed = true
			end
		end
	end
	-- the shine's stagger: the shining cards in page order
	local ix = 0
	for _, def in SECTIONS do
		local sec = self._sections[def.Id]
		for index = 1, #sec.Slots do
			local c = sec.Cards[index]
			if c ~= nil and c.Shine then
				c.ShineIx = ix
				ix += 1
			end
		end
	end
	if changed then
		self:_linkGraph()
		self:_refit()
	end
	if type(view.Coins) == "number" or type(view.Gems) == "number" then
		self:SetCounters(view.Coins, view.Gems)
	end
	if not self:_live() then
		self:_render(self._t) -- hidden: the new looks are written now, not at the next open
	end
end

function Binder._fillFeatured(self: any, f: any, live: boolean)
	local p = self._p
	setText(p.Title, f.Title)
	setText(p.Subtitle, f.Subtitle)
	setText(find(p.Rarity, "Label"), f.Rarity)
	setText(p.Includes, f.Includes)
	setText(p.OldLabel, f.OldPrice)
	setText(find(p.Discount, "Label"), f.Discount)
	if type(f.EndsText) == "string" then
		self:_rollText(self._rollEnds, f.EndsText, live)
	end
	if type(f.Price) == "table" then
		self:_setPrice(self._prices.Featured, f.Price, live)
	end
	self:_setGift(self._gifts.Featured, f.Gift, live)
end
