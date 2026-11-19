--!strict
--[[
	Kit — the menus' code-built UI components (no image assets): scaled canvases, display titles,
	panels, chunky buttons, setting rows (slider / toggle / choice), key caps and progress bars.

	Every interactive element is a real GuiButton (Selectable) so mouse, touch and gamepad GUI
	selection all work; the Roblox selection highlight is replaced by our own focus look (white
	plate, dark text, slight scale-up), shared by hover and gamepad / keyboard selection. Tilted
	INKWAVE cards rotate only their background plate, so icons and text stay upright (clipped
	pictograms need unrotated ancestors). Sizes are design pixels (the canvas UIScale maps them).
]]

local GuiService = game:GetService("GuiService")

local Create = require(script.Parent.Parent.UI.Create)
local Layout = require(script.Parent.Parent.Layout)
local MenuIcons = require(script.Parent.MenuIcons)
local MenuTheme = require(script.Parent.MenuTheme)

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font
local SIZE = MenuTheme.Size

export type Variant = "Menu" | "Primary" | "Ghost" | "Chip" | "Danger" | "Card" | "Tab"

export type ButtonSpec = {
	Name: string,
	Text: string?,
	Sub: string?,
	Icon: string?,
	Variant: Variant?,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Tilt: number?,
	TextSize: number?,
	LayoutOrder: number?,
	Parent: Instance,
	OnActivate: (() -> ())?,
	OnFocus: (() -> ())?,
	Accent: Color3?,
}

export type Button = {
	Root: TextButton,
	Plate: Frame,
	Content: Frame,
	Label: TextLabel?,
	SubLabel: TextLabel?,
	Icon: Frame?,
	Badge: TextLabel?,
	Variant: Variant,
	SetText: (self: Button, text: string) -> (),
	SetSub: (self: Button, text: string) -> (),
	SetIcon: (self: Button, name: string) -> (),
	SetEnabled: (self: Button, enabled: boolean) -> (),
	SetActive: (self: Button, active: boolean) -> (),
	SetAccent: (self: Button, color: Color3?) -> (),
	SetBadge: (self: Button, text: string?, color: Color3?) -> (),
	IsFocused: (self: Button) -> boolean,
	Refresh: (self: Button) -> (),
	Destroy: (self: Button) -> (),
	_hover: boolean,
	_selected: boolean,
	_enabled: boolean,
	_active: boolean,
	_accent: Color3?,
	_scale: UIScale,
	_stroke: UIStroke,
	_iconName: string?,
	_onFocus: (() -> ())?,
}

export type CanvasHandle = {
	Gui: ScreenGui,
	Canvas: Frame,
	Scale: UIScale,
	Size: Vector2, -- design px
	Factor: number,
	Compact: boolean,
	Touch: boolean,
	SetTouch: (self: CanvasHandle, touch: boolean) -> (),
	-- Studio preview: lay out for a centred `size` rectangle (phone viewports on a desktop).
	SetOverride: (self: CanvasHandle, size: Vector2?) -> (),
	OnLayout: (self: CanvasHandle, callback: (size: Vector2, compact: boolean) -> ()) -> (),
	Relayout: (self: CanvasHandle) -> (),
	Destroy: (self: CanvasHandle) -> (),
	_callbacks: { (Vector2, boolean) -> () },
	_connection: RBXScriptConnection?,
	_override: Vector2?,
}

local Kit = {}

Kit.Color = COLOR
Kit.Font = FONT
Kit.Size = SIZE

-- Called with a cue name ("Hover", "Select", "Back", "Toggle", "Error", ...); set by the menu.
local soundHook: ((cue: string) -> ())? = nil
-- Programmatic selection (Kit.select) does not play the hover cue until this clock time.
local quietSelectionUntil = -math.huge

function Kit.setSoundHook(hook: ((cue: string) -> ())?)
	soundHook = hook
end

function Kit.cue(name: string)
	local hook = soundHook
	if hook ~= nil then
		task.spawn(hook, name)
	end
end

------------------------------------------------------------------------------------------------
-- Canvas: a ScreenGui with a design-pixel canvas scaled like the HUD
------------------------------------------------------------------------------------------------

