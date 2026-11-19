--!strict
--[[
	TouchView — draws the touch controls from a TouchLayout and a per-frame render state. Presentation
	only: it never decides anything and never receives input (every object is non-Active, so touches
	on it still reach UserInputService unprocessed and the router hit-tests them itself).

	Elements: the move stick (faint resting hint, base + knob while held), round buttons with their
	Glyphs touch names (FIRE, SQUID, JUMP, BOMB, SPECIAL; SPECIAL fills with the charge and pulses in
	the local ink colour when ready; SQUID rings while swimming, so a toggled squid is visible; (2026-10-07)
	ZOOM rings while zoomed, its tap is a toggle), the
	standalone MAP button (when the HUD minimap is not shown) and an outline on the minimap while the
	map is open. Properties are only written when they change.
	(Chat 39) The one exception to "never receives input": SettingsButton, a real TextButton (the MAP
	button's look with a gear) below MAP, shown with the full controls; MobileController connects its
	Activated (the settings panel). Its taps are processed by the GUI, so they never reach the router.
	(2026-10-10, gun inspect) The second exception: InspectButton, SETTINGS' look with the Inspect action's touch
	name ("INSPECT"), placed after SETTINGS (TouchLayout); shown with the full controls while the map is closed
	(RenderState.InspectShown = false hides it too); MobileController connects its Activated (an Inspect press).
	(grenade limit, 2026-10-10) BOMB draws disabled while RenderState.SubEmpty (no grenades left this life; its
	touches still count), and "OUT OF GRENADES" sits above it at RenderState.SubNotice's scale (nil: hidden).
	Owner: Chat 23 (private helper of MobileController).
]]

local TouchLayout = require(script.Parent.TouchLayout)

export type RenderState = {
	Stick: { Active: boolean, Base: Vector2, Knob: Vector2 },
	Pressed: { [string]: boolean },
	Disabled: { [string]: boolean },
	SquidOn: boolean,
	ZoomOn: boolean?, -- (2026-10-07) the zoom is on (the ZOOM button rings in the ink colour)
	MapOpen: boolean,
	SpecialCharge: number,
	SpecialReady: boolean,
	Accent: Color3,
	Now: number,
	-- (2026-10-10, gun inspect) false hides INSPECT even with the full controls and the map closed (MobileController:
	-- until the layout was checked again after the map closed); nil = shown
	InspectShown: boolean?,
	-- (grenade limit, 2026-10-10) no grenades left this life (BOMB looks disabled); the "OUT OF GRENADES" label's
	-- scale above BOMB (nil = hidden)
	SubEmpty: boolean?,
	SubNotice: number?,
}

type ButtonParts = {
	Root: Frame,
	Stroke: UIStroke,
	Scale: UIScale,
	Label: TextLabel,
	Fill: Frame?,
	FillGradient: UIGradient?,
	Text: string,
	Notice: TextLabel?, -- (grenade limit, 2026-10-10) BOMB's "OUT OF GRENADES"
	NoticeScale: UIScale?,
}

type ViewFields = {
	Root: Frame,
	SettingsButton: TextButton, -- (Chat 39) the in-round settings button (MobileController wires it)
	_settingsStroke: UIStroke,
	_settingsLabel: TextLabel,
	InspectButton: TextButton, -- (2026-10-10, gun inspect) the in-round inspect button (MobileController wires it)
	_inspectStroke: UIStroke,
	_inspectLabel: TextLabel,
	_inspectText: string,
	_buttons: { [string]: ButtonParts },
	_base: Frame,
	_baseStroke: UIStroke,
	_knob: Frame,
	_mapButton: Frame,
	_mapStroke: UIStroke,
	_mapLabel: TextLabel,
	_mapOutline: Frame,
	_mapOutlineStroke: UIStroke,
	_layout: TouchLayout.Layout?,
	_cache: { [Instance]: { [string]: any } },
	_fillLevel: number,
}

local INK = Color3.fromRGB(24, 20, 34)
local WHITE = Color3.fromRGB(255, 255, 255)
local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local GEAR = "⚙" -- the lobby's settings button glyph (LobbyScreen.GearGlyph)
local INSPECT_TEXT = "INSPECT" -- (2026-10-10, gun inspect) the INSPECT button's text when no touch name is given
local NOTICE_TEXT = "OUT OF\nGRENADES" -- (grenade limit, 2026-10-10) above BOMB: two lines keep it off ZOOM
local NOTICE_RED = Color3.fromRGB(238, 42, 70) -- the HUD's NO INK / OUT OF GRENADES red

-- Transparencies per visual state.
local BUTTON_IDLE = 0.38
local BUTTON_PRESSED = 0.12
local BUTTON_DISABLED = 0.72
local STROKE_IDLE = 0.3
local LABEL_DISABLED = 0.55
local BASE_IDLE = 0.82
local BASE_ACTIVE = 0.55
local KNOB_IDLE = 0.62
local KNOB_ACTIVE = 0.18
local PRESSED_SCALE = 0.92

local View = {}
View.__index = View

export type TouchView = typeof(setmetatable({} :: ViewFields, View))

local function make(className: string, props: { [string]: any }): Instance
	local instance = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	instance.Parent = props.Parent
	return instance
end

local function circle(name: string, parent: Instance, color: Color3, transparency: number, zIndex: number): Frame
	local frame = make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color,
		BackgroundTransparency = transparency,
		BorderSizePixel = 0,
		Active = false,
		Selectable = false,
		ZIndex = zIndex,
		Parent = parent,
	}) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = frame })
	return frame
