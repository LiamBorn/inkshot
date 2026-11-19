
----------------------------------------------------------------------------------------------------------- input
-- a pointer press already animated this activation (held), else play a tap (pad A, keys, specs)
local function pressedRecently(p: Press, t: number): boolean
	return p.DownAt > -1e8 and t - p.DownAt < 1.5 and p.UpAt >= p.DownAt
end

-- UiFx's button (hover / press states, the click sound), the binder's Pose first; `list` keeps the connections
function Binder._wire(self: any, button: GuiButton?, options: { [string]: any }, onActivated: () -> (), onVisual: ((string) -> ())?, list: { RBXScriptConnection }?)
	if button == nil then
		return
	end
	local into = list or self._connections
	poseOf(button)
	local opts = { HoverScale = 1, PressScale = 1, SelectionRing = false, Drips = false }
	for k, v in options do
		(opts :: any)[k] = v
	end
	local ok, handle = pcall(UiFx.Button, button, opts)
	poseOf(button) -- UiFx's UiFxScale stays after the Pose
	button.SelectionImageObject = self._blank
	if not ok or handle == nil then
		warn("[ShopPage] UiFx.Button failed on " .. button:GetFullName() .. ": " .. tostring(handle))
		table.insert(into, (button :: any).Activated:Connect(onActivated))
		return
	end
	table.insert(into, handle.Activated:Connect(onActivated))
	if onVisual ~= nil then
		table.insert(into, handle.StateChanged:Connect(onVisual))
	end
end

function Binder._wirePrice(self: any, rec: any, list: { RBXScriptConnection }?)
	self:_wire(rec.Button, {}, function()
		self:_onPriceActivated(rec)
	end, function(visual: string)
		self:_onPriceVisual(rec, visual)
	end, list)
	self:_touchGuard(rec, rec.Button, list)
end

function Binder._wireGift(self: any, g: any, list: { RBXScriptConnection }?)
	if g == nil then
		return
	end
	self:_wire(g.Button, {}, function()
		if self:_guardTap(g.Button) then
			self:_activateGift(g, pressedRecently(g.Press, self._t))
		end
	end, function(visual: string)
		self:_onSimpleVisual(g, visual)
	end, list)
	self:_touchGuard(nil, g.Button, list)
end

function Binder._wireArt(self: any, key: string, hit: GuiButton?, list: { RBXScriptConnection }?)
	if hit == nil then
		return
	end
	local into = list or self._connections
	table.insert(into, hit.Activated:Connect(function()
		if self:_guardTap(hit) then
			self:_inspect(key)
		end
	end))
	self:_touchGuard(nil, hit, list)
end

-- a card's own connections (they go with the card)
function Binder._wireCard(self: any, c: any)
	local list: { RBXScriptConnection } = {}
	c.Connections = list
	self:_wirePrice(c.Price, list)
	self:_wireGift(c.Gift, list)
	self:_wireArt(c.Key, c.ArtHit, list)
	local frame = gui(c.Frame)
	if frame ~= nil then
		table.insert(list, frame.MouseEnter:Connect(function()
			c.PointerIn = self._device ~= "Touch"
		end))
		table.insert(list, frame.MouseLeave:Connect(function()
			c.PointerIn = false
		end))
	end
end

