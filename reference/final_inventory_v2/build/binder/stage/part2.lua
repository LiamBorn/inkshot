	for _, part in parts do
		local v = 1 - (1 - part.B * (1 - l)) * a
		if force or math.abs(v - part.L) > 1e-4 then
			part.L = v
			local inst: any = part.I
			inst[part.P] = v
		end
	end
end

local function restoreParts(parts: { any }?)
	if parts == nil then
		return
	end
	for _, part in parts do
		local inst: any = part.I
		if inst.Parent ~= nil then
			inst[part.P] = part.B
		end
		part.L = part.B
	end
end

-- a clone's parts from the template's (the clone may have been made while a screen fade dimmed the template)
local function cloneParts(templateParts: { any }, template: Instance, clone: Instance): { any }
	local map: { [Instance]: Instance } = { [template] = clone }
	local a, b = template:GetDescendants(), clone:GetDescendants()
	for i, inst in a do
		local other = b[i]
		if other ~= nil and other.ClassName == inst.ClassName and other.Name == inst.Name then
			map[inst] = other
		end
	end
	local out = {}
	for _, part in templateParts do
		local inst = map[part.I]
		if inst ~= nil then
			table.insert(out, { I = inst, P = part.P, B = part.B, L = -1 })
		end
	end
	return out
end

-- a roll's second label (authored invisible) fades with the first label's authored look
local function mirrorParts(partsA: { any }, labelA: Instance, labelB: Instance?): { any }
	if labelB == nil then
		return {}
	end
	local map: { [Instance]: Instance } = { [labelA] = labelB }
	local a, b = labelA:GetDescendants(), labelB:GetDescendants()
	for i, inst in a do
		local other = b[i]
		if other ~= nil and other.ClassName == inst.ClassName and other.Name == inst.Name then
			map[inst] = other
		end
	end
	local out = {}
	for _, part in partsA do
		local inst = map[part.I]
		if inst ~= nil then
			table.insert(out, { I = inst, P = part.P, B = part.B, L = -1 })
		end
	end
	return out
end

local function within(inst: Instance, root: Instance?): boolean
	return root ~= nil and (inst == root or inst:IsDescendantOf(root))
end
------------------------------------------------------------------------------------------------
-- Plain stand-ins for the ink and the effects (used only while InventoryInk / InventoryFx are missing)
------------------------------------------------------------------------------------------------

local LocalInk = {}
LocalInk.__index = LocalInk
function LocalInk.new(): any
	return setmetatable({ t = 0, items = {} }, LocalInk)
end
function LocalInk.Press(self: any, button: GuiObject, color: Color3?, opts: any?)
	local splat = button:FindFirstChild("Splat")
	if splat == nil or not splat:IsA("ImageLabel") then
		return
	end
	local held = type(opts) == "table" and opts.Held == true
	local rec = self.items[splat] or { Base = splat.ImageTransparency, Color = splat.ImageColor3 }
	rec.At, rec.Held, rec.Dry = self.t, held, nil
	self.items[splat] = rec
	if color ~= nil then
		splat.ImageColor3 = color
	end
	splat.Visible = true
	splat.ImageTransparency = rec.Base
end
function LocalInk.Release(self: any, button: GuiObject, opts: any?)
	local splat = button:FindFirstChild("Splat")
	local rec = if splat ~= nil then self.items[splat] else nil
	if rec == nil then
		return
	end
	if type(opts) == "table" and opts.Now then
		self:_finish(splat, rec)
	else
		rec.Held, rec.Dry = false, self.t
	end
end
function LocalInk._finish(self: any, splat: any, rec: any)
	splat.Visible = false
	splat.ImageTransparency = rec.Base
	splat.ImageColor3 = rec.Color
	self.items[splat] = nil
end
function LocalInk.Stamp(self: any, splat: GuiObject, opts: any?)
	local delay = if type(opts) == "table" and type(opts.Delay) == "number" then opts.Delay else 0
	if delay <= 0 then
		splat.Visible = true
	else
		self.items[splat] = { Show = self.t + delay, Stamp = true }
	end
end
function LocalInk.Dry(self: any, splat: GuiObject, _opts: any?)
	if splat:IsA("ImageLabel") then
		self.items[splat] = { Base = splat.ImageTransparency, Color = splat.ImageColor3, Dry = self.t, Hide = true }
	end
end
function LocalInk.OpenFlash(_self: any) end
function LocalInk.Dot(_self: any) end
function LocalInk.Close(self: any)
	self:Clear()
end
function LocalInk.Clear(self: any)
	for splat, rec in self.items do
		if not rec.Stamp then
			self:_finish(splat, rec)
		end
	end
	table.clear(self.items)
end
function LocalInk.Step(self: any, dt: number)
	self.t += dt
	for splat, rec in self.items do
		if rec.Stamp then
			if self.t >= rec.Show then
				splat.Visible = true
				self.items[splat] = nil
			end
		elseif rec.Dry ~= nil then
			local u = (self.t - rec.Dry) / T.Press.Dry.Time
			if u >= 1 then
				if rec.Hide then
					splat.Visible = false
					splat.ImageTransparency = rec.Base
					self.items[splat] = nil
				else
					self:_finish(splat, rec)
				end
			else
				splat.ImageTransparency = 1 - (1 - rec.Base) * (1 - ease("Quad", "In", u))
			end
		elseif not rec.Held and self.t - rec.At >= T.Press.Hold then
			rec.Dry = self.t
		end
	end
end
function LocalInk.Count(self: any): number
	local n = 0
	for _ in self.items do
		n += 1
	end
	return n
end
function LocalInk.Destroy(self: any)
	self:Clear()
end

local LocalFx = {}
LocalFx.__index = LocalFx
function LocalFx.new(): any
	return setmetatable({ t = 0, counts = {}, spins = {}, gains = {} }, LocalFx)