end

local function stroke(parent: Instance, transparency: number): UIStroke
	return make("UIStroke", {
		Color = WHITE,
		Thickness = 2,
		Transparency = transparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	}) :: UIStroke
end

local function label(parent: Instance, text: string, zIndex: number): TextLabel
	return make("TextLabel", {
		Name = "Label",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = FONT,
		Text = text,
		TextColor3 = WHITE,
		TextStrokeColor3 = INK,
		TextStrokeTransparency = 0.55,
		TextSize = 14,
		Active = false,
		Selectable = false,
		ZIndex = zIndex,
		Parent = parent,
	}) :: TextLabel
end

-- 0 up to `level` (from the bottom), transparent above: a liquid fill for a UIGradient at -90 deg.
local function fillSequence(level: number): NumberSequence
	if level <= 0.002 then
		return NumberSequence.new(1)
	elseif level >= 0.998 then
		return NumberSequence.new(0)
	end
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(level, 0),
		NumberSequenceKeypoint.new(math.min(level + 0.002, 0.999), 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Largest text size that keeps `text` inside a circle of `diameter` pixels.
local function fitText(text: string, diameter: number): number
	local byWidth = diameter * 0.78 / math.max(1, #text * 0.6)
	return math.max(8, math.floor(math.min(diameter * 0.3, byWidth)))
end

local function set(self: TouchView, instance: Instance, property: string, value: any)
	local cache = self._cache[instance]
	if cache == nil then
		cache = {}
		self._cache[instance] = cache
	end
	if cache[property] ~= value then
		cache[property] = value;
		(instance :: any)[property] = value
	end
end

-- (2026-10-10, gun inspect) `inspectText`: the INSPECT button's text (the Inspect action's touch name), default INSPECT
function View.new(parent: Instance, labels: { [string]: string }, mapText: string, inspectText: string?): TouchView
	local root = make("Frame", {
		Name = "Controls",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Active = false,
		Selectable = false,
		Parent = parent,
	}) :: Frame

	local base = circle("StickBase", root, INK, BASE_IDLE, 2)
	local baseStroke = stroke(base, 0.6)
	local knob = circle("StickKnob", root, WHITE, KNOB_IDLE, 3)

	local buttons: { [string]: ButtonParts } = {}
	for name, text in labels do
		local button = circle(name, root, INK, BUTTON_IDLE, 4)
		local buttonStroke = stroke(button, STROKE_IDLE)
		local scale = make("UIScale", { Parent = button }) :: UIScale
		local fill: Frame? = nil
		local gradient: UIGradient? = nil
		if name == "Special" then
			local fillFrame = circle("Fill", button, WHITE, 0.35, 5)
			fillFrame.Position = UDim2.fromScale(0.5, 0.5)
			fillFrame.Size = UDim2.fromScale(1, 1)
			gradient = make("UIGradient", { Rotation = -90, Transparency = fillSequence(0), Parent = fillFrame }) :: UIGradient
			fill = fillFrame
		end
		-- (grenade limit, 2026-10-10) BOMB's "OUT OF GRENADES", centred above it (the button's UIScale applies too)
		local notice: TextLabel? = nil
		local noticeScale: UIScale? = nil
		if name == "SubWeapon" then
			local text = make("TextLabel", {
				Name = "GrenadeNotice",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, -0.06),
				Size = UDim2.fromScale(1.5, 0.62),
				BackgroundTransparency = 1,
				FontFace = FONT,
				Text = NOTICE_TEXT,
				TextColor3 = NOTICE_RED,
				TextStrokeColor3 = INK,
				TextStrokeTransparency = 0,
				TextScaled = true,
				Active = false,
				Selectable = false,
				Visible = false,
				ZIndex = 7,
				Parent = button,
			}) :: TextLabel
			notice = text
			noticeScale = make("UIScale", { Parent = text }) :: UIScale
		end
		buttons[name] = {
			Root = button,
			Stroke = buttonStroke,
			Scale = scale,
			Label = label(button, text, 6),
			Fill = fill,
			FillGradient = gradient,
			Text = text,
			Notice = notice,
			NoticeScale = noticeScale,
		}
	end

	local mapButton = make("Frame", {
		Name = "MapButton",
		BackgroundColor3 = INK,
		BackgroundTransparency = BUTTON_IDLE,
		BorderSizePixel = 0,
		Active = false,
		Selectable = false,
		ZIndex = 4,
		Parent = root,
	}) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0.25, 0), Parent = mapButton })
	local mapStroke = stroke(mapButton, STROKE_IDLE)
	local mapLabel = label(mapButton, mapText, 6)

	local mapOutline = make("Frame", {
		Name = "MapOutline",
		BackgroundTransparency = 1,
		Active = false,
		Selectable = false,
		Visible = false,
		ZIndex = 4,
		Parent = root,
	}) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 20), Parent = mapOutline })
	local outlineStroke = stroke(mapOutline, 0)
	outlineStroke.Thickness = 4

	-- (Chat 39) settings: a real button (taps are processed by the GUI, so the router never sees them)
	local settingsButton = make("TextButton", {
		Name = "SettingsButton",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = INK,
		BackgroundTransparency = BUTTON_IDLE,
		BorderSizePixel = 0,
		Active = true,
		Selectable = false,
		ZIndex = 4,
		Parent = root,
	}) :: TextButton
	make("UICorner", { CornerRadius = UDim.new(0.25, 0), Parent = settingsButton })
	local settingsStroke = stroke(settingsButton, STROKE_IDLE)
	local settingsLabel = label(settingsButton, GEAR, 6)

	-- (2026-10-10, gun inspect) inspect: SETTINGS' look with the action's touch name, a real button like it
	local inspectButton = make("TextButton", {
		Name = "InspectButton",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = INK,
		BackgroundTransparency = BUTTON_IDLE,
		BorderSizePixel = 0,
		Active = true,
		Selectable = false,
		Visible = false, -- Render shows it
		ZIndex = 4,
		Parent = root,
	}) :: TextButton
	make("UICorner", { CornerRadius = UDim.new(0.25, 0), Parent = inspectButton })
	local inspectStroke = stroke(inspectButton, STROKE_IDLE)
	local inspectWord = if inspectText ~= nil and inspectText ~= "" then inspectText else INSPECT_TEXT
	local inspectLabel = label(inspectButton, inspectWord, 6)

	local fields: ViewFields = {
		Root = root,
		SettingsButton = settingsButton,
		_settingsStroke = settingsStroke,
		_settingsLabel = settingsLabel,
		InspectButton = inspectButton,
		_inspectStroke = inspectStroke,
		_inspectLabel = inspectLabel,
		_inspectText = inspectWord,
		_buttons = buttons,
		_base = base,
		_baseStroke = baseStroke,
		_knob = knob,
		_mapButton = mapButton,
		_mapStroke = mapStroke,
		_mapLabel = mapLabel,
		_mapOutline = mapOutline,
		_mapOutlineStroke = outlineStroke,
		_layout = nil,
		_cache = {},
		_fillLevel = 0,
	}
	return setmetatable(fields, View)