function Binder._wireButtons(self: any)
	local p = self._p
	self:_wirePrice(self._prices.Featured)
	self:_wireGift(self._gifts.Featured)
	self:_wireArt("Featured", self._artHits.Featured)
	-- BACK: the same path as Esc / B / Backspace
	self:_wire(p.Back, { Sound = UiFx.Sounds.Back }, function()
		self:_activateBack()
	end, function(visual: string)
		self:_onSimpleVisual(self._back, visual)
	end)
	-- "+" (D44: coins -> COIN PACKS, gems -> GEM PACKS; the controller decides)
	for name, cn in self._counters do
		self:_wire(cn.Plus, {}, function()
			self:_activatePlus(name, true)
		end, function(visual: string)
			self:_onSimpleVisual(cn, visual)
		end)
	end
	-- the pop-ups (CONTRACT §3 Pop): BUY / CANCEL, the picker's CANCEL and search, the toast's action, the dim
	local cp = self._confirmParts
	self:_wire(gui(cp.Buy) :: any, {}, function()
		self:_closeConfirm(true)
	end, nil)
	self:_wire(gui(cp.Cancel) :: any, { Sound = UiFx.Sounds.Back }, function()
		self:_closeConfirm(false)
	end, nil)
	local pp = self._pickerParts
	self:_wire(gui(pp.Cancel) :: any, { Sound = UiFx.Sounds.Back }, function()
		self:_cancelPicker()
	end, nil)
	local box = pp.Box
	if box ~= nil and box:IsA("TextBox") then
		table.insert(self._connections, box:GetPropertyChangedSignal("Text"):Connect(function()
			self:_onSearchText(box.Text)
		end))
	end
	local tp = self._toastParts
	if tp.Action ~= nil and tp.Action:IsA("GuiButton") then
		tp.Action.Selectable = false
		self:_wire(tp.Action, {}, function()
			self:_toastAction()
		end, nil)
	end
	local dim = p.Dim
	if dim ~= nil and dim:IsA("GuiObject") then
		table.insert(self._connections, dim.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				self:_dimClicked()
			end
		end))
	end
end

-- touch: remember where a finger went down; a drag (the touch row's scroll) is not a tap
function Binder._touchGuard(self: any, rec: any, button: GuiObject, list: { RBXScriptConnection }?)
	local into = list or self._connections
	local state = { Pos = nil :: Vector3?, Canvas = nil :: Vector2?, Scroller = nil :: ScrollingFrame?, Dragged = false }
	self._guards = self._guards or {}
	self._guards[button] = state
	if rec ~= nil then
		rec.Touch = state
	end
	table.insert(into, button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			state.Pos = input.Position
			state.Dragged = false
			local scroller = button:FindFirstAncestorWhichIsA("ScrollingFrame")
			state.Scroller = scroller
			state.Canvas = if scroller ~= nil then scroller.CanvasPosition else nil
		end
	end))
	table.insert(into, button.InputChanged:Connect(function(input: InputObject)
		local start = state.Pos
		if input.UserInputType == Enum.UserInputType.Touch and start ~= nil then
			if (Vector2.new(input.Position.X, input.Position.Y) - Vector2.new(start.X, start.Y)).Magnitude > TAP_SLOP then
				state.Dragged = true
			end
		end
	end))
end

-- false when the activation ended a drag of the touch row (then nothing happens)
function Binder._guardTap(self: any, button: GuiObject): boolean
	local state = self._guards and self._guards[button]
	if state == nil or state.Pos == nil then
		return true
	end
	local dragged = state.Dragged
	local scroller, canvas = state.Scroller, state.Canvas
	if scroller ~= nil and canvas ~= nil and (scroller.CanvasPosition - canvas).Magnitude > 2 then
		dragged = true
	end
	state.Pos, state.Canvas, state.Scroller, state.Dragged = nil, nil, nil, false
	return not dragged
end

function Binder._onPriceVisual(self: any, rec: any, visual: string)
	local t = self._t
	local wasDown = rec.Press.DownAt > rec.Press.UpAt and rec.Press.DownAt > -1e8
	rec.Hot = (visual == "Hot" or visual == "Pressed") and self._device ~= "Touch"
	if visual == "Pressed" then
		if self:_interactive() then
			rec.Press.DownAt = t
			rec.Press.UpAt = -1e9
		end
	elseif wasDown then
		rec.Press.UpAt = t
	end
end

function Binder._onSimpleVisual(self: any, holder: any, visual: string)
	local t = self._t
	local p = holder.Press
	local wasDown = p.DownAt > p.UpAt and p.DownAt > -1e8
	holder.Hot = (visual == "Hot" or visual == "Pressed") and self._device ~= "Touch"
	if visual == "Pressed" then
		if self:_interactive() then
			p.DownAt = t
			p.UpAt = -1e9
		end
	elseif wasDown then
		p.UpAt = t
	end