end
function LocalFx.Roll(_self: any, holder: Instance, _from: string, to: string)
	local label = if holder:IsA("TextLabel") then holder else holder:FindFirstChild("Label")
	setText(label, to)
end
function LocalFx.CountUp(self: any, label: TextLabel, from: number, to: number, _opts: any?)
	self.counts[label] = { From = from, To = to, At = self.t }
end
function LocalFx.Gain(self: any, label: TextLabel, text: string)
	label.Text = text
	label.Visible = true
	self.gains[label] = self.t
end
function LocalFx.Deny(_self: any) end
function LocalFx.Soon(_self: any) end
function LocalFx.Bump(_self: any) end
function LocalFx.Spin(self: any, spinner: GuiObject, on: boolean)
	spinner.Visible = on
	local label = if spinner.Parent ~= nil then spinner.Parent:FindFirstChild("Label") else nil
	if label ~= nil and label:IsA("TextLabel") then
		label.Visible = not on
	end
	self.spins[spinner] = if on then true else nil
end
function LocalFx.Step(self: any, dt: number)
	self.t += dt
	for label, c in self.counts do
		local sp = T.Coins.CountUp
		local u = (self.t - c.At) / sp.Time
		local v = lerp(c.From, c.To, ease(sp.Style, sp.Dir, u))
		label.Text = commas(v)
		if u >= 1 then
			self.counts[label] = nil
		end
	end
	for spinner in self.spins do
		spinner.Rotation = (spinner.Rotation + T.OpenN.SpinRate * dt) % 360
	end
	for label, at in self.gains do
		if self.t - at >= T.Coins.Gain.Time then
			label.Visible = false
			self.gains[label] = nil
		end
	end
end
function LocalFx.Clear(self: any)
	for label, c in self.counts do
		label.Text = commas(c.To)
	end
	table.clear(self.counts)
	for spinner in self.spins do
		self:Spin(spinner, false)
	end
	for label in self.gains do
		label.Visible = false
	end
	table.clear(self.gains)
end
function LocalFx.Count(self: any): number
	local n = 0
	for _ in self.counts do
		n += 1
	end
	for _ in self.spins do
		n += 1
	end
	return n
end
function LocalFx.Destroy(self: any)
	self:Clear()
end

------------------------------------------------------------------------------------------------
-- Template refs (CONTRACT §3)
------------------------------------------------------------------------------------------------

local function currency(frame: Instance): any
	return {
		Frame = frame,
		Holder = find(frame, "Holder"),
		Icon = find(frame, "Icon"),
		Amount = need(frame, "Amount"),
		Plus = find(frame, "PlusBtn"),
		Gain = find(frame, "Gain"),
	}
end

function InventoryScreenPages.refs(root: Instance): any
	local board = need(root, "Board")
	local P: any = {
		Root = root,
		Board = board,
		Background = find(root, "Background"),
		Templates = need(root, "Templates"),
	}
	P.CardTemplate = need(P.Templates, "Card")
	P.WellTemplate = find(P.Templates, "Well")
	P.Wells = find(board, "Wells")
	P.Band = need(board, "Band")
	P.Pager = need(board, "Pager")
	P.Prev = need(P.Pager, "PrevBtn")
	P.Next = need(P.Pager, "NextBtn")
	P.PageCount = need(P.Pager, "Count")
	P.Pill = find(P.PageCount, "Pill")
	P.PageClip = find(P.PageCount, "Clip")
	P.PageA = need(P.PageCount, "Clip.LabelA")
	P.PageB = find(P.PageCount, "Clip.LabelB")
	P.Left = need(board, "Left")
	P.Back = need(P.Left, "BackBtn")
	P.Right = need(board, "Right")
	P.Coins = currency(need(P.Right, "Coins"))
	P.Gems = currency(need(P.Right, "Gems"))
	P.Popup = need(board, "Popup")
	P.PopPose = find(P.Popup, "Pose")
	P.Flash = find(P.Popup, "Flash")
	P.Box = need(P.Popup, "Box")
	P.Close = need(P.Popup, "CloseBtn")
	P.Title = need(P.Popup, "Title")
	P.Art = need(P.Popup, "Art")
	P.Owned = need(P.Popup, "Owned")
	P.Desc = need(P.Popup, "Desc")
	P.ArtView = find(P.Popup, "ArtView")
	P.Rarity = find(P.Popup, "Rarity")
	P.Inspect = find(P.Popup, "InspectBtn")
	P.Equip = find(P.Popup, "EquipBtn")
	P.Contents = find(P.Popup, "ContentsBtn")
	P.List = find(P.Popup, "List")
	P.Rows = {}
	if P.List ~= nil then
		for j = 1, 5 do
			local row = find(P.List, "Row" .. j)
			if row ~= nil then
				table.insert(P.Rows, row)
			end
		end
	end
	P.Open = {}
	for j = 1, 3 do
		P.Open[j] = need(P.Popup, "Open" .. j)
	end
	P.Notice = find(P.Popup, "Notice")
	P.Empty = need(board, "Empty")
	P.Shop = find(P.Empty, "ShopBtn")
	P.FlyLayer = find(board, "FlyLayer")
	P.FocusRing = find(board, "FocusRing")
	return P
end

------------------------------------------------------------------------------------------------
-- Bind
------------------------------------------------------------------------------------------------

local Binder = {}
Binder.__index = Binder

local function poseOf(obj: Instance?): UIScale?
	local pose = if obj ~= nil then obj:FindFirstChild("Pose") else nil
	return if pose ~= nil and pose:IsA("UIScale") then pose else nil
end

-- the rest Position / Size of a template part (set again by every layout)
local function rest(self: any, obj: any): any
	local r = self._rest[obj]
	if r == nil then
		r = { P = obj.Position, S = obj.Size, R = obj.Rotation }
		self._rest[obj] = r
	end
	return r
