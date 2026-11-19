--!strict
--[[
	SettingsDesigner — the SETTINGS screen on the designer's StarterGui.UI.SettingsScreen (Figma "Settings", 577:146;
	2026-10-10 user request: "make this live, replace the current Settings Frame and replace it with the one that
	you just imported"). A MenuTypes.Screen like SettingsClassic (built by the Settings facade): the menu facade
	opens / closes it and routes Back / Q E (LB RB) / left right / Enter, and the same SettingsBinding edits
	SettingsController (applied at once, saved by its debounced RequestSaveSettings).

	The template is UiScreens' script-free clone in PlayerGui (shown and hidden through UiScreens, "Settings" layer).
	Its parts are read, not rebuilt, so the designer can restyle them in Studio:
	  Screen.Tabs.<GroupId>Btn   one tab per SettingsLayout group (ControlsBtn, CameraBtn, AudioBtn, GraphicsBtn,
	                             AccessibilityBtn; tabs without a group hide). Tabs.ControlsBtn's authored Face is
	                             the normal look and Tabs.CameraBtn's the selected look: every tab gets both
	                             (Face / SelectedFace) with its own Title text.
	  Screen.CloseBtn            Back (closes the panel, as Backspace / B do)
	  Screen.List.Row1 .. RowN   the row slots: Row1 is the row prototype, the slots' positions are where rows go
	                             (more rows than slots continue at the same step). A row:
	                               Card.Face.Title (Shadow + Text)     the setting's name
	                               Card.Face.Description               its hint (rows mainly for another device say
	                                                                   so: "MOUSE ONLY: ...")
	                               Card.Slider.Bar.Track.Fill, Card.Slider.Bar.Knob, Card.Slider.Value (Shadow + Text)
	  Screen.List.ResetBtn       restores the shown tab's defaults (moved down when a tab has more rows than slots)
	Row kinds: Slider (drag or click the bar, or left / right), Toggle (OFF | ON pills) and Choice (one pill per value,
	e.g. Camera view 3RD PERSON | 1ST PERSON). Pills are the tabs' faces (normal / selected look) laid over the
	slider's place. Every row also gets an invisible full-row "Hit" button under its card: gamepad / keyboard focus,
	and a click on a toggle / choice row flips / cycles it.
	Small screens (UiScale factor < COMPACT_FACTOR, phones): descriptions hide and titles centre in their cards.
	(2026-10-11, user requests) Rows a player cannot use are not listed (SettingsLayout.isRowShown: Aim assist only on a
	gamepad / touch, Camera view only in Studio). Each tab's shown rows take the slots in order (no blank slot), the list
	re-flows when the input device changes while the panel is open, a tab with no rows for the device hides (Q / E
	skip it), and RESET only resets the shown rows.
	Only Visible / Text / Position / Size are written at runtime: UiScreens' fades own the transparencies.
	Owner: settings live build (2026-10-10; reference/settings_live/CHANGES.md).
]]

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Kit = require(script.Parent.Parent.Kit)
local MenuTypes = require(script.Parent.Parent.MenuTypes)
local SettingsLayout = require(script.Parent.Parent.Model.SettingsLayout)
local UiScale = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiScale) -- Client/UI

type App = MenuTypes.App
type Row = SettingsLayout.Row

local SCREEN_NAME = "SettingsScreen"
local NORMAL_TAB = "ControlsBtn" -- the tab whose authored Face is the normal look
local SELECTED_TAB = "CameraBtn" -- the tab whose authored Face is the selected look
local PILL_GAP = 0.025 -- of the slider's width, between option pills
local PILL_HEIGHT = 1.2 -- of the slider's height
local HIT_PAD = Vector2.new(0.06, 0.6) -- the slider's drag area grows by these shares of the bar (width, height)
local COMPACT_FACTOR = 0.45 -- below this UiScale factor (phones) descriptions hide

local DEVICE_NAMES: { [string]: string } = {
	KeyboardMouse = "MOUSE",
	Gamepad = "CONTROLLER",
	Touch = "TOUCH",
}