end

function Binder._interactive(self: any): boolean
	return (self._phase == "Shown" or self._phase == "Opening") and not self:_popUp()
end

function Binder._live(self: any): boolean
	return self._phase == "Shown" or self._phase == "Opening"
end

-- a pop-up (GemConfirm, GiftPicker) is up and has the input
function Binder._popUp(self: any): boolean
	local pop = self._pop
	return pop ~= nil and pop.CloseAt == nil
end

function Binder._onPriceActivated(self: any, rec: any)
	if not self:_guardTap(rec.Button) then
		return
	end
	self:_activatePrice(rec, pressedRecently(rec.Press, self._t))
end

-- D7 + M3 + M4 / M16: the click on a price
function Binder._activatePrice(self: any, rec: any, fromPointer: boolean?)
	if not self:_interactive() then
		return
	end
	local t = self._t
	if not fromPointer then
		tap(rec.Press, t)
	end
	self:_note("Click:" .. rec.Key)
	local state = rec.State
	if state == "Owned" then
		self:_ctlCall("OnBuy", rec.Key) -- the controller says it is owned (a notice)
		return
	end
	if state == "Soon" then
		local called = self:_ctlCall("OnBuy", rec.Key) -- the controller answers Purchase(key, "Soon")
		if not called then
			self:_soon(rec)
		end
		return
	end
	if self._purchase ~= nil then
		return -- one purchase at a time
	end
	local key = rec.Key
	if rec.Currency == "Gems" then
		-- M16 / M17: the controller answers at once (ConfirmGems keeps the click's look; NotEnough plays M17 instead,
		-- without the yellow splat: the price never turns)
		self._denied = nil
		self._purchase = { Key = key, Phase = "Clicked", At = t, Gems = true }
		local called = self:_ctlCall("OnBuy", key)
		if self._denied == key then
			self._denied = nil
			return
		end
		local open = self._purchase
		if open == nil or open.Key ~= key then
			return
		end
		self:_inkCall("Press", rec.Button) -- I3: the yellow burst from the left end
		self:_select(rec)
		if not called then
			self:_at(t + T.Select.PromptDelay, function()
				local p = self._purchase
				if p ~= nil and p.Key == key and p.Phase == "Clicked" then
					self:Purchase(key, "Cancelled", { Reason = "NoController" })
				end
			end)
		end
		return
	end
	self:_inkCall("Press", rec.Button) -- I3: the yellow burst from the left end
	self:_select(rec)
	animTo(rec.Wait, 1, t, T.Buy.Dim)
	self._purchase = { Key = key, Phase = "Clicked", At = t }
	local called = self:_ctlCall("OnBuy", key)
	if not called then
		-- nothing sells in this place (no ShopController): back to flat once the prompt would have opened
		self:_at(t + T.Select.PromptDelay, function()
			local p = self._purchase
			if p ~= nil and p.Key == key and p.Phase == "Clicked" then
				self:Purchase(key, "Cancelled", { Reason = "NoController" })
			end
		end)
	end
end

-- the SelectedBuy look (D7): the turn, the halftone face, the price's own splat stamps (I14, ShopInk)
function Binder._select(self: any, rec: any)
	if tostring(switch(self.Gui, "SelectOn")) == "None" then
		return
	end
	local t = self._t
	animTo(rec.Sel, 1, t, T.Select.Turn)
	animTo(rec.SelFace, 1, t, T.Select.Face)
	if switch(self.Gui, "SelectSplat") ~= false and not rec.Stamped then
		rec.Stamped = true
		self:_inkCall("Stamp", rec.Button)
	end
end

