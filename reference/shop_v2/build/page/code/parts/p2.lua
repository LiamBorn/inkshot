
----------------------------------------------------------------------------------------------------------- pictures
local PICTURE_PROPS = { "Image", "ImageColor3", "ImageRectOffset", "ImageRectSize", "ScaleType", "SliceCenter", "SliceScale", "ResampleMode" }

-- a picture's look (everything but its transparency, which the fader owns)
local function pictureOf(source: Instance?): { [string]: any }?
	if source == nil or not (source:IsA("ImageLabel") or source:IsA("ImageButton")) then
		return nil
	end
	local look: { [string]: any } = {}
	for _, name in PICTURE_PROPS do
		local ok, value = pcall(function(): any
			return (source :: any)[name]
		end)
		if ok then
			look[name] = value
		end
	end
	return look
end

local function paint(target: Instance?, look: { [string]: any }?)
	if target == nil or look == nil or not (target:IsA("ImageLabel") or target:IsA("ImageButton")) then
		return
	end
	for name, value in look do
		if (target :: any)[name] ~= value then
			pcall(function()
				(target :: any)[name] = value
			end)
		end
	end
end

local function setVisible(object: Instance?, on: boolean)
	if object ~= nil and object:IsA("GuiObject") and object.Visible ~= on then
		object.Visible = on
	end
end

-- a source picture's box (Position / Size in Scale of a card's Face) moved into Scale of `item` (a box of that Face too):
-- the picture becomes item's child and moves / pops with it
local function boxInItem(item: GuiObject, position: UDim2, size: UDim2): (UDim2, UDim2)
	local ip, is = item.Position, item.Size
	local iw, ih = math.max(is.X.Scale, 1e-4), math.max(is.Y.Scale, 1e-4)
	return UDim2.fromScale(0.5 + (position.X.Scale - ip.X.Scale) / iw, 0.5 + (position.Y.Scale - ip.Y.Scale) / ih),
		UDim2.fromScale(size.X.Scale / iw, size.Y.Scale / ih)
end

----------------------------------------------------------------------------------------------------------- records
type PriceRec = {
	Key: string,
	Kind: string, -- "Featured" | "Deal" | "Offer" | "GemPack" | "CoinPack"
	Button: GuiButton,
	Mover: Mover,
	Node: FadeNode?,
	Card: any?,
	TurnTo: number,
	Face: Look?,
	SelectedFace: Look?,
	OwnedFace: Look?,
	Label: TextLabel?,
	LabelLook: Look?,
	LabelRest: { UDim2 }?,
	GemIcon: GuiObject?,
	GemLook: Look?,
	StateLabel: TextLabel?,
	StateLook: Look?,
	State: string,
	Currency: string,
	PriceText: string?,
	StateText: string?,
	Gems: number?,
	Amount: number?,
	Hot: boolean,
	Hover: Anim,
	Press: Press,
	Sel: Anim,
	SelFace: Anim,
	Dark: Anim,
	Wait: Anim,
	Stamped: boolean,
	ShakeAt: number,
	ShakeSpec: any,
	PopAt: number,
	PopExtra: number,
	GrantPending: boolean,
	Touch: { Pos: Vector3?, Canvas: Vector2?, Scroller: ScrollingFrame?, Dragged: boolean }?,
}