type Option = {
	Value: any,
	Button: GuiButton,
	Normal: GuiObject,
	Selected: GuiObject,
}

type RowView = {
	Row: Row,
	GroupId: string,
	Root: GuiObject,
	Hit: TextButton,
	Title: GuiObject,
	TitlePosition: UDim2,
	Description: TextLabel,
	Track: GuiObject,
	Fill: GuiObject,
	FillSize: UDim2,
	FillPosition: UDim2,
	Knob: GuiObject,
	KnobPosition: UDim2,
	Value: GuiObject,
	Options: { Option },
}

type Tab = {
	GroupId: string,
	Button: GuiButton,
	Normal: GuiObject,
	Selected: GuiObject,
}

export type SettingsDesigner = MenuTypes.Screen & {
	Gui: ScreenGui,
	GetRow: (self: any, key: string) -> any,
	GetActiveGroup: (self: any) -> string,
	_app: App,
	_screens: any?,
	_tabs: { Tab },
	_groupIds: { string },
	_rows: { RowView },
	_byHit: { [GuiObject]: RowView },
	_slots: { UDim2 },
	_reset: GuiButton,
	_resetHome: UDim2,
	_close: GuiButton,
	_active: number,
	_compact: boolean?,
	_connections: { RBXScriptConnection | any },
	_drag: { Connections: { RBXScriptConnection } }?,
}

local SettingsDesigner = {}

-- The child at a dotted path, or an error naming what is missing (the facade falls back to the classic screen).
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

-- A text holder is a TextLabel or a Frame of Shadow + Text labels (TextFrames).
local function setText(holder: Instance?, text: string)
	if holder == nil then
		return
	end
	if holder:IsA("TextLabel") then
		holder.Text = text
		return
	end
	for _, name in { "Text", "Shadow" } do
		local label = holder:FindFirstChild(name)
		if label ~= nil and label:IsA("TextLabel") then
			label.Text = text
		end
	end
end

local function textOf(holder: Instance?): string?
	if holder == nil then
		return nil
	end
	local label = if holder:IsA("TextLabel") then holder else holder:FindFirstChild("Text")
	if label ~= nil and label:IsA("TextLabel") then
		return label.Text
	end
	return nil
end

-- A copy of a tab face that fills its holder (a pill); its bubbles and dots stay round at any width.
local function pillFace(face: GuiObject, name: string, text: string): GuiObject
	local copy = face:Clone()
	copy.Name = name
	copy.AnchorPoint = Vector2.new(0.5, 0.5)
	copy.Position = UDim2.fromScale(0.5, 0.5)
	copy.Size = UDim2.fromScale(1, 1)
	setText(copy:FindFirstChild("Title"), text)
	for _, dotName in { "Bubble", "Bubble2", "GlossDot" } do
		local dot = copy:FindFirstChild(dotName)
		if dot ~= nil and dot:IsA("GuiObject") and dot:FindFirstChildOfClass("UIAspectRatioConstraint") == nil then
			local aspect = Instance.new("UIAspectRatioConstraint")
			aspect.AspectRatio = 1
			aspect.Parent = dot
		end
	end
	return copy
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

-- (2026-10-11) App.Studio when the app has it (the menus pass RunService:IsStudio()); nil lets SettingsLayout ask.
local function studioOf(app: App): boolean?
	local studio = (app :: any).Studio
	return if type(studio) == "boolean" then studio else nil
end

-- (2026-10-11) Whether the player on the current device sees this row (SettingsLayout.isRowShown).
local function isShown(self: SettingsDesigner, view: RowView): boolean
	return SettingsLayout.isRowShown(view.Row, self._app.GetDevice(), studioOf(self._app))
end

local function groupHasRows(self: SettingsDesigner, groupId: string): boolean
	for _, view in self._rows do
		if view.GroupId == groupId and isShown(self, view) then
			return true
		end
	end
	return false