-- back to flat (cancel, a pack bought, a spend): 0.10 s Quad Out; the splat dries (0.20 s, or `dry` seconds)
function Binder._unselect(self: any, rec: any, dry: number?, spec: any?)
	local t = self._t
	if switch(self.Gui, "RestSelected") == true and rec.State ~= "Owned" then
		return -- round 2's rule: every price rests selected
	end
	local s = spec or T.Select.Unturn
	animTo(rec.Sel, 0, t, s)
	animTo(rec.SelFace, 0, t, s)
	if rec.Stamped then
		rec.Stamped = false
		self:_inkCall("Dry", rec.Button, dry or T.Select.Dry.Time)
	end
end

-- M5: SOON shakes +-7 px (3 swings, 0.25 s) with ShopInk's grey flick (E5)
function Binder._soon(self: any, rec: any)
	rec.ShakeAt = self._t
	rec.ShakeSpec = T.Soon
	self:_inkCall("Deny", rec.Button, false)
	UiFx.PlaySound(UiFx.Sounds.Error)
end

-- M15: the gift square (shown only while giftable): its purple burst (I15), then the controller's check -> the picker
function Binder._activateGift(self: any, g: any, fromPointer: boolean?)
	if not self:_interactive() or not g.Shown then
		return
	end
	local t = self._t
	if not fromPointer then
		tap(g.Press, t)
	end
	self:_inkCall("Gift", g.Button)
	self._giftFrom = g.Button
	self:_note("Gift:" .. g.Key)
	self:_ctlCall("OnGift", g.Key)
end

function Binder._activateBack(self: any)
	if self._phase ~= "Shown" and self._phase ~= "Opening" then
		return
	end
	local t = self._t
	local b = self._back
	if not pressedRecently(b.Press, t) then
		tap(b.Press, t)
	end
	self:_inkCall("Press", self._p.Back) -- I3: red from the left end
	self:HandleBack()
end

-- D44: "+" points at its own row (the controller decides; alone, the binder points itself)
function Binder._activatePlus(self: any, which: string, fromButton: boolean?)
	if not self:_interactive() then
		return
	end
	local cn = self._counters[which]
	if cn == nil then
		return
	end
	local t = self._t
	if not (fromButton and pressedRecently(cn.Press, t)) then
		tap(cn.Press, t)
	end
	if cn.Plus ~= nil then
		self:_inkCall("Press", cn.Plus)
	end
	self._plusAt = t
	local called = self:_ctlCall("OnPlus", which)
	if not called then
		self:PointAt(if which == "Coins" then "CoinPacks" else "GemPacks")
	end
end

function Binder._inspect(self: any, key: string)
	if not self:_interactive() then
		return
	end
	UiFx.PlaySound(UiFx.Sounds.Click)
	self:_ctlCall("OnInspect", key)
end

