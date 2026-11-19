local f = game.ServerStorage:FindFirstChild("ShopV2ImportStage")
if not f then f = Instance.new("Folder"); f.Name = "ShopV2ImportStage"; f.Archivable = false; f.Parent = game.ServerStorage end
local v = f:FindFirstChild("ShopLayoutV2")
if not v then v = Instance.new("StringValue"); v.Name = "ShopLayoutV2"; v.Archivable = false; v.Parent = f end
v.Value = v.Value .. [====[	AnchorPoint: Vector2,
	ZIndex: number,
	Visible: boolean,
	BaseSize: UDim2?,
	FitLine: boolean,
}

local function backgroundColor(screen: Instance, motion: any): Color3
	local bg = screen:FindFirstChild("Background")
	if bg ~= nil and bg:IsA("GuiObject") and bg.BackgroundTransparency < 0.5 then
		return bg.BackgroundColor3
	end
	local c = if type(motion) == "table" and type(motion.C) == "table" then motion.C.Purple else nil
	return if typeof(c) == "Color3" then c else Color3.fromHex("c05cff")
end

local function cubicOut(a: number): number
	local q = 1 - math.clamp(a, 0, 1)
	return 1 - q * q * q
end

local function spec(motion: any, group: string, name: string?): any
	local T = if type(motion) == "table" then motion.T else nil
	local g = if type(T) == "table" then T[group] else nil
	if name == nil then
		return if type(g) == "table" then g else nil
	end
	return if type(g) == "table" and type(g[name]) == "table" then g[name] else nil
end

function ShopLayout.new(screen: GuiObject, opts: { [string]: any }?): any
	assert(typeof(screen) == "Instance" and screen:IsA("GuiObject"), "ShopLayout.new: screen must be the template's Screen frame")
	local board = screen:FindFirstChild("Board")
	assert(board ~= nil and board:IsA("GuiObject"), "ShopLayout.new: Screen.Board is missing")
	local page = board:FindFirstChild("Page")
	assert(page ~= nil and page:IsA("ScrollingFrame"), "ShopLayout.new: Screen.Board.Page (ScrollingFrame) is missing")
	local o = opts or {}
	local self = setmetatable({}, ShopLayout) :: any
	self.Screen = screen
	self.Board = board
	self.Page = page
	self.Content = page:FindFirstChild("Content")
	self.Gui = screen:FindFirstAncestorWhichIsA("LayerCollector")
	self._opts = o
	self._motion = o.Motion or DefaultMotion
	self._forcedDevice = nil
	self._viewOverride = if typeof(o.Viewport) == "Vector2" then o.Viewport else nil
	self._mode = "Board"
	self._deviceKind = "MouseKeyboard"
	self._view = Vector2.new(DW, DH)
	self._px = 1
	self._k = nil
	self._G = nil
	self._W, self._H = DW, DH
	self._strip = box(0, 0, DW, DH)
	self._CW = DW
	self._t = 0
	self._scroll = 0 -- touch: the row's scroll, canvas px
	self._written = nil
	self._glide = nil
	self._sy = 0 -- board: the page's scroll, design px
	self._gy = nil -- board: the page glide { From, To, T0, Time, Spec }
	self._maxY = PH - DH
	self._drag = nil
	self._applied = 0
	self._destroyed = false
	self._auth = {} :: { [Instance]: Rec } -- the template's own boxes (taken once, here)
	self._design = {} :: { [Instance]: Box } -- each part's authored box in its parent, design px
	self._rest = {} :: { [Instance]: { UDim2 } } -- the current mode's rest of every part it placed
	self._touched = {} :: { [Instance]: boolean } -- parts written since the last restore
	self._hidden = {} :: { [Instance]: boolean } -- parts hidden by the current mode (their Visible comes back)
	self._cardRec = setmetatable({}, { __mode = "k" }) :: any -- card parts: the binder's box and the layout's last write
	self._cardAuth = setmetatable({}, { __mode = "k" }) :: any -- adopted cards' parts: their boxes when adopted
	self._cards = setmetatable({}, { __mode = "k" }) :: any -- adopted cards
	self._p = {} :: { [string]: GuiObject } -- the named parts (PATHS), resolved once
	self._texts = {}
	self._buttons = {}
	self._missing = {}
	self._areas = {} :: { [GuiButton]: GuiButton }
	self._connections = {} :: { RBXScriptConnection }
	self._edgeA = { -1, -1 }
	self._page0 = { CanvasSize = page.CanvasSize, ScrollingEnabled = page.ScrollingEnabled, CanvasPosition = page.CanvasPosition }
	self:_snapshot()
	self:_build()
	if o.NoInput ~= true then
		self:_connectInput()
	end
	return self
end

-- the template's authored layout (once): every GuiObject's parent / box / ZIndex / Visible, FitLine BaseSize, the 16:9
-- lock; Templates and the binder's card clones are not the layout's (cards are handled by :Card)
function ShopLayout._snapshot(self: any)
	local templates = self.Screen:FindFirstChild("Templates")
	for _, d in self.Screen:GetDescendants() do
		if d:IsA("GuiObject") and d:GetAttribute(ShopLayout.Attribute) ~= true and not (templates ~= nil and d:IsDescendantOf(templates)) and d ~= templates then
			local base = d:GetAttribute("BaseSize")
			local fit = d:IsA("TextLabel") and (d:GetAttribute("FitLine") == true or typeof(base) == "UDim2")
			self._auth[d] = {
				Parent = d.Parent,
				Position = d.Position,
				Size = if fit and typeof(base) == "UDim2" then base else d.Size,
				AnchorPoint = d.AnchorPoint,
				ZIndex = d.ZIndex,
				Visible = d.Visible,
				BaseSize = if typeof(base) == "UDim2" then base else nil,
				FitLine = fit,
			}
		end
	end
	self._auth[self.Board] = self._auth[self.Board] or {
		Parent = self.Board.Parent,
		Position = self.Board.Position,
		Size = self.Board.Size,
		AnchorPoint = self.Board.AnchorPoint,
		ZIndex = self.Board.ZIndex,
		Visible = self.Board.Visible,
		BaseSize = nil,
		FitLine = false,
	}
	self._aspect = self.Board:FindFirstChildOfClass("UIAspectRatioConstraint")
	-- each part's box in its parent (design px; the page's children in the 1920 x 2160 canvas); and the board's content
	-- top at rest: the topmost part that draws, shows and must stay clear of Roblox's top bar (not the coins / gems, decor)
	local right = self.Board:FindFirstChild("Right")
	local top = math.huge
	local function walk(node: Instance, ay: number, pw: number, ph: number, counted: boolean)
		for _, child in node:GetChildren() do
			local rec = self._auth[child]
			if rec ~= nil then
				local b = boxOf(rec.Position, rec.Size, rec.AnchorPoint, pw, ph)
				self._design[child] = b
				local keep = counted and child ~= right and rec.Visible and not ShopLayout.isDecor(child)
				if keep and draws(child) then
					top = math.min(top, ay + b.y)
				end
				if child:IsA("ScrollingFrame") then
					walk(child, ay + b.y, DW, PH, keep) -- the page's canvas (CONTRACT §3: 1920 x 2160)
				else
					walk(child, ay + b.y, b.w, b.h, keep)
				end
			end
		end
	end
	walk(self.Board, 0, DW, DH, true)
	self._contentTop = if top < math.huge then top else 0
	local function resolve(root: Instance?, path: string)
		local node: Instance? = root
		for name in string.gmatch(path, "[^%.]+") do
			node = if node ~= nil then node:FindFirstChild(name) else nil
		end
		if node ~= nil and node:IsA("GuiObject") then
			self._p[path] = node
		end
	end
	for _, path in BOARD_PATHS do
		resolve(self.Board, path)
	end
	for _, path in CONTENT_PATHS do
		resolve(self.Content, path)
	end