end

local function placeCircle(self: TouchView, frame: Frame, center: Vector2, radius: number)
	set(self, frame, "Position", UDim2.fromOffset(center.X, center.Y))
	set(self, frame, "Size", UDim2.fromOffset(radius * 2, radius * 2))
end

local function placeRect(self: TouchView, frame: GuiObject, rect: Rect)
	set(self, frame, "Position", UDim2.fromOffset(rect.Min.X, rect.Min.Y))
	set(self, frame, "Size", UDim2.fromOffset(rect.Width, rect.Height))
end

function View.SetLayout(self: TouchView, layout: TouchLayout.Layout)
	self._layout = layout
	local strokeWidth = math.max(1.5, 5 * layout.Scale)
	for name, parts in self._buttons do
		local button = layout.Buttons[name]
		if button ~= nil then
			placeCircle(self, parts.Root, button.Center, button.Radius)
			set(self, parts.Label, "TextSize", fitText(parts.Text, button.Radius * 2))
			set(self, parts.Stroke, "Thickness", strokeWidth)
		end
	end
	set(self, self._baseStroke, "Thickness", strokeWidth)
	set(self, self._knob, "Size", UDim2.fromOffset(layout.KnobRadius * 2, layout.KnobRadius * 2))
	set(self, self._base, "Size", UDim2.fromOffset(layout.BaseRadius * 2, layout.BaseRadius * 2))
	placeRect(self, self._mapButton, layout.MapButton)
	set(self, self._mapLabel, "TextSize", math.max(10, math.floor(layout.MapButton.Height * 0.42)))
	set(self, self._mapStroke, "Thickness", strokeWidth)
	placeRect(self, self._mapOutline, layout.Map)
	placeRect(self, self.SettingsButton, layout.SettingsButton)
	set(self, self._settingsLabel, "TextSize", math.max(12, math.floor(layout.SettingsButton.Height * 0.62)))
	set(self, self._settingsStroke, "Thickness", strokeWidth)
	-- (2026-10-10, gun inspect) the word sized like the round buttons' names
	placeRect(self, self.InspectButton, layout.InspectButton)
	set(self, self._inspectLabel, "TextSize", fitText(self._inspectText, layout.InspectButton.Width))
	set(self, self._inspectStroke, "Thickness", strokeWidth)