----------------------------------------------------------------------------------------------------------- the pad graph
-- D43: the 17 prices on the board's six columns. ◀ ▶ along a row; ▲ ▼ between rows by column (the wide card catches
-- columns 5-6; the Featured card holds columns 1-3 of the first two rows); ▲ from DAILY DEALS to the gem "+"; ▼ from
-- COIN PACKS to BACK. RB / LB (CycleTab) jump sections; the page follows the ring (Step: ShopLayout:Follow).
function Binder._linkGraph(self: any)
	local P = self._prices
	local F = P.Featured.Button
	local coins = self._counters.Coins and self._counters.Coins.Plus
	local gems = self._counters.Gems and self._counters.Gems.Plus
	local back = self._p.Back
	local rows: { { any } } = {}
	for _, def in SECTIONS do
		local sec = self._sections[def.Id]
		local row = {}
		for index = 1, #sec.Slots do
			local c = sec.Cards[index]
			if c ~= nil then
				local first = def.Col + index - 1
				local span = if c.Wide then 2 else 1
				table.insert(row, { Button = c.Button, Key = c.Key, From = first, To = first + span - 1 })
			end
		end
		rows[def.Row] = row
	end
	local all: { GuiObject } = { F }
	for r = 1, 4 do
		for _, cell in rows[r] do
			table.insert(all, cell.Button)
		end
	end
	for _, button in all do
		for _, dir in { "Left", "Right", "Up", "Down" } do
			(button :: any)["NextSelection" .. dir] = nil
		end
	end
	local function link(from: any, dir: string, to: any)
		if from ~= nil and to ~= nil then
			(from :: any)["NextSelection" .. dir] = to
		end
	end
	-- the cell of `row` covering `col` (else the nearest)
	local function at(row: { any }, col: number): any
		local best, dist = nil, math.huge
		for _, cell in row do
			if col >= cell.From and col <= cell.To then
				return cell
			end
			local d = math.min(math.abs(col - cell.From), math.abs(col - cell.To))
			if d < dist then
				best, dist = cell, d
			end
		end
		return best
	end
	local function rowBelow(r: number): { any }?
		for k = r + 1, 4 do
			if #rows[k] > 0 then
				return rows[k]
			end
		end
		return nil
	end
	for r = 1, 4 do
		local row = rows[r]
		for i, cell in row do
			local b = cell.Button
			link(b, "Left", if i == 1 then (if r <= 2 then F else nil) else row[i - 1].Button)
			link(b, "Right", if row[i + 1] ~= nil then row[i + 1].Button else nil)
			local below = rowBelow(r)
			if below ~= nil then
				link(b, "Down", at(below, cell.From).Button)
			else
				link(b, "Down", back)
			end
			-- up: the row above by column; the Featured card holds columns 1-3 of rows 1-2; ▲ from the first row: the gem "+"
			local up: any = nil
			for k = r - 1, 1, -1 do
				if cell.From <= 3 and k <= 2 then
					up = F
					break
				end
				if #rows[k] > 0 then
					up = at(rows[k], cell.From).Button
					break
				end
			end
			if up == nil and r == 1 then
				up = gems
			elseif up == nil and cell.From <= 3 then
				up = F
			end
			link(b, "Up", up)
		end
	end
	local first = rows[1][1] or rows[2][1]
	link(F, "Right", if first ~= nil then first.Button else nil)
	local belowF = rowBelow(2)
	link(F, "Down", if belowF ~= nil then at(belowF, FEATURED_COL).Button else back)
	local deals = rows[1]
	link(gems, "Down", if #deals > 0 then deals[#deals].Button else F)
	link(gems, "Left", coins)
	link(coins, "Right", gems)
	link(coins, "Down", if #deals > 1 then deals[2].Button elseif #deals > 0 then deals[1].Button else F)
	link(back, "Up", F)
	-- the keys of the selectable parts (the ring and the pad focus)
	self._focusKeys = { [F] = "Featured" }
	for r = 1, 4 do
		for _, cell in rows[r] do
			self._focusKeys[cell.Button] = cell.Key
		end
	end
	if coins ~= nil then
		self._focusKeys[coins] = "Coins"
	end
	if gems ~= nil then
		self._focusKeys[gems] = "Gems"
	end
	self._focusKeys[back] = "Back"
	self._rows = rows
end

function Binder._wireInput(self: any)
	table.insert(self._connections, GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		self._focusOverride = nil
	end))
	table.insert(self._connections, self.Gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not self.Gui.Enabled then
			self:_bindPad(false)
			self:_clearHover()
		end
	end))
	if self.Gui:IsA("ScreenGui") then
		table.insert(self._connections, (self.Gui :: any):GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if self._layoutReal then
				self:_refit()
			end
		end))
	end
end

function Binder._detectDevice(self: any)
	if self._ctx.Device ~= nil then
		return -- given (specs, previews): kept until SetDevice
	end
	local module = Controllers:FindFirstChild("InputController")
	if module == nil or not module:IsA("ModuleScript") or Players.LocalPlayer == nil then
		return
	end
	local ok, input = pcall(require, module)
	if not ok or type(input) ~= "table" then
		return
	end
	local okDevice, device = pcall(function(): any
		return input:GetDevice()
	end)
	if okDevice and type(device) == "string" then
		self._device = DEVICES[device] or self._device
	end
	local changed = input.DeviceChanged
	if changed ~= nil and type(changed.Connect) == "function" then
		local okConnect, connection = pcall(function(): any
			return changed:Connect(function(next: any)
				self:SetDevice(next)
			end)
		end)
		if okConnect and connection ~= nil then
			table.insert(self._connections, connection)
		end
	end