function Kit.canvas(parent: Instance, name: string, displayOrder: number, insets: Enum.ScreenInsets): CanvasHandle
	local gui: ScreenGui = Create.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		DisplayOrder = displayOrder,
		IgnoreGuiInset = insets == Enum.ScreenInsets.None,
		ScreenInsets = insets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = true,
		Parent = parent,
	})
	local canvas = Create.frame({ Name = "Canvas", Size = UDim2.fromOffset(1920, 1080), Parent = gui })
	local scale: UIScale = Create.new("UIScale", { Parent = canvas })
	local handle: CanvasHandle
	handle = {
		Gui = gui,
		Canvas = canvas,
		Scale = scale,
		Size = Vector2.new(1920, 1080),
		Factor = 1,
		Compact = false,
		Touch = false,
		SetTouch = function(self: CanvasHandle, touch: boolean)
			if self.Touch ~= touch then
				self.Touch = touch
				self:Relayout()
			end
		end,
		SetOverride = function(self: CanvasHandle, size: Vector2?)
			self._override = size
			self:Relayout()
		end,
		OnLayout = function(self: CanvasHandle, callback: (Vector2, boolean) -> ())
			table.insert(self._callbacks, callback)
			callback(self.Size, self.Compact)
		end,
		Relayout = function(self: CanvasHandle)
			local override = self._override
			local absolute = if override ~= nil then override else self.Gui.AbsoluteSize
			if absolute.X <= 0 or absolute.Y <= 0 then
				absolute = Vector2.new(1920, 1080)
			end
			local factor = Layout.computeScale(absolute, self.Touch)
			local size = Layout.canvasSize(absolute, factor)
			self.Factor = factor
			self.Size = size
			self.Compact = Layout.isCompact(size, self.Touch)
			self.Scale.Scale = factor
			self.Canvas.Size = UDim2.fromOffset(size.X, size.Y)
			self.Canvas.AnchorPoint = if override ~= nil then Vector2.new(0.5, 0.5) else Vector2.zero
			self.Canvas.Position = if override ~= nil then UDim2.fromScale(0.5, 0.5) else UDim2.fromScale(0, 0)
			self.Canvas.ClipsDescendants = override ~= nil
			local compact = self.Compact
			for _, callback in self._callbacks do
				local ok, problem = pcall(function(): string?
					callback(size, compact)
					return nil
				end)
				if not ok then
					warn("[Menus] layout callback failed: " .. tostring(problem))
				end
			end
		end,
		Destroy = function(self: CanvasHandle)
			local connection = self._connection
			self._connection = nil
			if connection ~= nil then
				connection:Disconnect()
			end
			self.Gui:Destroy()
		end,
		_callbacks = {},
		_connection = nil,
		_override = nil,
	}
	handle._connection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		handle:Relayout()
	end)
	handle:Relayout()
	return handle
end

------------------------------------------------------------------------------------------------
-- Text
------------------------------------------------------------------------------------------------

-- Chunky display text: Fredoka One with a dark outline (the INKWAVE "iw-display" look).
function Kit.display(props: Create.Props): TextLabel
	local label = Create.label(props)
	label.FontFace = FONT.Display
	local stroke = Create.stroke(math.max(2, math.floor(label.TextSize / 14)), COLOR.Outline, 0)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	return label
end

--[[
	A screen title: display text with an outline and a drop shadow, authored at <= 100 px and scaled
	with a UIScale above that (TextSize is capped at 100 by the engine).
]]
function Kit.title(parent: Instance, text: string, size: number, props: Create.Props?): Frame
	local authored = math.min(size, 100)
	local holder = Create.frame({ Name = "Title", Size = UDim2.fromOffset(1200, authored + 16), Parent = parent })
	if props ~= nil then
		for key, value in props do
			(holder :: any)[key] = value
		end
	end
	local shadow = Create.label({
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, math.floor(authored * 0.08)),
		FontFace = FONT.Display,
		TextSize = authored,
		TextColor3 = COLOR.Outline,
		TextTransparency = 0.2,
		Text = text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = holder,
	})
	local shadowStroke = Create.stroke(math.max(3, math.floor(authored / 10)), COLOR.Outline, 0.2)
	shadowStroke.Parent = shadow
	local label = Kit.display({
		Name = "Text",
		Size = UDim2.fromScale(1, 1),
		TextSize = authored,
		Text = text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = holder,
	})
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		Create.setStrokeThickness(stroke, math.max(3, math.floor(authored / 10)))
	end
	if size > 100 then
		Create.new("UIScale", { Scale = size / 100, Parent = holder })
	end
	return holder