end

-- the parts the template doesn't have: the Row, the soft ends, the row's bar, the B glyph, the "+" touch areas
function ShopLayout._build(self: any)
	local board = self.Board
	local z = self.Page.ZIndex
	local row = Instance.new("ScrollingFrame")
	row.Name = "Row"
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.fromScale(0.5, 0.5)
	row.Size = UDim2.fromScale(1, 1)
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ScrollBarThickness = 0
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	row.AutomaticCanvasSize = Enum.AutomaticSize.None
	row.CanvasSize = UDim2.fromScale(1, 1)
	row.Selectable = false
	row.ZIndex = z
	row.Visible = false
	mark(row)
	row.Parent = board
	self._row = row
	self._rowZ = z

	-- E8 soft ends: the background colour, faded in by a UIGradient where the row hides cards
	local color = backgroundColor(self.Screen, self._motion)
	local function edge(name: string): Frame
		local f = frame(name, board)
		f.BackgroundTransparency = 0
		f.BackgroundColor3 = color
		f.ZIndex = z + 1
		f.Visible = false
		local g = Instance.new("UIGradient")
		g.Name = "Fade"
		g.Transparency = NumberSequence.new(1)
		mark(g)
		g.Parent = f
		return f
	end
	self._edgeL = edge("EdgeLeft")
	self._edgeR = edge("EdgeRight")

	-- the thin bar under the row (white 50 % x 0.8, the preview's): "RowBar" (the page's own bar is "ScrollBar")
	local bar = frame("RowBar", board)
	bar.BackgroundColor3 = Color3.new(1, 1, 1)
	bar.BackgroundTransparency = 0.6
	bar.ZIndex = z + 1
	bar.Visible = false
	corner(bar)
	self._bar = bar

	-- the B glyph right of BACK (console.mp4: 44 px, 14 px right of BACK, 20 px down; #d8344e; a 3 px drop)
	local left = self._p.Left
	if left ~= nil then
		local back = self._p["Left.BackBtn"]
		local gz = (if back ~= nil then back.ZIndex else left.ZIndex) + 1
		local g = frame("Glyph", left)
		g.ZIndex = gz
		g.Visible = false
		local shadow = frame("Shadow", g)
		shadow.BackgroundTransparency = 0.55
		shadow.BackgroundColor3 = Color3.new(0, 0, 0)
		shadow.Position = UDim2.fromScale(0.5, 0.5 + 3 / 44)
		shadow.ZIndex = gz
		corner(shadow)
		local face = frame("Face", g)
		face.BackgroundTransparency = 0
		face.BackgroundColor3 = ShopLayout.GlyphColor
		face.ZIndex = gz + 1
		corner(face)
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(0.8, 0.56)
		label.BackgroundTransparency = 1
		label.Text = "B"
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		pcall(function()
			label.FontFace = Font.fromName("BuilderSans", Enum.FontWeight.ExtraBold)
		end)
		label.ZIndex = gz + 2
		mark(label)
		label.Parent = face
		self._glyph = g
	end

	-- a "+" that draws its own picture gets an invisible 44 pt touch area (touch only), as v1
	for _, which in { "Coins", "Gems" } do
		local plus = self._p["Right." .. which .. ".PlusBtn"]
		if plus ~= nil and plus.Parent ~= nil and plus:IsA("GuiButton") and not growsItself(plus) then
			local area = Instance.new("TextButton")
			area.Name = "TouchArea"
			area.AnchorPoint = Vector2.new(0.5, 0.5)
			area.Position = plus.Position
			area.Size = plus.Size
			area.BackgroundTransparency = 1
			area.BorderSizePixel = 0
			area.Text = ""
			area.AutoButtonColor = false
			area.Selectable = false
			area.ZIndex = plus.ZIndex
			area.Visible = false
			mark(area)
			area:SetAttribute("For", which)
			area.Parent = plus.Parent
			self._areas[area] = plus
			local callback = self._opts.OnTouchArea
			if type(callback) == "function" then
				table.insert(self._connections, area.Activated:Connect(function()
					callback(plus, which)
				end))
			end
		end
	end
end

-- the mouse wheel and the bar's thumb (board modes); nothing else is connected
function ShopLayout._connectInput(self: any)
	local thumb = self._p["ScrollBar.Thumb"]
	if thumb ~= nil then
		table.insert(self._connections, thumb.InputBegan:Connect(function(input: InputObject)
			local t = input.UserInputType
			if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
				self:Drag("Begin", input.Position.Y)
			end
		end))
	end
	table.insert(self._connections, UserInputService.InputChanged:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseWheel then
			if self:_wheelOk() then
				self:Wheel(if input.Position.Z > 0 then -1 elseif input.Position.Z < 0 then 1 else 0)
			end
		elseif self._drag ~= nil and (t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch) then
			self:Drag("Move", input.Position.Y)
		end
	end))
	table.insert(self._connections, UserInputService.InputEnded:Connect(function(input: InputObject)
		local t = input.UserInputType
		if self._drag ~= nil and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) then
			self:Drag("End")
		end
	end))
