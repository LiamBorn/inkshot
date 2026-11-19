--!strict
--[[
	SettingsInkShot — the SETTINGS screen on the InkShot design (Figma InkShotSettings1-4 → "InkShotSettings Build"
	939:146, imported as StarterGui.UI.SettingsScreen with the attribute Design = "InkShot"; 2026-10-15 user request
	"Now Build this with your recommendations ... Replace the current [settings] with this one").
	A MenuTypes.Screen built by the Settings facade, like SettingsDesigner (today's screen, kept as the rollback): the
	menu facade opens / closes it and routes Back / Q E (LB RB) / left right / Enter; SettingsBinding edits
	SettingsController (applied at once, saved by its debounced RequestSaveSettings).

	Template (UiScreens' script-free clone in PlayerGui):
	  Screen.Board.Tabs.{General,Crosshair,Controls,Credits}TabBtn + Underline   the tabs and the sliding underline
	  Screen.Board.CloseBtn                                                     Back
	  Screen.Board.List.{HeaderRow,SliderRow,ToggleRow,ChoiceRow,BindRow,CreditRow,Scrollbar}
	                                                                            row prototypes (cloned at bind)
	  Screen.Board.InfoPanel.{Backing,Preview,InfoHeader,Description,ResetBtn}  the info panel (Preview on CROSSHAIR)
	  Screen.Board.ResetAllBtn, Screen.Board.Version
	Every row of every tab is built at bind (the screen fades record transparencies; nothing is cloned mid-fade) and
	tabs show / hide them. Motion (PLAN.md §6, no ink): the list drops down row by row (each row's slot grows from 0
	to its height, 35 ms apart), tabs drop in, the X pops with a quarter spin, the info panel slides in, RESET ALL
	rises; tab switches fold the old rows up and unroll the new ones; closing folds the list up from the bottom.
	Only Size / Position / Rotation / Text / Visible / colours are written at runtime (the fades own transparency).
	CONTROLS uses Shared.Input.KeyBinds + KeyBindsController when they exist (rebinding), else shows the keys
	read-only. The CROSSHAIR preview uses MatchHud's CrosshairPreview when it exists, else a simple drawn cross.
	Owner: InkShot Settings build (2026-10-15; reference/settings_inkshot/build/coordinator/CHANGES.md).
]]

local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InkShotLayout = require(script.Parent.Parent.Model.InkShotLayout)
local Kit = require(script.Parent.Parent.Kit)
local MenuTypes = require(script.Parent.Parent.MenuTypes)
local SettingsLayout = require(script.Parent.Parent.Model.SettingsLayout)

type App = MenuTypes.App
type Item = InkShotLayout.Item

local SCREEN_NAME = "SettingsScreen"

-- design numbers (Figma px)
local BOARD_W, BOARD_H = 1920, 1080
local LIST_H = 682.56
local LIST_W, LIST_W_WIDE = 783.36, 1217.28
local ROW_W, ROW_W_WIDE = 764.16, 1196
local HEIGHT = { Header = 62.4, Setting = 70.08, Bind = 87.4, Credit = 70.08, Notice = 330 }
local GAP_BEFORE_HEADER, GAP_AFTER_HEADER = 10, 12
local INFO_W, INFO_H = 426.24, 685.44
local TABS_W, TABS_H = 1212.5, 49.9
local STAGGER_OPEN, STAGGER_TAB = 0.035, 0.025
local ROW_GROW = 0.2
-- volume sliders play a sample on release, so the player hears the new level (AudioController cues)
local SAMPLE_CUE: { [string]: string } = {
	WeaponsVolume = "ShootShooter",
	MovementVolume = "StepInk",
	SfxVolume = "SplatSmall",
	MasterVolume = "ShootShooter",
	UiVolume = "UiClick",
}
local BLUR_SIZE = 6

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local function seq3(a: Color3, b: Color3, c: Color3): ColorSequence
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(0.55, b), ColorSequenceKeypoint.new(1, c) })
end
local function seq2(a: Color3, b: Color3): ColorSequence
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(1, b) })
end
local PILL = {
	On = { Seq = seq3(rgb(182, 245, 198), rgb(88, 200, 116), rgb(42, 146, 72)), Stroke = rgb(0, 72, 21) },
	Off = { Seq = seq3(rgb(255, 64, 64), rgb(212, 22, 22), rgb(154, 10, 10)), Stroke = rgb(74, 4, 4) },
	Dim = { Seq = seq3(rgb(109, 109, 109), rgb(71, 71, 71), rgb(43, 43, 43)), Stroke = rgb(0, 0, 0) },
}
local TAB_NORMAL, TAB_SELECTED = seq2(rgb(32, 32, 32), rgb(5, 5, 5)), seq2(rgb(74, 74, 74), rgb(22, 22, 22))
local ROW_NORMAL, ROW_HOVER, ROW_FLASH = seq2(rgb(80, 80, 80), rgb(53, 53, 53)), seq2(rgb(110, 110, 110), rgb(74, 74, 74)), seq2(rgb(225, 225, 225), rgb(190, 190, 190))
local BOX_NORMAL, BOX_BAD = seq2(rgb(42, 42, 42), rgb(13, 13, 13)), seq2(rgb(214, 40, 40), rgb(110, 10, 10))
local GLOW_WARM = rgb(255, 196, 120)

-- curves
local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function seg(t: number, s: number, d: number): number
	return clamp01((t - s) / d)
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
local function inCubic(u: number): number
	return u * u * u
end
local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
-- a press: squash then pop back (scale), 1 when idle
local function punch(age: number, squash: number, peak: number): number
	if age < 0 or age > 0.24 then
		return 1
	elseif age < 0.06 then
		return lerp(1, squash, outCubic(age / 0.06))
	elseif age < 0.13 then
		return lerp(squash, peak, outCubic((age - 0.06) / 0.07))
	end
	return lerp(peak, 1, outCubic((age - 0.13) / 0.11))