end
local function rebase(self: any, obj: any)
	if obj ~= nil then
		self._rest[obj] = { P = obj.Position, S = obj.Size, R = obj.Rotation }
	end
end

-- the game's one device rule (Client.Controllers.InputController), required at bind, never at load
local function inputController(): any
	if not RunService:IsRunning() then
		return nil -- Edit (checks, specs, previews): no device to follow (SetDevice decides)
	end
	local module = Controllers:FindFirstChild("InputController")
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, ctl = pcall(require, module)
	if ok and type(ctl) == "table" and type(ctl.GetDevice) == "function" then
		return ctl
	end
	return nil
end
local INPUT_OF = { KeyboardMouse = "Mouse", Gamepad = "Gamepad", Touch = "Touch" }

-- a key's own phase on the Legendary loop (deterministic: specs sample any instant)
local function phaseOf(key: string): number
	local h = 0
	for i = 1, #key do
		h = (h * 31 + string.byte(key, i)) % 2000
	end
	return h / 1000
end

function InventoryScreenPages.bind(gui: ScreenGui, actions: any): any
	local root = need(gui, "Pages")
	local P = InventoryScreenPages.refs(root)
	local self: any = setmetatable({}, Binder)
	self.Gui = gui
	self._root = root
	self._p = P
	self._actions = actions or {}
	self._k = { t = 0, live = {} }
	self._state = {}
	self._list = {} -- the PageCards in order (the model's, with an optimistic EQUIP on top)
	self._byKey = {} -- key -> PageCard
	self._stacks = {} -- crate / consumable id -> InventoryModel.items' Item (amounts, Desc, boosts)
	self._cards = {} -- key -> card record
	self._order = {} -- keys in slot order (cards leaving are already out of it)
	self._wells = {} -- [page (0-based)] = { well records }
	self._wellPages = 0
	self._rest = {}
	self._own = {} -- [obj] = { Position, Size } this binder wrote last (see _placeOwn)
	self._after = {} -- { At, Fn } on the binder clock
	self._conns = {}
	self._destroyed = false
	self._entered = false
	self._everShown = false
	self._resetPending = false
	self._entrance = nil
	self._moment = "Rest"
	self._momentAt = 0
	self._busy = false
	self._sending = nil
	self._use = nil
	self._coinsShown = nil
	self._gemsShown = nil
	self._device = nil
	self._inputKind = "Mouse"
	self._needLayout = false
	self._fading = false
	self._closing = false
	-- the strip (M16-M18): page p sits at rel(p) x Pitch; `_target` is the page turned to (an integer that keeps
	-- counting past the ends, so a wrap slides on), `_pos` eases to it, `_dragX` is a finger's offset (canvas px)
	self._pos = newVal(self._k, 0)
	self._target = 0
	self._dragX = 0
	self._swipe = nil
	self._dragUntil = -1e9
	self._lastWheel = -1e9
	self._pagesShown = 1 -- what the pager says (M20 rolls it)
	self._shone = {} -- key -> true: a NEW card shines once (M21)
	self._marked = {} -- SeenKey -> true: sent through actions.MarkNew
	self._equip = nil -- an optimistic EQUIP waiting for its answer (M19)

	-- the other looks stay in the gui, hidden while this binder is bound
	self._oldLooks = {}
	for _, name in { "Screen", "Minimal", "Final" } do
		local look = gui:FindFirstChild(name)
		if look ~= nil and look:IsA("GuiObject") then
			self._oldLooks[look] = look.Visible
			look.Visible = false
		end
	end

	-- everything the binder may move, so Destroy can put the template back as it was
	self._snap = {}
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") and not d:IsDescendantOf(P.Templates) then
			self._snap[d] = { d.Position, d.Size, d.Rotation, d.Visible, d.ZIndex }
		end
	end
	self._snapText = {}
	self._snapColor = {}
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") and not d:IsDescendantOf(P.Templates) then
			self._snapText[d] = d.Text
			self._snapColor[d] = d.TextColor3
		end
	end
	local aspect = P.Board:FindFirstChildOfClass("UIAspectRatioConstraint")
	self._aspect = aspect
	self._aspectWas = if aspect ~= nil then aspect.AspectRatio else nil
	root.Visible = true

	-- the pop-up's insides in Box px: the Popup frame's size and the Box's top-left in it (from the PC template)
	local popScale = P.Popup.Size
	self._popPx = Vector2.new(popScale.X.Scale * 1920 + popScale.X.Offset, popScale.Y.Scale * 1080 + popScale.Y.Offset)
	local function inPop(obj: any): any
		local pw, ph = self._popPx.X, self._popPx.Y
		local cx = obj.Position.X.Scale * pw + obj.Position.X.Offset
		local cy = obj.Position.Y.Scale * ph + obj.Position.Y.Offset
		local w = obj.Size.X.Scale * pw + obj.Size.X.Offset
		local h = obj.Size.Y.Scale * ph + obj.Size.Y.Offset
		return bx(cx - w * obj.AnchorPoint.X, cy - h * obj.AnchorPoint.Y, w, h)
	end
	local boxIn = inPop(P.Box)
	-- the Box picture carries its shadow: its "Panel" attribute is the dark panel's rect inside it (the Box px origin)
	local panel = P.Box:GetAttribute("Panel")
	if typeof(panel) == "Rect" and panel.Width > 0 then
		self._boxK = panel.Width / BOX_W
		self._boxOff = Vector2.new(boxIn.X + panel.Min.X, boxIn.Y + panel.Min.Y)
		self._boxMeasured = bx(boxIn.X + panel.Min.X, boxIn.Y + panel.Min.Y, panel.Width, panel.Height)
	else
		self._boxK = if boxIn.W > 0 then boxIn.W / BOX_W else 1
		self._boxOff = Vector2.new(boxIn.X, boxIn.Y)
		self._boxMeasured = boxIn
	end
	self._artViewBox = if P.ArtView ~= nil then inPop(P.ArtView) else nil

	self:_buildFaders()
	self:_buildRuntime()
	self:_buildHelpers()
	self:_wireAll()

	-- live signals: the viewport, the fade-out's end (Reset), the input kind; the wheel and the swipe (live only: an
	-- Edit session's own mouse must never turn a spec's pages)
	table.insert(self._conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self._needLayout = true
	end))
	table.insert(self._conns, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled and self._resetPending and not self._destroyed then
			self:_applyReset()
		end
	end))
	self._inputCtl = inputController()
	local ctl = self._inputCtl
	if ctl ~= nil and type(ctl.DeviceChanged) == "table" and type(ctl.DeviceChanged.Connect) == "function" then
		table.insert(self._conns, ctl.DeviceChanged:Connect(function(device: string)
			self:_onGameDevice(device)
		end))
		self:_onGameDevice(self:_gameDevice())
	else
		table.insert(self._conns, UserInputService.LastInputTypeChanged:Connect(function(kind: Enum.UserInputType)
			self:_setInputKind(kind)
		end))
		self:_setInputKind(UserInputService:GetLastInputType())
	end
	if RunService:IsRunning() and RunService:IsClient() then
		table.insert(self._conns, UserInputService.InputChanged:Connect(function(input: InputObject)
			if self._destroyed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				if self:_shown() and self._entered then
					self:_wheel(input.Position.Z)
				end
			elseif input.UserInputType == Enum.UserInputType.Touch then
				self:_touchMoved(input)
			end
		end))
		table.insert(self._conns, UserInputService.InputBegan:Connect(function(input: InputObject)
			if not self._destroyed and input.UserInputType == Enum.UserInputType.Touch then
				self:_touchBegan(input)
			end
		end))
		table.insert(self._conns, UserInputService.InputEnded:Connect(function(input: InputObject)
			if not self._destroyed and input.UserInputType == Enum.UserInputType.Touch then
				self:_touchEnded(input)
			end
		end))
	end

	self:_layout()
	self:SetState({})
	self:_popHideNow()
	self:_applyAll(true)
	return self
