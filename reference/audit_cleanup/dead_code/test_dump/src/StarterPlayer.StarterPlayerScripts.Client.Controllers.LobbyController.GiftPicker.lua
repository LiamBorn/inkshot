--!strict
--[[
	GiftPicker — who gets the bundle as a gift (weapon showroom, user request 2026-10-08; PLAN §10, decision S3):
	one panel shared by the bundle card and the showcase HUD (it opens inside whichever screen asked), built in
	code in the designer screens' style (the stats panel's dark gradient, FredokaOne, outlines that UiScale
	scales). Plus the gift toasts.

	  picker:Open(host, bundle)   host = the screen's root frame. Lists the players in this server (headshot,
	                              display name, @name) and finds anyone else by username (Players:
	                              GetUserIdFromNameAsync); SEND GIFT -> @name calls options.Send(userId, name)
	  picker:Result(ok, reason?)  the gift purchase's answer: the sent animation (a gift box drops in, shakes, pops
	                              with confetti) and "Gift sent to @name!", or the reason on the panel
	  picker:Close()  picker:IsOpen()  picker:Select(userId)  picker:Search(text) (yields)  picker:Inspect()
	  picker:ShowReceived(host, { BundleName, FromName }, { Open, Preview })   the recipient's toast: OPEN plays
	                              the box animation, PREVIEW opens the bundle card
	Tweens: the panel slides up (0.3 s Quint Out) while the background dims to 50 %; rows fade in 0.03 s apart;
	the selected row gets a white outline and grows to 1.03.
	Runtime instances only (marked LobbyRuntime), in the screen clones.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Common = require(script.Parent.Common)
local StoreButtons = require(script.Parent.StoreButtons)
local UiFx = require(script.Parent.Parent.Parent.UI.UiFx)

export type Row = { UserId: number, Name: string, DisplayName: string, Tag: string }