end

-- (2026-10-11) The tab shown for a request of tab `index`: that one, or the next one in `direction` that has rows on
-- this device; `index` (wrapped) when no tab has any.
local function shownTab(self: SettingsDesigner, index: number, direction: number): number
	local count = #self._groupIds
	local wrapped = ((index - 1) % count) + 1
	local step = if direction < 0 then -1 else 1
	for offset = 0, count - 1 do
		local candidate = ((wrapped - 1 + offset * step) % count) + 1
		if groupHasRows(self, self._groupIds[candidate]) then
			return candidate
		end
	end
	return wrapped
end

local function slotPosition(slots: { UDim2 }, index: number): UDim2
	if index <= #slots then
		return slots[index]
	end
	local last = slots[#slots]
	local step = if #slots >= 2 then last - slots[#slots - 1] else UDim2.fromScale(0, 0.2)
	local extra = index - #slots
	return UDim2.new(last.X.Scale, last.X.Offset, last.Y.Scale + step.Y.Scale * extra, last.Y.Offset + step.Y.Offset * extra)
end

local function hintFor(row: Row, device: string): string
	-- (a hint that already says "... only" keeps its own words)
	if SettingsLayout.isForOtherDevice(row, device) and row.Devices ~= nil and not string.find(string.lower(row.Hint), "only", 1, true) then
		local names = {}
		for _, name in row.Devices do
			table.insert(names, DEVICE_NAMES[name] or string.upper(name))
		end
		return table.concat(names, " / ") .. " ONLY: " .. row.Hint
	end
	return row.Hint
end

local function paintRow(self: SettingsDesigner, view: RowView, value: any)
	local row = view.Row
	if row.Kind == "Slider" then
		local fraction = SettingsLayout.fraction(row, if type(value) == "number" then value else 0)
		setText(view.Value, SettingsLayout.format(row, value))
		local fillSize, fillPosition = view.FillSize, view.FillPosition
		view.Fill.Size = UDim2.new(fraction, 0, fillSize.Y.Scale, fillSize.Y.Offset)
		view.Fill.Position = UDim2.new(fraction / 2, 0, fillPosition.Y.Scale, fillPosition.Y.Offset)
		view.Fill.Visible = fraction > 0.002
		view.Knob.Position = UDim2.new(fraction, 0, view.KnobPosition.Y.Scale, view.KnobPosition.Y.Offset)
	else
		for _, option in view.Options do
			local on = option.Value == value
			option.Normal.Visible = not on
			option.Selected.Visible = on
		end
	end
	view.Description.Text = hintFor(row, self._app.GetDevice())
end

local function stopDrag(self: SettingsDesigner)
	local drag = self._drag
	if drag == nil then
		return
	end
	self._drag = nil
	for _, connection in drag.Connections do
		connection:Disconnect()
	end
end

local function dragTo(self: SettingsDesigner, view: RowView, x: number)
	local track = view.Track
	local left = track.AbsolutePosition.X
	local width = track.AbsoluteSize.X
	if width <= 0 then
		return
	end
	self._app.Settings:SetFraction(view.Row.Key, (x - left) / width)
end

local function startDrag(self: SettingsDesigner, view: RowView, input: InputObject)
	stopDrag(self)
	-- Only X matters, and input X is in the same space as AbsolutePosition (insets are vertical).
	dragTo(self, view, input.Position.X)
	local connections: { RBXScriptConnection } = {}
	table.insert(connections, UserInputService.InputChanged:Connect(function(changed: InputObject)
		local kind = changed.UserInputType
		if kind == Enum.UserInputType.MouseMovement or (kind == Enum.UserInputType.Touch and changed == input) then
			dragTo(self, view, changed.Position.X)
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(ended: InputObject)
		if ended == input or ended.UserInputType == Enum.UserInputType.MouseButton1 then
			stopDrag(self)
		end
	end))
	self._drag = { Connections = connections }
end

-- Click / Enter / gamepad A on a row: toggles flip, choices cycle, sliders keep their value.
local function activateRow(self: SettingsDesigner, view: RowView)
	local row = view.Row
	if row.Kind == "Toggle" then
		self._app.Settings:Toggle(row.Key)
	elseif row.Kind == "Choice" then
		self._app.Settings:Cycle(row.Key, 1)
	end
end

local function buildRow(self: SettingsDesigner, prototype: GuiObject, list: Instance, row: Row, groupId: string, index: number, faces: { Normal: GuiObject, Selected: GuiObject }): RowView
	local root = prototype:Clone()
	root.Name = row.Key
	root.Position = slotPosition(self._slots, index)
	root.Visible = false
	local face = need(root, "Card.Face")
	local title = need(face, "Title") :: GuiObject
	local description = need(face, "Description") :: TextLabel
	local slider = need(root, "Card.Slider") :: GuiObject
	local bar = need(slider, "Bar") :: GuiObject
	local track = need(bar, "Track") :: GuiObject
	local fill = need(track, "Fill") :: GuiObject
	local knob = need(bar, "Knob") :: GuiObject
	local value = need(slider, "Value") :: GuiObject
	setText(title, row.Label)
	description.Text = row.Hint

	local hit = invisibleButton("Hit")
	hit.ZIndex = 0 -- under the card: clicks reach it wherever the card has no control of its own
	hit.Selectable = true
	hit.NextSelectionLeft = hit -- left / right adjust this row (HandleAdjust) instead of moving the focus
	hit.NextSelectionRight = hit
	hit.Parent = root

	local view: RowView = {
		Row = row,
		GroupId = groupId,
		Root = root,
		Hit = hit,
		Title = title,
		TitlePosition = title.Position,
		Description = description,
		Track = track,
		Fill = fill,
		FillSize = fill.Size,
		FillPosition = fill.Position,
		Knob = knob,
		KnobPosition = knob.Position,
		Value = value,
		Options = {},
	}

	if row.Kind == "Slider" then
		-- The bar's drag area: a little wider and taller than the bar, Active so it never activates the row.
		local area = Instance.new("Frame")
		area.Name = "DragArea"
		area.BackgroundTransparency = 1
		area.BorderSizePixel = 0
		area.Active = true
		area.AnchorPoint = Vector2.new(0.5, 0.5)
		area.Position = bar.Position
		area.Size = UDim2.fromScale(bar.Size.X.Scale * (1 + HIT_PAD.X), bar.Size.Y.Scale * (1 + HIT_PAD.Y))
		area.ZIndex = 10
		area.Parent = slider
		table.insert(self._connections, area.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				startDrag(self, view, input)
			end
		end))
	else
		bar.Visible = false
		value.Visible = false
		local values: { any } = if row.Kind == "Toggle" then { false, true } else (row.Values or {}) :: any
		local count = math.max(#values, 1)
		local width = (1 - PILL_GAP * (count - 1)) / count
		for optionIndex, optionValue in values do
			local text = SettingsLayout.format(row, optionValue)
			local button = invisibleButton("Option" .. optionIndex)
			button.Selectable = false -- the row's Hit takes the focus; left / right pick
			button.Position = UDim2.fromScale((optionIndex - 1) * (width + PILL_GAP) + width / 2, 0.5)
			button.Size = UDim2.fromScale(width, PILL_HEIGHT)
			button.ZIndex = 10
			local normal = pillFace(faces.Normal, "Face", text)
			normal.Parent = button
			local selected = pillFace(faces.Selected, "SelectedFace", text)
			selected.Visible = false
			selected.Parent = button
			button:SetAttribute("Value", optionValue)
			button.Parent = slider
			table.insert(self._connections, button.Activated:Connect(function()
				self._app.Settings:SetValue(row.Key, optionValue)
			end))
			table.insert(view.Options, { Value = optionValue, Button = button, Normal = normal, Selected = selected })
		end
	end

	table.insert(self._connections, hit.Activated:Connect(function()
		activateRow(self, view)
	end))
	Kit.bindActivate(hit, function()
		activateRow(self, view)
	end)
	root.Parent = list
	return view
end

-- Phones: descriptions would be a few pixels tall; hide them and centre the titles.
local function applyCompact(self: SettingsDesigner)
	local compact = UiScale.FactorOf(self.Gui) < COMPACT_FACTOR
	if compact == self._compact then
		return
	end
	self._compact = compact
	for _, view in self._rows do
		view.Description.Visible = not compact
		local home = view.TitlePosition
		view.Title.Position = if compact then UDim2.new(home.X.Scale, home.X.Offset, 0.5, 0) else home
	end
end

local function selectTab(self: SettingsDesigner, index: number, direction: number?)
	local count = #self._groupIds
	if count == 0 then
		return
	end
	local wrapped = shownTab(self, index, direction or 1) -- (2026-10-11) skips a tab with no rows on this device
	self._active = wrapped
	local groupId = self._groupIds[wrapped]
	for tabIndex, tab in self._tabs do
		tab.Normal.Visible = tabIndex ~= wrapped
		tab.Selected.Visible = tabIndex == wrapped
		tab.Button.Visible = tabIndex == wrapped or groupHasRows(self, tab.GroupId) -- (2026-10-11) empty tabs hide
	end
	local visible: { GuiObject } = {}
	local shownRows = 0
	for _, view in self._rows do
		local shown = view.GroupId == groupId and isShown(self, view)
		view.Root.Visible = shown
		if shown then
			shownRows += 1
			-- (2026-10-11) the shown rows take the slots in order: a hidden row leaves no blank slot
			view.Root.Position = slotPosition(self._slots, shownRows)
			table.insert(visible, view.Hit)
		end
	end
	-- RESET stays under the last row when a tab has more rows than the design's slots.
	local extra = math.max(0, shownRows - #self._slots)
	local home = self._resetHome
	local step = slotPosition(self._slots, #self._slots + 1) - slotPosition(self._slots, #self._slots)
	self._reset.Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + step.Y.Scale * extra, home.Y.Offset + step.Y.Offset * extra)
	table.insert(visible, self._reset)
	Kit.chain(visible, false, false)
	-- The tab bar (and the close button at its end) leads down into the rows; the first row leads up to the tab.
	local top: { GuiObject } = {}
	for _, tab in self._tabs do
		if tab.Button.Visible then
			table.insert(top, tab.Button)
		end
	end
	table.insert(top, self._close)
	Kit.chain(top, true, true)
	for _, object in top do
		object.NextSelectionDown = visible[1]
	end
	visible[1].NextSelectionUp = self._tabs[wrapped].Button
	local selected = GuiService.SelectedObject
	if selected ~= nil and self._byHit[selected] ~= nil and not (self._byHit[selected] :: RowView).Root.Visible then
		Kit.select(visible[1])
	end
end

function SettingsDesigner.new(app: App, parent: Frame, gui: ScreenGui, screens: any?): SettingsDesigner
	if gui:GetAttribute("SettingsBound") == true then
		error("the SettingsScreen clone is already bound", 0)
	end
	local screen = need(gui, "Screen")
	local tabBar = need(screen, "Tabs")
	local list = need(screen, "List")
	local close = need(screen, "CloseBtn") :: GuiButton
	local reset = need(list, "ResetBtn") :: GuiButton
	local prototype = need(list, "Row1") :: GuiObject
	for _, path in { "Card.Face.Title", "Card.Face.Description", "Card.Slider.Bar.Track.Fill", "Card.Slider.Bar.Knob", "Card.Slider.Value" } do
		need(prototype, path)
	end
	for _, group in app.Settings.Groups do -- every check before the clone is changed
		local button = need(tabBar, group.Id .. "Btn")
		if not button:IsA("GuiButton") then
			error(button:GetFullName() .. " is not a button", 0)
		end
	end
	-- Prototypes are copied before the screen is ever shown (its fades write transparencies into live parts).
	local faces = {
		Normal = (need(tabBar, NORMAL_TAB .. ".Face") :: GuiObject):Clone(),
		Selected = (need(tabBar, SELECTED_TAB .. ".Face") :: GuiObject):Clone(),
	}
	local rowPrototype = prototype:Clone()
	local slots: { UDim2 } = {}
	while true do
		local slot = list:FindFirstChild("Row" .. (#slots + 1))
		if slot == nil or not slot:IsA("GuiObject") then
			break
		end
		table.insert(slots, slot.Position)
	end
	for index = 1, #slots do
		(list:FindFirstChild("Row" .. index) :: Instance):Destroy()
	end

	local root = Instance.new("Frame") -- the facade's canvas holder (the panel itself is the designer ScreenGui)
	root.Name = "Settings"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	root.Parent = parent

	local self: SettingsDesigner
	self = {
		Id = "Settings",
		Root = root,
		Gui = gui,
		Show = SettingsDesigner.Show,
		Hide = SettingsDesigner.Hide,
		Layout = SettingsDesigner.Layout,
		Step = function() end,
		DefaultFocus = SettingsDesigner.DefaultFocus,
		HandleBack = nil,
		HandleAdjust = SettingsDesigner.HandleAdjust,
		HandleTab = SettingsDesigner.HandleTab,
		Destroy = SettingsDesigner.Destroy,
		GetRow = SettingsDesigner.GetRow,
		GetActiveGroup = SettingsDesigner.GetActiveGroup,
		_app = app,
		_screens = screens,
		_tabs = {},
		_groupIds = {},
		_rows = {},
		_byHit = {},
		_slots = slots,
		_reset = reset,
		_resetHome = reset.Position,
		_close = close,
		_active = 1,
		_compact = nil,
		_connections = {},
		_drag = nil,
	} :: any

	local used: { [Instance]: boolean } = {}
	for groupIndex, group in app.Settings.Groups do
		local button = tabBar:FindFirstChild(group.Id .. "Btn")
		if button == nil or not button:IsA("GuiButton") then
			error(string.format("%s.%sBtn is missing (one tab per settings group)", tabBar:GetFullName(), group.Id), 0)
		end
		used[button] = true
		local authored = button:FindFirstChild("Face")
		local label = textOf(if authored ~= nil then authored:FindFirstChild("Title") else nil) or group.Label
		local normal = faces.Normal:Clone()
		normal.Name = "Face"
		setText(normal:FindFirstChild("Title"), label)
		local selected = faces.Selected:Clone()
		selected.Name = "SelectedFace"
		setText(selected:FindFirstChild("Title"), label)
		selected.Visible = false
		if authored ~= nil then
			authored:Destroy()
		end
		normal.Parent = button
		selected.Parent = button
		table.insert(self._groupIds, group.Id)
		table.insert(self._tabs, { GroupId = group.Id, Button = button, Normal = normal, Selected = selected })
		local function open()
			selectTab(self, groupIndex)
		end
		table.insert(self._connections, button.Activated:Connect(open))
		Kit.bindActivate(button, open)
		for rowIndex, row in group.Rows do
			local view = buildRow(self, rowPrototype, list, row, group.Id, rowIndex, faces)
			table.insert(self._rows, view)
			self._byHit[view.Hit] = view
		end
	end
	for _, child in tabBar:GetChildren() do
		if child:IsA("GuiButton") and not used[child] then
			child.Visible = false -- a designer tab with no settings group
		end
	end

	local function back()
		app.Back()
	end
	table.insert(self._connections, close.Activated:Connect(back))
	Kit.bindActivate(close, back)
	local function resetTab()
		local groupId = self._groupIds[self._active]
		-- (2026-10-11) only the rows this player sees (a hidden row keeps its value)
		local count = app.Settings:ResetGroup(groupId, function(row: Row): boolean
			return SettingsLayout.isRowShown(row, app.GetDevice(), studioOf(app))
		end)
		app.Toast(if count > 0 then "Defaults restored" else "Already on the defaults", nil)
	end
	table.insert(self._connections, reset.Activated:Connect(resetTab))
	Kit.bindActivate(reset, resetTab)

	table.insert(self._connections, app.Settings.RowChanged:Connect(function(key: string, value: any)
		for _, view in self._rows do
			if view.Row.Key == key then
				paintRow(self, view, value)
			end
		end
	end))
	table.insert(self._connections, app.DeviceChanged:Connect(function()
		for _, view in self._rows do
			paintRow(self, view, app.Settings:Value(view.Row.Key))
		end
		selectTab(self, self._active) -- (2026-10-11) the device's rows: shown / hidden and re-flowed, focus kept on a row
	end))
	table.insert(self._connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		applyCompact(self)
	end))
	gui:SetAttribute("SettingsBound", true)
	for _, view in self._rows do
		paintRow(self, view, app.Settings:Value(view.Row.Key))
	end
	selectTab(self, 1)
	applyCompact(self)
	return self
end

function SettingsDesigner.Layout(_self: SettingsDesigner, _size: Vector2, _compact: boolean)
	-- The designer screen lays itself out (scale + aspect-locked sections, UiScale); compact follows its factor.
end

function SettingsDesigner.Show(self: SettingsDesigner)
	self.Root.Visible = true
	self._app.Settings:Refresh()
	for _, view in self._rows do
		paintRow(self, view, self._app.Settings:Value(view.Row.Key))
	end
	selectTab(self, self._active)
	applyCompact(self)
	local screens = self._screens
	if screens ~= nil then
		local select = if self._app.GetDevice() == "Gamepad" then SettingsDesigner.DefaultFocus(self) else nil
		screens:Show(SCREEN_NAME, { Select = select })
	else
		self.Gui.Enabled = true
	end
end

function SettingsDesigner.Hide(self: SettingsDesigner)
	stopDrag(self)
	self.Root.Visible = false
	local screens = self._screens
	if screens ~= nil then
		screens:Hide(SCREEN_NAME)
	else
		self.Gui.Enabled = false
	end
end

function SettingsDesigner.DefaultFocus(self: SettingsDesigner): GuiObject?
	local groupId = self._groupIds[self._active]
	for _, view in self._rows do
		if view.GroupId == groupId and isShown(self, view) then
			return view.Hit
		end
	end
	local tab = self._tabs[self._active]
	return if tab ~= nil then tab.Button else self._close
end

function SettingsDesigner.HandleAdjust(self: SettingsDesigner, object: GuiObject, direction: number): boolean
	local view = self._byHit[object]
	if view == nil then
		return false
	end
	local row = view.Row
	local binding = self._app.Settings
	if row.Kind == "Slider" then
		binding:Nudge(row.Key, direction)
	elseif row.Kind == "Choice" then
		binding:Cycle(row.Key, direction)
	else
		binding:SetValue(row.Key, direction > 0)
	end
	self._app.Cue("Tick")
	return true
end

function SettingsDesigner.HandleTab(self: SettingsDesigner, direction: number): boolean
	local step = if direction < 0 then -1 else 1
	selectTab(self, self._active + step, step)
	self._app.Cue("Toggle")
	local focus = SettingsDesigner.DefaultFocus(self)
	if focus ~= nil and GuiService.SelectedObject ~= nil then
		Kit.select(focus)
	end
	return true
end

function SettingsDesigner.Destroy(self: SettingsDesigner)
	stopDrag(self)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self.Root:Destroy()
end

-- Specs / tools: the row view of a setting key (nil when that key has no row).
function SettingsDesigner.GetRow(self: SettingsDesigner, key: string): RowView?
	for _, view in self._rows do
		if view.Row.Key == key then
			return view
		end
	end
	return nil
end

function SettingsDesigner.GetActiveGroup(self: SettingsDesigner): string
	return self._groupIds[self._active]
end

return SettingsDesigner