----------------------------------------------------------------------------------------------------------- new
function ShopPage.new(screenGui: ScreenGui, ctx: any, actions: any): any
	assert(typeof(screenGui) == "Instance" and screenGui:IsA("LayerCollector"), "ShopPage.new: a ScreenGui is needed")
	local o = if type(ctx) == "table" then ctx else {}
	local self = setmetatable({}, Binder) :: any
	self.Gui = screenGui
	self.Preview = nil
	self.Design = ShopPage.Design
	self._ctx = o
	self._actions = if type(actions) == "table" then actions else {}
	self._ctl = {} -- ShopController's actions
	self._t = 0
	self._phase = "Hidden" -- Hidden | Shown | Opening | Closing | Closed
	self._serial = 0
	self._introAt = nil :: number?
	self._introSerial = 0
	self._introLower = false -- this open plays GEM PACKS / COIN PACKS too (touch rows, RevealOnView off)
	self._introEnd = 0
	self._noWipe = false
	self._closeAt = nil :: number?
	self._closeDone = nil :: (() -> ())?
	self._closePlan = nil :: any
	self._due = {} :: { { At: number, Fn: () -> () } }
	self._purchase = nil :: any
	self._focusOverride = nil :: GuiObject?
	self._device = DEVICES[tostring(o.Device or "")] or "MouseKeyboard"
	self._connections = {} :: { RBXScriptConnection }
	self._runtime = {} :: { Instance }
	self._failed = {} :: { [string]: boolean }
	self._calls = {} :: { [string]: number }
	self._destroyed = false
	self._padBound = false
	self._shopSet = false
	self._day = nil :: number?
	self._restricted = false
	self._pointPending = nil :: string?
	self._pointAt = nil :: number?
	self._pointSection = nil :: string?
	self._headerPopAt = {} :: { [string]: number }
	self._revealed = {} :: { [string]: number } -- M14: when each lower section dropped in (once per open)
	self._revealPlanned = {} :: { [string]: boolean }
	self._toast = nil :: any
	self._bubble = nil :: any
	self._pop = nil :: any
	self._spendAt = -1e9
	self._shineT0 = 0
	self._denied = nil :: string?
	self._plusAt = -1e9
	self._followed = nil :: GuiObject?
	self._lastSection = "Featured"
	local pageH = screenGui:GetAttribute("PageHeight")
	self._pageH = if type(pageH) == "number" and pageH > 0 then pageH else PAGE_H
	self._own = {} :: { [Instance]: { Position: UDim2, Size: UDim2, Adopted: boolean } }
	self._cards = {} :: { [string]: any }
	self._sections = {} :: { [string]: any }
	self._prices = {} :: { [string]: PriceRec }
	self._gifts = {} :: { [string]: any }
	self._clones = {} :: { [Instance]: boolean }

	self:_bindTemplate()
	self:_buildLayout()
	self:_buildRuntime()
	self:_buildFader()
	self:_buildInk()
	self:_wireButtons()
	self:_wireInput()
	self:_linkGraph()
	self:_detectDevice()
	self:_refit()
	self:_render(self._t)
	self:_bindController() -- ShopController:Bind: the actions back, then SetShop + SetCounters at once
	self:_render(self._t)
	return self
end