end

-- the keys the Shop takes while it shows (only with a player, not in specs): Y inspects (D8), X gifts (D43), PageDown /
-- PageUp jump a section (keyboard, PLAN §6)
function Binder._bindPad(self: any, on: boolean)
	if on == self._padBound or Players.LocalPlayer == nil then
		return
	end
	self._padBound = on
	if not on then
		ContextActionService:UnbindAction(PAD_ACTION)
		return
	end
	ContextActionService:BindActionAtPriority(PAD_ACTION, function(_name: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		return if self:_padKey(input.KeyCode) then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
	end, false, PAD_PRIORITY, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonX, Enum.KeyCode.PageDown, Enum.KeyCode.PageUp)
end

-- one key (also the specs' way in): true when the Shop used it
function Binder._padKey(self: any, code: Enum.KeyCode): boolean
	if not self:_interactive() then
		return false
	end
	if code == Enum.KeyCode.ButtonY then
		local key = self:_focusKey()
		if key == "Featured" or (key ~= nil and self._cards[key] ~= nil and self._cards[key].Kind == "Deal") then
			self:_inspect(key :: string)
			return true
		end
	elseif code == Enum.KeyCode.ButtonX then
		local key = self:_focusKey()
		local g = if key ~= nil then self._gifts[key] else nil
		if g ~= nil and g.Shown then
			self:_activateGift(g, false)
			return true
		end
	elseif code == Enum.KeyCode.PageDown or code == Enum.KeyCode.PageUp then
		return self:_jumpSection(if code == Enum.KeyCode.PageDown then 1 else -1, false)
	end
	return false
end

-- the focused button: a spec's override, else the engine's selection when it is one of ours
function Binder._focusButton(self: any): GuiObject?
	local override = self._focusOverride
	if override ~= nil then
		return override
	end
	local selected = GuiService.SelectedObject
	if selected ~= nil and self._focusKeys[selected] ~= nil then
		return selected
	end
	return nil
end

function Binder._focusKey(self: any): string?
	local button = self:_focusButton()
	return if button ~= nil then self._focusKeys[button] else nil
end

-- moves the pad focus (the engine's selection with a player, the override in specs)
function Binder._setFocus(self: any, button: GuiObject?)
	if button == nil then
		return
	end
	if Players.LocalPlayer ~= nil and self._device == "Gamepad" then
		local ok = pcall(function()
			GuiService.SelectedObject = button
		end)
		if ok and GuiService.SelectedObject == button then
			self._focusOverride = nil
			return
		end
	end
	self._focusOverride = button
end

----------------------------------------------------------------------------------------------------------- sections
function Binder._sectionHasCards(self: any, id: string): boolean
	if id == "Featured" then
		return true
	end
	local sec = self._sections[id]
	return sec ~= nil and next(sec.Cards) ~= nil
end

function Binder._firstCard(self: any, id: string): any
	local sec = self._sections[id]
	if sec == nil then
		return nil
	end
	for index = 1, #sec.Slots do
		local c = sec.Cards[index]
		if c ~= nil then
			return c
		end
	end
	return nil
end

function Binder._currentSection(self: any): string
	local key = if self._device == "Gamepad" then self:_focusKey() else nil
	if key == "Featured" then
		return "Featured"
	end
	local c = if key ~= nil then self._cards[key] else nil
	if c ~= nil then
		return c.Section.Id
	end
	local ok, id = self:_layoutCall("SectionAt")
	if ok and type(id) == "string" and table.find(SECTION_ORDER, id) ~= nil then
		return id
	end
	return self._lastSection or "Featured"
end

-- RB / LB (D43) and PageDown / PageUp: the next / previous section with cards; the pad's ring moves to its first price
function Binder._jumpSection(self: any, dir: number, moveFocus: boolean): boolean
	if not self:_interactive() then
		return false
	end
	local index = table.find(SECTION_ORDER, self:_currentSection()) or 1
	local nextIndex = index
	repeat
		nextIndex += dir
	until nextIndex < 1 or nextIndex > #SECTION_ORDER or self:_sectionHasCards(SECTION_ORDER[nextIndex])
	if nextIndex < 1 or nextIndex > #SECTION_ORDER then
		return false
	end
	local id = SECTION_ORDER[nextIndex]
	self._lastSection = id
	self:_scrollSection(id, T.PageScroll.Section.Time, "Section", self._t)
	if moveFocus and self._device == "Gamepad" then
		local first = self:_firstCard(id)
		self:_setFocus(if id == "Featured" or first == nil then self._prices.Featured.Button else first.Button)
	end
	self:_note("Jump:" .. id)
	return true
end

-- the section's top-left Y on the page (design px of Content, from the rests); nil when it isn't on the page
function Binder._designTop(self: any, part: Instance?): number?
	local content = self._p.ContentRoot
	if part == nil or content == nil then
		return nil
	end
	local y = 0
	local node: Instance = part
	while node ~= content do
		if not node:IsA("GuiObject") then
			return nil
		end
		local parent = node.Parent
		if parent == nil then
			return nil
		end
		local ph = designSize(parent, self._p.Board, self._design, self._pageH).Y
		local position, size = self:_rest(node)
		local h = size.Y.Scale * ph + size.Y.Offset
		y += position.Y.Scale * ph + position.Y.Offset - node.AnchorPoint.Y * h
		node = parent
	end
	return y
end

-- M14 drops in on the board modes (the touch row shows every section with the open)
function Binder._revealMode(self: any): boolean
	return not self:_touchMode() and switch(self.Gui, "RevealOnView") ~= false and switch(self.Gui, "PageScroll") ~= false
end

-- the page scrolls to a section (M8, RB / LB, PageDown / PageUp); the lower sections the scroll brings in drop in (M14),
-- at the preview's beats for that kind of scroll ("Point": +0.24, then +0.12; "Section": +0.10, then +0.15)
function Binder._scrollSection(self: any, id: string, time: number, why: string, start: number)
	local ok, y = self:_layoutCall("ScrollTo", id, time)
	if not self:_revealMode() then
		return
	end
	local R = T.Reveal
	local delay = if why == "Point" then (R.PointDelay or 0.24) else (R.SectionDelay or 0.10)
	local stagger = if why == "Point" then (R.PointStagger or 0.12) else (R.SectionStagger or 0.15)
	local target = if ok and type(y) == "number" then y else nil
	local j = 0
	for _, def in SECTIONS do
		if not def.Lower or self._revealed[def.Id] ~= nil or self._revealPlanned[def.Id] then
			continue
		end
		local sec = self._sections[def.Id]
		local top = self:_designTop(sec.Header)
		local comes: boolean
		if target ~= nil and top ~= nil then
			comes = top >= target and top < target + 1000
		else
			local wanted = self._sections[id]
			comes = wanted ~= nil and wanted.Lower == true
		end
		if comes then
			self._revealPlanned[def.Id] = true
			local serial = self._introSerial
			local sectionId = def.Id
			self:_at(start + delay + stagger * j, function()
				if self._introSerial == serial and self._revealed[sectionId] == nil then
					self:_reveal(sectionId)
				end
			end)
			j += 1
		end
	end
end

function Binder._reveal(self: any, id: string)
	if self._revealed[id] ~= nil then
		return
	end
	self._revealed[id] = self._t
	self._revealPlanned[id] = nil
	self:_note("Reveal:" .. id)
end

-- is `part` on screen with `margin` board px to spare above the view's bottom edge (ShopLayout:InView, else drawn boxes)
function Binder._inView(self: any, part: Instance?, margin: number): boolean?
	if part == nil or not part:IsA("GuiObject") then
		return false
	end
	local layout = self._layout
	if type(layout.InView) == "function" then
		local ok, result = pcall(layout.InView, layout, part, margin)
		if ok and type(result) == "boolean" then
			return result
		end
	end
	local board = self._p.Board
	local bs = board.AbsoluteSize
	if bs.Y > 1 and part.AbsoluteSize.Y > 0 then
		local px = self._pxNow or 1
		local top = part.AbsolutePosition.Y
		return top < board.AbsolutePosition.Y + bs.Y - margin * px and top + part.AbsoluteSize.Y > board.AbsolutePosition.Y
	end
	return nil -- unknown (not drawn, no layout method)
end

function Binder._checkReveal(self: any)
	if not self:_revealMode() or not self:_live() then
		return
	end
	for _, def in SECTIONS do
		if def.Lower and self._revealed[def.Id] == nil and not self._revealPlanned[def.Id] then
			if self:_inView(self._sections[def.Id].Header, T.Reveal.Margin or 200) == true then
				self:_reveal(def.Id)
			end
		end
	end
end

-- the ring moved (the pad): the page follows it (scroll just enough that its row is in view, 0.32 s)
function Binder._follow(self: any)
	if self._device ~= "Gamepad" or not self:_live() then
		self._followed = nil
		return
	end
	local focus = self:_focusButton()
	if focus == self._followed then
		return
	end
	self._followed = focus
	if focus == nil then
		return
	end
	local key = self._focusKeys[focus]
	local c = if key ~= nil then self._cards[key] else nil
	if c ~= nil then
		self._lastSection = c.Section.Id
	elseif key == "Featured" then
		self._lastSection = "Featured"
	end
	if key == "Coins" or key == "Gems" or key == "Back" or key == nil then
		return
	end
	local ok, y = self:_layoutCall("Follow", if c ~= nil then c.Frame else focus, T.PageScroll.Section.Time)
	if ok and type(y) == "number" and self:_revealMode() then
		-- a known destination: the lower sections it brings in drop in at the console video's beats
		local j = 0
		for _, def in SECTIONS do
			if def.Lower and self._revealed[def.Id] == nil and not self._revealPlanned[def.Id] then
				local top = self:_designTop(self._sections[def.Id].Header)
				if top ~= nil and top >= y and top < y + 1000 then
					self._revealPlanned[def.Id] = true
					local id = def.Id
					local serial = self._introSerial
					self:_at(self._t + (T.Reveal.SectionDelay or 0.10) + (T.Reveal.SectionStagger or 0.15) * j, function()
						if self._introSerial == serial then
							self:_reveal(id)
						end
					end)
					j += 1
				end
			end
		end
	end
end

-- every look the binder fades itself is written again on the next render (UiScreens' transitions may have written theirs)
function Binder._dirtyLooks(self: any)
	local function dirty(l: Look?)
		if l ~= nil then
			l.Last = -1
		end
	end
	for _, rec in self._prices do
		dirty(rec.Face)
		dirty(rec.SelectedFace)
		dirty(rec.OwnedFace)
		dirty(rec.LabelLook)
		dirty(rec.StateLook)
		dirty(rec.GemLook)
	end
	for _, r in { self._rollEnds, self._rollRefresh } do
		if r ~= nil then
			dirty(r.LookA)
			dirty(r.LookB)
		end
	end
	for _, cn in self._counters do
		dirty(cn.GainLook)
	end
	for _, l in self._ringLooks do
		dirty(l)
	end
end

function Binder._clearHover(self: any)
	for _, rec in self._prices do
		rec.Hot = false
	end
	for _, c in self._cards do
		c.PointerIn = false
	end
	for _, g in self._gifts do
		g.Hot = false
	end
	for _, cn in self._counters do
		cn.Hot = false
	end
	self._back.Hot = false
end