end

-- the wheel scrolls the page only while the shop is up, on a board mode, with no pop-up open and no text box typing
function ShopLayout._wheelOk(self: any): boolean
	if self._destroyed or self._G ~= nil then
		return false
	end
	local gui = self.Gui
	if gui ~= nil and gui:IsA("ScreenGui") and not gui.Enabled then
		return false
	end
	if not self.Screen.Visible or not self.Board.Visible then
		return false
	end
	local pop = self._p.Pop
	if pop ~= nil and pop.Visible then
		return false
	end
	local ok, focused = pcall(function(): TextBox?
		return UserInputService:GetFocusedTextBox()
	end)
	return not (ok and focused ~= nil)
end

------------------------------------------------------------------------------------------------------- state readers
function ShopLayout._tenFoot(self: any): boolean
	if self._opts.TenFoot ~= nil then
		return self._opts.TenFoot == true
	end
	local ok, tv = pcall(function(): boolean
		return GuiService:IsTenFootInterface()
	end)
	return ok and tv == true
end

function ShopLayout._insets(self: any): Insets
	local out: { [string]: any } = {}
	local given = self._opts.Insets
	if type(given) == "table" then
		for k, v in given do
			out[k] = v
		end
	end
	if out.TenFoot == nil then
		out.TenFoot = self:_tenFoot()
	end
	return out :: any
