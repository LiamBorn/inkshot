--!strict
--[[
	InventoryPad — the FinalInventory screen's gamepad graph and focus ring (PLAN.md §6 / ★ D17, M15, E9):
	  - the ring starts on the first crate (the binder's GetDefault = pad:Default());
	  - ◀ ▶ ▲ ▼ move through the grid in reading order (▶ at a row's end goes on to the next row, ◀ at a row's start back
	    to the row above's end); ▲ from the first row goes to the gem "+", ▼ from the last row to BACK;
	  - A opens the focused crate's pop-up (Roblox's own A = the card's Activated) and the binder puts the ring on x1;
	  - in the pop-up ◀ ▶ move between CONTENTS (or a consumable's first slot) and the amounts you can use; X = CONTENTS
	    (ContextActionService priority 3101, the FinalSettings / Missions pattern); B stays InventoryController's
	    (CloseCard first, then Back) and the ring goes back to its crate.
	  - the ring (Board.FocusRing: white 4 px + a green glow) glides 0.12 s Cubic Out (InventoryMotion.T.Ring), driven by
	    the binder's Step (deterministic), and follows its target's live box (scroll, hover growth).
	  - every object the pad links gets a blank SelectionImageObject and keeps it, so neither Roblox's blue box nor UiFx's
	    ring ever draws (the Lobby Minimal kit's v5 fix; UiScreens' deferred UiFx adoption would otherwise swap its ring in).
	User request 2026-11-04: "Look at the entire plan and implement it into Studio ... make sure its scaled for all devices
	Mobile, Console, and PC". Build contract reference/final_inventory/build/CONTRACT.md §4.5; API notes
	reference/final_inventory/build/layout/API.md.

	  InventoryPad.new(opts) -> pad
	    opts.Ring: GuiObject?        the focus ring (Board.FocusRing); without it the pad makes one in opts.Layer
	    opts.Layer: GuiObject?       the ring's parent (default Ring.Parent)
	    opts.Back, opts.GemPlus, opts.CoinPlus, opts.Shop: GuiObject?   BACK, the "+" buttons, the empty state's SHOP
	    opts.Pixel: (() -> number)?  screen px per canvas px (the ring's 8 px pad); default Layer.AbsoluteSize.Y / 1080
	    opts.OnFocus: ((obj, kind, index) -> ())?   kind "Card" | "Button" | "Back" | "Plus" | "Shop" | "None"
	    opts.OnContents: (() -> ())?  X while the pop-up is open with CONTENTS (the toggle)
	    opts.Enabled: boolean?       default false (the binder enables the pad on a gamepad)
	  pad:Grid(cards, perRow)        the Card ImageButtons in grid order (call again after every re-lay)
	  pad:Popup(buttons?, { Focus?, Card?, Contents? }?)   the pop-up's visible row in order; nil or {} = closed
	  pad:Focus(obj?)                pad:Default() -> GuiObject?     pad:Step(dt)     pad:SetEnabled(on)
	  pad:Inspect() -> { ... }       pad:Destroy()
	  test hooks: pad:_move("Left" | "Right" | "Up" | "Down") -> GuiObject?  (what the D-pad does), pad:_x() -> boolean
	  pure helper: InventoryPad.ringBox(target, pad) -> { X, Y, W, H }
	Owner: inv-layout (reference/final_inventory/build/layout/CHANGES.md).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local PAD_PRIORITY = 3101 -- one above the menu facade's bindings (3100), only while the pop-up is open
local GREEN = Color3.fromHex("49f365")
local WHITE = Color3.new(1, 1, 1)
local DIRECTIONS = { "Left", "Right", "Up", "Down" }

-- the ring's numbers: InventoryMotion.T.Ring (0.12 s Cubic Out, fade 0.12, pad 8, stroke 4); these are the fallback
local RING = { Time = 0.12, Style = "Cubic", Dir = "Out", Fade = 0.12, Pad = 8, Stroke = 4 }
local InventoryMotion: any = nil
do
	local holder = script.Parent
	local module = if holder ~= nil then holder:FindFirstChild("InventoryMotion") else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" then
			InventoryMotion = result
			local T = result.T
			if type(T) == "table" and type(T.Ring) == "table" then
				RING = T.Ring
			end
		end
	end
end

local function ease(spec: any, u: number): number
	if u <= 0 then
		return 0
	elseif u >= 1 then
		return 1
	end
	if InventoryMotion ~= nil and type(InventoryMotion.ease) == "function" then
		local ok, v = pcall(InventoryMotion.ease, spec, u)
		if ok and type(v) == "number" then
			return v
		end
	end
	return 1 - (1 - u) ^ 3
end

local function fadeEase(u: number): number
	u = math.clamp(u, 0, 1)
	return 1 - (1 - u) * (1 - u) -- Quad Out
end

type Box = { X: number, Y: number, W: number, H: number }

local function lerpBox(a: Box, b: Box, u: number): Box
	return {
		X = a.X + (b.X - a.X) * u,
		Y = a.Y + (b.Y - a.Y) * u,
		W = a.W + (b.W - a.W) * u,
		H = a.H + (b.H - a.H) * u,
	}
end

local InventoryPad = {}
InventoryPad.__index = InventoryPad
InventoryPad.Priority = PAD_PRIORITY

-- the ring's box around a target box, `pad` px out on every side (the preview's FR - 8 / + 16)
function InventoryPad.ringBox(target: Box, pad: number): Box
	return { X = target.X - pad, Y = target.Y - pad, W = target.W + 2 * pad, H = target.H + 2 * pad }
end

local function isGui(x: any): boolean
	return typeof(x) == "Instance" and (x :: Instance):IsA("GuiObject")
end

-- a ring like the template's (white 4 px + a green glow), for a binder / stand-in without Board.FocusRing
local function makeRing(layer: Instance): Frame
	local ring = Instance.new("Frame")
	ring.Name = "FocusRing"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.BorderSizePixel = 0
	ring.Visible = false
	ring.ZIndex = 60
	ring.Active = false
	ring.Selectable = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Stroke"
	stroke.Color = WHITE
	stroke.Thickness = RING.Stroke or 4
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = ring
	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1, 1)
	glow.BackgroundTransparency = 1
	glow.ZIndex = 59
	glow.Selectable = false
	local glowCorner = Instance.new("UICorner")
	glowCorner.CornerRadius = UDim.new(0, 18)
	glowCorner.Parent = glow
	local glowStroke = Instance.new("UIStroke")
	glowStroke.Name = "GlowStroke"
	glowStroke.Color = GREEN
	glowStroke.Thickness = 10
	glowStroke.Transparency = 0.55
	glowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	glowStroke.Parent = glow
	glow.Parent = ring
	ring.Parent = layer
	return ring
end

-- every transparency the ring fades (UIStrokes, pictures, filled frames), with its resting value
local function fadeParts(ring: Instance): { { Object: Instance, Prop: string, Base: number } }
	local parts = {}
	local function add(obj: Instance)
		if obj:IsA("UIStroke") then
			table.insert(parts, { Object = obj, Prop = "Transparency", Base = obj.Transparency })
		elseif obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
			table.insert(parts, { Object = obj, Prop = "ImageTransparency", Base = (obj :: ImageLabel).ImageTransparency })
		elseif obj:IsA("Frame") and (obj :: Frame).BackgroundTransparency < 1 then
			table.insert(parts, { Object = obj, Prop = "BackgroundTransparency", Base = (obj :: Frame).BackgroundTransparency })
		end
	end
	add(ring)
	for _, d in ring:GetDescendants() do
		add(d)
	end
	return parts
end

function InventoryPad.new(opts: { [string]: any }?): any
	local o: { [string]: any } = if type(opts) == "table" then opts else {}
	local self: any = setmetatable({}, InventoryPad)
	self._opts = o
	self._enabled = o.Enabled == true
	self._destroyed = false
	self._t = 0
	self._cards = {} :: { GuiObject }
	self._perRow = 5
	self._popup = nil :: { GuiObject }?
	self._contents = nil :: GuiObject?
	self._popupCard = nil :: GuiObject?
	self._focus = nil :: GuiObject?
	self._kind = "None"
	self._index = nil :: number?
	self._lastCard = nil :: GuiObject?
	self._dimmed = {} :: { [GuiObject]: boolean }
	self._watch = {} :: { [GuiObject]: RBXScriptConnection }
	self._xWanted = false
	self._xBound = false
	self._actionName = "InventoryPadContents_" .. string.sub(tostring(self), -8)
	-- the ring
	local layer: Instance? = if isGui(o.Layer) then o.Layer elseif isGui(o.Ring) then (o.Ring :: Instance).Parent else nil
	self._layer = layer
	if isGui(o.Ring) then
		self._ring = o.Ring
		self._ownRing = false
	elseif layer ~= nil then
		self._ring = makeRing(layer)
		self._ownRing = true
	else
		self._ring = nil
		self._ownRing = false
	end
	if self._ring ~= nil then
		local ring = self._ring :: GuiObject
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Visible = false
		self._fade = fadeParts(ring)
	else
		self._fade = {}
	end
	self._alpha = 0
	self._alphaFrom, self._alphaTo, self._alphaAt = 0, 0, -1e9
	self._glideFrom = nil :: Box?
	self._glideAt = -1e9
	self._shown = nil :: Box?
	self._w = { X = 0, Y = 0, W = 0, H = 0, A = -1, LX = 0, LY = 0 } -- what the ring last showed
	self._fromTop = nil :: GuiObject?
	self._fromBottom = nil :: GuiObject?
	self._lastButtonIndex = nil :: number?
	-- one blank selection image for everything the pad links
	local blank = Instance.new("Frame")
	blank.Name = "InventoryPadNoSelection"
	blank.BackgroundTransparency = 1
	blank.BorderSizePixel = 0
	blank.Size = UDim2.fromScale(0, 0)
	self._blank = blank
	self._connections = {} :: { RBXScriptConnection }
	table.insert(
		self._connections,
		GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			self:_selectionChanged()
		end)
	)
	for _, key in { "Back", "GemPlus", "CoinPlus", "Shop" } do
		if isGui(o[key]) then
			self:_watchObject(o[key])
		end
	end
	self:_link()
	return self
end

------------------------------------------------------------------------------------------------------------- objects

function InventoryPad._watchObject(self: any, obj: GuiObject)
	if self._watch[obj] ~= nil then
		if obj.SelectionImageObject ~= self._blank then
			obj.SelectionImageObject = self._blank
		end
		return
	end
	obj.SelectionImageObject = self._blank
	self._watch[obj] = obj:GetPropertyChangedSignal("SelectionImageObject"):Connect(function()
		if not self._destroyed and obj.SelectionImageObject ~= self._blank then
			obj.SelectionImageObject = self._blank
		end
	end)
end

function InventoryPad._prune(self: any)
	for obj, conn in self._watch do
		if obj.Parent == nil then
			conn:Disconnect()
			self._watch[obj] = nil
		end
	end
end

-- what an object is to the pad: kind + index
function InventoryPad._classify(self: any, obj: GuiObject?): (string, number?)
	if obj == nil then
		return "None", nil
	end
	local popup = self._popup
	if popup ~= nil then
		local at = table.find(popup, obj)
		if at ~= nil then
			return "Button", at
		end
	end
	local at = table.find(self._cards, obj)
	if at ~= nil then
		return "Card", at
	end
	local o = self._opts
	if obj == o.Back then
		return "Back", nil
	elseif obj == o.CoinPlus then
		return "Plus", 1
	elseif obj == o.GemPlus then
		return "Plus", 2
	elseif obj == o.Shop then
		return "Shop", nil
	end
	return "Other", nil
end

local function link(obj: GuiObject?, left: GuiObject?, right: GuiObject?, up: GuiObject?, down: GuiObject?)
	if obj == nil then
		return
	end
	-- "stay" is a link to itself, so Roblox never guesses a neighbour
	obj.NextSelectionLeft = left or obj
	obj.NextSelectionRight = right or obj
	obj.NextSelectionUp = up or obj
	obj.NextSelectionDown = down or obj
end

-- the grid graph (PLAN §6 / D17) and the pop-up's row
function InventoryPad._link(self: any)
	local o = self._opts
	local back: GuiObject? = if isGui(o.Back) then o.Back else nil
	local gem: GuiObject? = if isGui(o.GemPlus) then o.GemPlus else nil
	local coin: GuiObject? = if isGui(o.CoinPlus) then o.CoinPlus else nil
	local shop: GuiObject? = if isGui(o.Shop) then o.Shop else nil
	local cards = self._cards
	local n = #cards
	local per = self._perRow
	if per <= 0 or per >= n then
		per = math.max(n, 1)
	end
	local rows = if n > 0 then math.ceil(n / per) else 0
	for i, card in cards do
		local row = (i - 1) // per
		local below = cards[i + per]
		link(
			card,
			cards[i - 1],
			cards[i + 1],
			if row > 0 then cards[i - per] else gem,
			below or (if row < rows - 1 then cards[n] else back)
		)
	end
	-- the top row's last card / the last row's first: where the "+" and BACK lead by default
	local topCard: GuiObject? = if n > 0 then cards[math.min(per, n)] else nil
	local bottomCard: GuiObject? = if n > 0 then cards[(rows - 1) * per + 1] else nil
	if self._fromTop ~= nil and table.find(cards, self._fromTop) then
		topCard = self._fromTop
	end
	if self._fromBottom ~= nil and table.find(cards, self._fromBottom) then
		bottomCard = self._fromBottom
	end
	local intoGrid: GuiObject? = topCard or shop or back
	link(gem, coin, nil, nil, intoGrid)
	link(coin, nil, gem, nil, intoGrid)
	link(back, nil, nil, bottomCard or shop or gem, nil)
	if n == 0 then
		link(shop, nil, nil, gem, back)
	elseif shop ~= nil then
		link(shop, nil, nil, gem, back)
	end
	-- the pop-up's row: ◀ ▶ along it, ▲ ▼ stay
	local popup = self._popup
	if popup ~= nil then
		for j, b in popup do
			link(b, popup[j - 1], popup[j + 1], nil, nil)
		end
	end
end

-- while the pop-up is open nothing behind it can be selected
function InventoryPad._dim(self: any, on: boolean)
	if on then
		local o = self._opts
		local behind = {}
		for _, c in self._cards do
			table.insert(behind, c)
		end
		for _, key in { "Back", "GemPlus", "CoinPlus", "Shop" } do
			if isGui(o[key]) then
				table.insert(behind, o[key])
			end
		end
		for _, obj in behind do
			if self._dimmed[obj] == nil then
				self._dimmed[obj] = obj.Selectable
				obj.Selectable = false
			end
		end
	else
		for obj, was in self._dimmed do
			if obj.Parent ~= nil then
				obj.Selectable = was
			end
		end
		self._dimmed = {}
	end
end

------------------------------------------------------------------------------------------------------------- the API

function InventoryPad.Grid(self: any, cards: { GuiObject }?, perRow: number?)
	if self._destroyed then
		return
	end
	local list: { GuiObject } = {}
	if type(cards) == "table" then
		for _, c in cards do
			if isGui(c) then
				table.insert(list, c)
			end
		end
	end
	local before = self._focus
	local beforeIndex = if self._kind == "Card" then self._index else nil
	self._cards = list
	self._perRow = if type(perRow) == "number" and perRow >= 1 then math.floor(perRow) else 5
	for _, c in list do
		self:_watchObject(c)
		if self._popup == nil then
			c.Selectable = true
		end
	end
	if self._popup ~= nil then
		self:_dim(true)
	end
	self:_prune()
	self:_link()
	-- the focused card left (M11): the card now at its place, else the empty state's SHOP, else BACK
	if beforeIndex ~= nil and before ~= nil and not table.find(list, before) then
		local nextFocus: GuiObject? = list[math.min(beforeIndex, #list)] or self:_fallback()
		self:Focus(nextFocus)
	elseif before ~= nil then
		self._kind, self._index = self:_classify(before)
	end
end

function InventoryPad._fallback(self: any): GuiObject?
	local o = self._opts
	if isGui(o.Shop) and (o.Shop :: GuiObject).Visible and #self._cards == 0 then
		return o.Shop
	end
	return if isGui(o.Back) then o.Back else nil
end

-- the pop-up opened (buttons = its visible row in order: CONTENTS first on a crate, then the amounts you can use), or
-- re-laid (M12: the focus stays on its button, or the one now at its place), or closed (nil / {}: the ring goes back
-- to its card). opts.Focus = where the ring starts (default the button named Open1, else the first); opts.Card = the
-- card it belongs to (default the last focused card); opts.Contents = the CONTENTS button (default the one named
-- ContentsBtn in the row): X presses it.
function InventoryPad.Popup(self: any, buttons: { GuiObject }?, popupOpts: { [string]: any }?)
	if self._destroyed then
		return
	end
	local po: { [string]: any } = if type(popupOpts) == "table" then popupOpts else {}
	local list: { GuiObject } = {}
	if type(buttons) == "table" then
		for _, b in buttons do
			if isGui(b) then
				table.insert(list, b)
			end
		end
	end
	if #list == 0 then
		-- closed: restore the grid and put the ring back on its card
		local was = self._popup
		local card = self._popupCard
		self._popup = nil
		self._contents = nil
		self._popupCard = nil
		self._lastButtonIndex = nil
		self:_dim(false)
		self:_link()
		self:_bindX()
		if was ~= nil and (self._focus == nil or table.find(was, self._focus) ~= nil) then
			local target: GuiObject? = if card ~= nil and table.find(self._cards, card) then card else self._cards[1]
			self:Focus(target or self:_fallback())
		end
		return
	end
	local reLay = self._popup ~= nil
	local oldFocus, oldKind, oldIndex = self._focus, self._kind, self._index
	self._popup = list
	local contents: GuiObject? = if isGui(po.Contents) then po.Contents else nil
	if contents == nil then
		for _, b in list do
			if b.Name == "ContentsBtn" then
				contents = b
				break
			end
		end
	end
	self._contents = contents
	if not reLay then
		local card: GuiObject? = if isGui(po.Card) then po.Card else nil
		if card == nil and oldKind == "Card" then
			card = oldFocus
		end
		self._popupCard = card or self._lastCard
	elseif isGui(po.Card) then
		self._popupCard = po.Card
	end
	for _, b in list do
		self:_watchObject(b)
		b.Selectable = true
	end
	self:_link()
	-- focus first, then make the grid unselectable (a selected card turning unselectable would clear the selection)
	local target: GuiObject? = nil
	if reLay and oldKind == "Button" and oldFocus ~= nil then
		if table.find(list, oldFocus) then
			target = oldFocus
		else
			target = list[math.min(oldIndex or 1, #list)]
		end
	elseif reLay and oldFocus == nil and self._lastButtonIndex ~= nil then
		target = list[math.min(self._lastButtonIndex, #list)]
	elseif isGui(po.Focus) and table.find(list, po.Focus) then
		target = po.Focus
	else
		for _, b in list do
			if b.Name == "Open1" then
				target = b
				break
			end
		end
		target = target or list[1]
	end
	if target ~= self._focus or not reLay then
		self:Focus(target)
	else
		self._kind, self._index = self:_classify(target)
	end
	self:_dim(true)
	self:_bindX()
end

function InventoryPad.Focus(self: any, obj: GuiObject?)
	if self._destroyed then
		return
	end
	self:_setFocus(if isGui(obj) then obj else nil, true)
end

function InventoryPad.Default(self: any): GuiObject?
	return self._cards[1] or self:_fallback()
end

function InventoryPad.SetEnabled(self: any, on: boolean)
	if self._destroyed then
		return
	end
	on = on == true
	if on == self._enabled then
		return
	end
	self._enabled = on
	self:_fadeTo(if on and self._focus ~= nil then 1 else 0)
	if on and self._focus ~= nil then
		self:_select(self._focus)
	end
	self:_bindX()
end

function InventoryPad.Step(self: any, dt: number)
	if self._destroyed then
		return
	end
	self:_wantAlpha() -- a change seen now (its target hid / came back) fades from now, not from the end of this step
	self._t += math.max(0, tonumber(dt) or 0)
	self:_draw()
end

function InventoryPad.Inspect(self: any): { [string]: any }
	local shown = self._shown
	return {
		Enabled = self._enabled,
		Focus = if self._focus ~= nil then (self._focus :: GuiObject).Name else nil,
		FocusObject = self._focus,
		Kind = self._kind,
		Index = self._index,
		Popup = self._popup ~= nil,
		Buttons = if self._popup ~= nil then #self._popup else 0,
		Contents = self._contents ~= nil,
		XWanted = self._xWanted,
		XBound = self._xBound,
		Cards = #self._cards,
		PerRow = self._perRow,
		Ring = {
			Alpha = self._alpha,
			Visible = self._ring ~= nil and (self._ring :: GuiObject).Visible,
			X = if shown then shown.X else nil,
			Y = if shown then shown.Y else nil,
			W = if shown then shown.W else nil,
			H = if shown then shown.H else nil,
			Gliding = self._t < self._glideAt + (RING.Time or 0.12),
		},
		Priority = PAD_PRIORITY,
	}
end

function InventoryPad.Destroy(self: any)
	if self._destroyed then
		return
	end
	self._xWanted = false
	if self._xBound then
		pcall(function()
			ContextActionService:UnbindAction(self._actionName)
		end)
		self._xBound = false
	end
	self:_dim(false)
	self._destroyed = true
	for _, c in self._connections do
		c:Disconnect()
	end
	for _, c in self._watch do
		c:Disconnect()
	end
	self._watch = {}
	self._connections = {}
	if self._ownRing and self._ring ~= nil then
		(self._ring :: Instance):Destroy()
	elseif self._ring ~= nil then
		(self._ring :: GuiObject).Visible = false
	end
	self._blank:Destroy()
end

------------------------------------------------------------------------------------------------------------- test hooks

-- what the D-pad does: follow the focused object's NextSelection link
function InventoryPad._move(self: any, dir: string): GuiObject?
	if self._destroyed or self._focus == nil or table.find(DIRECTIONS, dir) == nil then
		return nil
	end
	local from = self._focus :: GuiObject
	local target = (from :: any)["NextSelection" .. dir]
	if not isGui(target) then
		return nil
	end
	local t = target :: GuiObject
	if t ~= from and (not t.Visible or not t.Selectable) then
		return from
	end
	self:_setFocus(t, true)
	return t
end

-- what X does: the CONTENTS toggle while the pop-up is open with CONTENTS (true = handled)
function InventoryPad._x(self: any): boolean
	if self._destroyed or not self._enabled or self._popup == nil or self._contents == nil then
		return false
	end
	local fn = self._opts.OnContents
	if type(fn) == "function" then
		local ok, err = pcall(fn)
		if not ok then
			warn("[InventoryPad] OnContents failed: " .. tostring(err))
		end
	end
	return true
end

------------------------------------------------------------------------------------------------------------- internals

function InventoryPad._setFocus(self: any, obj: GuiObject?, select: boolean)
	local prev = self._focus
	local prevKind = self._kind
	local kind, index = self:_classify(obj)
	-- remember the card you came from: ▼ from the "+" and ▲ from BACK lead back to it
	if prevKind == "Card" and prev ~= nil and obj ~= nil then
		if kind == "Plus" then
			self._fromTop = prev
			self:_link()
		elseif kind == "Back" then
			self._fromBottom = prev
			self:_link()
		end
	end
	if kind == "Card" and self._popup == nil then
		self._lastCard = obj
	elseif kind == "Button" then
		self._lastButtonIndex = index
	end
	if obj ~= prev then
		-- the ring glides from where it shows; appearing (hidden) it starts at the target
		self._glideFrom = if self._alpha > 0.05 then self._shown else nil
		self._glideAt = self._t
	end
	self._focus = obj
	self._kind, self._index = kind, index
	self:_fadeTo(if obj ~= nil and self._enabled then 1 else 0)
	if select and obj ~= nil then
		self:_select(obj)
	end
	if obj ~= prev then
		local fn = self._opts.OnFocus
		if type(fn) == "function" then
			local ok, err = pcall(fn, obj, kind, index)
			if not ok then
				warn("[InventoryPad] OnFocus failed: " .. tostring(err))
			end
		end
	end
	self:_draw()
end

-- GuiService's selection follows the pad's focus (running + enabled only: Edit and specs never touch it)
function InventoryPad._select(self: any, obj: GuiObject)
	if not self._enabled or not RunService:IsRunning() then
		return
	end
	if GuiService.SelectedObject ~= obj and obj.Visible and obj.Selectable then
		pcall(function()
			GuiService.SelectedObject = obj
		end)
	end
end

-- Roblox moved the selection (the D-pad, UiScreens' default, a device change)
function InventoryPad._selectionChanged(self: any)
	if self._destroyed then
		return
	end
	local selected = GuiService.SelectedObject
	if selected == self._focus then
		return
	end
	if selected == nil then
		self:_setFocus(nil, false)
		return
	end
	local kind = self:_classify(selected)
	if kind ~= "Other" then
		self:_setFocus(selected, false)
	end
end

function InventoryPad._bindX(self: any)
	local want = self._enabled and self._popup ~= nil and self._contents ~= nil and not self._destroyed
	self._xWanted = want
	if want == self._xBound then
		return
	end
	if want and not (RunService:IsRunning() and RunService:IsClient()) then
		return -- Edit and specs never bind (LocalPlayer is the Studio user there, so it can't tell)
	end
	self._xBound = want
	if want then
		ContextActionService:BindActionAtPriority(
			self._actionName,
			function(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
				if state ~= Enum.UserInputState.Begin then
					return Enum.ContextActionResult.Pass
				end
				return if self:_x() then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
			end,
			false,
			PAD_PRIORITY,
			Enum.KeyCode.ButtonX
		)
	else
		ContextActionService:UnbindAction(self._actionName)
	end
end

-- the ring shows while the pad is on and its focus is shown
function InventoryPad._wantAlpha(self: any)
	local obj = self._focus
	self:_fadeTo(if self._enabled and obj ~= nil and obj.Parent ~= nil and obj.Visible then 1 else 0)
end

function InventoryPad._fadeTo(self: any, to: number)
	if to == self._alphaTo then
		return
	end
	self._alphaFrom = self._alpha
	self._alphaTo = to
	self._alphaAt = self._t
end

function InventoryPad._pixel(self: any): number
	local fn = self._opts.Pixel
	if type(fn) == "function" then
		local ok, v = pcall(fn)
		if ok and type(v) == "number" and v > 0 then
			return v
		end
	end
	local layer = self._layer
	if layer ~= nil and layer:IsA("GuiObject") then
		local h = (layer :: GuiObject).AbsoluteSize.Y
		if h > 0 then
			return h / 1080
		end
	end
	return 1
end

-- the focus's live box in the layer's absolute px (nil when it can't be measured)
function InventoryPad._targetBox(self: any): Box?
	local obj = self._focus
	local layer = self._layer
	if obj == nil or layer == nil or not layer:IsA("GuiObject") or obj.Parent == nil or not obj.Visible then
		return nil
	end
	local ls = (layer :: GuiObject).AbsoluteSize
	if ls.X <= 0 or ls.Y <= 0 then
		return nil
	end
	local lp = (layer :: GuiObject).AbsolutePosition
	local p, s = obj.AbsolutePosition, obj.AbsoluteSize
	if s.X <= 0 or s.Y <= 0 then
		return nil
	end
	return InventoryPad.ringBox({ X = p.X - lp.X, Y = p.Y - lp.Y, W = s.X, H = s.Y }, (RING.Pad or 8) * self:_pixel())
end

function InventoryPad._draw(self: any)
	local ring = self._ring
	self:_wantAlpha()
	-- the alpha (the ring fades in / out with the focus)
	local fadeTime = RING.Fade or 0.12
	local fu = if fadeTime > 0 then (self._t - self._alphaAt) / fadeTime else 1
	self._alpha = self._alphaFrom + (self._alphaTo - self._alphaFrom) * fadeEase(fu)
	-- the box (glides from where it showed to the target's live box)
	local target = self:_targetBox()
	if target ~= nil then
		local from = self._glideFrom
		local u = ease(RING, (self._t - self._glideAt) / (RING.Time or 0.12))
		self._shown = if from ~= nil and u < 1 then lerpBox(from, target, u) else target
	end
	if ring == nil then
		return
	end
	local r = ring :: GuiObject
	local alpha = self._alpha
	local b = self._shown
	local visible = alpha > 0.001 and b ~= nil
	if r.Visible ~= visible then
		r.Visible = visible
	end
	if not visible or b == nil then
		return
	end
	local ls = (self._layer :: GuiObject).AbsoluteSize
	local w = self._w
	if w.X == b.X and w.Y == b.Y and w.W == b.W and w.H == b.H and w.A == alpha and w.LX == ls.X and w.LY == ls.Y then
		return
	end
	w.X, w.Y, w.W, w.H, w.A, w.LX, w.LY = b.X, b.Y, b.W, b.H, alpha, ls.X, ls.Y
	r.Position = UDim2.fromScale((b.X + b.W / 2) / ls.X, (b.Y + b.H / 2) / ls.Y)
	r.Size = UDim2.fromScale(b.W / ls.X, b.H / ls.Y)
	for _, part in self._fade do
		local value = 1 - (1 - part.Base) * alpha
		local target2 = part.Object :: any
		if target2[part.Prop] ~= value then
			target2[part.Prop] = value
		end
	end
	if self._ownRing then
		local stroke = r:FindFirstChild("Stroke")
		if stroke ~= nil and stroke:IsA("UIStroke") then
			local thick = (RING.Stroke or 4) * self:_pixel()
			if math.abs(stroke.Thickness - thick) > 1e-3 then
				stroke.Thickness = thick
			end
		end
	end
end

return InventoryPad