end

------------------------------------------------------------------------------------------------
-- Faders and runtime parts
------------------------------------------------------------------------------------------------

local function isSplat(inst: Instance): boolean
	return inst.Name == "Splat"
end

function Binder._buildFaders(self: any)
	local P = self._p
	-- the card template: its body (the Selected picture, the count, the live art holder and the shine are driven on
	-- their own), the count's two labels, its splat
	local card = P.CardTemplate
	local selected = card:FindFirstChild("Selected")
	local count = card:FindFirstChild("Count")
	local wide = card:FindFirstChild("ItemWide")
	local shine = card:FindFirstChild("Shine")
	self._cardBody = capture(card, function(inst: Instance): boolean
		return inst == selected or inst == count or inst == wide or inst == shine
	end)
	local labelA = find(count, "Clip.LabelA")
	local splat = find(count, "Splat")
	self._cardLabel = if labelA ~= nil then capture(labelA) else {}
	self._cardSplat = if splat ~= nil then capture(splat) else {}
	self._wellParts = if P.WellTemplate ~= nil then capture(P.WellTemplate) else {}

	-- the pop-up: Flash and every click Splat belong to the ink; the X's own splat is ours (pop-up alpha)
	local pop = P.Popup
	local own = { P.Title, P.Art, P.Owned, P.Desc, P.List, P.Contents, P.Notice, P.Flash, P.ArtView, P.Rarity, P.Inspect, P.Equip }
	for j = 1, 3 do
		table.insert(own, P.Open[j])
	end
	self._popBody = capture(pop, function(inst: Instance): boolean
		for _, o in own do
			if o ~= nil and inst == o then
				return true
			end
		end
		return false
	end)
	self._popTitle = capture(P.Title)
	self._popArt = capture(P.Art)
	self._popOwnedParts = capture(P.Owned)
	self._popDesc = capture(P.Desc)
	self._popNotice = if P.Notice ~= nil then capture(P.Notice) else nil
	self._popRarity = if P.Rarity ~= nil then capture(P.Rarity) else nil
	self._popRows = {}
	for j, row in P.Rows do
		self._popRows[j] = capture(row)
	end
	-- buttons: body (no Splat, Texture, Spinner, Label), the label alone (InventoryFx fades it while spinning)
	local function buttonParts(btn: Instance): (any, any)
		local label = btn:FindFirstChild("Label")
		local body = capture(btn, function(inst: Instance): boolean
			return isSplat(inst) or inst.Name == "Texture" or inst.Name == "Spinner" or inst == label
		end)
		return body, if label ~= nil then capture(label) else {}
	end
	self._btnParts = {}
	for _, obj in { P.Contents, P.Inspect, P.Equip, P.Open[1], P.Open[2], P.Open[3] } do
		if obj ~= nil then
			self._btnParts[obj] = { buttonParts(obj) }
		end
	end
	-- the screen's own groups (M1 brings them in): BACK, the currency bars, the empty state, the pager
	self._backParts = capture(P.Back, isSplat)
	self._coinParts = capture(P.Coins.Frame, function(inst: Instance): boolean
		return isSplat(inst) or inst == P.Coins.Gain
	end)
	self._gemParts = capture(P.Gems.Frame, function(inst: Instance): boolean
		return isSplat(inst) or inst == P.Gems.Gain
	end)
	self._emptyParts = capture(P.Empty, isSplat)
	local function arrowParts(btn: Instance): any
		return capture(btn, function(inst: Instance): boolean
			return isSplat(inst) or inst.Name == "Glyph"
		end)
	end
	self._prevParts = arrowParts(P.Prev)
	self._nextParts = arrowParts(P.Next)
	self._prevGlyph = if P.Prev:FindFirstChild("Glyph") ~= nil then capture(P.Prev.Glyph) else {}
	self._nextGlyph = if P.Next:FindFirstChild("Glyph") ~= nil then capture(P.Next.Glyph) else {}
	self._pillParts = if P.Pill ~= nil then capture(P.Pill) else {}
	self._pageAParts = capture(P.PageA)
	self._pageBParts = mirrorParts(self._pageAParts, P.PageA, P.PageB)