end

function Kit.setTitleText(holder: Frame, text: string)
	for _, child in holder:GetChildren() do
		if child:IsA("TextLabel") then
			child.Text = text
		end
	end
end

function Kit.body(props: Create.Props): TextLabel
	local label = Create.label(props)
	if props.FontFace == nil then
		label.FontFace = FONT.Body
	end
	if props.TextSize == nil then
		label.TextSize = SIZE.Body
	end
	return label
end

------------------------------------------------------------------------------------------------
-- Panels, key caps, bars
------------------------------------------------------------------------------------------------

function Kit.panel(props: Create.Props, radius: number?): Frame
	local panel = Create.box(COLOR.Ink, props)
	if props.BackgroundTransparency == nil then
		panel.BackgroundTransparency = 0.06
	end
	Create.corner(radius or SIZE.Corner).Parent = panel
	Create.stroke(SIZE.Stroke, COLOR.InkLine, 0.2).Parent = panel
	return panel
end

-- A small key cap ("ENTER", "A", "LB"); hidden when `text` is empty (touch).
function Kit.keycap(parent: Instance, text: string, height: number?): Frame
	local h = height or 34
	local cap = Create.box(COLOR.White, {
		Name = "KeyCap",
		Size = UDim2.fromOffset(h, h),
		AutomaticSize = Enum.AutomaticSize.X,
		Visible = text ~= "",
		Parent = parent,
	})
	Create.corner(math.floor(h * 0.28)).Parent = cap
	Create.new("UIPadding", {
		PaddingLeft = UDim.new(0, math.floor(h * 0.28)),
		PaddingRight = UDim.new(0, math.floor(h * 0.28)),
		Parent = cap,
	})
	Create.label({
		Name = "Text",
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		FontFace = FONT.BodyHeavy,
		TextSize = math.floor(h * 0.56),
		TextColor3 = COLOR.Ink,
		Text = text,
		Parent = cap,
	})
	return cap
end

function Kit.setKeycap(cap: Frame, text: string)
	cap.Visible = text ~= ""
	local label = cap:FindFirstChild("Text")
	if label ~= nil and label:IsA("TextLabel") then
		label.Text = text
	end
end

--[[
	A horizontal row of hints: { { Key = "ENTER", Text = "Select" }, ... } laid out right-to-left
	from the parent's right edge. Returns the row frame (rebuild it to change the hints).
]]
function Kit.hints(parent: Instance, hints: { { Key: string, Text: string } }, props: Create.Props?): Frame
	local row = Create.frame({
		Name = "Hints",
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(900, 40),
		Parent = parent,
	})
	if props ~= nil then
		for key, value in props do
			(row :: any)[key] = value
		end
	end
	Create.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})
	for index, hint in hints do
		if hint.Key ~= "" then
			local cap = Kit.keycap(row, hint.Key, 34)
			cap.LayoutOrder = index * 2
		end
		local label = Create.label({
			Name = "Hint" .. index,
			Size = UDim2.fromOffset(0, 34),
			AutomaticSize = Enum.AutomaticSize.X,
			FontFace = FONT.Body,
			TextSize = 22,
			TextColor3 = COLOR.White,
			Text = hint.Text,
			LayoutOrder = index * 2 + 1,
			Parent = row,
		})
		if index < #hints then
			Create.new("UIPadding", { PaddingRight = UDim.new(0, 14), Parent = label })
		end
	end
	return row
end

-- A rounded bar with a fill (0..1). Returns the track and the fill frame.
function Kit.bar(parent: Instance, props: Create.Props, color: Color3): (Frame, Frame)
	local track = Create.box(COLOR.InkSoft, props)
	track.Parent = parent
	Create.corner().Parent = track
	local fill = Create.box(color, { Name = "Fill", Size = UDim2.fromScale(0, 1), Parent = track })
	Create.corner().Parent = fill
	return track, fill
end

function Kit.setBar(fill: Frame, fraction: number)
	local t = math.clamp(if fraction == fraction then fraction else 0, 0, 1)
	fill.Size = UDim2.fromScale(t, 1)
	fill.Visible = t > 0.001
end