export type Options = {
	Send: (userId: number, name: string) -> boolean, -- fires the gift request; false = not sent
	Notice: ((text: string, kind: string?) -> ())?,
	GiftImage: string?, -- the gift icon art (the sent animation's box)
	-- injectable for specs: the players in the server and the username lookup
	ListPlayers: (() -> { Row })?,
	LookUp: ((name: string) -> (number?, string?))?,
	LocalUserId: number?,
}

export type Picker = {
	Open: (self: Picker, host: GuiObject, bundle: { Id: string, DisplayName: string }) -> (),
	Close: (self: Picker) -> (),
	IsOpen: (self: Picker) -> boolean,
	IsSending: (self: Picker) -> boolean,
	Select: (self: Picker, userId: number?) -> (),
	Search: (self: Picker, text: string) -> boolean,
	Result: (self: Picker, ok: boolean, reason: string?) -> (),
	ShowReceived: (self: Picker, host: GuiObject, info: { BundleName: string, FromName: string, AsToken: boolean? }, actions: { Open: () -> (), Preview: () -> () }) -> (),
	PlayGiftBox: (self: Picker, host: GuiObject?, onDone: (() -> ())?) -> (),
	Inspect: (self: Picker) -> { [string]: any },
	Destroy: (self: Picker) -> (),
}

local GiftPicker = {}

GiftPicker.HeadshotUrl = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"
GiftPicker.DefaultGiftImage = "rbxassetid://78677599692313" -- the card's gift icon (Figma ChestSingle GiftBtn)
-- (2026-11-12, audit client_ui_lobby#17) s a send in flight survives a close and reopen (one gift at a time)
GiftPicker.SendHold = 30

local FONT = Common.Font
local OUTLINE = Common.Outline
local PANEL_TOP = Color3.fromRGB(42, 34, 70)
local PANEL_BOTTOM = Color3.fromRGB(21, 16, 41)
local TILE_TOP = Color3.fromRGB(13, 10, 24)
local TILE_BOTTOM = Color3.fromRGB(27, 22, 49)
local CYAN = { Color3.fromRGB(125, 243, 255), Color3.fromRGB(47, 212, 245), Color3.fromRGB(15, 155, 208) }
local LIME = { Color3.fromRGB(200, 251, 74), Color3.fromRGB(174, 238, 34), Color3.fromRGB(111, 191, 10) }
local MUTED = Color3.fromRGB(182, 174, 214)

local function mark(instance: Instance): Instance
	instance:SetAttribute(Common.RuntimeAttribute, true)
	return instance
end

local function frame(name: string, parent: Instance?, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	if props ~= nil then
		for key, value in props do
			(f :: any)[key] = value
		end
	end
	mark(f)
	f.Parent = parent
	return f
end

local function corner(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
end

local function stroke(parent: Instance, base: number, color: Color3?, transparency: number?, border: boolean?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or OUTLINE
	s.Thickness = base
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = if border then Enum.ApplyStrokeMode.Border else Enum.ApplyStrokeMode.Contextual
	s:SetAttribute("BaseThickness", base)
	s.Parent = parent
	return s
end

local function gradient(parent: Instance, colors: { Color3 })
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	if #colors == 3 then
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, colors[1]),
			ColorSequenceKeypoint.new(0.45, colors[2]),
			ColorSequenceKeypoint.new(1, colors[3]),
		})
	else
		g.Color = ColorSequence.new(colors[1], colors[2])
	end
	g.Parent = parent
end

local function hardShadow(parent: Instance, color: Color3, offset: number)
	local ok, shadow = pcall(Instance.new, "UIShadow")
	if not ok or shadow == nil then
		return
	end
	local s = shadow :: any
	pcall(function()
		s.Color = color
		s.Transparency = 0
		s.BlurRadius = UDim.new(0, 0)
		s.Offset = UDim2.fromOffset(0, offset)
		s:SetAttribute("BaseBlur", 0)
		s:SetAttribute("BaseOffset", Vector2.new(0, offset))
		s.ZIndex = -1
	end)
	s.Parent = parent
end

local function text(name: string, parent: Instance, value: string, position: UDim2, size: UDim2, options: { Color: Color3?, Stroke: number?, Align: Enum.TextXAlignment?, Z: number?, Max: number? }?): TextLabel
	local opts = options or {}
	local label = Common.label(parent, {
		Name = name,
		Text = value,
		Position = position,
		Size = size,
		Color = opts.Color,
		Stroke = opts.Stroke or 2,
		Alignment = opts.Align,
		ZIndex = opts.Z or 3,
		MaxTextSize = opts.Max,
	})
	label.Text = value
	if (opts.Stroke or 2) <= 0 then
		local s = label:FindFirstChildOfClass("UIStroke")
		if s ~= nil then
			s:Destroy()
		end
	end
	return label
end

-- A designer-style button: gradient face, rounded, outlined, a hard shadow, an outlined label.
local function button(name: string, parent: Instance, label: string, position: UDim2, size: UDim2, colors: { Color3 }, shadowColor: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.BorderSizePixel = 0
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = position
	b.Size = size
	b.ZIndex = 4
	corner(b, 0.3)
	gradient(b, colors)
	stroke(b, 3, OUTLINE, 0, true)
	hardShadow(b, shadowColor, 4)
	mark(b)
	text("Label", b, label, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.58), { Stroke = 2.5, Z = 5 })
	b.Parent = parent
	return b
end

local function defaultPlayers(): { Row }
	local rows: { Row } = {}
	local me = Players.LocalPlayer
	for _, player in Players:GetPlayers() do
		if player ~= me then
			table.insert(rows, { UserId = player.UserId, Name = player.Name, DisplayName = player.DisplayName, Tag = "IN SERVER" })
		end
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)
	return rows
end

local function defaultLookUp(name: string): (number?, string?)
	local ok, userId = pcall(function(): number
		return Players:GetUserIdFromNameAsync(name)
	end)
	if not ok or type(userId) ~= "number" then
		return nil, nil
	end
	local named, exact = pcall(function(): string
		return Players:GetNameFromUserIdAsync(userId)
	end)
	return userId, if named and type(exact) == "string" then exact else name
end

function GiftPicker.new(options: Options): Picker
	local root: Frame? = nil
	local panel: Frame? = nil
	local dim: Frame? = nil
	local list: ScrollingFrame? = nil
	local status: TextLabel? = nil
	local sendBtn: TextButton? = nil
	local box: TextBox? = nil
	local rows: { Row } = {}
	local rowButtons: { [number]: TextButton } = {}
	local selected: number? = nil
	local sending: { UserId: number, Name: string, At: number? }? = nil
	local bundleInfo: { Id: string, DisplayName: string }? = nil
	local open = false
	local token = 0
	local connections: { RBXScriptConnection | any } = {}
	local rowConnections: { RBXScriptConnection | any } = {} -- (audit client_ui_lobby#18) the rows' clicks, per refill
	local searchToken = 0 -- (audit client_ui_lobby#16) the newest search; older answers are dropped
	local self = {} :: Picker

	local function notice(textValue: string, kind: string?)
		if options.Notice ~= nil then
			options.Notice(textValue, kind)
		end
	end

	local function setStatus(textValue: string, kind: string?)
		local label = status
		if label == nil then
			return
		end
		label.Text = textValue
		label.TextColor3 = if kind == "Error" then Color3.fromRGB(255, 120, 120) elseif kind == "Good" then Common.LobbyInk else MUTED
	end

	local function rowOf(userId: number): Row?
		for _, row in rows do
			if row.UserId == userId then
				return row
			end
		end
		return nil
	end

	local function paintSend()
		local b = sendBtn
		if b == nil then
			return
		end
		local row = if selected ~= nil then rowOf(selected) else nil
		local label = b:FindFirstChild("Label")
		local caption = if sending ~= nil then "SENDING..." elseif row ~= nil then "SEND GIFT → @" .. row.Name else "PICK A PLAYER"
		if label ~= nil and label:IsA("TextLabel") then
			label.Text = caption
		end
		local handle = UiFx.Get(b)
		if handle ~= nil then
			local disabled = row == nil or sending ~= nil
			if handle:IsDisabled() ~= disabled then
				handle:SetDisabled(disabled)
			end
		end
	end

	local function paintSelection()
		for userId, rowButton in rowButtons do
			local on = userId == selected
			local line = rowButton:FindFirstChild("Selection")
			if line ~= nil and line:IsA("UIStroke") then
				UiFx.Tween(line, 0.12, { Transparency = if on then 0 else 1 })
			end
			local scale = rowButton:FindFirstChild("RowScale")
			if scale ~= nil and scale:IsA("UIScale") then
				UiFx.Tween(scale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = if on then 1.03 else 1 })
			end
		end
		paintSend()
	end

	local function addRow(row: Row, index: number, stagger: boolean)
		local holder = list
		if holder == nil then
			return
		end
		local b = Instance.new("TextButton")
		b.Name = "Row" .. row.UserId
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = Color3.new(1, 1, 1)
		b.BorderSizePixel = 0
		b.Size = UDim2.new(0.96, 0, 0, 0)
		b.LayoutOrder = index
		b.ZIndex = 3
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 6.2
		aspect.Parent = b
		b.Size = UDim2.fromScale(0.96, 1)
		corner(b, 0.22)
		gradient(b, { TILE_TOP, TILE_BOTTOM })
		stroke(b, 2.5, OUTLINE, 0, true)
		local selection = stroke(b, 2.5, Color3.new(1, 1, 1), 1, true)
		selection.Name = "Selection"
		local scale = Instance.new("UIScale")
		scale.Name = "RowScale"
		scale.Parent = b
		local shot = Instance.new("ImageLabel")
		shot.Name = "Headshot"
		shot.BackgroundColor3 = Color3.fromRGB(58, 50, 92)
		shot.BorderSizePixel = 0
		shot.AnchorPoint = Vector2.new(0.5, 0.5)
		shot.Position = UDim2.fromScale(0.09, 0.5)
		shot.Size = UDim2.fromScale(0.13, 0.78)
		shot.Image = string.format(GiftPicker.HeadshotUrl, row.UserId)
		shot.ZIndex = 4
		local shotAspect = Instance.new("UIAspectRatioConstraint")
		shotAspect.AspectRatio = 1
		shotAspect.Parent = shot
		corner(shot, 0.5)
		stroke(shot, 2, OUTLINE, 0, true)
		mark(shot)
		shot.Parent = b
		text("DisplayName", b, row.DisplayName, UDim2.fromScale(0.47, 0.36), UDim2.fromScale(0.58, 0.36), { Align = Enum.TextXAlignment.Left, Z = 4 })
		text("Handle", b, "@" .. row.Name, UDim2.fromScale(0.47, 0.7), UDim2.fromScale(0.58, 0.26), { Align = Enum.TextXAlignment.Left, Color = MUTED, Stroke = 0, Z = 4 })
		text("Tag", b, row.Tag, UDim2.fromScale(0.87, 0.5), UDim2.fromScale(0.2, 0.26), { Color = Common.LobbyInk, Stroke = 1.5, Z = 4 })
		mark(b)
		b.Parent = holder
		rowButtons[row.UserId] = b
		local handle = UiFx.Button(b, { HoverScale = 1.02, PressScale = 0.98 })
		table.insert(rowConnections, handle.Activated:Connect(function()
			self:Select(row.UserId)
		end))
		if stagger and not UiFx.IsReducedMotion() then
			-- rows fade in 0.03 s apart
			local labels: { TextLabel } = {}
			for _, child in b:GetDescendants() do
				if child:IsA("TextLabel") then
					table.insert(labels, child)
					child.TextTransparency = 1
				end
			end
			b.BackgroundTransparency = 1
			shot.ImageTransparency = 1
			task.delay(0.12 + (index - 1) * 0.03, function()
				if b.Parent == nil then
					return
				end
				UiFx.Tween(b, 0.18, { BackgroundTransparency = 0 })
				UiFx.Tween(shot, 0.18, { ImageTransparency = 0 })
				for _, label in labels do
					UiFx.Tween(label, 0.18, { TextTransparency = 0 })
				end
			end)
		end
	end

	local function fillRows(stagger: boolean)
		-- (2026-11-12, audit client_ui_lobby#18) the old rows' clicks go with them (they stayed until Destroy)
		for _, connection in rowConnections do
			connection:Disconnect()
		end
		table.clear(rowConnections)
		for _, b in rowButtons do
			b:Destroy()
		end
		table.clear(rowButtons)
		for index, row in rows do
			addRow(row, index, stagger)
		end
		local holder = list
		if holder ~= nil then
			local layout = holder:FindFirstChildOfClass("UIListLayout")
			if layout ~= nil then
				holder.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 8)
			end
		end
		if #rows == 0 then
			setStatus("Nobody else is in this server - find a player by username", nil)
		end
		paintSelection()
	end

	local function build(host: GuiObject)
		if root ~= nil then
			(root :: Frame).Parent = host
			return
		end
		local r = frame("LobbyGiftPicker", host, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 50 })
		local d = frame("Dim", r, {
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 600, 1, 600),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.5,
			ZIndex = 1,
			Active = true,
		})
		local p = frame("Panel", r, {
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromScale(0.36, 0.66),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0,
			ZIndex = 2,
			Active = true,
			SelectionGroup = true,
		})
		local pAspect = Instance.new("UIAspectRatioConstraint")
		pAspect.AspectRatio = 0.86
		pAspect.Parent = p
		corner(p, 0.06)
		gradient(p, { PANEL_TOP, PANEL_BOTTOM })
		stroke(p, 4, OUTLINE, 0, true)
		hardShadow(p, Color3.new(0, 0, 0), 8)
		text("Title", p, "SEND A GIFT", UDim2.fromScale(0.5, 0.075), UDim2.fromScale(0.7, 0.085), { Stroke = 4, Z = 3 })
		text("Bundle", p, "", UDim2.fromScale(0.5, 0.14), UDim2.fromScale(0.7, 0.045), { Color = Color3.fromRGB(255, 214, 64), Stroke = 2, Z = 3 })
		-- close (X)
		local close = Instance.new("TextButton")
		close.Name = "CloseBtn"
		close.Text = "✕"
		close.FontFace = FONT
		close.TextScaled = true
		close.TextColor3 = Color3.new(1, 1, 1)
		close.AutoButtonColor = false
		close.BackgroundColor3 = Color3.new(1, 1, 1)
		close.BorderSizePixel = 0
		close.AnchorPoint = Vector2.new(0.5, 0.5)
		close.Position = UDim2.fromScale(0.93, 0.065)
		close.Size = UDim2.fromScale(0.09, 0.077)
		close.ZIndex = 4
		local closeAspect = Instance.new("UIAspectRatioConstraint")
		closeAspect.AspectRatio = 1
		closeAspect.Parent = close
		corner(close, 0.5)
		gradient(close, { Color3.fromRGB(255, 120, 120), Color3.fromRGB(230, 60, 72), Color3.fromRGB(170, 28, 44) })
		stroke(close, 3, OUTLINE, 0, true)
		local closePad = Instance.new("UIPadding")
		closePad.PaddingTop = UDim.new(0.2, 0)
		closePad.PaddingBottom = UDim.new(0.2, 0)
		closePad.PaddingLeft = UDim.new(0.2, 0)
		closePad.PaddingRight = UDim.new(0.2, 0)
		closePad.Parent = close
		mark(close)
		close.Parent = p
		-- search: a username field and FIND
		local field = frame("Search", p, {
			Position = UDim2.fromScale(0.39, 0.215),
			Size = UDim2.fromScale(0.68, 0.075),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0,
			ZIndex = 3,
		})
		corner(field, 0.3)
		gradient(field, { TILE_TOP, TILE_BOTTOM })
		stroke(field, 2.5, OUTLINE, 0, true)
		local input = Instance.new("TextBox")
		input.Name = "Input"
		input.BackgroundTransparency = 1
		input.BorderSizePixel = 0
		input.AnchorPoint = Vector2.new(0.5, 0.5)
		input.Position = UDim2.fromScale(0.5, 0.5)
		input.Size = UDim2.fromScale(0.9, 0.62)
		input.FontFace = FONT
		input.TextScaled = true
		input.TextColor3 = Color3.new(1, 1, 1)
		input.PlaceholderText = "Find a player by username"
		input.PlaceholderColor3 = MUTED
		input.Text = ""
		input.ClearTextOnFocus = false
		input.TextXAlignment = Enum.TextXAlignment.Left
		input.ZIndex = 4
		mark(input)
		input.Parent = field
		local find = button("FindBtn", p, "FIND", UDim2.fromScale(0.85, 0.215), UDim2.fromScale(0.2, 0.075), LIME, Color3.fromRGB(43, 82, 0))
		-- the player list
		local scroller = Instance.new("ScrollingFrame")
		scroller.Name = "List"
		scroller.BackgroundTransparency = 1
		scroller.BorderSizePixel = 0
		scroller.AnchorPoint = Vector2.new(0.5, 0.5)
		scroller.Position = UDim2.fromScale(0.5, 0.55)
		scroller.Size = UDim2.fromScale(0.9, 0.52)
		scroller.ScrollBarThickness = 6
		scroller.ScrollBarImageColor3 = MUTED
		scroller.CanvasSize = UDim2.new()
		scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroller.ScrollingDirection = Enum.ScrollingDirection.Y
		scroller.ZIndex = 3
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Vertical
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0.012, 0)
		layout.Parent = scroller
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.01, 0)
		pad.Parent = scroller
		mark(scroller)
		scroller.Parent = p
		local line = text("Status", p, "", UDim2.fromScale(0.5, 0.845), UDim2.fromScale(0.86, 0.04), { Color = MUTED, Stroke = 0, Z = 3 })
		local send = button("SendBtn", p, "PICK A PLAYER", UDim2.fromScale(0.5, 0.925), UDim2.fromScale(0.8, 0.09), CYAN, Color3.fromRGB(4, 63, 87))
		root, panel, dim, list, status, sendBtn, box = r, p, d, scroller, line, send, input
		table.insert(connections, UiFx.Button(close, { Sound = UiFx.Sounds.Back }).Activated:Connect(function()
			self:Close()
		end))
		table.insert(connections, UiFx.Button(find).Activated:Connect(function()
			task.spawn(function()
				self:Search(input.Text)
			end)
		end))
		table.insert(connections, input.FocusLost:Connect(function(enterPressed: boolean)
			if enterPressed and input.Text ~= "" then
				task.spawn(function()
					self:Search(input.Text)
				end)
			end
		end))
		table.insert(connections, UiFx.Button(send, { Sound = UiFx.Sounds.Confirm }).Activated:Connect(function()
			local userId = selected
			local row = if userId ~= nil then rowOf(userId) else nil
			local info = bundleInfo
			if row == nil or info == nil or sending ~= nil then
				return
			end
			sending = { UserId = row.UserId, Name = row.Name, At = os.clock() }
			paintSend()
			setStatus("Waiting for the purchase...", nil)
			if not options.Send(row.UserId, row.Name) then
				sending = nil
				paintSend()
				setStatus("", nil)
			end
		end))
		table.insert(connections, d.InputBegan:Connect(function(inputObject: InputObject)
			if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
				if sending == nil then
					self:Close()
				end
			end
		end))
	end

	function self.Open(_self: Picker, host: GuiObject, bundle: { Id: string, DisplayName: string })
		token += 1
		bundleInfo = bundle
		build(host)
		open = true
		-- (2026-11-12, audit client_ui_lobby#17) a send still in flight stays (one gift at a time) unless it is older than
		-- SendHold s (a purchase answer that never came)
		if sending ~= nil and os.clock() - ((sending :: any).At or -math.huge) > GiftPicker.SendHold then
			sending = nil
		end
		local r = root :: Frame
		r.Visible = true
		local title = (panel :: Frame):FindFirstChild("Bundle")
		if title ~= nil and title:IsA("TextLabel") then
			title.Text = string.upper(bundle.DisplayName)
		end
		if box ~= nil then
			(box :: TextBox).Text = ""
		end
		setStatus("", nil)
		rows = if options.ListPlayers ~= nil then options.ListPlayers() else defaultPlayers()
		if selected ~= nil and rowOf(selected) == nil then
			selected = nil
		end
		fillRows(true)
		-- the panel slides up from under the card, the background dims to 50 %
		local p = panel :: Frame
		local d = dim :: Frame
		if UiFx.IsReducedMotion() then
			p.Position = UDim2.fromScale(0.5, 0.52)
			d.BackgroundTransparency = 0.5
		else
			p.Position = UDim2.fromScale(0.5, 1.2)
			d.BackgroundTransparency = 1
			TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.52) }):Play()
			TweenService:Create(d, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.5 }):Play()
		end
		UiFx.PlaySound(UiFx.Sounds.Open)
		local first = next(rowButtons)
		UiFx.Select(if first ~= nil then rowButtons[first] else sendBtn)
	end

	function self.Close(_self: Picker)
		if not open then
			return
		end
		open = false -- (audit client_ui_lobby#17) a send in flight stays: its answer (Result) ends it
		token += 1
		local mine = token
		local r = root
		if r == nil then
			return
		end
		UiFx.PlaySound(UiFx.Sounds.Close)
		-- the gamepad selection leaves with the panel (the room's HUD keeps none of its own)
		local selected = GuiService.SelectedObject
		if selected ~= nil and selected:IsDescendantOf(r) then
			GuiService.SelectedObject = nil
		end
		if UiFx.IsReducedMotion() then
			r.Visible = false
			return
		end
		TweenService:Create(panel :: Frame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5, 1.2) }):Play()
		TweenService:Create(dim :: Frame, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		task.delay(0.22, function()
			if token == mine and not open then
				r.Visible = false
			end
		end)
	end

	function self.IsOpen(_self: Picker): boolean
		return open
	end

	function self.IsSending(_self: Picker): boolean
		return sending ~= nil
	end

	function self.Select(_self: Picker, userId: number?)
		if sending ~= nil then
			return
		end
		selected = userId
		paintSelection()
	end

	-- Finds a player by username and puts them first (selected). True when found.
	function self.Search(_self: Picker, query: string): boolean
		local name = string.gsub(string.gsub(query, "^%s*@?", ""), "%s+$", "")
		if name == "" then
			return false
		end
		searchToken += 1
		local mine = searchToken
		setStatus("Looking for @" .. name .. "...", nil)
		local lookUp = options.LookUp or defaultLookUp
		local userId, exact = lookUp(name)
		-- (2026-11-12, audit client_ui_lobby#16) a newer search (or a close) took over: this answer is dropped (a slow
		-- answer for "alice" used to select alice after a search for "bob": a paid gift's recipient)
		if not open or mine ~= searchToken then
			return false
		end
		if userId == nil then
			setStatus("No player called @" .. name, "Error")
			UiFx.PlaySound(UiFx.Sounds.Error)
			return false
		end
		local me = options.LocalUserId or (if Players.LocalPlayer ~= nil then Players.LocalPlayer.UserId else nil)
		if userId == me then
			setStatus("That's you - pick someone else", "Error")
			return false
		end
		local found = rowOf(userId)
		if found == nil then
			table.insert(rows, 1, { UserId = userId, Name = exact or name, DisplayName = exact or name, Tag = "FOUND" })
			fillRows(false)
		end
		setStatus("", nil)
		self:Select(userId)
		return true
	end

	-- A gift box drops into the centre (Bounce Out 0.5 s), shakes twice, pops with confetti.
	function self.PlayGiftBox(_self: Picker, host: GuiObject?, onDone: (() -> ())?)
		local target = host or (if root ~= nil then (root :: Frame).Parent else nil)
		if target == nil or not target:IsA("GuiObject") then
			if onDone ~= nil then
				onDone()
			end
			return
		end
		local gift = Instance.new("ImageLabel")
		gift.Name = "LobbyGiftBox"
		gift.BackgroundTransparency = 1
		gift.BorderSizePixel = 0
		gift.AnchorPoint = Vector2.new(0.5, 0.5)
		gift.Position = UDim2.fromScale(0.5, -0.2)
		gift.Size = UDim2.fromScale(0.16, 0.16)
		gift.Image = options.GiftImage or GiftPicker.DefaultGiftImage
		gift.ScaleType = Enum.ScaleType.Fit
		gift.ZIndex = 62
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.Parent = gift
		local scale = Instance.new("UIScale")
		scale.Parent = gift
		mark(gift)
		gift.Parent = target
		task.spawn(function()
			if UiFx.IsReducedMotion() then
				gift.Position = UDim2.fromScale(0.5, 0.45)
				task.wait(0.4)
			else
				local drop = TweenService:Create(gift, TweenInfo.new(0.5, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.45) })
				drop:Play()
				drop.Completed:Wait()
				for _, angle in { -12, 12, -10, 10, 0 } do
					local shakeTween = TweenService:Create(gift, TweenInfo.new(0.06, Enum.EasingStyle.Sine), { Rotation = angle })
					shakeTween:Play()
					shakeTween.Completed:Wait()
				end
				local pop = TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.35 })
				pop:Play()
				pop.Completed:Wait()
			end
			StoreButtons.Burst(target :: GuiObject, gift.AbsolutePosition + gift.AbsoluteSize / 2, Color3.fromRGB(125, 243, 255))
			UiFx.PlaySound(UiFx.Sounds.Confirm)
			local fade = TweenService:Create(gift, TweenInfo.new(0.25), { ImageTransparency = 1 })
			TweenService:Create(scale, TweenInfo.new(0.25), { Scale = 0.2 }):Play()
			fade:Play()
			fade.Completed:Wait()
			gift:Destroy()
			if onDone ~= nil then
				onDone()
			end
		end)
	end

	function self.Result(_self: Picker, ok: boolean, reason: string?)
		local sent = sending
		sending = nil
		if ok then
			local host = if root ~= nil then (root :: Frame).Parent else nil
			self:Close()
			local name = if sent ~= nil then sent.Name else "your friend"
			self:PlayGiftBox(if host ~= nil and host:IsA("GuiObject") then host else nil, function()
				notice("Gift sent to @" .. name .. "!", "Good")
			end)
			return
		end
		paintSend()
		if reason == "Cancelled" then
			setStatus("", nil)
			return
		end
		local message = StoreButtons.reasonText(reason) or "The gift didn't go through, you weren't charged"
		setStatus(message, "Error")
		UiFx.PlaySound(UiFx.Sounds.Error)
	end

	-- The recipient's toast: "@buyer sent you TEST BUNDLE!" with OPEN and PREVIEW.
	function self.ShowReceived(_self: Picker, host: GuiObject, info: { BundleName: string, FromName: string, AsToken: boolean? }, actions: { Open: () -> (), Preview: () -> () })
		local old = host:FindFirstChild("LobbyGiftToast")
		if old ~= nil then
			old:Destroy()
		end
		local toast = frame("LobbyGiftToast", host, {
			Position = UDim2.fromScale(0.5, -0.12),
			Size = UDim2.fromScale(0.4, 0.13),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0,
			ZIndex = 55,
			Active = true,
		})
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 5.4
		aspect.Parent = toast
		corner(toast, 0.2)
		gradient(toast, { PANEL_TOP, PANEL_BOTTOM })
		stroke(toast, 4, OUTLINE, 0, true)
		hardShadow(toast, Color3.new(0, 0, 0), 6)
		local icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.08, 0.5)
		icon.Size = UDim2.fromScale(0.13, 0.7)
		icon.Image = options.GiftImage or GiftPicker.DefaultGiftImage
		icon.ScaleType = Enum.ScaleType.Fit
		icon.ZIndex = 56
		mark(icon)
		icon.Parent = toast
		-- AsToken: they owned it already, so it became a gift for them to send on
		local message = "@" .. info.FromName .. " sent you " .. string.upper(info.BundleName) .. (if info.AsToken then " - yours to gift on!" else "!")
		text("Message", toast, message, UDim2.fromScale(0.47, 0.3), UDim2.fromScale(0.62, 0.3), { Stroke = 2.5, Z = 56 })
		local openBtn = button("OpenBtn", toast, "OPEN", UDim2.fromScale(0.3, 0.7), UDim2.fromScale(0.26, 0.36), LIME, Color3.fromRGB(43, 82, 0))
		local previewBtn = button("PreviewBtn", toast, "PREVIEW", UDim2.fromScale(0.62, 0.7), UDim2.fromScale(0.3, 0.36), CYAN, Color3.fromRGB(4, 63, 87))
		local closeAt = os.clock() + 14
		local function dismiss()
			closeAt = -1
			if toast.Parent == nil then
				return
			end
			local away = TweenService:Create(toast, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5, -0.12) })
			away:Play()
			away.Completed:Once(function()
				toast:Destroy()
			end)
		end
		UiFx.Button(openBtn).Activated:Connect(function()
			dismiss()
			actions.Open()
		end)
		UiFx.Button(previewBtn).Activated:Connect(function()
			dismiss()
			actions.Preview()
		end)
		TweenService:Create(toast, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.12) }):Play()
		UiFx.PlaySound(UiFx.Sounds.Open)
		task.delay(14, function()
			if closeAt > 0 and os.clock() >= closeAt - 0.05 then
				dismiss()
			end
		end)
	end

	function self.Inspect(_self: Picker): { [string]: any }
		local names: { string } = {}
		for _, row in rows do
			table.insert(names, row.Name)
		end
		local send = sendBtn
		local label = if send ~= nil then send:FindFirstChild("Label") else nil
		return {
			Open = open,
			Rows = names,
			Selected = selected,
			Sending = sending ~= nil,
			Send = if label ~= nil and label:IsA("TextLabel") then label.Text else nil,
			Status = if status ~= nil then (status :: TextLabel).Text else nil,
			Parent = if root ~= nil and (root :: Frame).Parent ~= nil then ((root :: Frame).Parent :: Instance):GetFullName() else nil,
		}
	end

	function self.Destroy(_self: Picker)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for _, connection in rowConnections do
			connection:Disconnect()
		end
		table.clear(rowConnections)
		if root ~= nil then
			(root :: Frame):Destroy()
			root = nil
		end
	end

	return self
end

return GiftPicker