-- every part of CONTRACT §3 this binder reads (the frames, the Featured price, the sections and Templates.Card are required)
function Binder._bindTemplate(self: any)
	local root = self.Gui
	local p: { [string]: any } = {}
	p.Screen = need(root, "Screen")
	p.Board = need(p.Screen, "Board")
	p.Background = find(p.Screen, "Background")
	p.Templates = need(p.Screen, "Templates")
	p.Page = find(p.Board, "Page")
	p.Content = find(p.Page, "Content")
	local content = p.Content or p.Page or p.Board
	p.ContentRoot = content
	p.SplatsBehind = find(content, "SplatsBehind")
	p.Featured = need(content, "Featured")
	p.FBase = find(p.Featured, "Base")
	p.FPanel = find(p.Featured, "Panel")
	p.FShine = find(p.Featured, "PanelShine") or find(p.FPanel, "Shine")
	p.KoiAK = find(p.Featured, "KoiAK")
	p.KoiPistol = find(p.Featured, "KoiPistol")
	p.FTag = find(p.Featured, "FeaturedTag")
	p.Title = find(p.Featured, "Title")
	p.Subtitle = find(p.Featured, "Subtitle")
	p.Rarity = find(p.Featured, "RarityTag")
	p.Includes = find(p.Featured, "Includes")
	p.Timer = find(p.Featured, "Timer")
	p.TimerLabel = find(p.Timer, "Label")
	p.Price = need(p.Featured, "Price")
	p.FBuy = need(p.Price, "BuyBtn")
	p.Old = find(p.Price, "OldPrice")
	p.OldLabel = find(p.Old, "Label")
	p.Strike = find(p.Old, "Strike")
	p.Discount = find(p.Price, "Discount")
	p.FGift = find(p.Featured, "GiftBtn") or find(p.Price, "GiftBtn")
	p.Left = find(p.Board, "Left")
	p.Back = need(p.Board, "Left.BackBtn")
	p.Right = find(p.Board, "Right")
	p.ScrollBar = find(p.Board, "ScrollBar")
	p.Fly = find(p.Board, "FlyLayer")
	p.Pop = find(p.Board, "Pop")
	p.Dim = find(p.Pop, "Dim")
	p.Confirm = find(p.Pop, "GemConfirm")
	p.Picker = find(p.Pop, "GiftPicker")
	p.Toast = find(p.Pop, "Toast")
	p.Bubble = find(p.Pop, "Bubble")
	p.Ring = find(p.Board, "FocusRing")
	p.TCard = need(p.Templates, "Card")
	p.TCardWide = find(p.Templates, "CardWide") or p.TCard
	p.TRarities = find(p.Templates, "Rarities")
	p.TTags = find(p.Templates, "Tags")
	p.TPiles = find(p.Templates, "Piles")
	p.TItems = find(p.Templates, "Items")
	p.TOddsRow = find(p.Templates, "OddsRow")
	p.TPlayerRow = find(p.Templates, "PlayerRow")
	self._p = p

	-- the sections (CONTRACT §3: Header, Refresh (deals), Cards.Slot1..n; a slot's Wide attribute = the wide box)
	for order, def in SECTIONS do
		local frame = need(content, def.Frame)
		local holder = find(frame, "Cards") or frame
		local slots: { GuiObject } = {}
		local i = 1
		while true do
			local slot = holder:FindFirstChild("Slot" .. i)
			if slot == nil or not slot:IsA("GuiObject") then
				break
			end
			slots[i] = slot
			i += 1
		end
		if #slots == 0 then
			error("ShopPage: the template has no " .. def.Frame .. ".Cards.Slot1", 2)
		end
		self._sections[def.Id] = {
			Def = def,
			Id = def.Id,
			Order = order,
			Frame = frame,
			Header = find(frame, "Header"),
			HeaderLabel = find(frame, "Header.Label"),
			Refresh = find(frame, "Refresh"),
			Holder = holder,
			Slots = slots,
			Cards = {} :: { any }, -- in slot order (left-packed)
			Lower = def.Lower,
		}
	end

	-- the counters (Right.Coins / Right.Gems: Icon, Holder, Count, PlusBtn, Gain)
	self._counters = {}
	for _, name in { "Coins", "Gems" } do
		local frame = find(p.Right, name)
		if frame ~= nil then
			local gain = find(frame, "Gain")
			self._counters[name] = {
				Name = name,
				Frame = frame,
				Icon = find(frame, "Icon"),
				Count = find(frame, "Count"),
				Plus = find(frame, "PlusBtn"),
				Gain = gain,
				GainColor = if textOf(gain) then (gain :: any).TextColor3 else nil,
				From = nil :: number?,
				To = nil :: number?,
				At = -1e9,
				Spec = nil :: any,
				Shown = nil :: string?,
				BumpAt = -1e9,
				GainAt = -1e9,
				GainText = nil :: string?,
				GainSpec = T.Buy.Gain,
				Flying = nil :: any,
				Hold = nil :: number?,
				Hover = anim(0),
				Press = press(),
				Hot = false,
			}
		end
	end
	self._back = { Hover = anim(0), Press = press(), Hot = false }

	-- the tag looks (EPIC, LEGENDARY, NEW, POPULAR, BEST VALUE): Templates.Tags, then the card templates' own
	self._tagLooks = {}
	local function learn(label: Instance?, shape: Instance?, name: string?)
		local text = name or (if label ~= nil then Common.labelText(label) else nil)
		if type(text) ~= "string" or text == "" or self._tagLooks[text] ~= nil then
			return
		end
		self._tagLooks[text] = {
			TextColor3 = if textOf(label) then (label :: any).TextColor3 else nil,
			Picture = pictureOf(shape),
		}
	end
	if p.TTags ~= nil then
		for _, entry in p.TTags:GetChildren() do
			learn(entry:FindFirstChild("Label"), entry:FindFirstChild("Shape"), entry.Name)
		end
	end
	for _, card in { p.TCard, p.TCardWide } do
		learn(find(card, "Tag.Label"), find(card, "Tag.Shape"), nil)
	end

	-- the rarity looks (D47): Templates.Rarities.<Rarity> { Plate, Face, PlateWide, FaceWide, Shine?, ShineWide? }
	self._rarities = {}
	if p.TRarities ~= nil then
		for _, entry in p.TRarities:GetChildren() do
			self._rarities[entry.Name] = {
				Plate = pictureOf(entry:FindFirstChild("Plate")),
				Face = pictureOf(entry:FindFirstChild("Face")),
				PlateWide = pictureOf(entry:FindFirstChild("PlateWide")),
				FaceWide = pictureOf(entry:FindFirstChild("FaceWide")),
				Shine = entry:FindFirstChild("Shine"),
				ShineWide = entry:FindFirstChild("ShineWide"),
			}
		end
	end

	self._design = {}
	self._movers = {} :: { Mover }
	self._moverOf = {} :: { [Instance]: Mover }
end

function Binder._mover(self: any, part: any, restRot: number?, leftEdge: boolean?): Mover?
	local object = gui(part)
	if object == nil then
		return nil
	end
	local existing = self._moverOf[object]
	if existing ~= nil then
		return existing
	end
	local parent = object.Parent
	local size = if parent ~= nil then designSize(parent, self._p.Board, self._design, self._pageH) else Vector2.new(DESIGN_W, DESIGN_H)
	if parent ~= nil and parent:IsA("ScrollingFrame") then
		size = Vector2.new(size.X, if parent.Name == "Page" then self._pageH else size.Y)
	end
	local m: Mover = {
		Part = object,
		Pose = poseOf(object),
		ParentW = math.max(size.X, 1e-3),
		ParentH = math.max(size.Y, 1e-3),
		RestRot = restRot,
		LeftEdge = leftEdge == true,
		Dx = 0,
		Dy = 0,
		S = 1,
		Sx = 1,
		Rot = restRot,
		LastS = 1,
		LastRot = if restRot ~= nil then restRot else object.Rotation,
		Wrote = false,
	}
	table.insert(self._movers, m)
	self._moverOf[object] = m
	return m
end

-- a mover that leaves (its card is gone): its part keeps whatever it shows; nothing writes it again
function Binder._dropMover(self: any, part: Instance?)
	if part == nil then
		return
	end
	local m = self._moverOf[part]
	if m == nil then
		return
	end
	self._moverOf[part] = nil
	local index = table.find(self._movers, m)
	if index ~= nil then
		table.remove(self._movers, index)
	end
end

function Binder._newPrice(self: any, key: string, kind: string, button: GuiButton, card: any?): PriceRec
	local rec: any = {
		Key = key,
		Kind = kind,
		Button = button,
		Mover = self:_mover(button, 0),
		Card = card,
		TurnTo = if kind == "Featured" then (T.Select.Turn.FeaturedTo or T.Select.Turn.To) else T.Select.Turn.To,
		State = "Buy",
		Currency = "Robux",
		Hot = false,
		Hover = anim(0),
		Press = if card ~= nil then card.Press else press(), -- a card's price and face press together (D26)
		Sel = anim(0),
		SelFace = anim(0),
		Dark = anim(0),
		Wait = anim(0),
		Stamped = false,
		ShakeAt = -1e9,
		ShakeSpec = T.Soon,
		PopAt = -1e9,
		PopExtra = 0,
		GrantPending = false,
		Touch = nil,
	}
	self._prices[key] = rec
	if card ~= nil then
		card.Price = rec
	end
	return rec
end

function Binder._newGift(self: any, key: string, button: Instance?, card: any?): any
	if button == nil or not button:IsA("GuiButton") then
		return nil
	end
	button.Selectable = false -- the pad gifts with X (D43); the ring stays on the prices
	local g = {
		Key = key,
		Button = button,
		Mover = self:_mover(button),
		Card = card,
		State = "Hidden",
		Shown = false,
		AppearAt = -1e9,
		SentAt = -1e9,
		Hover = anim(0),
		Press = press(),
		Hot = false,
		Node = nil :: FadeNode?,
	}
	button.Visible = false
	self._gifts[key] = g
	if card ~= nil then
		card.Gift = g
	end
	return g
end

function Binder._buildLayout(self: any)
	local p = self._p
	-- every template part that moves gets its mover (and so its Pose) before any layout or UiFx touches it
	local oldTilt = -(tonumber(switch(self.Gui, "OldPriceTilt")) or 8)
	self._mv = {
		Featured = self:_mover(p.Featured),
		FTag = self:_mover(p.FTag),
		Title = self:_mover(p.Title),
		Subtitle = self:_mover(p.Subtitle),
		Rarity = self:_mover(p.Rarity),
		Includes = self:_mover(p.Includes),
		Timer = self:_mover(p.Timer),
		Old = self:_mover(p.Old, oldTilt),
		Strike = self:_mover(p.Strike, nil, true),
		Discount = self:_mover(p.Discount),
		KoiAK = self:_mover(p.KoiAK),
		KoiPistol = self:_mover(p.KoiPistol),
		Back = self:_mover(p.Back),
		Board = self:_mover(p.Board),
		Confirm = self:_mover(p.Confirm),
		Picker = self:_mover(p.Picker),
		Toast = self:_mover(p.Toast),
		Bubble = self:_mover(p.Bubble),
	}
	for _, sec in self._sections do
		sec.HeaderMover = self:_mover(sec.Header)
		sec.RefreshMover = self:_mover(sec.Refresh)
	end
	for _, cn in self._counters do
		cn.Mover = self:_mover(cn.Frame)
		cn.IconMover = self:_mover(cn.Icon)
		cn.CountMover = self:_mover(cn.Count)
		cn.PlusMover = self:_mover(cn.Plus)
		cn.GainMover = self:_mover(cn.Gain)
	end
	self:_newPrice("Featured", "Featured", p.FBuy, nil)
	self:_newGift("Featured", p.FGift, nil)

	-- ShopLayout (device layouts + the page scroll) or the board as designed
	local Layout = if self._ctx.Layout == false then nil else (self._ctx.Layout or sibling("ShopLayout"))
	local layout: any = nil
	if type(Layout) == "table" and type(Layout.new) == "function" then
		local ok, result = pcall(Layout.new, p.Screen, {
			Motion = ShopMotion,
			Device = self._device,
			GetDevice = function(): string
				return self._device
			end,
			Viewport = self._ctx.Viewport,
			TenFoot = self._ctx.TenFoot,
			OnTouchArea = function(plus: any, which: any)
				self:_activatePlus(if which == "Coins" or which == "Gems" then which else (if plus ~= nil and plus:FindFirstAncestor("Coins") then "Coins" else "Gems"), false)
			end,
		})
		if ok and type(result) == "table" then
			layout = result
		else
			warn("[ShopPage] ShopLayout.new failed: " .. tostring(result))
		end
	end
	self._layoutReal = layout ~= nil
	if layout == nil then
		layout = NoLayout.new(p.Board)
		for _, m in self._movers do
			layout._rest[m.Part] = { m.Part.Position, m.Part.Size }
		end
	end
	self._layout = layout
end

local function cleanCopy(label: TextLabel, name: string): TextLabel
	local copy = label:Clone()
	for _, child in copy:GetChildren() do
		if not (child:IsA("UIStroke") or child:IsA("UITextSizeConstraint") or child:IsA("UIGradient") or child:IsA("UIPadding")) then
			child:Destroy()
		end
	end
	copy.Name = name
	return copy
end

-- a price's own parts: the faces' looks, the label (and its gem-price box), the GemIcon, the ✓ OWNED / SOON line
function Binder._priceParts(self: any, rec: PriceRec)
	local button = rec.Button
	local face = find(button, "Face")
	local selected = find(button, "SelectedFace")
	local owned = find(button, "OwnedFace")
	local label = textOf(find(button, "Label"))
	rec.Label = label
	if owned ~= nil and owned:IsA("GuiObject") then
		owned.Visible = true -- shown and hidden by its transparency from here
	end
	if selected ~= nil and selected:IsA("GuiObject") then
		selected.Visible = true
	end
	rec.Face = lookOf(face, "ImageTransparency", false)
	rec.SelectedFace = lookOf(selected, "ImageTransparency", true)
	rec.OwnedFace = lookOf(owned, "ImageTransparency", true)
	local gem = find(button, "GemIcon")
	if gem ~= nil and gem:IsA("GuiObject") then
		rec.GemIcon = gem
		rec.GemLook = lookOf(gem, if gem:IsA("ImageLabel") or gem:IsA("ImageButton") then "ImageTransparency" else "BackgroundTransparency", true)
		gem.Visible = false
	end
	if label ~= nil then
		rec.PriceText = label.Text
		rec.LabelRest = { label.Position, label.Size }
		local state = cleanCopy(label, "StateLabel")
		state.Text = OWNED_TEXT
		state.TextColor3 = C.OwnedLabel
		state.ZIndex = label.ZIndex + 1
		state.Visible = true
		state.Position = label.Position
		state.Size = label.Size
		if state.TextScaled then
			local s = state.Size
			state.Size = UDim2.new(s.X.Scale, s.X.Offset, s.Y.Scale * STATE_TEXT_K, s.Y.Offset * STATE_TEXT_K)
			local limit = state:FindFirstChildOfClass("UITextSizeConstraint")
			if limit ~= nil then
				limit.MaxTextSize = math.max(1, math.floor(limit.MaxTextSize * STATE_TEXT_K + 0.5))
			end
		else
			state.TextSize = math.max(1, math.floor(state.TextSize * STATE_TEXT_K + 0.5))
		end
		for _, name in { "BaseTextSize", "BaseMaxTextSize" } do
			local base = state:GetAttribute(name)
			if type(base) == "number" then
				state:SetAttribute(name, base * STATE_TEXT_K)
			end
		end
		local baseSize = state:GetAttribute("BaseSize")
		if typeof(baseSize) == "UDim2" then
			state:SetAttribute("BaseSize", UDim2.new(baseSize.X.Scale, baseSize.X.Offset, baseSize.Y.Scale * STATE_TEXT_K, baseSize.Y.Offset * STATE_TEXT_K))
		end
		mark(state)
		if rec.Card == nil then
			table.insert(self._runtime, state)
		end
		state.Parent = label.Parent
		rec.StateLabel = state
		rec.LabelLook = lookOf(label, "TextTransparency", true)
		rec.StateLook = lookOf(state, "TextTransparency", true)
	end
end

-- the parts of a price the binder fades itself (never the fader's)
local function skipPrice(F: Fader, rec: PriceRec)
	local button = rec.Button
	for _, name in { "Face", "SelectedFace", "OwnedFace", "Splat", "GemIcon" } do
		local part = button:FindFirstChild(name)
		if part ~= nil then
			F.Skip[part] = true
		end
	end
	if rec.Label ~= nil then
		F.Skip[rec.Label] = true
	end
	if rec.StateLabel ~= nil then
		F.Skip[rec.StateLabel] = true
	end
end

-- a transparent hit area over a card's art (D8: inspect)
function Binder._artHit(self: any, parent: Instance?, key: string, owned: boolean): TextButton?
	if parent == nil then
		return nil
	end
	local hit = Instance.new("TextButton")
	hit.Name = "ArtHit"
	hit.AnchorPoint = Vector2.new(0.5, 0.5)
	hit.Position = UDim2.fromScale(0.5, 0.5)
	hit.Size = UDim2.fromScale(1, 1)
	hit.BackgroundTransparency = 1
	hit.BorderSizePixel = 0
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.Selectable = false
	hit.ZIndex = 1
	hit:SetAttribute("Key", key)
	mark(hit)
	if owned then
		table.insert(self._runtime, hit)
	end
	hit.Parent = parent
	return hit
end

-- the binder's own template parts: the Featured price's state line, the rolling texts' copies, the Featured art hit area,
-- the invisible selection image (the focus ring is ours), the pop-ups' looks
function Binder._buildRuntime(self: any)
	local p = self._p
	local blank = Instance.new("Frame")
	blank.Name = "ShopNoRing"
	blank.BackgroundTransparency = 1
	blank.BorderSizePixel = 0
	blank.Size = UDim2.fromScale(1, 1)
	mark(blank)
	table.insert(self._runtime, blank)
	blank.Parent = p.Templates
	self._blank = blank

	self:_priceParts(self._prices.Featured)

	-- M6: the rolling texts (ENDS IN on the Featured timer, REFRESH IN): two copies inside the label, clipped by it
	local function roll(label: any): any
		local text = textOf(label)
		if text == nil then
			return nil
		end
		text.ClipsDescendants = true
		local function copy(name: string): TextLabel
			local c = cleanCopy(text, name)
			for attr in c:GetAttributes() do
				c:SetAttribute(attr, nil)
			end
			c.AnchorPoint = Vector2.new(0.5, 0.5)
			c.Position = UDim2.fromScale(0.5, 0.5)
			c.Size = UDim2.fromScale(1, 1)
			c.Rotation = 0
			c.Visible = false
			c.ZIndex = text.ZIndex
			mark(c)
			table.insert(self._runtime, c)
			c.Parent = text
			return c
		end
		local a, b = copy("RollOld"), copy("RollNew")
		return {
			Label = text,
			A = a,
			B = b,
			LookA = lookOf(a, "TextTransparency", true),
			LookB = lookOf(b, "TextTransparency", true),
			At = nil :: number?,
			To = text.Text,
			H = math.max(designSize(text, p.Board, self._design, self._pageH).Y, 1),
		}
	end
	self._rollEnds = roll(p.TimerLabel)
	self._rollRefresh = roll(self._sections.Deals.Refresh)

	-- D8: the Featured art inspects (the panel with the two Koi skins)
	self._artHits = {}
	self._artHits.Featured = self:_artHit(p.FPanel or p.FBase, "Featured", true)

	-- the counters' "+N" and the toast / bubble / pop-ups start hidden
	for _, cn in self._counters do
		cn.GainLook = lookOf(cn.Gain, "TextTransparency", true)
		setVisible(cn.Gain, false)
		cn.Shown = Common.labelText(cn.Count)
	end
	setVisible(p.Pop, false)
	for _, part in { p.Confirm, p.Picker, p.Toast, p.Bubble } do
		setVisible(part, false)
	end
	if p.Dim ~= nil and p.Dim:IsA("GuiObject") then
		p.Dim.Visible = false
		p.Dim.BackgroundTransparency = 1
		p.Dim.Active = true -- a click on the dim cancels (a pop-up's CANCEL); it also keeps clicks off the page
	end
	-- the pop-ups' parts the binder fills
	local cf = p.Confirm
	self._confirmParts = if cf ~= nil
		then {
			Tile = find(cf, "Tile"),
			Plate = find(cf, "Tile.Plate"),
			Face = find(cf, "Tile.Face"),
			Item = find(cf, "Tile.Item"),
			Name = find(cf, "Name"),
			PriceLabel = find(cf, "Price.Label"),
			Odds = find(cf, "Odds"),
			OddsList = find(cf, "Odds.List"),
			Cancel = find(cf, "CancelBtn"),
			Buy = find(cf, "BuyBtn"),
			BuyLabel = find(cf, "BuyBtn.Label"),
			Panel = find(cf, "Panel"),
		}
		else {}
	local cp = self._confirmParts
	cp.Rest = {}
	for _, name in { "Panel", "Cancel", "Buy" } do
		local part = cp[name]
		if part ~= nil and part:IsA("GuiObject") then
			cp.Rest[name] = { part.Position, part.Size }
		end
	end
	if cf ~= nil and cf:IsA("GuiObject") then
		cp.Rest.Self = { cf.Position, cf.Size }
	end
	local pk = p.Picker
	self._pickerParts = if pk ~= nil
		then {
			Box = find(pk, "Search.Box"),
			List = find(pk, "List"),
			Status = find(pk, "Status"),
			Cancel = find(pk, "CancelBtn"),
			Title = find(pk, "Title"),
		}
		else {}
	setVisible(self._pickerParts.Status, false)
	local ts = p.Toast
	self._toastParts = if ts ~= nil
		then {
			Icon = find(ts, "Icon"),
			Line1 = find(ts, "Line1"),
			Line2 = find(ts, "Line2"),
			Action = find(ts, "ActionBtn"),
			ActionLabel = find(ts, "ActionBtn.Label"),
			Line1Color = if textOf(find(ts, "Line1")) then (find(ts, "Line1") :: any).TextColor3 else nil,
		}
		else {}
	self._bubbleLabel = find(p.Bubble, "Label")

	-- the focus ring: the ring frame and every part in it, each faded from its authored look
	local ring = p.Ring
	self._ringLooks = {}
	if ring ~= nil then
		local parts: { Instance } = { ring }
		for _, child in ring:GetDescendants() do
			if child:IsA("GuiObject") then
				table.insert(parts, child)
			end
		end
		for _, part in parts do
			local prop = if part:IsA("ImageLabel") or part:IsA("ImageButton") then "ImageTransparency" else "BackgroundTransparency"
			local look = lookOf(part, prop, false) :: Look
			for _, s in look.Strokes do
				s.Base = shownBase(s.Stroke.Transparency)
			end
			table.insert(self._ringLooks, look)
		end
		ring.Visible = false
	end
	self._ringA = anim(0)
	self._ringTarget = nil :: GuiObject?
	self._ringFrom = nil :: { number }?
	self._ringAt = -1e9
	self._ringBox = nil :: { number }?
	-- the Featured panel's shine (E14): its white silhouette picture, when the template has one
	local cs = cardShine()
	if p.FShine ~= nil and p.FShine:IsA("GuiObject") and cs ~= nil then
		if p.FShine:FindFirstChildOfClass("UIGradient") == nil then
			pcall(cs.attach, p.FShine)
		end
		p.FShine.Visible = false
		self._featuredShine = p.FShine
	end
end

-- the template's fade branches (PLAN §5 M1 / M9): the background, the board, the Featured card and its parts, headers,
-- REFRESH IN, the counters, BACK, the pop-ups; each card adds its own branch when it is cloned
function Binder._buildFader(self: any)
	local p = self._p
	local F = newFader()
	local function skip(object: Instance?)
		if object ~= nil then
			F.Skip[object] = true
		end
	end
	skipPrice(F, self._prices.Featured)
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil then
			skip(r.A)
			skip(r.B)
		end
	end
	for _, cn in self._counters do
		skip(cn.Gain)
	end
	skip(p.Ring)
	skip(p.Fly)
	skip(p.Templates)
	skip(self._blank)
	skip(p.Dim)
	skip(self._featuredShine)
	local nodes: { [string]: FadeNode? } = {}
	nodes.Background = addNode(F, "Background", p.Background, nil)
	nodes.Board = addNode(F, "Board", p.Board, nil)
	nodes.Behind = addNode(F, "SplatsBehind", p.SplatsBehind, nodes.Board)
	nodes.Featured = addNode(F, "Featured", p.Featured, nodes.Board)
	for _, name in { "FTag", "Title", "Subtitle", "Rarity", "Includes", "Timer", "Old", "Discount", "KoiAK", "KoiPistol" } do
		nodes[name] = addNode(F, name, p[name], nodes.Featured)
	end
	nodes.FBuy = addNode(F, "FBuy", p.FBuy, nodes.Featured)
	self._prices.Featured.Node = nodes.FBuy
	local fg = self._gifts.Featured
	if fg ~= nil then
		fg.Node = addNode(F, "FGift", fg.Button, nodes.Featured)
	end
	for id, sec in self._sections do
		sec.HeaderNode = addNode(F, "Header:" .. id, sec.Header, nodes.Board)
		sec.RefreshNode = addNode(F, "Refresh:" .. id, sec.Refresh, nodes.Board)
	end
	for _, cn in self._counters do
		cn.Node = addNode(F, cn.Name, cn.Frame, nodes.Board)
	end
	nodes.Back = addNode(F, "Back", p.Back, nodes.Board)
	nodes.Pop = addNode(F, "Pop", p.Pop, nodes.Board)
	nodes.Confirm = addNode(F, "GemConfirm", p.Confirm, nodes.Pop)
	nodes.Picker = addNode(F, "GiftPicker", p.Picker, nodes.Pop)
	nodes.Toast = addNode(F, "Toast", p.Toast, nodes.Pop)
	nodes.Bubble = addNode(F, "Bubble", p.Bubble, nodes.Pop)
	self._nodes = nodes
	self._fader = F
	scan(F, self.Gui, nil)
end

function Binder._buildInk(self: any)
	local Ink = if self._ctx.Ink == false then nil else (self._ctx.Ink or sibling("ShopInk"))
	local ink: any = nil
	if type(Ink) == "table" and type(Ink.new) == "function" then
		local ok, result = pcall(Ink.new, self._p.Screen, ShopMotion, { Gui = self.Gui, Seed = self._ctx.Seed })
		if ok and type(result) == "table" then
			ink = result
		else
			warn("[ShopPage] ShopInk.new failed: " .. tostring(result))
		end
	end
	self._inkReal = ink ~= nil
	self._ink = ink or NoInk.new()
end