end

function View.Render(self: TouchView, state: RenderState, mapOnly: boolean)
	local layout = self._layout
	if layout == nil then
		return
	end

	-- Stick: resting hint, or base + knob under the thumb.
	local stick = state.Stick
	local showStick = not mapOnly
	set(self, self._base, "Visible", showStick)
	set(self, self._knob, "Visible", showStick)
	if showStick then
		local basePosition = if stick.Active then stick.Base else layout.StickIdle
		local knobPosition = if stick.Active then stick.Knob else layout.StickIdle
		set(self, self._base, "Position", UDim2.fromOffset(basePosition.X, basePosition.Y))
		set(self, self._knob, "Position", UDim2.fromOffset(knobPosition.X, knobPosition.Y))
		set(self, self._base, "BackgroundTransparency", if stick.Active then BASE_ACTIVE else BASE_IDLE)
		set(self, self._baseStroke, "Transparency", if stick.Active then 0.3 else 0.6)
		set(self, self._knob, "BackgroundTransparency", if stick.Active then KNOB_ACTIVE else KNOB_IDLE)
	end

	-- Buttons.
	local pulse = 0.5 + 0.5 * math.sin(state.Now * 6)
	for name, parts in self._buttons do
		set(self, parts.Root, "Visible", not mapOnly)
		if mapOnly then
			continue
		end
		local pressed = state.Pressed[name] == true
		-- (grenade limit, 2026-10-10) BOMB with no grenades left looks disabled (its touches still count)
		local disabled = state.Disabled[name] == true or (name == "SubWeapon" and state.SubEmpty == true)
		local notice, noticeScale = parts.Notice, parts.NoticeScale
		if notice ~= nil and noticeScale ~= nil then
			local size = state.SubNotice
			set(self, notice, "Visible", size ~= nil)
			if size ~= nil then
				set(self, noticeScale, "Scale", size)
			end
		end
		local background = if disabled then BUTTON_DISABLED elseif pressed then BUTTON_PRESSED else BUTTON_IDLE
		set(self, parts.Root, "BackgroundTransparency", background)
		set(self, parts.Scale, "Scale", if pressed then PRESSED_SCALE else 1)
		set(self, parts.Label, "TextTransparency", if disabled then LABEL_DISABLED else 0)
		local strokeColor = WHITE
		local strokeTransparency = if disabled then 0.7 elseif pressed then 0 else STROKE_IDLE
		if name == "Squid" and state.SquidOn then
			strokeColor = state.Accent
			strokeTransparency = 0
		elseif name == "Zoom" and state.ZoomOn == true then
			strokeColor = state.Accent
			strokeTransparency = 0
		elseif name == "Special" then
			local fill = parts.Fill
			local gradient = parts.FillGradient
			if fill ~= nil and gradient ~= nil then
				local level = if state.SpecialReady then 1 else math.clamp(state.SpecialCharge, 0, 1)
				local quantised = math.floor(level * 50 + 0.5) / 50
				set(self, fill, "BackgroundColor3", state.Accent)
				set(self, fill, "BackgroundTransparency", if state.SpecialReady then 0.15 else 0.45)
				if quantised ~= self._fillLevel then
					self._fillLevel = quantised
					gradient.Transparency = fillSequence(quantised)
				end
			end
			if state.SpecialReady then
				strokeColor = state.Accent:Lerp(WHITE, 0.35 * pulse)
				strokeTransparency = 0
				set(self, parts.Scale, "Scale", (if pressed then PRESSED_SCALE else 1) * (1 + 0.06 * pulse))
			end
			set(self, parts.Label, "TextTransparency", if state.SpecialReady or disabled then 0 else 0.25)
		end
		set(self, parts.Stroke, "Color", strokeColor)
		set(self, parts.Stroke, "Transparency", strokeTransparency)
	end

	-- MAP: standalone button, or an outline on the HUD minimap while the map is open.
	set(self, self._mapButton, "Visible", layout.MapStandalone)
	set(self, self._mapButton, "BackgroundTransparency", if state.MapOpen then BUTTON_PRESSED else BUTTON_IDLE)
	set(self, self._mapStroke, "Color", if state.MapOpen then state.Accent else WHITE)
	set(self, self._mapStroke, "Transparency", if state.MapOpen then 0 else STROKE_IDLE)
	set(self, self._mapOutline, "Visible", state.MapOpen and not layout.MapStandalone)
	set(self, self._mapOutlineStroke, "Color", state.Accent)

	-- (Chat 39) SETTINGS: with the full controls only (splatted = the MAP target alone)
	local settingsPressed = state.Pressed.Settings == true
	set(self, self.SettingsButton, "Visible", not mapOnly)
	set(self, self.SettingsButton, "BackgroundTransparency", if settingsPressed then BUTTON_PRESSED else BUTTON_IDLE)
	set(self, self._settingsStroke, "Transparency", if settingsPressed then 0 else STROKE_IDLE)

	-- (2026-10-10, gun inspect) INSPECT: with the full controls while the map is closed (the Map context has no
	-- inspect)
	local inspectPressed = state.Pressed.Inspect == true
	set(self, self.InspectButton, "Visible", not mapOnly and not state.MapOpen and state.InspectShown ~= false)
	set(self, self.InspectButton, "BackgroundTransparency", if inspectPressed then BUTTON_PRESSED else BUTTON_IDLE)
	set(self, self._inspectStroke, "Transparency", if inspectPressed then 0 else STROKE_IDLE)