end

function ShopLayout._deviceNow(self: any): string
	if self._forcedDevice ~= nil then
		return self._forcedDevice
	end
	local get = self._opts.GetDevice
	if type(get) == "function" then
		local ok, device = pcall(get)
		if ok and type(device) == "string" then
			return ShopLayout.device(device)
		end
	end
	if self._opts.Device ~= nil then
		return ShopLayout.device(self._opts.Device)
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Touch"
	end
	return "MouseKeyboard"
end

-- the band Roblox's top bar keeps, GUI px from the screen's top (0 when ClearTopbar is off)
function ShopLayout._topband(self: any): number
	local on = ShopLayout.ClearTopbar
	local attr = if self.Gui ~= nil then self.Gui:GetAttribute("ClearTopbar") else nil
	if type(attr) == "boolean" then
		on = attr
	end
	if not on then
		return 0
	end
	local given = self._opts.Insets
	if type(given) == "table" and type(given.Top) == "number" then
		return if given.Top > 0 then given.Top + 1 else 0
	end
	local ok, inset = pcall(function(): Vector2
		return (GuiService:GetGuiInset())
	end)
	local bar = if ok and typeof(inset) == "Vector2" and inset.Y > 0 then inset.Y else ShopLayout.Topbar
	return bar + 1 -- 1 px clear of it
end

-- the size the layout fills, GUI px: a preview override, else the Screen's own, the ScreenGui's, the camera's
function ShopLayout._viewport(self: any): Vector2
	local view = self._viewOverride
	if typeof(view) == "Vector2" and view.X > 1 and view.Y > 1 then
		return view
	end
	local own = self.Screen.AbsoluteSize
	if own.X > 1 and own.Y > 1 then
		return own
	end
	local gui = self.Gui
	if gui ~= nil and gui:IsA("GuiBase2d") then
		local size = (gui :: GuiBase2d).AbsoluteSize
		if size.X > 1 and size.Y > 1 then
			return size
		end
	end
	local camera = Workspace.CurrentCamera
	if camera ~= nil and camera.ViewportSize.X > 1 and camera.ViewportSize.Y > 1 then
		return camera.ViewportSize
	end
	return Vector2.new(DW, DH)
end

------------------------------------------------------------------------------------------------------- writers
function ShopLayout._set(self: any, part: GuiObject, position: UDim2, size: UDim2)
	part.Position = position
	part.Size = size
	self._rest[part] = { position, size }
	self._touched[part] = true
end

function ShopLayout._hide(self: any, part: GuiObject?)
	if part ~= nil and part.Visible then
		part.Visible = false
		self._hidden[part] = true
	end
end

-- a FitLine label's box is its BaseSize: UiScreens' UiScale watch re-fits from it on every resize / show
function ShopLayout._fit(self: any, label: Instance, size: UDim2)
	if not label:IsA("TextLabel") then
		return
	end
	label:SetAttribute("BaseSize", size)
	if UiScale ~= nil and type(UiScale.FitLine) == "function" then
		pcall(UiScale.FitLine, label)
	end