end

function Binder._buildRuntime(self: any)
	local P = self._p
	local board = P.Board
	-- a pop-up grow scale when the template has none (a second UIScale on a GuiObject is ignored by the engine)
	if P.PopPose == nil then
		local pose = Instance.new("UIScale")
		pose.Name = "Pose"
		mark(pose)
		pose.Parent = P.Popup
		P.PopPose = pose
	end
	-- the page count's bump (M20) when the template has no scale on it
	local countPose = P.PageCount:FindFirstChildOfClass("UIScale")
	if countPose == nil then
		countPose = Instance.new("UIScale")
		countPose.Name = "Pose"
		mark(countPose)
		countPose.Parent = P.PageCount
	end
	self._countPose = countPose
	-- the tap-outside catcher (D32): under the pop-up, above everything else on the board, only while it is open
	local maxZ = 1
	for _, child in board:GetChildren() do
		if child:IsA("GuiObject") and child ~= P.Popup and child ~= P.FlyLayer and child ~= P.FocusRing then
			maxZ = math.max(maxZ, child.ZIndex)
		end
	end
	local catcher = Instance.new("TextButton")
	catcher.Name = "Catcher"
	catcher.Text = ""
	catcher.AutoButtonColor = false
	catcher.BackgroundTransparency = 1
	catcher.Selectable = false
	catcher.AnchorPoint = Vector2.new(0.5, 0.5)
	catcher.Position = UDim2.fromScale(0.5, 0.5)
	catcher.Size = UDim2.fromScale(4, 4)
	catcher.ZIndex = maxZ + 1
	catcher.Visible = false
	mark(catcher)
	catcher.Parent = board
	self._catcher = catcher
	self._zWas = {}
	local function above(obj: GuiObject?, z: number)
		if obj ~= nil and obj.ZIndex < z then
			self._zWas[obj] = obj.ZIndex
			obj.ZIndex = z
		end
	end
	above(P.Popup, maxZ + 2)
	above(P.FlyLayer, maxZ + 3)
	above(P.FocusRing, maxZ + 4)
	-- the FlyLayer tells the ink its canvas height (InventoryInk: Pixel = height / DesignHeight)
	if P.FlyLayer ~= nil then
		self._flyHeightWas = P.FlyLayer:GetAttribute("DesignHeight")
	end
	-- a template without a Wells frame: the wells go under the band (behind the cards)
	if P.Wells == nil and P.WellTemplate ~= nil then
		local wells = Instance.new("Frame")
		wells.Name = "Wells"
		wells.BackgroundTransparency = 1
		wells.BorderSizePixel = 0
		wells.AnchorPoint = Vector2.new(0.5, 0.5)
		wells.ZIndex = math.max(1, P.Band.ZIndex - 1)
		mark(wells)
		wells.Parent = board
		P.Wells = wells
	end
end

function Binder._buildHelpers(self: any)
	local P = self._p
	local layer = P.FlyLayer or P.Board
	self._inkReal = false
	if InkModule ~= nil and type(InkModule.new) == "function" then
		local ok, ink = pcall(InkModule.new, layer, {})
		if ok and ink ~= nil then
			self._ink = ink
			self._inkReal = true
		else
			warnOnce("ink", "InventoryInk.new failed: " .. tostring(ink))
		end
	end
	if self._ink == nil then
		self._ink = LocalInk.new()
	end
	if FxModule ~= nil and type(FxModule.new) == "function" then
		local ok, fx = pcall(FxModule.new, { Layer = layer })
		if ok and fx ~= nil then
			self._fx = fx
		else
			warnOnce("fx", "InventoryFx.new failed: " .. tostring(fx))
		end
	end
	if self._fx == nil then
		self._fx = LocalFx.new()
	end
	if PadModule ~= nil and type(PadModule.new) == "function" then
		local ok, pad = pcall(PadModule.new, {
			Ring = P.FocusRing,
			Layer = P.Board,
			Back = P.Back,
			GemPlus = P.Gems.Plus,
			CoinPlus = P.Coins.Plus,
			Shop = P.Shop,
			Pixel = function(): number
				return self:_px()
			end,
			OnFocus = function(obj: any, kind: string, index: number?)
				self:_padFocus(obj, kind, index)
			end,
			OnContents = function()
				self:_contents()
			end,
			OnX = function(btn: any)
				self:_padX(btn)
			end,
			Enabled = false,
		})
		if ok and pad ~= nil then
			self._pad = pad
		else
			warnOnce("pad", "InventoryPad.new failed: " .. tostring(pad))
		end
	end
end

function Binder._call(self: any, target: any, method: string, ...: any): any
	if target == nil then
		return nil
	end
	local fn = target[method]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, target, ...)
	if not ok then
		warnOnce("call:" .. method, method .. " failed: " .. tostring(result))
		return nil
	end
	return result