------------------------------------------------------------------------------------------------
-- Buttons
------------------------------------------------------------------------------------------------

-- Activation callbacks by button root (weak keys): keyboard Enter and dev automation press the
-- selected / named button through the same code path as a click.
local activators: { [GuiObject]: () -> () } = setmetatable({}, { __mode = "k" }) :: any

-- Activates a Kit button (as if clicked). Returns false for objects that are not Kit buttons.
function Kit.activate(object: GuiObject?): boolean
	if object == nil then
		return false
	end
	local activate = activators[object]
	if activate == nil then
		return false
	end
	activate()
	return true
end

-- (2026-10-10, additive) Makes `fn` the keyboard Enter / Kit.activate action of a button Kit did not build
-- (a designer screen's: Screens/SettingsDesigner); nil removes it.
function Kit.bindActivate(object: GuiObject, fn: (() -> ())?)
	activators[object] = fn
end

-- An invisible selection image so GuiService's default highlight never shows (we draw focus).
local function blankSelection(): Frame
	return Create.frame({ Name = "NoSelectionImage", Size = UDim2.fromScale(0, 0) })
end

local function paint(button: Button)
	local focused = button._hover or button._selected
	local variant = button.Variant
	local enabled = button._enabled
	local active = button._active
	local accent = button._accent or COLOR.Accent
	local fill: Color3 = COLOR.Ink
	local fillTransparency = 0.04
	local text: Color3 = COLOR.White
	local strokeColor: Color3 = COLOR.InkLine
	local strokeTransparency = 0.15
	local strokeThickness = SIZE.Stroke
	if variant == "Primary" then
		fill = accent
		text = COLOR.Ink
		strokeColor = COLOR.Outline
		strokeTransparency = 0
		strokeThickness = 4
	elseif variant == "Danger" then
		fill = COLOR.Danger
		text = COLOR.White
		strokeColor = COLOR.Outline
		strokeTransparency = 0
	elseif variant == "Ghost" then
		fillTransparency = 0.35
	elseif variant == "Tab" then
		fillTransparency = if active then 0 else 0.3
		fill = if active then COLOR.InkSoft else COLOR.Ink
		strokeColor = if active then accent else COLOR.InkLine
		strokeTransparency = if active then 0 else 0.4
	elseif variant == "Card" then
		strokeColor = if active then accent else COLOR.InkLine
		strokeTransparency = if active then 0 else 0.2
		strokeThickness = if active then 5 else SIZE.Stroke
	end
	if active and (variant == "Menu" or variant == "Chip") then
		strokeColor = accent
		strokeTransparency = 0
	end
	if focused and enabled then
		if variant == "Card" then
			strokeColor = COLOR.White
			strokeTransparency = 0
			strokeThickness = SIZE.FocusStroke
		else
			fill = COLOR.White
			fillTransparency = 0
			text = COLOR.Ink
			strokeColor = COLOR.Outline
			strokeTransparency = 0
			strokeThickness = 4
		end
	elseif focused then
		strokeColor = COLOR.White
		strokeTransparency = 0.3
	end
	local plate = button.Plate
	plate.BackgroundColor3 = fill
	plate.BackgroundTransparency = fillTransparency
	button._stroke.Color = strokeColor
	button._stroke.Transparency = strokeTransparency
	Create.setStrokeThickness(button._stroke, strokeThickness)
	local contentTransparency = if enabled then 0 else 0.45
	local label = button.Label
	if label ~= nil then
		label.TextColor3 = text
		label.TextTransparency = contentTransparency
	end
	local sub = button.SubLabel
	if sub ~= nil then
		sub.TextColor3 = if text == COLOR.White then COLOR.Muted else COLOR.InkSoft
		sub.TextTransparency = contentTransparency
	end
	local icon = button.Icon
	if icon ~= nil then
		MenuIcons.recolor(icon, text, fill)
	end
	local target = if focused and enabled then SIZE.FocusScale else 1
	button._scale.Scale = target
end

local function makeButton(spec: ButtonSpec): Button
	local variant: Variant = spec.Variant or "Menu"
	local root: TextButton = Create.button({
		Name = spec.Name,
		Size = spec.Size,
		Position = spec.Position or UDim2.fromOffset(0, 0),
		AnchorPoint = spec.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Selectable = true,
		LayoutOrder = spec.LayoutOrder or 0,
		SelectionImageObject = blankSelection(),
		Parent = spec.Parent,
	})
	local scale: UIScale = Create.new("UIScale", { Parent = root })
	local radius = if variant == "Chip" or variant == "Tab" then 999 else SIZE.Corner
	local plate = Create.box(COLOR.Ink, {
		Name = "Plate",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Rotation = spec.Tilt or 0,
		ZIndex = 1,
		Parent = root,
	})
	if radius >= 999 then
		Create.corner().Parent = plate
	else
		Create.corner(radius).Parent = plate
	end
	local stroke = Create.stroke(SIZE.Stroke, COLOR.InkLine, 0.15)
	stroke.Parent = plate
	local content = Create.frame({ Name = "Content", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = root })

	local height = spec.Size.Y.Offset
	local textSize = spec.TextSize or (if variant == "Chip" or variant == "Tab" then 22 elseif height >= 100 then 46 else 36)
	local left = 26
	local icon: Frame? = nil
	if spec.Icon ~= nil and spec.Icon ~= "" and variant ~= "Card" then
		local iconSize = math.floor(math.min(height * 0.5, 56))
		icon = MenuIcons.create(content, spec.Icon, COLOR.White, COLOR.Ink, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, left, 0.5, 0),
			Size = UDim2.fromOffset(iconSize, iconSize),
			ZIndex = 3,
		})
		left += iconSize + 18
	end
	local label: TextLabel? = nil
	local subLabel: TextLabel? = nil
	if spec.Text ~= nil and variant ~= "Card" then
		local hasSub = spec.Sub ~= nil and spec.Sub ~= ""
		local centered = variant == "Chip" or variant == "Tab" or (icon == nil and variant ~= "Menu")
		label = Create.label({
			Name = "Label",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = if centered then UDim2.new(0, 12, if hasSub then 0.36 else 0.5, 0) else UDim2.new(0, left, if hasSub then 0.36 else 0.5, -1),
			Size = if centered then UDim2.new(1, -24, 0, textSize + 8) else UDim2.new(1, -left - 20, 0, textSize + 8),
			FontFace = if variant == "Chip" or variant == "Tab" then FONT.BodyHeavy else FONT.Display,
			TextSize = textSize,
			Text = spec.Text,
			TextXAlignment = if centered then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
			Parent = content,
		})
		if hasSub then
			subLabel = Create.label({
				Name = "Sub",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = if centered then UDim2.new(0, 12, 0.72, 0) else UDim2.new(0, left, 0.72, 0),
				Size = if centered then UDim2.new(1, -24, 0, 26) else UDim2.new(1, -left - 20, 0, 26),
				FontFace = FONT.Body,
				TextSize = 20,
				Text = spec.Sub or "",
				TextXAlignment = if centered then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 3,
				Parent = content,
			})
		end
	end

	local button: Button
	button = {
		Root = root,
		Plate = plate,
		Content = content,
		Label = label,
		SubLabel = subLabel,
		Icon = icon,
		Badge = nil,
		Variant = variant,
		SetText = function(self: Button, newText: string)
			if self.Label ~= nil then
				self.Label.Text = newText
			end
		end,
		SetSub = function(self: Button, newText: string)
			if self.SubLabel ~= nil then
				self.SubLabel.Text = newText
			end
		end,
		SetIcon = function(self: Button, name: string)
			local current = self.Icon
			if current ~= nil and self._iconName ~= name then
				self._iconName = name
				MenuIcons.set(current, name, COLOR.White, COLOR.Ink)
				paint(self)
			end
		end,
		SetEnabled = function(self: Button, enabled: boolean)
			if self._enabled ~= enabled then
				self._enabled = enabled
				paint(self)
			end
		end,
		SetActive = function(self: Button, isActive: boolean)
			if self._active ~= isActive then
				self._active = isActive
				paint(self)
			end
		end,
		SetAccent = function(self: Button, color: Color3?)
			self._accent = color
			paint(self)
		end,
		SetBadge = function(self: Button, badgeText: string?, color: Color3?)
			local badge = self.Badge
			if badgeText == nil or badgeText == "" then
				if badge ~= nil then
					badge.Visible = false
				end
				return
			end
			if badge == nil then
				local created = Create.label({
					Name = "Badge",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -10, 0, -12),
					Size = UDim2.fromOffset(0, 30),
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundTransparency = 0,
					BackgroundColor3 = COLOR.Accent2,
					FontFace = FONT.BodyHeavy,
					TextSize = 18,
					TextColor3 = COLOR.White,
					Rotation = 4,
					ZIndex = 6,
					Parent = self.Root,
				})
				Create.corner(10).Parent = created
				Create.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = created })
				Create.stroke(3, COLOR.Outline, 0).Parent = created
				badge = created
				self.Badge = created
			end
			local shown = badge :: TextLabel
			shown.Text = badgeText
			shown.BackgroundColor3 = color or COLOR.Accent2
			shown.Visible = true
		end,
		IsFocused = function(self: Button): boolean
			return self._hover or self._selected
		end,
		Refresh = function(self: Button)
			paint(self)
		end,
		Destroy = function(self: Button)
			Kit.bindActivate(self.Root, nil) -- (2026-11-12, audit client_ui_hud#38) Kit.activate's entry holds this root: drop it
			self.Root:Destroy()
		end,
		_hover = false,
		_selected = false,
		_enabled = true,
		_active = false,
		_accent = spec.Accent,
		_scale = scale,
		_stroke = stroke,
		_iconName = spec.Icon,
		_onFocus = spec.OnFocus,
	}

	root.MouseEnter:Connect(function()
		button._hover = true
		paint(button)
		Kit.cue("Hover")
		local onFocus = button._onFocus
		if onFocus ~= nil then
			onFocus()
		end
	end)
	root.MouseLeave:Connect(function()
		button._hover = false
		paint(button)
	end)
	root.SelectionGained:Connect(function()
		button._selected = true
		paint(button)
		-- Navigation ticks, but not when the menu itself moved the focus (screen changes).
		if os.clock() > quietSelectionUntil then
			Kit.cue("Hover")
		end
		local onFocus = button._onFocus
		if onFocus ~= nil then
			onFocus()
		end
	end)
	root.SelectionLost:Connect(function()
		button._selected = false
		paint(button)
	end)
	local onActivate = spec.OnActivate
	local function activate()
		button._scale.Scale = 0.96
		task.delay(0.08, function()
			if root.Parent ~= nil then
				paint(button)
			end
		end)
		if onActivate ~= nil then
			onActivate()
		end
	end
	root.Activated:Connect(activate)
	activators[root] = activate
	paint(button)
	return button