end
local function lerpSeq(a: ColorSequence, b: ColorSequence, u: number): ColorSequence
	if u <= 0 then
		return a
	elseif u >= 1 then
		return b
	end
	local points = {}
	for i, ka in a.Keypoints do
		local kb = b.Keypoints[i] or b.Keypoints[#b.Keypoints]
		table.insert(points, ColorSequenceKeypoint.new(ka.Time, ka.Value:Lerp(kb.Value, u)))
	end
	return ColorSequence.new(points)
end

-- template helpers
local function need(parent: Instance, path: string): Instance
	local current = parent
	for part in string.gmatch(path, "[^%.]+") do
		local child = current:FindFirstChild(part)
		if child == nil then
			error(string.format("%s.%s is missing", current:GetFullName(), part), 0)
		end
		current = child
	end
	return current
end
local function setText(holder: Instance?, text: string)
	if holder == nil then
		return
	end
	if holder:IsA("TextLabel") or holder:IsA("TextButton") then
		(holder :: any).Text = text
		return
	end
	for _, name in { "Text", "Shadow" } do
		local label = holder:FindFirstChild(name)
		if label ~= nil and label:IsA("TextLabel") then
			label.Text = text
		end
	end
end
local function setGraphemes(holder: Instance?, count: number)
	if holder == nil then
		return
	end
	local labels = if holder:IsA("TextLabel") then { holder } else { holder:FindFirstChild("Text"), holder:FindFirstChild("Shadow") }
	for _, label in labels do
		if label ~= nil and label:IsA("TextLabel") then
			label.MaxVisibleGraphemes = count
		end
	end
end
local function setTextColor(holder: Instance?, color: Color3)
	if holder == nil then
		return
	end
	local label = if holder:IsA("TextLabel") then holder else holder:FindFirstChild("Text")
	if label ~= nil and label:IsA("TextLabel") then
		label.TextColor3 = color
	end
end
local function gradientOf(object: Instance): UIGradient?
	return object:FindFirstChildOfClass("UIGradient")
end
local function frame(name: string, parent: Instance?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	if parent ~= nil then
		f.Parent = parent
	end
	return f
end
local function invisibleButton(name: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.Text = ""
	button.AutoButtonColor = false
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.Size = UDim2.fromScale(1, 1)
	return button
end
local function scaled(size: UDim2, k: number): UDim2
	return UDim2.new(size.X.Scale * k, size.X.Offset * k, size.Y.Scale * k, size.Y.Offset * k)
end
local function offsetPx(position: UDim2, dx: number, dy: number, w: number, h: number): UDim2
	return UDim2.new(position.X.Scale + dx / w, position.X.Offset, position.Y.Scale + dy / h, position.Y.Offset)
end

-- optional systems from the helper builds (feature detected)
local function findModule(root: Instance?, name: string): ModuleScript?
	if root == nil then
		return nil
	end
	local found = root:FindFirstChild(name, true)
	return if found ~= nil and found:IsA("ModuleScript") then found else nil
end
local function tryRequire(module: ModuleScript?): any
	if module == nil then
		return nil
	end
	local ok, result = pcall(function(): any
		return (require :: any)(module)
	end)
	return if ok then result else nil
end
local function connectSignal(signal: any, fn: (...any) -> ()): any
	if signal == nil then
		return nil
	end
	local ok, connection = pcall(function(): any
		return signal:Connect(fn)
	end)
	return if ok then connection else nil
end

type Box = {
	Button: GuiButton,
	Keycap: GuiObject,
	KeycapSize: UDim2,
	CapSize: UDim2,
	Key: TextLabel,
	KeySize: UDim2,
	MouseLeft: GuiObject,
	MouseRight: GuiObject,
	Gradient: UIGradient?,
	Listen: UIStroke,
	Dots: TextLabel,
	Timer: Frame,
	Shown: string?,
	PopAt: number,
	BadAt: number,
}

type View = {
	Item: Item,
	TabIndex: number,
	Kind: string, -- Header | Slider | Toggle | Choice | Bind | Credit | Notice
	Row: any?, -- SettingsLayout.Row (setting rows)
	Slot: Frame,
	Root: GuiObject,
	Hit: TextButton?,
	FullH: number,
	GapBefore: number,
	GapAfter: number,
	Gradient: UIGradient?,
	Accent: Frame?,
	Focus: UIStroke?,
	Shown: boolean,
	Order: number,
	Top: number,
	HoverK: number,
	FlashAt: number,
	-- slider
	Track: GuiObject?,
	Fill: GuiObject?,
	Knob: GuiObject?,
	KnobSize: UDim2?,
	ValueText: Instance?,
	MinText: Instance?,
	MaxText: Instance?,
	Display: number, -- the value drawn (glides to the real one)
	GlideFrom: number,
	GlideTo: number,
	GlideAt: number,
	GlideFor: number,
	ReleaseAt: number,
	-- toggle / choice
	Pills: { { Button: GuiButton, Gradient: UIGradient?, Stroke: UIStroke?, Value: any, Shine: Frame, Kind: string, PressAt: number } }?,
	PillAt: number,
	PillFrom: any,
	-- bind
	Boxes: { Box }?,
}

export type SettingsInkShot = MenuTypes.Screen & {
	Gui: ScreenGui,
	_app: App,
	_screens: any?,
	[string]: any,
}

local SettingsInkShot = {}

local function now(): number
	return os.clock()
end

local function studioOf(app: App): boolean?
	local studio = (app :: any).Studio
	return if type(studio) == "boolean" then studio else nil
end

-- the setting key a view edits on this device (Camera Sensitivity has one per device)
local function keyOf(self: any, view: View): string?
	local item = view.Item
	if item.DeviceKeys ~= nil then
		return item.DeviceKeys[self._app.GetDevice()] or item.Key
	end
	return item.Key
end

local function isShown(self: any, view: View): boolean
	local item = view.Item
	if item.Kind ~= "Setting" then
		return true
	end
	local key = keyOf(self, view)
	if key == nil then
		return false
	end
	local row = SettingsLayout.findRow(key)
	if row == nil then
		return false
	end
	if not SettingsLayout.isRowShown(row, self._app.GetDevice(), studioOf(self._app)) then
		return false
	end
	if item.Devices ~= nil and table.find(item.Devices, self._app.GetDevice()) == nil then
		return false
	end
	return true
end

----------------------------------------------------------------------------------------------------------- rows
local function newSlot(self: any, root: GuiObject, fullH: number): Frame
	local slot = frame("Slot_" .. root.Name, self._content) -- unique per row, so playtest paths can reach it
	slot.ClipsDescendants = true
	slot.Visible = false
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Parent = slot
	return slot
end

local function addRowChrome(view: View)
	local root = view.Root
	view.Gradient = gradientOf(root)
	local accent = frame("Accent", root)
	accent.BackgroundTransparency = 0
	accent.BackgroundColor3 = Color3.new(1, 1, 1)
	accent.ZIndex = 20
	accent.Size = UDim2.fromScale(0, 0.9)
	accent.Position = UDim2.fromScale(0, 0.45)
	view.Accent = accent
	local focus = Instance.new("UIStroke")
	focus.Name = "Focus"
	focus.Color = Color3.new(1, 1, 1)
	focus.Thickness = 2
	focus.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	focus.Enabled = false
	focus.Parent = root
	view.Focus = focus
end

local function addHit(self: any, view: View)
	local hit = invisibleButton("Hit")
	hit.ZIndex = 0
	hit.Selectable = true
	hit.NextSelectionLeft = hit
	hit.NextSelectionRight = hit
	hit.Parent = view.Root
	view.Hit = hit
	self._byHit[hit] = view
	table.insert(self._connections, hit.Activated:Connect(function()
		self:_focusView(view, false)
	end))
	Kit.bindActivate(hit, function()
		self:_activateView(view)
	end)
end

local function buildBox(self: any, view: View, button: GuiButton, slot: number, keycapProto: GuiObject, mouseL: GuiObject, mouseR: GuiObject): Box
	local keycap = button:FindFirstChild("Keycap") :: GuiObject?
	if keycap == nil then
		keycap = keycapProto:Clone()
		keycap.Parent = button
	end
	local ml = button:FindFirstChild("MouseLeft") :: GuiObject?
	if ml == nil then
		ml = mouseL:Clone()
		ml.Parent = button
	end
	local mr = button:FindFirstChild("MouseRight") :: GuiObject?
	if mr == nil then
		mr = mouseR:Clone()
		mr.Parent = button
	end
	local key = need(keycap :: Instance, "Key") :: TextLabel
	local listen = Instance.new("UIStroke")
	listen.Name = "Listen"
	listen.Color = Color3.new(1, 1, 1)
	listen.Thickness = 2.5
	listen.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	listen.Enabled = false
	listen.Parent = button
	local dots = Instance.new("TextLabel")
	dots.Name = "Dots"
	dots.BackgroundTransparency = 1
	dots.AnchorPoint = Vector2.new(0.5, 0.5)
	dots.Position = UDim2.fromScale(0.5, 0.48)
	dots.Size = UDim2.fromScale(0.8, 0.5)
	dots.Font = Enum.Font.FredokaOne
	dots.TextScaled = true
	dots.TextColor3 = Color3.new(1, 1, 1)
	dots.Text = "•••"
	dots.Visible = false
	dots.ZIndex = 30
	dots.Parent = button
	local timer = frame("Timer", button)
	timer.BackgroundTransparency = 0
	timer.BackgroundColor3 = Color3.new(1, 1, 1)
	timer.Position = UDim2.fromScale(0.5, 0.9)
	timer.Size = UDim2.fromScale(0.8, 0.06)
	timer.Visible = false
	timer.ZIndex = 30
	local box: Box = {
		Button = button,
		Keycap = keycap :: GuiObject,
		KeycapSize = (keycap :: GuiObject).Size,
		CapSize = (keycap :: GuiObject).Size,
		Key = key,
		KeySize = key.Size,
		MouseLeft = ml :: GuiObject,
		MouseRight = mr :: GuiObject,
		Gradient = gradientOf(button),
		Listen = listen,
		Dots = dots,
		Timer = timer,
		Shown = "\0",
		PopAt = -10,
		BadAt = -10,
	}
	table.insert(self._connections, button.Activated:Connect(function()
		self:_listen(view, slot)
	end))
	return box
end

local function buildView(self: any, item: Item, tabIndex: number, order: number): View
	local protos = self._protos
	local kind = item.Kind
	local row: any = nil
	local rowKind = kind
	if kind == "Setting" then
		row = SettingsLayout.findRow(item.Key :: string)
		assert(row ~= nil, "no SettingsLayout row for " .. tostring(item.Key))
		rowKind = if item.OnValue ~= nil then "Toggle" else row.Kind -- Slider | Toggle | Choice
	end
	local proto = if kind == "Header" then protos.Header
		elseif kind == "Bind" then protos.Bind
		elseif kind == "Credit" or kind == "Notice" then protos.Credit
		elseif rowKind == "Slider" then protos.Slider
		elseif rowKind == "Toggle" then protos.Toggle
		else protos.Choice
	local root = proto:Clone() :: GuiObject
	root.Name = (item.Key or item.Action or item.Label):gsub("[^%w]", "")
	local fullH = HEIGHT[kind] or HEIGHT.Setting
	local isHeader = kind == "Header"
	local view: View = {
		Item = item,
		TabIndex = tabIndex,
		Kind = if kind == "Setting" then rowKind else kind,
		Row = row,
		Slot = nil :: any,
		Root = root,
		Hit = nil,
		FullH = fullH,
		GapBefore = if isHeader and order > 1 then GAP_BEFORE_HEADER else 0,
		GapAfter = if isHeader then GAP_AFTER_HEADER else 0,
		Shown = false,
		Order = order,
		Top = 0,
		HoverK = 0,
		FlashAt = -10,
		Display = 0,
		GlideFrom = 0,
		GlideTo = 0,
		GlideAt = -10,
		GlideFor = 0,
		ReleaseAt = -10,
		PillAt = -10,
		PillFrom = nil,
	}
	view.Slot = newSlot(self, root, fullH)
	setText(root:FindFirstChild("Label"), item.Label)

	if isHeader then
		return view
	end
	addRowChrome(view)
	if kind == "Credit" or kind == "Notice" then
		setText(root:FindFirstChild("PlayerName"), item.Label)
		setText(root:FindFirstChild("Role"), item.Role or "")
		if kind == "Notice" then
			local name = root:FindFirstChild("PlayerName") :: GuiObject?
			if name ~= nil then
				name.Position = UDim2.fromScale(0.5, 0.5)
				name.Size = UDim2.fromScale(0.95, 0.9)
				for _, labelName in { "Text", "Shadow" } do
					local label = name:FindFirstChild(labelName)
					if label ~= nil and label:IsA("TextLabel") then
						label.TextWrapped = true
						label.TextYAlignment = Enum.TextYAlignment.Top
						label.TextXAlignment = Enum.TextXAlignment.Left
					end
				end
			end
			local role = root:FindFirstChild("Role") :: GuiObject?
			if role ~= nil then
				role.Visible = false
			end
		end
		self._rootToView[root] = view
		return view
	end
	addHit(self, view)
	self._rootToView[root] = view

	if view.Kind == "Slider" then
		local slider = need(root, "Slider")
		view.Track = need(slider, "Track") :: GuiObject
		view.Fill = need(slider, "Fill") :: GuiObject
		view.Knob = need(slider, "Knob") :: GuiObject
		view.KnobSize = (view.Knob :: GuiObject).Size
		view.ValueText = (view.Knob :: GuiObject):FindFirstChild("Value")
		view.MinText = root:FindFirstChild("Min")
		view.MaxText = root:FindFirstChild("Max")
		local display = item.Display
		setText(view.MinText, InkShotLayout.formatNumber(display, row.Min or 0))
		setText(view.MaxText, InkShotLayout.formatNumber(display, row.Max or 1))
		local area = Instance.new("Frame")
		area.Name = "DragArea"
		area.BackgroundTransparency = 1
		area.BorderSizePixel = 0
		area.Active = true
		area.AnchorPoint = Vector2.new(0.5, 0.5)
		area.Position = UDim2.fromScale(0.5, 0.5)
		area.Size = UDim2.fromScale(1.08, 1.8)
		area.ZIndex = 25
		area.Parent = slider
		table.insert(self._connections, area.InputBegan:Connect(function(input: InputObject)
			local inputKind = input.UserInputType
			if inputKind == Enum.UserInputType.MouseButton1 or inputKind == Enum.UserInputType.Touch then
				self:_startDrag(view, input)
			end
		end))
	elseif view.Kind == "Toggle" or view.Kind == "Choice" then
		local pills = {}
		local function addPill(button: GuiButton, value: any, pillKind: string)
			local shine = frame("Shine", button)
			shine.BackgroundTransparency = 0.35
			shine.BackgroundColor3 = Color3.new(1, 1, 1)
			shine.Size = UDim2.fromScale(0.28, 1.6)
			shine.Rotation = 20
			shine.Visible = false
			shine.ZIndex = 15
			table.insert(pills, { Button = button, Gradient = gradientOf(button), Stroke = button:FindFirstChildOfClass("UIStroke"), Value = value, Shine = shine, Kind = pillKind, PressAt = -10 })
			table.insert(self._connections, button.Activated:Connect(function()
				self:_pick(view, value)
			end))
		end
		if view.Kind == "Toggle" then
			local on = need(root, "OnBtn") :: GuiButton
			local off = need(root, "OffBtn") :: GuiButton
			addPill(off, if item.OffValue ~= nil then item.OffValue else false, "Off")
			addPill(on, if item.OnValue ~= nil then item.OnValue else true, "On")
		else
			local values = row.Values or {}
			for index = 1, 4 do
				local button = root:FindFirstChild("Opt" .. index .. "Btn") :: GuiButton?
				if button ~= nil then
					if values[index] ~= nil then
						setText(button:FindFirstChild("Label"), (item.OptionLabels and item.OptionLabels[index]) or string.upper(tostring(values[index])))
						addPill(button, values[index], "On")
					else
						button.Visible = false
					end
				end
			end
		end
		view.Pills = pills :: any
	elseif view.Kind == "Bind" then
		local main = need(root, "MainBtn") :: GuiButton
		local spare = need(root, "SpareBtn") :: GuiButton
		local keycap = need(main, "Keycap") :: GuiObject
		local ml = need(main, "MouseLeft") :: GuiObject
		local mr = need(main, "MouseRight") :: GuiObject
		view.Boxes = {
			buildBox(self, view, main, 1, keycap, ml, mr),
			buildBox(self, view, spare, 2, keycap, ml, mr),
		}
	end
	return view
end

----------------------------------------------------------------------------------------------------------- values
local function settingValue(self: any, view: View): any
	local key = keyOf(self, view)
	return if key ~= nil then self._app.Settings:Value(key) else nil
end

local function syncView(self: any, view: View, glide: boolean)
	if view.Kind == "Slider" then
		local value = settingValue(self, view)
		local number = if type(value) == "number" then value else 0
		if glide then
			view.GlideFrom = view.Display
			view.GlideTo = number
			view.GlideAt = now()
			view.GlideFor = 0.22
		else
			view.Display = number
			view.GlideFrom = number
			view.GlideTo = number
			view.GlideAt = -10
		end
	elseif view.Kind == "Toggle" or view.Kind == "Choice" then
		local value = settingValue(self, view)
		if glide and view.PillFrom ~= nil and view.PillFrom ~= value then
			view.PillAt = now()
		end
		view.PillFrom = value
	end
end

----------------------------------------------------------------------------------------------------------- new
function SettingsInkShot.new(app: App, parent: Frame, gui: ScreenGui, screens: any?): SettingsInkShot
	if gui:GetAttribute("SettingsBound") == true then
		error("the SettingsScreen clone is already bound", 0)
	end
	local board = need(gui, "Screen.Board")
	local tabs = need(board, "Tabs")
	local list = need(board, "List") :: GuiObject
	local info = need(board, "InfoPanel") :: GuiObject
	local close = need(board, "CloseBtn") :: GuiButton
	local resetAll = need(board, "ResetAllBtn") :: GuiButton
	local reset = need(info, "ResetBtn") :: GuiButton
	local header = need(info, "InfoHeader") :: GuiObject
	local description = need(info, "Description") :: GuiObject
	local preview = need(info, "Preview") :: GuiObject
	local version = board:FindFirstChild("Version") :: GuiObject?
	local tabButtons = {
		need(tabs, "GeneralTabBtn") :: GuiButton,
		need(tabs, "CrosshairTabBtn") :: GuiButton,
		need(tabs, "ControlsTabBtn") :: GuiButton,
		need(tabs, "CreditsTabBtn") :: GuiButton,
	}
	local underline = need(tabs, "Underline") :: GuiObject
	local protos = {
		Header = need(list, "HeaderRow") :: GuiObject,
		Slider = need(list, "SliderRow") :: GuiObject,
		Toggle = need(list, "ToggleRow") :: GuiObject,
		Choice = need(list, "ChoiceRow") :: GuiObject,
		Bind = need(list, "BindRow") :: GuiObject,
		Credit = need(list, "CreditRow") :: GuiObject,
	}
	for _, path in { "Slider.Track", "Slider.Fill", "Slider.Knob" } do
		need(protos.Slider, path)
	end
	need(protos.Toggle, "OnBtn")
	need(protos.Toggle, "OffBtn")
	need(protos.Bind, "MainBtn.Keycap.Key")
	need(protos.Bind, "MainBtn.MouseLeft")
	need(protos.Bind, "MainBtn.MouseRight")
	need(protos.Bind, "SpareBtn")
	need(header, "Label")
	local scrollbar = need(list, "Scrollbar") :: GuiObject

	-- prototypes leave the template (copies are made now, before the screen is ever shown)
	local copies = {}
	for name, proto in protos do
		copies[name] = proto:Clone()
		proto:Destroy()
	end

	local root = frame("Settings", parent) -- the facade's canvas holder (the panel itself is the ScreenGui)
	root.Visible = false

	local content = frame("Content", list)
	content.ZIndex = 1

	local self: any = {
		Id = "Settings",
		Root = root,
		Gui = gui,
		Show = SettingsInkShot.Show,
		Hide = SettingsInkShot.Hide,
		Layout = SettingsInkShot.Layout,
		Step = function() end,
		DefaultFocus = SettingsInkShot.DefaultFocus,
		HandleBack = nil,
		HandleAdjust = SettingsInkShot.HandleAdjust,
		HandleTab = SettingsInkShot.HandleTab,
		Destroy = SettingsInkShot.Destroy,
		_app = app,
		_screens = screens,
		_board = board,
		_tabsFrame = tabs,
		_tabs = tabButtons,
		_tabBase = {},
		_underline = underline,
		_underlineBase = underline.Position,
		_list = list,
		_listBase = { Position = list.Position, Size = list.Size },
		_content = content,
		_scrollbar = scrollbar,
		_scrollbarBase = scrollbar.Size,
		_info = info,
		_infoBase = info.Position,
		_header = header,
		_headerLabel = need(header, "Label"),
		_description = description,
		_preview = preview,
		_reset = reset,
		_resetBase = reset.Size,
		_close = close,
		_closeBase = { Position = close.Position, Size = close.Size },
		_resetAllBtn = resetAll,
		_resetAllBase = { Position = resetAll.Position, Size = resetAll.Size },
		_version = version,
		_versionBase = if version ~= nil then version.Position else nil,
		_protos = copies,
		_views = {},
		_byHit = {},
		_rootToView = {},
		_connections = {},
		_tab = 1,
		_tabFrom = 1,
		_tabAt = -10,
		_switchAt = nil,
		_phase = "closed",
		_openAt = -10,
		_closeAt = -10,
		_buildAt = -10,
		_stagger = STAGGER_OPEN,
		_scroll = 0,
		_scrollTarget = 0,
		_hover = nil,
		_hoverCtl = nil,
		_focus = nil,
		_infoView = nil,
		_infoPrev = nil,
		_infoAt = -10,
		_note = nil,
		_noteAt = -10,
		_armedAt = -10,
		_drag = nil,
		_touchScroll = nil,
		_listening = nil,
		_serial = 0,
		_heartbeat = nil,
		_versionAt = 0,
		_country = nil,
		_closeHover = 0,
		_tabHover = { 0, 0, 0, 0 },
		_pressAt = {},
		_xhAt = -10,
	}
	for index, button in tabButtons do
		self._tabBase[index] = { Position = button.Position, Gradient = gradientOf(button), Label = button:FindFirstChild("Label") }
	end
	-- header text swap: a second label slides out while the new one slides in
	local labelOut = self._headerLabel:Clone()
	labelOut.Name = "LabelOut"
	labelOut.Parent = header
	self._headerLabelOut = labelOut
	self._headerLabelBase = self._headerLabel.Position
	-- info panel layouts: CROSSHAIR (as imported: preview on top) and the others (header at the top)
	self._infoLayout = {
		Crosshair = { Header = header.Position, Description = description.Position },
		Normal = {
			Header = UDim2.fromScale((13.44 + 396.48 / 2) / INFO_W, (10.56 + 67.2 / 2) / INFO_H),
			Description = UDim2.fromScale((14 + 372 / 2) / INFO_W, (88.7 + 300 / 2) / INFO_H),
		},
	}
	-- a short note line above RESET (key moves, "Back to default")
	local note = description:Clone()
	note.Name = "Note"
	note.Position = UDim2.fromScale(0.5, 0.835)
	note.Size = UDim2.fromScale(0.9, 0.04)
	note.Parent = info
	setText(note, "")
	for _, labelName in { "Text", "Shadow" } do
		local label = note:FindFirstChild(labelName)
		if label ~= nil and label:IsA("TextLabel") then
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.TextYAlignment = Enum.TextYAlignment.Center
			label.TextColor3 = if labelName == "Text" then rgb(255, 214, 214) else label.TextColor3
		end
	end
	note.Visible = false
	self._noteLabel = note
	-- the crosshair preview host
	local host = frame("CrosshairHost", preview)
	host.Size = UDim2.fromScale(0.3, 0.44)
	host.ZIndex = 20
	self._xhHost = host
	setmetatable(self, { __index = SettingsInkShot })

	-- optional systems
	local playerScripts = if Players.LocalPlayer ~= nil then Players.LocalPlayer:FindFirstChild("PlayerScripts") else nil
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	self._keyBinds = tryRequire(findModule(if shared ~= nil then shared:FindFirstChild("Input") else nil, "KeyBinds"))
	self._keyBindsController = tryRequire(findModule(playerScripts, "KeyBindsController"))
	self._audio = tryRequire(findModule(playerScripts, "AudioController"))
	local previewModule = tryRequire(findModule(playerScripts, "CrosshairPreview"))
	if previewModule ~= nil and type(previewModule.new) == "function" then
		-- the real rig at match size: CrosshairPreview sizes itself from the Figma Preview box (395.52 x 269.76)
		local ok, made = pcall(previewModule.new, preview, { Style = "Rifle" })
		if ok then
			self._xhPreview = made
		end
	end
	if self._xhPreview == nil then
		self:_buildFallbackCrosshair()
	end

	-- build every row of every tab now
	local actions = nil
	local kb = self._keyBinds
	if kb ~= nil and type(kb.Actions) == "table" then
		actions = kb.Actions
	end
	local controlItems = InkShotLayout.controlItems(actions or InkShotLayout.FALLBACK_BINDS)
	for tabIndex, tab in InkShotLayout.Tabs do
		local items = if tab.Id == "Controls" then controlItems else tab.Items
		local order = 0
		for _, item in items do
			order += 1
			local ok, view = pcall(buildView, self, item, tabIndex, order)
			if ok then
				table.insert(self._views, view)
			else
				warn("[SettingsInkShot] row skipped: " .. tostring(view))
				order -= 1
			end
		end
	end

	-- buttons
	for index, button in tabButtons do
		local function open()
			self:_selectTab(index)
		end
		table.insert(self._connections, button.Activated:Connect(open))
		Kit.bindActivate(button, open)
	end
	local function back()
		if self:_capturing() then
			return
		end
		self._pressAt.close = now()
		app.Back()
	end
	table.insert(self._connections, close.Activated:Connect(back))
	Kit.bindActivate(close, back)
	local function resetRow()
		self:_resetInfoRow()
	end
	table.insert(self._connections, reset.Activated:Connect(resetRow))
	Kit.bindActivate(reset, resetRow)
	local function resetAllTab()
		self:_resetAllTab()
	end
	table.insert(self._connections, resetAll.Activated:Connect(resetAllTab))
	Kit.bindActivate(resetAll, resetAllTab)

	-- values
	table.insert(self._connections, app.Settings.RowChanged:Connect(function(key: string, _value: any)
		for _, view in self._views do
			if view.Item.Kind == "Setting" and keyOf(self, view) == key then
				if self._drag ~= nil and self._drag.View == view then
					syncView(self, view, false)
				else
					syncView(self, view, true)
				end
				if self._tab == 2 then
					self._xhAt = now()
				end
			end
		end
	end))
	table.insert(self._connections, app.DeviceChanged:Connect(function()
		for _, view in self._views do
			syncView(self, view, false)
		end
		self:_refreshShown()
	end))
	local controller = self._keyBindsController
	if controller ~= nil then
		local connection = connectSignal(controller.Changed, function()
			self._bindsDirty = true
		end)
		if connection ~= nil then
			table.insert(self._connections, connection)
		end
	end

	-- pointer: hover, wheel, touch scroll, slider drags
	table.insert(self._connections, UserInputService.InputChanged:Connect(function(input: InputObject)
		if not root.Visible then
			return
		end
		local inputKind = input.UserInputType
		if inputKind == Enum.UserInputType.MouseMovement then
			self:_pointerAt(input.Position)
			local drag = self._drag
			if drag ~= nil and drag.Mouse then
				self:_dragTo(drag.View, input.Position.X)
			end
		elseif inputKind == Enum.UserInputType.MouseWheel then
			if self:_overList(input.Position) then
				self:_scrollBy(-input.Position.Z * 90)
			end
		elseif inputKind == Enum.UserInputType.Touch then
			local drag = self._drag
			if drag ~= nil and drag.Input == input then
				self:_dragTo(drag.View, input.Position.X)
			end
			local touch = self._touchScroll
			if touch ~= nil and touch.Input == input then
				local k = self:_boardScale()
				self:_scrollTo(touch.Start - (input.Position.Y - touch.Y) / k, true)
			end
		end
	end))
	table.insert(self._connections, UserInputService.InputBegan:Connect(function(input: InputObject)
		if not root.Visible or self._drag ~= nil then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch and self:_overList(input.Position) then
			self._touchScroll = { Input = input, Y = input.Position.Y, Start = self._scrollTarget }
		end
	end))
	table.insert(self._connections, UserInputService.InputEnded:Connect(function(input: InputObject)
		local drag = self._drag
		if drag ~= nil and (input == drag.Input or input.UserInputType == Enum.UserInputType.MouseButton1) then
			drag.View.ReleaseAt = now()
			self._drag = nil
			self:_playSample(drag.View)
		end
		local touch = self._touchScroll
		if touch ~= nil and touch.Input == input then
			self._touchScroll = nil
		end
	end))
	table.insert(self._connections, GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local view = self._byHit[GuiService.SelectedObject]
		if view ~= nil then
			self:_focusView(view, true)
		end
	end))

	-- buttons this screen animates by Size: UiFx keeps its sounds and selection ring, not its own hover / press scale
	local uiFx = tryRequire(findModule(if playerScripts ~= nil then playerScripts:FindFirstChild("Client") else nil, "UiFx"))
	if uiFx ~= nil and type(uiFx.Button) == "function" then
		local animated = { close, reset, resetAll }
		for _, view in self._views do
			for _, pill in view.Pills or {} do
				table.insert(animated, pill.Button)
			end
		end
		for _, button in animated do
			pcall(uiFx.Button, button, { HoverScale = 1, PressScale = 1 })
		end
	end

	self:_installBridge()
	gui:SetAttribute("SettingsBound", true)
	for _, view in self._views do
		syncView(self, view, false)
	end
	self:_refreshShown()
	self:_render(now())
	return self :: SettingsInkShot
end

----------------------------------------------------------------------------------------------------------- tabs / shown rows
function SettingsInkShot._refreshShown(self: any)
	local order = 0
	local first = true
	for _, view in self._views do
		local shown = view.TabIndex == self._tab and isShown(self, view)
		view.Shown = shown
		view.Slot.Visible = shown
		if shown then
			order += 1
			view.Order = order
			view.GapBefore = if view.Kind == "Header" and not first then GAP_BEFORE_HEADER else 0
			first = false
		end
	end
	self:_refreshBinds()
	self:_chain()
end

function SettingsInkShot._chain(self: any)
	local hits = {}
	for _, view in self._views do
		if view.Shown and view.Hit ~= nil then
			table.insert(hits, view.Hit)
		end
	end
	if self._tab ~= 4 then
		table.insert(hits, self._reset)
		table.insert(hits, self._resetAllBtn)
	end
	if #hits > 0 then
		Kit.chain(hits, false, false)
	end
	local top = {}
	for _, button in self._tabs do
		table.insert(top, button)
	end
	table.insert(top, self._close)
	Kit.chain(top, true, true)
	for _, object in top do
		object.NextSelectionDown = hits[1]
	end
	if hits[1] ~= nil then
		hits[1].NextSelectionUp = self._tabs[self._tab]
	end
end

-- true while a key capture runs (or still holds the mouse button it took): the panel's buttons ignore that click
function SettingsInkShot._capturing(self: any): boolean
	if self._listening ~= nil then
		return true
	end
	local controller = self._keyBindsController
	if controller ~= nil and type(controller.IsCapturing) == "function" then
		local ok, busy = pcall(controller.IsCapturing, controller)
		return ok and busy == true
	end
	return false
end

function SettingsInkShot._selectTab(self: any, index: number)
	if self:_capturing() then
		return
	end
	self._pressAt["tab" .. index] = now()
	if index == self._tab or self._switchAt ~= nil then
		return
	end
	self:_cancelListen()
	self._tabFrom = self._tab
	self._tab = index
	self._tabAt = now()
	self._switchAt = now() + 0.14 -- the old rows fold, then the new ones unroll
	self._armedAt = -10
	self._app.Cue("Toggle")
end

function SettingsInkShot._firstSetting(self: any): View?
	for _, view in self._views do
		if view.Shown and view.Hit ~= nil then
			return view
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------------- focus / info
function SettingsInkShot._pickInfo(self: any, view: View?)
	if view == nil or view == self._infoView or view.Item.Title == nil then
		return
	end
	self._infoPrev = self._infoView
	self._infoView = view
	self._infoAt = now()
	setText(self._headerLabelOut, if self._infoPrev ~= nil then self._infoPrev.Item.Title or "" else "")
	setText(self._headerLabel, view.Item.Title or "")
	setText(self._description, view.Item.Info or "")
	setGraphemes(self._description, 0)
end

function SettingsInkShot._focusView(self: any, view: View, fromSelection: boolean)
	self._focus = view
	self:_pickInfo(view)
	if fromSelection then
		self:_scrollIntoView(view)
	end
end

function SettingsInkShot._activateView(self: any, view: View)
	self:_focusView(view, false)
	if view.Kind == "Toggle" then
		local pills = view.Pills or {}
		local current = settingValue(self, view)
		for _, pill in pills do
			if pill.Value ~= current then
				self:_pick(view, pill.Value)
				return
			end
		end
	elseif view.Kind == "Choice" then
		local key = keyOf(self, view)
		if key ~= nil then
			self._app.Settings:Cycle(key, 1)
			self._app.Cue("Toggle")
		end
	elseif view.Kind == "Bind" then
		self:_listen(view, 1)
	end
end

function SettingsInkShot._pick(self: any, view: View, value: any)
	if self:_capturing() then
		return
	end
	self:_focusView(view, false)
	local key = keyOf(self, view)
	if key == nil then
		return
	end
	for _, pill in view.Pills or {} do
		if pill.Value == value then
			pill.PressAt = now()
		end
	end
	if self._app.Settings:Value(key) ~= value then
		view.PillFrom = self._app.Settings:Value(key)
		view.PillAt = now()
		self._app.Settings:SetValue(key, value)
		self._app.Cue("Toggle")
	end
end

function SettingsInkShot._noteText(self: any, text: string)
	self._note = text
	self._noteAt = now()
	setText(self._noteLabel, text)
end

function SettingsInkShot._resetInfoRow(self: any)
	if self:_capturing() then
		return
	end
	self._pressAt.reset = now()
	local view = self._infoView
	if view == nil then
		return
	end
	view.FlashAt = now()
	if view.Kind == "Bind" then
		local controller = self._keyBindsController
		if controller ~= nil and type(controller.Reset) == "function" then
			pcall(controller.Reset, controller, view.Item.Action)
			self._bindsDirty = true
		end
	else
		local key = keyOf(self, view)
		local row = if key ~= nil then SettingsLayout.findRow(key) else nil
		if row ~= nil then
			self._app.Settings:SetValue(key :: string, row.Default)
		end
	end
	self:_noteText("Back to default")
	self._app.Cue("Toggle")
end

function SettingsInkShot._resetAllTab(self: any)
	if self:_capturing() then
		return
	end
	self._pressAt.resetAll = now()
	local t = now()
	if t - self._armedAt > 2.5 then
		self._armedAt = t -- the first press asks "SURE?"
		setText(self._resetAllBtn:FindFirstChild("Label"), "SURE?")
		self._app.Cue("Tick")
		return
	end
	self._armedAt = -10
	setText(self._resetAllBtn:FindFirstChild("Label"), "RESET ALL")
	local index = 0
	local controller = self._keyBindsController
	for _, view in self._views do
		if view.Shown and view.Hit ~= nil then
			index += 1
			view.FlashAt = t + index * 0.03
			if view.Kind == "Bind" then
				if controller ~= nil and type(controller.Reset) == "function" then
					pcall(controller.Reset, controller, view.Item.Action)
				end
			else
				local key = keyOf(self, view)
				local row = if key ~= nil then SettingsLayout.findRow(key) else nil
				if row ~= nil then
					local default = row.Default
					task.delay(index * 0.03, function()
						self._app.Settings:SetValue(key :: string, default)
					end)
				end
			end
		end
	end
	self._bindsDirty = true
	self._app.Toast(InkShotLayout.Tabs[self._tab].Label .. " back to defaults", nil)
	self._app.Cue("Toggle")
end

----------------------------------------------------------------------------------------------------------- key binds
function SettingsInkShot._bindKeys(self: any, view: View): { string? }
	local controller = self._keyBindsController
	if controller ~= nil and type(controller.Get) == "function" then
		local ok, keys = pcall(controller.Get, controller, view.Item.Action)
		if ok and type(keys) == "table" then
			return keys
		end
	end
	return (view.Item.Default or {}) :: any
end

function SettingsInkShot._refreshBinds(self: any)
	self._bindsDirty = false
	for _, view in self._views do
		if view.Kind == "Bind" and view.Boxes ~= nil then
			local keys = self:_bindKeys(view)
			for slot, box in view.Boxes do
				local key = keys[slot]
				local shown = key or ""
				if box.Shown ~= shown then
					if box.Shown ~= "\0" then
						box.PopAt = now()
					end
					box.Shown = shown
					local mouse = shown == "MouseButton1" or shown == "MouseButton2" or shown == "MouseButton3"
					box.MouseLeft.Visible = shown == "MouseButton1" or shown == "MouseButton3"
					box.MouseRight.Visible = shown == "MouseButton2"
					box.Keycap.Visible = shown ~= "" and not mouse
					local text = InkShotLayout.keyText(shown)
					box.Key.Text = text
					local wide = #text > 1
					local base = box.KeycapSize
					box.CapSize = if wide then UDim2.new(math.min(0.9, base.X.Scale * (0.55 + 0.32 * #text)), base.X.Offset, base.Y.Scale, base.Y.Offset) else base
					box.Keycap.Size = box.CapSize
					box.Key.Size = if wide then UDim2.fromScale(0.86, 0.5) else box.KeySize
				end
			end
		end
	end
end

function SettingsInkShot._cancelListen(self: any)
	local listen = self._listening
	if listen == nil then
		return
	end
	self._listening = nil
	if listen.Cancel ~= nil then
		pcall(listen.Cancel)
	end
end

function SettingsInkShot._listen(self: any, view: View, slot: number)
	if self:_capturing() then
		return
	end
	self:_focusView(view, false)
	local controller = self._keyBindsController
	if controller == nil or type(controller.Capture) ~= "function" or (type(controller.IsEnabled) == "function" and not controller:IsEnabled()) then
		self:_noteText("Keys can't be changed yet")
		return
	end
	self:_cancelListen()
	local token = {}
	local listen: any = { View = view, Slot = slot, At = now(), Token = token }
	self._listening = listen
	local ok, cancel = pcall(controller.Capture, controller, function(keyName: string?)
		if self._listening ~= listen then
			return
		end
		self._listening = nil
		self:_captured(view, slot, keyName)
	end)
	if ok then
		listen.Cancel = cancel
	else
		self._listening = nil
		self:_noteText("Keys can't be changed right now")
	end
end

function SettingsInkShot._captured(self: any, view: View, slot: number, keyName: string?)
	local controller = self._keyBindsController
	if keyName == nil or keyName == "Escape" then
		self:_noteText("Cancelled")
		return
	end
	if keyName == "Backspace" or keyName == "Delete" then
		if slot == 2 and type(controller.Clear) == "function" then
			pcall(controller.Clear, controller, view.Item.Action, 2)
			self:_noteText("Second box cleared")
		else
			self:_noteText("The first box can't be empty")
		end
		self._bindsDirty = true
		return
	end
	local okReserved, reserved = pcall(function(): boolean
		local kb = self._keyBinds
		return kb ~= nil and type(kb.IsReserved) == "function" and kb.IsReserved(keyName) == true
	end)
	if okReserved and reserved then
		self:_noteText(InkShotLayout.keyText(keyName) .. " is RESERVED")
		self._app.Cue("Error")
		return
	end
	local ok, result = pcall(controller.Set, controller, view.Item.Action, slot, keyName)
	if not ok or type(result) ~= "table" then
		self:_noteText("That key can't be used")
		self._app.Cue("Error")
		return
	end
	if result.Error ~= nil then
		local errors = {
			Reserved = InkShotLayout.keyText(keyName) .. " is RESERVED",
			ReadOnly = "Keys can't be changed right now",
			MainRequired = "The first box can't be empty",
		}
		self:_noteText(errors[result.Error] or "That key can't be used")
		self._app.Cue("Error")
		self._bindsDirty = true
		return
	end
	local text = InkShotLayout.keyText(keyName)
	if result.Moved ~= nil then
		local other = self:_bindView(result.Moved.Action)
		if other ~= nil and other.Boxes ~= nil and other.Boxes[result.Moved.Slot] ~= nil then
			other.Boxes[result.Moved.Slot].BadAt = now()
		end
		local otherLabel = if other ~= nil then other.Item.Label else tostring(result.Moved.Action)
		if result.Restored ~= nil then
			self:_noteText(string.format("%s moved from %s · %s is back on %s", text, otherLabel, otherLabel, InkShotLayout.keyText(result.Restored.Key)))
		elseif result.NoKey ~= nil then
			self:_noteText(string.format("%s moved from %s · %s has no key now", text, otherLabel, otherLabel))
		else
			self:_noteText(string.format("%s moved from %s", text, otherLabel))
		end
	else
		self:_noteText(view.Item.Label .. " is on " .. text)
	end
	self._bindsDirty = true
	self._app.Cue("Toggle")
end

function SettingsInkShot._bindView(self: any, action: string): View?
	for _, view in self._views do
		if view.Kind == "Bind" and view.Item.Action == action then
			return view
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------------- pointer
function SettingsInkShot._boardScale(self: any): number
	local size = self._board.AbsoluteSize
	return if size.Y > 0 then size.Y / BOARD_H else 1
end

function SettingsInkShot._objectsAt(self: any, position: Vector3 | Vector2): { GuiObject }
	local playerGui = self.Gui.Parent
	if playerGui == nil or not playerGui:IsA("PlayerGui") then
		return {}
	end
	local ok, objects = pcall(function(): any
		return (playerGui :: PlayerGui):GetGuiObjectsAtPosition(position.X, position.Y)
	end)
	return if ok then objects else {}
end

function SettingsInkShot._overList(self: any, position: Vector3 | Vector2): boolean
	for _, object in self:_objectsAt(position) do
		if object == self._list or object:IsDescendantOf(self._list) then
			return true
		end
	end
	return false
end

function SettingsInkShot._pointerAt(self: any, position: Vector3 | Vector2)
	local hover: View? = nil
	local control: string? = nil
	for _, object in self:_objectsAt(position) do
		local a: Instance? = object
		while a ~= nil and a ~= self.Gui do
			local view = self._rootToView[a]
			if view ~= nil and hover == nil then
				hover = view
			end
			if control == nil then
				if a == self._close then
					control = "close"
				else
					for index, button in self._tabs do
						if a == button then
							control = "tab" .. index
						end
					end
				end
			end
			a = a.Parent
		end
	end
	self._hover = hover
	self._hoverCtl = control
	if hover ~= nil and hover.Item.Title ~= nil then
		self:_pickInfo(hover)
	end
end

function SettingsInkShot._startDrag(self: any, view: View, input: InputObject)
	self:_focusView(view, false)
	self._drag = { View = view, Input = input, Mouse = input.UserInputType == Enum.UserInputType.MouseButton1 }
	self:_dragTo(view, input.Position.X)
end

function SettingsInkShot._playSample(self: any, view: View)
	local cue = SAMPLE_CUE[view.Item.Key or ""]
	local audio = self._audio
	if cue == nil or audio == nil or type(audio.Play) ~= "function" then
		return
	end
	pcall(audio.Play, audio, cue)
end

function SettingsInkShot._dragTo(self: any, view: View, x: number)
	local track = view.Track
	local key = keyOf(self, view)
	if track == nil or key == nil then
		return
	end
	local width = track.AbsoluteSize.X
	if width <= 0 then
		return
	end
	-- the knob stays inside the track (PLAN C4): its centre runs from half a knob in to half a knob from the end
	local knobShare = (view.KnobSize :: UDim2).X.Scale
	local fraction = ((x - track.AbsolutePosition.X) / width - knobShare / 2) / math.max(1 - knobShare, 0.01)
	local before = self._app.Settings:Value(key)
	self._app.Settings:SetFraction(key, clamp01(fraction))
	if self._app.Settings:Value(key) ~= before then
		self._app.Cue("Tick")
	end
end

----------------------------------------------------------------------------------------------------------- scrolling
function SettingsInkShot._contentHeight(self: any): number
	local total = 0
	for _, view in self._views do
		if view.Shown then
			total += view.GapBefore + view.FullH + view.GapAfter
		end
	end
	return total
end

function SettingsInkShot._scrollTo(self: any, target: number, instant: boolean?)
	local maximum = math.max(0, self:_contentHeight() - LIST_H)
	self._scrollTarget = math.clamp(target, 0, maximum)
	if instant then
		self._scroll = self._scrollTarget
	end
end

function SettingsInkShot._scrollBy(self: any, delta: number)
	self:_scrollTo(self._scrollTarget + delta)
end

function SettingsInkShot._scrollIntoView(self: any, view: View)
	local top = 0
	for _, other in self._views do
		if other.Shown then
			if other == view then
				break
			end
			top += other.GapBefore + other.FullH + other.GapAfter
		end
	end
	top += view.GapBefore
	local bottom = top + view.FullH
	if top < self._scrollTarget then
		self:_scrollTo(top - 16)
	elseif bottom > self._scrollTarget + LIST_H then
		self:_scrollTo(bottom - LIST_H + 16)
	end
end

----------------------------------------------------------------------------------------------------------- crosshair preview fallback
function SettingsInkShot._buildFallbackCrosshair(self: any)
	local host = self._xhHost
	local parts = {}
	for _, name in { "Dot", "Left", "Right", "Up", "Down" } do
		local back = frame(name .. "Back", host)
		back.BackgroundTransparency = 0
		back.BackgroundColor3 = rgb(14, 22, 32)
		back.ZIndex = 21
		local front = frame(name, host)
		front.BackgroundTransparency = 0
		front.BackgroundColor3 = Color3.new(1, 1, 1)
		front.ZIndex = 22
		parts[name] = { Front = front, Back = back }
	end
	self._xhParts = parts
end

function SettingsInkShot._drawCrosshair(self: any, t: number)
	local settings = self._app.Settings
	local function value(key: string, fallback: number): number
		local v = settings:Value(key)
		return if type(v) == "number" then v else fallback
	end
	local pop = punch(t - self._xhAt, 1, 1.25)
	if self._xhPreview ~= nil then
		if self._xhApplied ~= self._xhAt then
			self._xhApplied = self._xhAt
			pcall(function()
				self._xhPreview:Apply(nil)
			end)
			if self._xhAt > 0 and type(self._xhPreview.Pop) == "function" then
				pcall(self._xhPreview.Pop, self._xhPreview)
			end
		end
		return
	end
	local parts = self._xhParts
	if parts == nil then
		return
	end
	local k = self:_boardScale() * pop
	local dot = value("CrosshairDot", 3) * k
	local width = value("CrosshairWidth", 3) * k
	local length = value("CrosshairLength", 8) * k
	local gap = 6 * k
	local color = Color3.fromRGB(value("CrosshairR", 255), value("CrosshairG", 255), value("CrosshairB", 255))
	local outline = settings:Value("CrosshairOutline") ~= false
	local stroke = 1.4 * k
	local function place(name: string, x: number, y: number, w: number, h: number, show: boolean)
		local p = parts[name]
		p.Front.Visible = show
		p.Back.Visible = show and outline
		p.Front.BackgroundColor3 = color
		p.Front.Position = UDim2.new(0.5, x, 0.5, y)
		p.Front.Size = UDim2.fromOffset(w, h)
		p.Back.Position = UDim2.new(0.5, x, 0.5, y)
		p.Back.Size = UDim2.fromOffset(w + stroke * 2, h + stroke * 2)
	end
	place("Dot", 0, 0, dot, dot, dot > 0.05)
	local bars = length > 0.05 and width > 0.05
	place("Left", -(gap + length / 2), 0, length, width, bars)
	place("Right", gap + length / 2, 0, length, width, bars)
	place("Up", 0, -(gap + length / 2), width, length, bars)
	place("Down", 0, gap + length / 2, width, length, bars)
end

----------------------------------------------------------------------------------------------------------- render
local function rowAppear(self: any, view: View, t: number, visibleCount: number): (number, number)
	local index = math.min(view.Order, 14) - 1
	local start = self._buildAt + index * self._stagger
	local u = seg(t, start, ROW_GROW)
	local h = outCubic(u)
	local slide = -10 * (1 - outCubic(u))
	if self._phase == "closing" then
		local foldStart = self._closeAt + math.max(0, visibleCount - view.Order) * 0.014
		h *= 1 - inCubic(seg(t, foldStart, 0.13)) * 0.999
	end
	if self._switchAt ~= nil and view.TabIndex == self._tabFrom then
		h *= 1 - inCubic(seg(t, self._tabAt, 0.12)) * 0.999
	end
	return h, slide
end

function SettingsInkShot._render(self: any, t: number)
	local phase = self._phase
	local closing = phase == "closing"
	local closeAge = t - self._closeAt
	local openAt = self._openAt
	-- (PLAN D15) the world behind blurs a little while the panel is open
	local openK = if phase == "closed" then 0 elseif closing then 1 - outCubic(seg(closeAge, 0.1, 0.28)) else outCubic(seg(t, openAt, 0.25))
	self:_blurWorld(openK)

	-- a tab switch: once the old rows have folded, the new tab's rows unroll
	if self._switchAt ~= nil and t >= self._switchAt then
		self._switchAt = nil
		self:_refreshShown()
		self._buildAt = t
		self._stagger = STAGGER_TAB
		self:_scrollTo(0, true)
		self._infoView = nil
		self._focus = nil
		self:_pickInfo(self:_firstSetting())
	end

	-- tabs drop in 0.05 s apart, lift away on close; the chosen one gets the lighter face
	local selU = seg(t, self._tabAt, 0.2)
	for index, button in self._tabs do
		local base = self._tabBase[index]
		local start = openAt + 0.04 + 0.05 * (index - 1)
		local y = -26 * (1 - outBack(seg(t, start, 0.3), 1.4))
		if closing then
			y -= 22 * outCubic(seg(closeAge, 0.06 + 0.03 * (4 - index), 0.16))
		end
		local press = punch(t - (self._pressAt["tab" .. index] or -10), 0.94, 1.03)
		button.Position = offsetPx(base.Position, 0, y * press, TABS_W, TABS_H)
		button.Visible = t >= start and not (closing and closeAge > 0.06 + 0.03 * (4 - index) + 0.16)
		local hoverTarget = if self._hoverCtl == "tab" .. index then 1 else 0
		self._tabHover[index] += (hoverTarget - self._tabHover[index]) * 0.25
		local selected = if index == self._tab then (if self._tabFrom == self._tab then 1 else selU) elseif index == self._tabFrom then 1 - selU else 0
		local k = math.max(selected, self._tabHover[index] * 0.45)
		if base.Gradient ~= nil then
			base.Gradient.Color = lerpSeq(TAB_NORMAL, TAB_SELECTED, k)
		end
		setTextColor(base.Label, if k > 0.5 then Color3.new(1, 1, 1) else rgb(217, 217, 217))
	end
	-- the white underline slides between tabs
	do
		local from, to = self._tabBase[self._tabFrom].Position, self._tabBase[self._tab].Position
		local fromW, toW = self._tabs[self._tabFrom].Size.X.Scale, self._tabs[self._tab].Size.X.Scale
		local u = outCubic(seg(t, self._tabAt, 0.24))
		local inset = 28 / TABS_W
		local underline = self._underline
		local base = self._underlineBase
		underline.Position = UDim2.new(lerp(from.X.Scale, to.X.Scale, u), 0, base.Y.Scale, base.Y.Offset)
		underline.Size = UDim2.new(lerp(fromW, toW, u) - inset, 0, underline.Size.Y.Scale, underline.Size.Y.Offset)
		underline.Visible = t - openAt > 0.3 and not (closing and closeAge > 0.12)
	end
	-- the X pops in with a quarter spin; hover turns it
	do
		local u = seg(t, openAt + 0.26, 0.32)
		local size = lerp(0.3, 1, outBack(u, 2.2))
		local rotation = -90 * (1 - outCubic(u))
		if closing then
			size *= 1 - 0.5 * seg(closeAge, 0, 0.14)
		end
		local hoverTarget = if self._hoverCtl == "close" then 1 else 0
		self._closeHover += (hoverTarget - self._closeHover) * 0.25
		size *= punch(t - (self._pressAt.close or -10), 0.85, 1.08) * (1 + 0.08 * self._closeHover)
		rotation += 90 * self._closeHover
		self._close.Size = scaled(self._closeBase.Size, size)
		self._close.Rotation = rotation
		self._close.Visible = t >= openAt + 0.26 and not (closing and closeAge > 0.14)
	end

	-- the list: wide on CREDITS, rows unroll / fold, scrolling
	local wideU = if self._tab == 4 then outCubic(seg(t, self._tabAt, 0.3)) elseif self._tabFrom == 4 then 1 - outCubic(seg(t, self._tabAt, 0.3)) else 0
	local listW = lerp(LIST_W, LIST_W_WIDE, wideU)
	local rowW = lerp(ROW_W, ROW_W_WIDE, wideU)
	local listLeft = 357
	self._list.Size = UDim2.fromScale(listW / BOARD_W, self._listBase.Size.Y.Scale)
	self._list.Position = UDim2.fromScale((listLeft + listW / 2) / BOARD_W, self._listBase.Position.Y.Scale)
	self._scroll += (self._scrollTarget - self._scroll) * 0.22
	local visibleCount = 0
	do
		local acc = 0
		for _, view in self._views do
			if view.Shown then
				if acc - self._scroll < LIST_H then
					visibleCount += 1
				end
				acc += view.GapBefore + view.FullH + view.GapAfter
			end
		end
	end
	local y = -self._scroll
	for _, view in self._views do
		if view.Shown or (self._switchAt ~= nil and view.TabIndex == self._tabFrom) then
			local h, slide = rowAppear(self, view, t, visibleCount)
			local full = view.GapBefore + view.FullH + view.GapAfter
			local current = math.max(full * h, 0.5)
			local slot = view.Slot
			slot.Visible = h > 0.002
			slot.Size = UDim2.fromScale(rowW / listW, current / LIST_H)
			slot.Position = UDim2.fromScale((rowW / 2) / listW, (y + current / 2) / LIST_H)
			local root = view.Root
			root.Size = UDim2.fromScale(1, view.FullH / current)
			root.Position = UDim2.fromScale(0.5, (view.GapBefore + view.FullH / 2 + slide) / current)
			if view.Shown then
				y += current
			end
			if view.Kind ~= "Header" then
				self:_renderRow(view, t)
			end
		end
	end
	-- the scrollbar thumb
	do
		local full = self:_contentHeight()
		local bar = self._scrollbar
		if full > LIST_H + 1 then
			local h = math.max(60, LIST_H * LIST_H / full)
			local maximum = full - LIST_H
			local top = (self._scroll / maximum) * (LIST_H - h)
			bar.Visible = t - self._buildAt > 0.3 and not closing
			bar.Size = UDim2.fromScale(7.7 / listW, h / LIST_H)
			bar.Position = UDim2.fromScale((listW - 7.6) / listW, (top + h / 2) / LIST_H)
		else
			bar.Visible = false
		end
	end

	-- info panel: slides in from the right; hidden on CREDITS
	do
		local show = if self._tab == 4 then 1 - outCubic(seg(t, self._tabAt, 0.26)) elseif self._tabFrom == 4 then outCubic(seg(t, self._tabAt, 0.26)) else 1
		local x = 48 * (1 - outCubic(seg(t, openAt + 0.22, 0.34))) + 60 * (1 - show)
		if closing then
			x += 40 * outCubic(seg(closeAge, 0, 0.18))
		end
		self._info.Position = offsetPx(self._infoBase, x, 0, BOARD_W, BOARD_H)
		self._info.Visible = t >= openAt + 0.22 and show > 0.02 and not (closing and closeAge > 0.18)
		self:_renderInfo(t)
	end
	-- RESET ALL rises in; "SURE?" glows while armed
	do
		local show = if self._tab == 4 then 1 - outCubic(seg(t, self._tabAt, 0.2)) elseif self._tabFrom == 4 then outCubic(seg(t, self._tabAt, 0.2)) else 1
		local y = 26 * (1 - outBack(seg(t, openAt + 0.42, 0.3), 1.6)) + 30 * (1 - show)
		if closing then
			y += 20 * outCubic(seg(closeAge, 0, 0.16))
		end
		local armed = t - self._armedAt < 2.5
		if not armed and self._armedAt > 0 then
			self._armedAt = -10
			setText(self._resetAllBtn:FindFirstChild("Label"), "RESET ALL")
		end
		local size = punch(t - (self._pressAt.resetAll or -10), 0.92, 1.06) * (if armed then 1 + 0.025 * math.sin((t - self._armedAt) * 12) else 1)
		local base = self._resetAllBase
		self._resetAllBtn.Position = offsetPx(base.Position, 0, y, BOARD_W, BOARD_H)
		self._resetAllBtn.Size = scaled(base.Size, size)
		self._resetAllBtn.Visible = t >= openAt + 0.42 and show > 0.02 and not (closing and closeAge > 0.16)
		local gradient = gradientOf(self._resetAllBtn)
		if gradient ~= nil then
			local glow = if armed then 0.35 + 0.25 * math.sin((t - self._armedAt) * 12) else 0
			gradient.Color = lerpSeq(seq3(rgb(232, 32, 42), rgb(181, 16, 26), rgb(122, 6, 16)), seq3(GLOW_WARM, rgb(232, 70, 40), rgb(150, 20, 16)), glow)
		end
	end
	-- version line: place version, your country, your ping
	if self._version ~= nil then
		self._version.Visible = t >= openAt + 0.5 and not (closing and closeAge > 0.15)
		if t - self._versionAt > 1 then
			self._versionAt = t
			self:_updateVersion()
		end
	end
	if self._bindsDirty then
		self:_refreshBinds()
	end
end

function SettingsInkShot._renderRow(self: any, view: View, t: number)
	local hoverTarget = if self._hover == view then 1 else 0
	view.HoverK += (hoverTarget - view.HoverK) * 0.3
	local hover = view.HoverK
	local flash = 0
	if view.FlashAt > 0 then
		local age = t - view.FlashAt
		if age >= 0 and age < 0.5 then
			flash = (if age < 0.03 then age / 0.03 else 1 - (age - 0.03) / 0.47) * 0.5
		end
	end
	if view.Gradient ~= nil then
		local color = lerpSeq(ROW_NORMAL, ROW_HOVER, hover)
		view.Gradient.Color = if flash > 0 then lerpSeq(color, ROW_FLASH, flash) else color
	end
	if view.Accent ~= nil then
		view.Accent.Size = UDim2.fromScale((4 / ROW_W) * hover, 0.9)
		view.Accent.Position = UDim2.fromScale((2 / ROW_W) * hover, 0.45)
		view.Accent.Visible = hover > 0.02
	end
	if view.Focus ~= nil then
		local focused = self._focus == view
		view.Focus.Enabled = focused
		if focused then
			local pulse = 0.5 + 0.5 * math.sin(t * 5)
			view.Focus.Color = Color3.new(1, 1, 1):Lerp(rgb(170, 170, 170), pulse * 0.6)
		end
	end
	local label = view.Root:FindFirstChild("Label") :: GuiObject?
	if label ~= nil then
		local base = label:GetAttribute("BaseX")
		if base == nil then
			label:SetAttribute("BaseX", label.Position.X.Scale)
			base = label.Position.X.Scale
		end
		label.Position = UDim2.new((base :: number) + (6 / ROW_W) * hover, 0, label.Position.Y.Scale, label.Position.Y.Offset)
	end

	if view.Kind == "Slider" then
		local row = view.Row
		local display: number
		if view.GlideAt > 0 and t - view.GlideAt < view.GlideFor then
			display = lerp(view.GlideFrom, view.GlideTo, outCubic(clamp01((t - view.GlideAt) / view.GlideFor)))
		else
			display = view.GlideTo
		end
		view.Display = display
		local fraction = SettingsLayout.fraction(row, display)
		local knobShare = (view.KnobSize :: UDim2).X.Scale
		local centre = knobShare / 2 + fraction * (1 - knobShare)
		local fill = view.Fill :: GuiObject
		fill.Size = UDim2.new(centre, 0, fill.Size.Y.Scale, fill.Size.Y.Offset)
		fill.Position = UDim2.new(centre / 2, 0, fill.Position.Y.Scale, fill.Position.Y.Offset)
		local knob = view.Knob :: GuiObject
		knob.Position = UDim2.new(centre, 0, knob.Position.Y.Scale, knob.Position.Y.Offset)
		local held = self._drag ~= nil and self._drag.View == view
		local size = if held then 1.1 else punch(t - view.ReleaseAt, 1, 1.1)
		knob.Size = scaled(view.KnobSize :: UDim2, size)
		local shownValue = if held then (self._app.Settings:Value(keyOf(self, view) :: string) :: number) else display
		setText(view.ValueText, InkShotLayout.formatNumber(view.Item.Display, shownValue))
	elseif view.Pills ~= nil then
		local current = settingValue(self, view)
		local age = t - view.PillAt
		for _, pill in view.Pills do
			local chosen = pill.Value == current
			local was = pill.Value == view.PillFrom and not chosen
			local k: number
			if age >= 0 and age < 0.16 then
				k = if chosen then outCubic(age / 0.16) elseif was then 1 - outCubic(age / 0.16) else 0
			else
				k = if chosen then 1 else 0
			end
			local look = if pill.Kind == "Off" then PILL.Off else PILL.On
			if pill.Gradient ~= nil then
				pill.Gradient.Color = lerpSeq(PILL.Dim.Seq, look.Seq, k)
			end
			if pill.Stroke ~= nil then
				pill.Stroke.Color = PILL.Dim.Stroke:Lerp(look.Stroke, k)
			end
			setTextColor(pill.Button:FindFirstChild("Label"), Color3.new(1, 1, 1):Lerp(rgb(150, 150, 150), 1 - k))
			local base = pill.Button:GetAttribute("BaseSize")
			if base == nil then
				pill.Button:SetAttribute("BaseSize", pill.Button.Size)
				base = pill.Button.Size
			end
			pill.Button.Size = scaled(base :: UDim2, punch(t - pill.PressAt, 0.9, 1.08))
			local sweepAge = t - view.PillAt
			if chosen and sweepAge >= 0 and sweepAge < 0.4 then
				pill.Shine.Visible = true
				pill.Shine.Position = UDim2.fromScale(lerp(-0.3, 1.3, outCubic(sweepAge / 0.4)), 0.5)
			else
				pill.Shine.Visible = false
			end
		end
	elseif view.Boxes ~= nil then
		local listen = self._listening
		for slot, box in view.Boxes do
			local listening = listen ~= nil and listen.View == view and listen.Slot == slot
			local la = if listening then t - listen.At else 0
			box.Listen.Enabled = listening and (math.floor(la * 4) % 2 == 0)
			box.Dots.Visible = listening
			if listening then
				box.Dots.Text = string.rep("•", 1 + math.floor(la * 3) % 3)
			end
			local mouse = box.Shown == "MouseButton1" or box.Shown == "MouseButton2" or box.Shown == "MouseButton3"
			box.Keycap.Visible = not listening and box.Shown ~= "" and not mouse
			box.MouseLeft.Visible = not listening and (box.Shown == "MouseButton1" or box.Shown == "MouseButton3")
			box.MouseRight.Visible = not listening and box.Shown == "MouseButton2"
			box.Timer.Visible = listening
			box.Timer.Size = UDim2.fromScale(0.8 * clamp01(1 - la / 5), 0.06)
			local popAge = t - box.PopAt
			local pop = if popAge >= 0 and popAge < 0.26 then (if popAge < 0.12 then lerp(0.3, 1.18, outCubic(popAge / 0.12)) else lerp(1.18, 1, outCubic((popAge - 0.12) / 0.14))) else 1
			box.Keycap.Size = scaled(box.CapSize, pop)
			local badAge = t - box.BadAt
			local bad = if badAge >= 0 and badAge < 0.6 then math.abs(math.sin(badAge / 0.6 * math.pi * 2)) else 0
			if box.Gradient ~= nil then
				box.Gradient.Color = lerpSeq(BOX_NORMAL, BOX_BAD, bad)
			end
		end
	end
end

function SettingsInkShot._renderInfo(self: any, t: number)
	local tabId = InkShotLayout.Tabs[self._tab].Id
	local showingTab = if self._switchAt ~= nil then InkShotLayout.Tabs[self._tabFrom].Id else tabId
	local crosshair = showingTab == "Crosshair"
	local layout = if crosshair then self._infoLayout.Crosshair else self._infoLayout.Normal
	self._preview.Visible = crosshair
	self._header.Position = layout.Header
	self._description.Position = layout.Description
	if crosshair then
		local art = self._preview:FindFirstChild("Art") :: GuiObject?
		if art ~= nil then
			local base = art:GetAttribute("BaseSize")
			if base == nil then
				art:SetAttribute("BaseSize", art.Size)
				base = art.Size
			end
			art.Size = scaled(base :: UDim2, lerp(1.08, 1, outCubic(seg(t, self._buildAt, 0.45))))
		end
		self:_drawCrosshair(t)
	end
	-- the header text swap: old slides out up, new slides in from below
	local u = seg(t, self._infoAt, 0.16)
	local base = self._headerLabelBase
	self._headerLabelOut.Position = UDim2.new(base.X.Scale, 0, base.Y.Scale - 0.24 * outCubic(u), 0)
	self._headerLabelOut.Visible = u < 1 and self._infoPrev ~= nil
	self._headerLabel.Position = UDim2.new(base.X.Scale, 0, base.Y.Scale + 0.24 * (1 - outCubic(u)), 0)
	-- the description types itself in
	local text = if self._infoView ~= nil then self._infoView.Item.Info or "" else ""
	local typed = seg(t, self._infoAt + 0.04, 0.3)
	setGraphemes(self._description, if typed >= 1 then -1 else math.floor(utf8.len(text) or #text) * typed)
	-- RESET pops in after the panel
	local size = lerp(0.6, 1, outBack(seg(t, self._openAt + 0.5, 0.28), 2)) * punch(t - (self._pressAt.reset or -10), 0.92, 1.06)
	self._reset.Size = scaled(self._resetBase, size)
	-- the note above RESET
	local noteAge = t - self._noteAt
	self._noteLabel.Visible = self._note ~= nil and noteAge < 2.5
end

function SettingsInkShot._updateVersion(self: any)
	local version = self._version
	if version == nil then
		return
	end
	local player = Players.LocalPlayer
	if self._country == nil and player ~= nil then
		self._country = "…"
		task.spawn(function()
			local ok, code = pcall(function(): string
				return LocalizationService:GetCountryRegionForPlayerAsync(player)
			end)
			self._country = if ok and type(code) == "string" and code ~= "" then code else ""
		end)
	end
	local ping = 0
	if player ~= nil then
		local ok, seconds = pcall(function(): number
			return player:GetNetworkPing()
		end)
		if ok and type(seconds) == "number" then
			ping = math.floor(seconds * 1000 + 0.5)
		end
	end
	local parts = { "v" .. tostring(game.PlaceVersion) .. " (BETA)" }
	if self._country ~= nil and self._country ~= "" and self._country ~= "…" then
		table.insert(parts, self._country)
	end
	table.insert(parts, tostring(ping) .. "ms")
	setText(version, table.concat(parts, " • "))
end

----------------------------------------------------------------------------------------------------------- open / close
function SettingsInkShot._beginOpen(self: any)
	local t = now()
	self._phase = "opening"
	self._openAt = t
	self._buildAt = t + 0.14
	self._stagger = STAGGER_OPEN
end

function SettingsInkShot._ensureStepping(self: any)
	if self._heartbeat ~= nil then
		return
	end
	self._heartbeat = RunService.Heartbeat:Connect(function()
		local t = now()
		if self._phase == "opening" and t - self._openAt > 0.9 then
			self._phase = "open"
		end
		self:_render(t)
	end)
end

function SettingsInkShot._stopStepping(self: any)
	if self._heartbeat ~= nil then
		self._heartbeat:Disconnect()
		self._heartbeat = nil
	end
	self:_blurWorld(0)
end

-- A camera BlurEffect (3D world only) while the panel is up; only for the player's own screen, never in specs.
function SettingsInkShot._blurWorld(self: any, k: number)
	local blur = self._blurEffect
	if k <= 0.001 or self.Gui:FindFirstAncestorOfClass("PlayerGui") == nil then
		if blur ~= nil then
			blur:Destroy()
			self._blurEffect = nil
		end
		return
	end
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	if blur == nil or blur.Parent == nil then
		blur = Instance.new("BlurEffect")
		blur.Name = "InkShotSettingsBlur"
		blur.Parent = camera
		self._blurEffect = blur
	end
	blur.Size = BLUR_SIZE * k
end

function SettingsInkShot.Layout(_self: any, _size: Vector2, _compact: boolean)
	-- the board lays itself out (scale + aspect-locked board, UiScale)
end

function SettingsInkShot.Show(self: any)
	self._serial += 1
	self.Root.Visible = true
	self._app.Settings:Refresh()
	for _, view in self._views do
		syncView(self, view, false)
	end
	self._tabFrom = self._tab
	self._tabAt = -10
	self._switchAt = nil
	self._armedAt = -10
	setText(self._resetAllBtn:FindFirstChild("Label"), "RESET ALL")
	self:_refreshShown()
	self:_scrollTo(0, true)
	self._infoView = nil
	self._infoPrev = nil
	self:_pickInfo(self:_firstSetting())
	-- closed pose until the screen is in view: the dropdown starts as it appears (after the open wipe's hole opens)
	self._phase = "opening"
	self._openAt = math.huge
	self._buildAt = math.huge
	self._closeAt = -10
	self:_ensureStepping()
	self:_render(now())
	local serial = self._serial
	local function reveal()
		if self._serial == serial then
			self:_beginOpen()
		end
	end
	local screens = self._screens
	if screens ~= nil then
		local select = if self._app.GetDevice() == "Gamepad" then SettingsInkShot.DefaultFocus(self) else nil
		screens:Show(SCREEN_NAME, { Select = select, OnReveal = reveal })
	else
		self.Gui.Enabled = true
		reveal()
	end
	task.delay(3, function() -- a reveal that never came (wipe interrupted): open anyway
		if self._serial == serial and self._openAt == math.huge then
			self:_beginOpen()
		end
	end)
end

function SettingsInkShot.Hide(self: any)
	self._serial += 1
	local serial = self._serial
	self:_cancelListen()
	self._drag = nil
	self._touchScroll = nil
	self.Root.Visible = false
	if self._phase ~= "closed" and self._openAt ~= math.huge then
		self._phase = "closing"
		self._closeAt = now()
	end
	local function finish()
		if self._serial ~= serial then
			return
		end
		self._phase = "closed"
		self:_stopStepping()
		local screens = self._screens
		if screens ~= nil then
			screens:Hide(SCREEN_NAME)
		else
			self.Gui.Enabled = false
		end
	end
	if self._phase == "closing" then
		task.delay(0.3, finish) -- the list folds up first
	else
		finish()
	end
end

function SettingsInkShot.DefaultFocus(self: any): GuiObject?
	local view = self:_firstSetting()
	if view ~= nil and view.Hit ~= nil then
		return view.Hit
	end
	return self._tabs[self._tab]
end

function SettingsInkShot.HandleAdjust(self: any, object: GuiObject, direction: number): boolean
	local view = self._byHit[object]
	if view == nil then
		return false
	end
	local key = keyOf(self, view)
	if key == nil then
		return false
	end
	local binding = self._app.Settings
	if view.Kind == "Slider" then
		binding:Nudge(key, direction)
		if now() - (view.SampleAt or 0) > 0.25 then
			view.SampleAt = now()
			self:_playSample(view)
		end
	elseif view.Kind == "Choice" then
		binding:Cycle(key, direction)
	elseif view.Kind == "Toggle" then
		local want = if direction > 0 then (if view.Item.OnValue ~= nil then view.Item.OnValue else true) else (if view.Item.OffValue ~= nil then view.Item.OffValue else false)
		self:_pick(view, want)
		return true
	else
		return false
	end
	self._app.Cue("Tick")
	return true
end

function SettingsInkShot.HandleTab(self: any, direction: number): boolean
	if self._listening ~= nil then
		return true -- a key box is listening: Q / E are keys now
	end
	local count = #self._tabs
	local index = ((self._tab - 1 + (if direction < 0 then -1 else 1)) % count) + 1
	self:_selectTab(index)
	local focus = SettingsInkShot.DefaultFocus(self)
	if focus ~= nil and GuiService.SelectedObject ~= nil then
		task.delay(0.16, function()
			Kit.select(SettingsInkShot.DefaultFocus(self))
		end)
	end
	return true
end

function SettingsInkShot.Destroy(self: any)
	self:_cancelListen()
	self:_stopStepping()
	for _, connection in self._connections do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(self._connections)
	if self._xhPreview ~= nil and type(self._xhPreview.Destroy) == "function" then
		pcall(self._xhPreview.Destroy, self._xhPreview)
	end
	local bridge = self.Gui:FindFirstChild("InkShotBridge")
	if bridge ~= nil then
		bridge:Destroy()
	end
	self.Root:Destroy()
end

----------------------------------------------------------------------------------------------------------- dev bridge (playtests)
function SettingsInkShot._installBridge(self: any)
	local bridge = Instance.new("BindableFunction")
	bridge.Name = "InkShotBridge"
	bridge.OnInvoke = function(verb: string, arg: any, arg2: any): any
		if verb == "State" then
			local shown = {}
			for _, view in self._views do
				if view.Shown then
					table.insert(shown, view.Item.Key or view.Item.Action or view.Item.Label)
				end
			end
			return {
				Tab = self._tab, Phase = self._phase, Rows = shown, Info = if self._infoView ~= nil then self._infoView.Item.Title else nil,
				Scroll = self._scroll, Content = self:_contentHeight(), KeyBinds = self._keyBindsController ~= nil,
				CrosshairPreview = self._xhPreview ~= nil, Armed = now() - self._armedAt < 2.5,
			}
		elseif verb == "Tab" then
			self:_selectTab(arg)
			return true
		elseif verb == "Press" then
			if arg == "Close" then
				self._app.Back()
			elseif arg == "Reset" then
				self:_resetInfoRow()
			elseif arg == "ResetAll" then
				self:_resetAllTab()
			end
			return true
		elseif verb == "Focus" then
			for _, view in self._views do
				if view.Shown and (view.Item.Key == arg or view.Item.Action == arg) then
					self:_focusView(view, true)
					return true
				end
			end
			return false
		elseif verb == "Pick" then
			for _, view in self._views do
				if view.Shown and view.Item.Key == arg then
					self:_pick(view, arg2)
					return true
				end
			end
			return false
		elseif verb == "Fraction" then
			for _, view in self._views do
				if view.Shown and view.Item.Key == arg and view.Kind == "Slider" then
					self._app.Settings:SetFraction(keyOf(self, view) :: string, arg2)
					return self._app.Settings:Value(keyOf(self, view) :: string)
				end
			end
			return nil
		elseif verb == "Listen" then
			local view = self:_bindView(arg)
			if view ~= nil then
				self:_listen(view, arg2 or 1)
				return self._listening ~= nil
			end
			return false
		elseif verb == "Captured" then
			local listen = self._listening
			if listen ~= nil then
				self._listening = nil
				self:_cancelListenSilently(listen)
				self:_captured(listen.View, listen.Slot, arg)
				return true
			end
			return false
		elseif verb == "Binds" then
			local view = self:_bindView(arg)
			return if view ~= nil then self:_bindKeys(view) else nil
		elseif verb == "Scroll" then
			self:_scrollTo(arg, true)
			return self._scroll
		end
		return nil
	end
	bridge.Parent = self.Gui
end

function SettingsInkShot._cancelListenSilently(_self: any, listen: any)
	if listen.Cancel ~= nil then
		pcall(listen.Cancel)
	end
end

return SettingsInkShot