end
-- the ink, unless Pages.InkFx is off: then a staying splat only shows at rest and nothing else lands
function Binder._inkDo(self: any, method: string, ...: any): any
	if not switch("InkFx", true) then
		local first = ...
		if method == "Stamp" and typeof(first) == "Instance" and first:IsA("GuiObject") then
			first.Visible = true
		elseif method == "Dry" and typeof(first) == "Instance" and first:IsA("GuiObject") and first.Name == "Splat" then
			first.Visible = false
		end
		return nil
	end
	return self:_call(self._ink, method, ...)
end
function Binder._fxDo(self: any, method: string, ...: any): any
	return self:_call(self._fx, method, ...)
end

------------------------------------------------------------------------------------------------
-- Buttons
------------------------------------------------------------------------------------------------

-- wires a GuiButton: activation through UiFx when it is there (taps on its touch hit area count too), hover from the
-- mouse only (M4: no hover on touch), the press starting on touch-down (M4)
function Binder._wire(self: any, obj: GuiButton?, onClick: () -> (), opts: any?)
	if obj == nil then
		return
	end
	local o = opts or {}
	local handle: any = nil
	if UiFxModule ~= nil and type(UiFxModule.Button) == "function" then
		local fxOpts: any = { HoverScale = 1, PressScale = 1, SelectionRing = false }
		if o.Silent then
			fxOpts.Sound = false
			fxOpts.HoverSound = false
			fxOpts.MinTouchSize = 0
		end
		local ok, h = pcall(UiFxModule.Button, obj, fxOpts)
		if ok then
			handle = h
		end
	end
	local fire = function()
		if not self._destroyed then
			onClick()
		end
	end
	if handle ~= nil and handle.Activated ~= nil and type(handle.Activated.Connect) == "function" then
		table.insert(self._conns, handle.Activated:Connect(fire))
	else
		table.insert(self._conns, obj.Activated:Connect(fire))
	end
	if o.OnHover ~= nil then
		table.insert(self._conns, obj.MouseEnter:Connect(function()
			if self._inputKind ~= "Touch" and not self._destroyed then
				o.OnHover(true)
			end
		end))
		table.insert(self._conns, obj.MouseLeave:Connect(function()
			if not self._destroyed then
				o.OnHover(false)
			end
		end))
	end
	if o.OnTouchDown ~= nil then
		table.insert(self._conns, obj.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch and not self._destroyed then
				o.OnTouchDown()
			end
		end))
	end
end