end

function Kit.button(spec: ButtonSpec): Button
	return makeButton(spec)
end

------------------------------------------------------------------------------------------------
-- Focus helpers (gamepad / keyboard GUI selection)
------------------------------------------------------------------------------------------------

-- Selects `object` for gamepad / keyboard navigation (nil clears). Silent (no hover cue).
function Kit.select(object: GuiObject?)
	if GuiService.SelectedObject ~= object then
		quietSelectionUntil = os.clock() + 0.05
		GuiService.SelectedObject = object
	end
end

-- Moves the focus like a player would (with the hover cue): keyboard navigation.
function Kit.navigateTo(object: GuiObject?)
	if GuiService.SelectedObject ~= object then
		GuiService.SelectedObject = object
	end
end

-- True when `object` is on screen: visible through every ancestor up to its ScreenGui.
function Kit.isShown(object: GuiObject?): boolean
	if object == nil or object.Parent == nil then
		return false
	end
	local current: Instance? = object
	while current ~= nil do
		if current:IsA("GuiObject") then
			if not current.Visible then
				return false
			end
		elseif current:IsA("LayerCollector") then
			return current.Enabled
		end
		current = current.Parent
	end
	return false
end

-- Links a list of selectable objects vertically (or horizontally) with wrap-around.
function Kit.chain(objects: { GuiObject }, horizontal: boolean?, wrap: boolean?)
	local count = #objects
	for index, object in objects do
		local previous = objects[index - 1] or (if wrap then objects[count] else nil)
		local nextObject = objects[index + 1] or (if wrap then objects[1] else nil)
		-- nil clears a link (the engine accepts it; the type definitions do not say so).
		if horizontal then
			object.NextSelectionLeft = previous :: any
			object.NextSelectionRight = nextObject :: any
		else
			object.NextSelectionUp = previous :: any
			object.NextSelectionDown = nextObject :: any
		end
	end
end

return Kit