end

function View.SetVisible(self: TouchView, visible: boolean)
	set(self, self.Root, "Visible", visible)
end

-- Button and map rects actually drawn (layer pixels), for the Studio overlap audit.
function View.GetDrawnRects(self: TouchView): { [string]: Rect }
	local rects: { [string]: Rect } = {}
	for name, parts in self._buttons do
		if parts.Root.Visible then
			rects[name] = Rect.new(parts.Root.AbsolutePosition, parts.Root.AbsolutePosition + parts.Root.AbsoluteSize)
		end
	end
	if self._mapButton.Visible then
		local frame = self._mapButton
		rects.MapButton = Rect.new(frame.AbsolutePosition, frame.AbsolutePosition + frame.AbsoluteSize)
	end
	if self.SettingsButton.Visible then
		local button = self.SettingsButton
		rects.SettingsButton = Rect.new(button.AbsolutePosition, button.AbsolutePosition + button.AbsoluteSize)
	end
	if self.InspectButton.Visible then -- (2026-10-10, gun inspect)
		local button = self.InspectButton
		rects.InspectButton = Rect.new(button.AbsolutePosition, button.AbsolutePosition + button.AbsoluteSize)
	end
	if self._base.Visible then
		local frame = self._base
		rects.StickBase = Rect.new(frame.AbsolutePosition, frame.AbsolutePosition + frame.AbsoluteSize)
	end
	return rects
end

function View.Destroy(self: TouchView)
	table.clear(self._cache)
	self.Root:Destroy()
end

return View