function Binder._wireAll(self: any)
	local P = self._p
	self._btn = {}
	local function btn(obj: any, color: Color3, kind: string): any
		local rec = {
			Obj = obj,
			Pose = poseOf(obj),
			Art = obj:FindFirstChild("Art"),
			Texture = obj:FindFirstChild("Texture"),
			Splat = obj:FindFirstChild("Splat"),
			Label = obj:FindFirstChild("Label"),
			Spinner = obj:FindFirstChild("Spinner"),
			Color = color,
			Kind = kind,
			A = newVal(self._k, 1),
			S = newVal(self._k, 1),
			X = newVal(self._k, 0),
			Sel = newVal(self._k, 0),
			Hov = newVal(self._k, 0),
			Dark = newVal(self._k, 0), -- EQUIPPED (M19)
			PressAt = -1e9,
			TouchAt = -1e9,
			Shown = true,
			Wait = false,
			Amount = nil,
			IsDark = false,
			Hover = false,
			Focus = false,
		}
		local parts = self._btnParts[obj]
		if parts ~= nil then
			rec.Body, rec.LabelParts = parts[1], parts[2]
		end
		if rec.Art ~= nil and rec.Art:IsA("ImageLabel") then
			rec.ArtColor = rec.Art.ImageColor3
		end
		if rec.Label ~= nil and rec.Label:IsA("TextLabel") then
			rec.LabelColor = rec.Label.TextColor3
		end
		self._btn[obj] = rec
		return rec
	end
	local function hoverOf(b: any): (boolean) -> ()
		return function(on: boolean)
			b.Hover = on
			self:_btnLook(b)
		end
	end
	local function touchOf(b: any): () -> ()
		return function()
			self:_touchPress(b)
		end
	end
	-- the pop-up's row: CONTENTS (only with Pages.Contents = true), the amounts, INSPECT / PREVIEW, EQUIP
	if P.Contents ~= nil then
		local contents = btn(P.Contents, C.Contents, "Contents")
		contents.Shown = false
		self._wire(self, P.Contents, function()
			self:_contents()
		end, { OnHover = hoverOf(contents), OnTouchDown = touchOf(contents) })
	end
	self._openBtns = {}
	for j = 1, 3 do
		local b = btn(P.Open[j], C.Buy, "Open")
		b.Index = j
		self._openBtns[j] = b
		self._wire(self, P.Open[j], function()
			self:_amount(j)
		end, { OnHover = hoverOf(b), OnTouchDown = touchOf(b) })
	end
	if P.Inspect ~= nil then
		local b = btn(P.Inspect, pc("Inspect", C.Contents), "Inspect")
		b.Shown = false
		self._wire(self, P.Inspect, function()
			self:_inspectPress()
		end, { OnHover = hoverOf(b), OnTouchDown = touchOf(b) })
	end
	if P.Equip ~= nil then
		local b = btn(P.Equip, pc("Equip", C.Buy), "Equip")
		b.Shown = false
		self._wire(self, P.Equip, function()
			self:_equipPress()
		end, { OnHover = hoverOf(b), OnTouchDown = touchOf(b) })
	end
	-- the X, BACK, the "+" squares, SHOP: grow on hover (5 %), squash on press
	local close = btn(P.Close, C.X, "Close")
	self._wire(self, P.Close, function()
		self:_closePop("X")
	end, { OnHover = hoverOf(close), OnTouchDown = touchOf(close) })
	local back = btn(P.Back, C.Back, "Back")
	back.DX = newVal(self._k, 0)
	self._wire(self, P.Back, function()
		self:_back()
	end, { OnHover = hoverOf(back), OnTouchDown = touchOf(back) })
	for _, cur in { P.Coins, P.Gems } do
		if cur.Plus ~= nil then
			local where = if cur == P.Coins then "Coins" else "Gems"
			local plus = btn(cur.Plus, if cur == P.Coins then C.Gold else C.Blue, "Plus")
			plus.Where = where
			self._wire(self, cur.Plus, function()
				self:_shopPress(plus, where)
			end, { OnHover = hoverOf(plus), OnTouchDown = touchOf(plus) })
		end
	end
	if P.Shop ~= nil then
		local shop = btn(P.Shop, C.Buy, "Shop")
		shop.Where = "Gems"
		self._wire(self, P.Shop, function()
			self:_shopPress(shop, "Gems")
		end, { OnHover = hoverOf(shop), OnTouchDown = touchOf(shop) })
	end
	-- the pager's arrows (D7-D9): a click turns (M16) with its pink splat centred (I11); hover lights it (D8)
	self._arrows = {}
	for j, obj in { P.Prev, P.Next } do
		local dir = if j == 1 then -1 else 1
		local a = btn(obj, pc("Pager", Color3.fromHex("f4b4b4")), "Arrow")
		a.Dir = dir
		a.Pop = newVal(self._k, 1) -- shown: UIScale 0 -> 1 (M20)
		a.Light = newVal(self._k, 0) -- a key / bumper / wheel turn lights it (M16)
		a.Parts = if j == 1 then self._prevParts else self._nextParts
		a.Glyph = obj:FindFirstChild("Glyph")
		a.GlyphParts = if j == 1 then self._prevGlyph else self._nextGlyph
		a.On = true
		self._arrows[j] = a
		self._wire(self, obj, function()
			self:_arrowClick(dir)
		end, { OnHover = hoverOf(a), OnTouchDown = touchOf(a) })
	end
	self._wire(self, self._catcher, function()
		self:_closePop("Outside")
	end, { Silent = true })

	-- the pop-up's own values
	local pop: any = {
		Open = false,
		Key = nil,
		Kind = nil,
		Closing = false,
		ListOn = false,
		A = newVal(self._k, 0),
		S = newVal(self._k, 1),
		DX = newVal(self._k, 0),
		DY = newVal(self._k, 0),
		TitleA = newVal(self._k, 1),
		TitleDY = newVal(self._k, 0),
		OwnedA = newVal(self._k, 1),
		OwnedDY = newVal(self._k, 0),
		OwnedPopAt = -1e9,
		ArtA = newVal(self._k, 1),
		ArtS = newVal(self._k, 1),
		ArtFit = 1,
		Show = newVal(self._k, 1),
		DescA = newVal(self._k, 0),
		DescS = newVal(self._k, 1),
		NoticeA = newVal(self._k, 0),
		NoticeUntil = -1e9,
		PreviewS = newVal(self._k, 1),
		PreviewUntil = nil,
		Rows = {},
		Amounts = {},
		Shown = 0,
		HidesAt = nil,
	}
	for j = 1, #P.Rows do
		pop.Rows[j] = { A = newVal(self._k, 0), DY = newVal(self._k, 0), Fill = newVal(self._k, 0), Share = 0, Used = false }
	end
	self._pop = pop
	-- the screen's groups (M1)
	self._g = {
		Back = back,
		Coins = { A = newVal(self._k, 1), DY = newVal(self._k, 0), Parts = self._coinParts, Frame = P.Coins.Frame },
		Gems = { A = newVal(self._k, 1), DY = newVal(self._k, 0), Parts = self._gemParts, Frame = P.Gems.Frame },
		Empty = { A = newVal(self._k, 1), DY = newVal(self._k, 0), Parts = self._emptyParts, Frame = P.Empty },
		Pager = { A = newVal(self._k, 1), DY = newVal(self._k, 0) },
	}
	-- the page count's roll (M16 / M20): LabelA rolls out, LabelB in, up for next, down for previous
	self._roll = { R = newVal(self._k, 0), Dir = 1, Text = "1/1", Seq = 0 }
	self._pillBumpAt = -1e9
	self._boardS = newVal(self._k, 1)
end

------------------------------------------------------------------------------------------------
-- Clock, device, layout
------------------------------------------------------------------------------------------------

function Binder._now(self: any): number
	return self._k.t
end
function Binder._at(self: any, delay: number, fn: () -> ())
	table.insert(self._after, { At = self._k.t + delay, Fn = fn })
end
function Binder._shown(self: any): boolean
	return self.Gui.Enabled and self.Gui.Parent ~= nil
end
function Binder._fadeRunning(self: any): boolean
	if Transitions == nil or type(Transitions.IsRunning) ~= "function" then
		return false
	end
	local ok, running = pcall(Transitions.IsRunning, self.Gui)
	return ok and running == true
end
-- (no InputController) the last input type decides the input kind
function Binder._setInputKind(self: any, kind: Enum.UserInputType)
	local name = if kind == Enum.UserInputType.Touch
		then "Touch"
		elseif string.sub(kind.Name, 1, 7) == "Gamepad" then "Gamepad"
		elseif kind == Enum.UserInputType.Keyboard or string.sub(kind.Name, 1, 5) == "Mouse" then "Mouse"
		else self._inputKind
	self:_setInput(name)
end
-- InputController's device ("KeyboardMouse" | "Gamepad" | "Touch") or nil
function Binder._gameDevice(self: any): string?
	local ctl = self._inputCtl
	if ctl == nil then
		return nil
	end
	local ok, device = pcall(ctl.GetDevice, ctl)
	return if ok and INPUT_OF[device] ~= nil then device else nil