end

function ShopLayout._miss(self: any, path: string)
	if table.find(self._missing, path) == nil then
		table.insert(self._missing, path)
	end
end

-- a part inside a card (the binder's clone): remember the box the binder (or the template) gave it the first time the
-- layout writes it, or again whenever it holds something else than the layout's last write (the binder changed it)
function ShopLayout._cardWrite(self: any, part: GuiObject?, position: UDim2, size: UDim2)
	if part == nil then
		return
	end
	local rec = self._cardRec[part]
	local auth = self._cardAuth[part]
	local base = part:GetAttribute("BaseSize")
	if auth ~= nil then
		rec = rec or {}
		rec.BP, rec.BS, rec.BB = auth.Position, auth.Size, auth.BaseSize
		self._cardRec[part] = rec
	elseif rec == nil or part.Position ~= rec.WP or part.Size ~= rec.WS then
		rec = { BP = part.Position, BS = part.Size, BB = if typeof(base) == "UDim2" then base else nil }
		self._cardRec[part] = rec
	end
	part.Position, part.Size = position, size
	rec.WP, rec.WS = position, size
	self._rest[part] = { position, size }
	if part:IsA("TextLabel") and part:GetAttribute("FitLine") == true then
		self:_fit(part, size)
	end
end

-- the base box of a card part (the binder's / the template's), whether or not the layout moved it since
function ShopLayout._cardBase(self: any, part: GuiObject): (UDim2, UDim2)
	local auth = self._cardAuth[part]
	if auth ~= nil then
		return auth.Position, auth.Size
	end
	local rec = self._cardRec[part]
	if rec ~= nil and part.Position == rec.WP and part.Size == rec.WS then
		return rec.BP, rec.BS
	end
	return part.Position, part.Size
end

-- the cards' parts back to the binder's boxes (only where they still hold the layout's last write)
function ShopLayout._cardRestore(self: any)
	for part, rec in self._cardRec do
		if part.Parent ~= nil and part.Position == rec.WP and part.Size == rec.WS then
			part.Position, part.Size = rec.BP, rec.BS
			if part:IsA("TextLabel") and part:GetAttribute("FitLine") == true then
				self:_fit(part, rec.BB or rec.BS)
			end
		end
	end
	table.clear(self._cardRec)
end

-- every part back to the template's own parent / box / ZIndex / Visible; the 16:9 lock back; the runtime parts hidden
function ShopLayout._restore(self: any)
	-- parents first (the sections come back out of the row), then the boxes
	for part in self._touched do
		local rec: Rec? = self._auth[part]
		if rec ~= nil and rec.Parent ~= nil and part.Parent ~= nil and part.Parent ~= rec.Parent then
			part.Parent = rec.Parent
		end
	end
	for part in self._touched do
		local rec: Rec? = self._auth[part]
		if rec ~= nil and part.Parent ~= nil then
			part.Position = rec.Position
			part.Size = rec.Size
			part.ZIndex = rec.ZIndex
			if rec.FitLine then
				self:_fit(part, rec.BaseSize or rec.Size)
			end
		end
	end
	for part in self._hidden do
		local rec: Rec? = self._auth[part]
		if part.Parent ~= nil then
			part.Visible = if rec ~= nil then rec.Visible else true
		end
	end
	table.clear(self._hidden)
	table.clear(self._touched)
	table.clear(self._rest)
	self:_cardRestore()
	if self._aspect ~= nil and self._aspect.Parent ~= self.Board then
		self._aspect.Parent = self.Board
	end
	self._row.Visible = false
	self._edgeL.Visible = false
	self._edgeR.Visible = false
	self._bar.Visible = false
	for area in self._areas do
		area.Visible = false
	end
	if self._glyph ~= nil then
		self._glyph.Visible = false
	end
end

------------------------------------------------------------------------------------------------------- Apply
function ShopLayout.Apply(self: any, forced: string?): string
	if self._destroyed then
		return self._mode
	end
	local view = self:_viewport()
	local device = self:_deviceNow()
	local mode: string? = if forced ~= nil and table.find(ShopLayout.Modes, forced) ~= nil then forced else nil
	if mode == nil then
		local attr = if self.Gui ~= nil then self.Gui:GetAttribute("ForceLayout") else nil
		mode = if type(attr) == "string" and table.find(ShopLayout.Modes, attr) ~= nil then attr else ShopLayout.modeFor(view, device, self:_insets())
	end
	self._view = view
	self._deviceKind = device
	table.clear(self._texts)
	table.clear(self._buttons)
	table.clear(self._missing)
	self:_restore()
	self._mode = mode
	if mode == "Phone" or mode == "Tablet" then
		self:_touch(mode :: string, view)
	else
		self:_board(mode :: string, view)
	end
	self._applied += 1
	self:Step(0)
	return mode :: string
end

-- Board / Wide / Console: the window (x0.92 on a TV); Wide pins Left / Right / the ScrollBar to the screen's edges (D13);
-- the page scrolls (M13)
function ShopLayout._board(self: any, mode: string, view: Vector2)
	local board = self.Board
	self._k, self._G = nil, nil
	self._W, self._H = DW, DH
	self._scroll, self._glide = 0, nil
	-- the frame the 16:9 window fits in (GUI px): the screen (x0.92 on a TV); below Roblox's top bar when the content
	-- would reach under it (the frame's bottom edge stays) (v1's rule)
	local s = if mode == "Console" then ShopLayout.ConsoleScale else 1
	local fx, fw = view.X * (1 - s) / 2, view.X * s
	local fy, fh = view.Y * (1 - s) / 2, view.Y * s
	local px = math.min(fw / DW, fh / DH)
	local band = self:_topband()
	self._band, self._cleared = band, false
	if band > 0 and fy + (fh - DH * px) / 2 + self._contentTop * px < band - 0.5 then
		local bottom = fy + fh
		fy = math.max(fy, band)
		fh = math.max(1, bottom - fy)
		px = math.min(fw / DW, fh / DH)
		self._cleared = true
	end
	self._px = px
	self._boardBox = box(fx + (fw - DW * px) / 2, fy + (fh - DH * px) / 2, DW * px, DH * px)
	if mode == "Console" or self._cleared then
		local p, sz = udims(board.AnchorPoint, box(fx, fy, fw, fh), view.X, view.Y)
		self:_set(board, p, sz)
	end
	-- the page: a 2160-tall canvas (Offset: 2160 x the window's scale), driven by the layout, never by Roblox's wheel
	local page = self.Page
	page.CanvasSize = UDim2.new(1, 0, 0, PH * px)
	page.ScrollingEnabled = false
	self._maxY = PH - DH
	self._sy = math.clamp(self._sy, 0, self._maxY)
	if self._gy ~= nil then
		self._gy.To = math.clamp(self._gy.To, 0, self._maxY)
	end
	if mode == "Wide" then
		local shift = math.max(0, (view.X / (DW * px) - 1) / 2) -- the side margin, in window widths
		for name, sign in { Left = -1, Right = 1, ScrollBar = 1 } do
			local part = self._p[name]
			local r: Rec? = if part ~= nil then self._auth[part] else nil
			if part ~= nil and r ~= nil then
				self:_set(part, r.Position + UDim2.fromScale(sign * shift, 0), r.Size)
			end
		end
	end
	-- the B glyph: on a TV, and whenever a gamepad drives the screen
	local glyph = self._glyph
	if glyph ~= nil then
		local left, back = self._p.Left, self._p["Left.BackBtn"]
		local ld = if left ~= nil then self._design[left] else nil
		local bd = if back ~= nil then self._design[back] else nil
		if ld ~= nil and bd ~= nil then
			local p, sz = udims(glyph.AnchorPoint, box(bd.x + bd.w + 14, bd.y + 20, 44, 44), ld.w, ld.h)
			glyph.Position, glyph.Size = p, sz
		end
		glyph.Visible = mode == "Console" or self._deviceKind == "Gamepad"
	end
	self:_writeY()
end

-- Phone / Tablet (D42): the preview's touchGeom; the five sections move into the Row and every part takes its touch box
function ShopLayout._touch(self: any, mode: string, view: Vector2)
	local k = ShopLayout.canvasK(mode, view) :: number
	local H = if mode == "Phone" then ShopLayout.PhoneCanvasH else ShopLayout.TabletCanvasH
]====]
return "ShopLayoutV2 part 2/4: " .. #v.Value