end
function Binder._onGameDevice(self: any, device: string?)
	if device == nil or INPUT_OF[device] == nil or self._device ~= nil then
		return
	end
	local wasTouch = self._inputKind == "Touch"
	self:_setInput(INPUT_OF[device])
	if (device == "Touch") ~= wasTouch then
		self._needLayout = true -- touch <-> board layouts
	end
end
-- "Mouse" | "Gamepad" | "Touch": hover on / off, the pad ring on gamepad
function Binder._setInput(self: any, name: string)
	if name == self._inputKind then
		return
	end
	self._inputKind = name
	if self._pad ~= nil then
		self:_call(self._pad, "SetEnabled", name == "Gamepad")
	end
	for _, rec in self._cards do
		if name == "Touch" then
			rec.Hover = false
		end
		self:_cardLook(rec)
	end
	for _, b in self._btn do
		if name == "Touch" then
			b.Hover = false
		end
		self:_btnLook(b)
	end
end
-- the layout's device: SetDevice's override, else InputController's (touch = the touch layouts), else the old rule;
-- the console layout (board x0.92, title-safe) only on a ten-foot screen
function Binder._deviceNow(self: any): string
	if self._device ~= nil then
		return self._device
	end
	local game_ = self:_gameDevice()
	if game_ == "Touch" then
		return "Touch"
	elseif game_ == nil and UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		return "Touch"
	end
	local ok, tenFoot = pcall(function(): boolean
		return GuiService:IsTenFootInterface()
	end)
	if ok and tenFoot then
		return "Gamepad"
	end
	return "Mouse"
end
function Binder._viewport(self: any): Vector2
	if self._viewportOverride ~= nil then
		return self._viewportOverride
	end
	local size = self.Gui.AbsoluteSize
	if size.X > 1 and size.Y > 1 then
		return size
	end
	return Vector2.zero
end
-- screen px per canvas px (0 while nothing is laid out: Edit / ServerStorage)
function Binder._px(self: any): number
	local h = self._p.Board.AbsoluteSize.Y
	local geo = self._geo
	if h <= 0 or geo == nil then
		return 0
	end
	return h / geo.H
end

-- the whole layout for the current viewport and device (instant)
function Binder._layout(self: any)
	local vp = self:_viewport()
	self._vpUsed = if vp.X > 1 then vp else nil
	self._mode = layoutCall("mode", self._vpUsed, self:_deviceNow())
	local raw = layoutCall("pages", self._mode, self._vpUsed)
	if type(raw) ~= "table" or type(raw.Slot) ~= "function" then
		raw = LocalLayout.pages(self._mode, self._vpUsed)
	end
	local old = self._geo
	local geo = normGeo(raw)
	self._geo = geo
	self:_layoutStatic(geo)
	if old ~= nil and (old.Per ~= geo.Per or old.Pitch ~= geo.Pitch or old.W ~= geo.W or old.H ~= geo.H or old.K ~= geo.K) then
		-- another page size: the strip starts again on the page that holds the first card it showed
		local first = old.Per * imod(math.floor(self._target + 0.5), math.max(1, self:_pageCountFor(old.Per)))
		self:_rebuildWells()
		self._target = math.floor(first / geo.Per)
		self._pos:set(self._target)
	end
	self:_placeCards(false)
	self:_cardTexts()
	self:_ensureWells(self:_pageCount())
	self._wellPages = self:_pageCount()
	self._pagesShown = self:_pageCount()
	self:_setCountNow()
	self:_arrowsNow()
	self:_fitLabels()
	self:_padGrid()
	self._needLayout = false
end

-- a part's template box (the bind-time snapshot) in its parent's design px
function Binder._tbox(self: any, obj: any, pw: number, ph: number): any
	local s = self._snap[obj]
	local pos: UDim2 = if s ~= nil then s[1] else obj.Position
	local size: UDim2 = if s ~= nil then s[2] else obj.Size
	local w = size.X.Scale * pw + size.X.Offset
	local h = size.Y.Scale * ph + size.Y.Offset
	local cx = pos.X.Scale * pw + pos.X.Offset
	local cy = pos.Y.Scale * ph + pos.Y.Offset
	return bx(cx - w * obj.AnchorPoint.X, cy - h * obj.AnchorPoint.Y, w, h)
end

function Binder._layoutStatic(self: any, geo: any)
	local P = self._p
	local W, H = geo.W, geo.H
	-- the board: the canvas's aspect, x0.92 on a TV (centred)
	if self._aspect ~= nil then
		setProp(self._aspect, "AspectRatio", geo.Aspect)
	end
	local bs = (geo.BoardScale or 1) * self._boardS.V
	setProp(P.Board, "Size", UDim2.fromScale(bs, bs))
	-- the strip's frames cover the canvas: cards and wells are placed in canvas px (no hard clip: they fade, §5)
	place(P.Band, bx(0, 0, W, H), W, H)
	if P.Wells ~= nil then
		place(P.Wells, bx(0, 0, W, H), W, H)
	end
	-- BACK, the bars, the empty state and the pager keep the template's layout (the Figma frame) on a board: on a wide
	-- screen Left / Right slide to the screen's edges; on touch each group is fitted (uniformly) into its touch box
	local pins = geo.Pins or { Left = 0, Right = 0 }
	local leftT = self:_tbox(P.Left, 1920, 1080)
	local rightT = self:_tbox(P.Right, 1920, 1080)
	local emptyT = self:_tbox(P.Empty, 1920, 1080)
	local pagerT = self:_tbox(P.Pager, 1920, 1080)
	local leftB, rightB, emptyB, pagerB = leftT, rightT, emptyT, pagerT
	if geo.Touch then
		if geo.Back ~= nil then
			leftB = fitBox(leftT, geo.Back, "Left")
		end
		local all = curBoxes(geo.Coins)
		for _, b in curBoxes(geo.Gems) do
			table.insert(all, b)
		end
		local bars = union(all)
