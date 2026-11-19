--!strict
--[[
	SettingsClassic (2026-10-10: was Screens/Settings; now the fallback of the Settings facade, which draws the
	designer's StarterGui.UI.SettingsScreen through SettingsDesigner whenever UiScreens has bound it; this code-built
	screen stands in for specs and a missing / not yet bound template. Unchanged apart from this note.)
	Settings — every SettingsConfig field, grouped in tabs (CONTROLS, CAMERA, AUDIO, GRAPHICS,
	ACCESSIBILITY; Menus/Model/SettingsLayout). Rows are sliders (drag, click, or left / right),
	toggles and choices; each edit goes through SettingsBinding -> SettingsController:Set, so it
	applies at once (camera, sensitivity, volume, ...) and is saved by SettingsController's
	debounced RequestSaveSettings. Reachable from the main menu and from the pause overlay.
	(2026-10-11, user requests) Rows a player cannot use are not listed (SettingsLayout.isRowShown: Aim assist only on
	a gamepad / touch, Camera view only in Studio); the list layout closes the gap, the rows follow a device change
	while the screen is open, a tab with no rows for the device hides (Q / E skip it), and RESET only resets shown rows.
]]

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Create = require(script.Parent.Parent.Parent.UI.Create)
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Parent.Kit)
local MenuIcons = require(script.Parent.Parent.MenuIcons)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local MenuTypes = require(script.Parent.Parent.MenuTypes)
local SettingsLayout = require(script.Parent.Parent.Model.SettingsLayout)

type App = MenuTypes.App
type Row = SettingsLayout.Row

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font

local ROW_WIDTH = 1120
local ROW_HEIGHT = 92
local CONTROL_WIDTH = 440

local DEVICE_NAMES: { [string]: string } = {
	KeyboardMouse = "MOUSE",
	Gamepad = "CONTROLLER",
	Touch = "TOUCH",
}

type RowView = {
	Row: Row,
	Button: Kit.Button,
	Value: TextLabel,
	Fill: Frame?,
	Knob: Frame?,
	Switch: Frame?,
	SwitchKnob: Frame?,
	DeviceTag: TextLabel?,
	GroupId: string,
}

export type Settings = MenuTypes.Screen & {
	_app: App,
	_header: Common.Header,
	_tabs: { Kit.Button },
	_groupIds: { string },
	_list: ScrollingFrame,
	_rows: { RowView },
	_byRoot: { [GuiObject]: RowView },
	_active: number,
	_reset: Kit.Button,
	_note: TextLabel,
	_hints: Common.HintRow,
	_connections: { any },
	_drag: { Row: RowView, Connections: { RBXScriptConnection } }?,
}

local Settings = {}

local function paintRow(view: RowView, value: any, app: App)
	local row = view.Row
	view.Value.Text = SettingsLayout.format(row, value)
	if row.Kind == "Slider" then
		local fraction = SettingsLayout.fraction(row, if type(value) == "number" then value else 0)
		local fill = view.Fill
		if fill ~= nil then
			fill.Size = UDim2.fromScale(fraction, 1)
		end
		local knob = view.Knob
		if knob ~= nil then
			knob.Position = UDim2.fromScale(fraction, 0.5)
		end
	elseif row.Kind == "Toggle" then
		local on = value == true
		local switch = view.Switch
		if switch ~= nil then
			switch.BackgroundColor3 = if on then COLOR.Accent else COLOR.InkSoft
		end
		local knob = view.SwitchKnob
		if knob ~= nil then
			knob.Position = if on then UDim2.new(1, -30, 0.5, 0) else UDim2.new(0, 30, 0.5, 0)
		end
		view.Value.TextColor3 = if on then COLOR.Accent else COLOR.Muted
	end
	local tag = view.DeviceTag
	if tag ~= nil then
		tag.Visible = SettingsLayout.isForOtherDevice(row, app.GetDevice())
	end
end

local function stopDrag(self: Settings)
	local drag = self._drag
	if drag == nil then
		return
	end
	self._drag = nil
	for _, connection in drag.Connections do
		connection:Disconnect()
	end
end

local function dragTo(self: Settings, view: RowView, track: GuiObject, x: number)
	local left = track.AbsolutePosition.X
	local width = track.AbsoluteSize.X
	if width <= 0 then
		return
	end
	self._app.Settings:SetFraction(view.Row.Key, (x - left) / width)
end

local function startDrag(self: Settings, view: RowView, track: GuiObject, input: InputObject)
	stopDrag(self)
	-- Only X matters, and input X is in the same space as AbsolutePosition (insets are vertical).
	dragTo(self, view, track, input.Position.X)
	local connections: { RBXScriptConnection } = {}
	table.insert(connections, UserInputService.InputChanged:Connect(function(changed: InputObject)
		local kind = changed.UserInputType
		if kind == Enum.UserInputType.MouseMovement or (kind == Enum.UserInputType.Touch and changed == input) then
			dragTo(self, view, track, changed.Position.X)
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(ended: InputObject)
		if ended == input or ended.UserInputType == Enum.UserInputType.MouseButton1 then
			stopDrag(self)
		end
	end))
	self._drag = { Row = view, Connections = connections }
end

local function buildRow(self: Settings, row: Row, groupId: string, order: number): RowView
	local app = self._app
	local button = Kit.button({
		Name = row.Key,
		Variant = "Card",
		Size = UDim2.fromOffset(ROW_WIDTH, ROW_HEIGHT),
		LayoutOrder = order,
		Parent = self._list,
		OnActivate = function()
			if row.Kind == "Toggle" then
				app.Cue("Toggle")
				app.Settings:Toggle(row.Key)
			elseif row.Kind == "Choice" then
				app.Cue("Toggle")
				app.Settings:Cycle(row.Key, 1)
			end
		end,
	})
	local content = button.Content
	Create.label({
		Name = "Label",
		Position = UDim2.fromOffset(28, 14),
		Size = UDim2.fromOffset(ROW_WIDTH - CONTROL_WIDTH - 60, 36),
		FontFace = FONT.Display,
		TextSize = 30,
		Text = row.Label,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
		Parent = content,
	})
	Create.label({
		Name = "Hint",
		Position = UDim2.fromOffset(28, 52),
		Size = UDim2.fromOffset(ROW_WIDTH - CONTROL_WIDTH - 60, 26),
		FontFace = FONT.BodyMedium,
		TextSize = 19,
		TextColor3 = COLOR.Muted,
		Text = row.Hint,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = content,
	})
	local deviceTag: TextLabel? = nil
	if row.Devices ~= nil then
		local names = {}
		for _, device in row.Devices do
			table.insert(names, DEVICE_NAMES[device] or device)
		end
		deviceTag = Common.chip(content, table.concat(names, " / ") .. " ONLY", COLOR.InkSoft, COLOR.Muted, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -CONTROL_WIDTH - 36, 0.5, 0),
			TextSize = 16,
			ZIndex = 3,
		})
	end
	local control = Create.frame({
		Name = "Control",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -24, 0.5, 0),
		Size = UDim2.fromOffset(CONTROL_WIDTH, 60),
		ZIndex = 3,
		Parent = content,
	})
	local value = Create.label({
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(110, 40),
		FontFace = FONT.Display,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
		Parent = control,
	})
	local view: RowView = {
		Row = row,
		Button = button,
		Value = value,
		Fill = nil,
		Knob = nil,
		Switch = nil,
		SwitchKnob = nil,
		DeviceTag = deviceTag,
		GroupId = groupId,
	}
	if row.Kind == "Slider" then
		-- The track is Active so clicks on it drag the slider instead of activating the row.
		local hit = Create.frame({
			Name = "TrackHit",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.new(1, -130, 0, 48),
			Active = true,
			ZIndex = 4,
			Parent = control,
		})
		local track, fill = Kit.bar(hit, {
			Name = "Track",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.new(1, 0, 0, 14),
			ZIndex = 4,
		}, COLOR.Accent)
		fill.ZIndex = 5
		local knob = Create.circle(34, COLOR.White, { Name = "Knob", Position = UDim2.fromScale(0, 0.5), ZIndex = 6, Parent = track })
		Create.stroke(4, COLOR.Outline, 0).Parent = knob
		view.Fill = fill
		view.Knob = knob
		hit.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				startDrag(self, view, track, input)
			end
		end)
	elseif row.Kind == "Toggle" then
		local switch = Create.box(COLOR.InkSoft, {
			Name = "Switch",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -130, 0.5, 0),
			Size = UDim2.fromOffset(110, 52),
			ZIndex = 4,
			Parent = control,
		})
		Create.corner().Parent = switch
		Create.stroke(3, COLOR.Outline, 0).Parent = switch
		local knob = Create.circle(42, COLOR.White, { Name = "Knob", Position = UDim2.new(0, 30, 0.5, 0), ZIndex = 5, Parent = switch })
		Create.stroke(3, COLOR.Outline, 0).Parent = knob
		view.Switch = switch
		view.SwitchKnob = knob
	else
		value.Size = UDim2.fromOffset(260, 40)
		value.Position = UDim2.new(1, -60, 0.5, 0)
		value.TextXAlignment = Enum.TextXAlignment.Center
		for _, direction in { -1, 1 } do
			local arrow = Create.new("TextButton", {
				Name = if direction < 0 then "Previous" else "Next",
				AnchorPoint = Vector2.new(if direction < 0 then 0 else 1, 0.5),
				Position = if direction < 0 then UDim2.new(1, -372, 0.5, 0) else UDim2.new(1, 0, 0.5, 0),
				Size = UDim2.fromOffset(52, 52),
				BackgroundColor3 = COLOR.InkSoft,
				Text = "",
				AutoButtonColor = true,
				Selectable = false,
				ZIndex = 4,
				Parent = control,
			}) :: TextButton
			Create.corner().Parent = arrow
			MenuIcons.create(arrow, "Chevron", COLOR.White, COLOR.InkSoft, {
				Size = UDim2.fromOffset(30, 30),
				Rotation = if direction < 0 then 0 else 180,
				ZIndex = 5,
			})
			arrow.Activated:Connect(function()
				app.Cue("Toggle")
				app.Settings:Cycle(row.Key, direction)
			end)
		end
	end
	-- Left / right on this row never moves the selection away (they adjust instead).
	button.Root.NextSelectionLeft = button.Root
	button.Root.NextSelectionRight = button.Root
	paintRow(view, app.Settings:Value(row.Key), app)
	return view
end

-- (2026-10-11) App.Studio when the app has it (the menus pass RunService:IsStudio()); nil lets SettingsLayout ask.
local function studioOf(app: App): boolean?
	local studio = (app :: any).Studio
	return if type(studio) == "boolean" then studio else nil
end

-- (2026-10-11) Whether the player on the current device sees this row (SettingsLayout.isRowShown).
local function isShown(self: Settings, view: RowView): boolean
	return SettingsLayout.isRowShown(view.Row, self._app.GetDevice(), studioOf(self._app))
end

local function groupHasRows(self: Settings, groupId: string): boolean
	for _, view in self._rows do
		if view.GroupId == groupId and isShown(self, view) then
			return true
		end
	end
	return false
end

-- (2026-10-11) The tab shown for a request of tab `index`: that one, or the next one in `direction` with rows.
local function shownTab(self: Settings, index: number, direction: number): number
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

local function selectTab(self: Settings, index: number, direction: number?)
	local count = #self._groupIds
	if count == 0 then
		return
	end
	local wrapped = shownTab(self, index, direction or 1) -- (2026-10-11) skips a tab with no rows on this device
	self._active = wrapped
	local groupId = self._groupIds[wrapped]
	for tabIndex, tab in self._tabs do
		tab:SetActive(tabIndex == wrapped)
		tab.Root.Visible = tabIndex == wrapped or groupHasRows(self, self._groupIds[tabIndex]) -- (2026-10-11)
	end
	local visible: { GuiObject } = {}
	for _, view in self._rows do
		local shown = view.GroupId == groupId and isShown(self, view) -- (2026-10-11) the list layout closes the gap
		view.Button.Root.Visible = shown
		if shown then
			table.insert(visible, view.Button.Root)
		end
	end
	table.insert(visible, self._reset.Root)
	Kit.chain(visible, false, false)
	-- Tabs lead down into the rows; the first row leads up into the active tab.
	for _, tab in self._tabs do
		tab.Root.NextSelectionDown = visible[1]
	end
	visible[1].NextSelectionUp = self._tabs[wrapped].Root
	self._list.CanvasPosition = Vector2.zero
	local selected = GuiService.SelectedObject
	if selected ~= nil and self._byRoot[selected] ~= nil and not selected.Visible then
		Kit.select(visible[1])
	end
end

function Settings.new(app: App, parent: Frame): Settings
	local root = Create.frame({ Name = "Settings", Size = UDim2.fromScale(1, 1), Visible = false, Parent = parent })
	local header = Common.header(app, root, "SETTINGS")
	local tabBar = Create.frame({ Name = "Tabs", Size = UDim2.fromOffset(ROW_WIDTH, 64), Parent = root })
	Create.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = tabBar,
	})
	local list: ScrollingFrame = Create.new("ScrollingFrame", {
		Name = "Rows",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(ROW_WIDTH + 40, 600),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = COLOR.Muted,
		Selectable = false,
		Parent = root,
	})
	Create.new("UIListLayout", {
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		Parent = list,
	})
	Create.new("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		Parent = list,
	})

	local self: Settings
	self = {
		Id = "Settings",
		Root = root,
		Show = Settings.Show,
		Hide = Settings.Hide,
		Layout = Settings.Layout,
		Step = function() end,
		DefaultFocus = Settings.DefaultFocus,
		HandleBack = nil,
		HandleAdjust = Settings.HandleAdjust,
		HandleTab = Settings.HandleTab,
		Destroy = Settings.Destroy,
		_app = app,
		_header = header,
		_tabs = {},
		_groupIds = {},
		_list = list,
		_rows = {},
		_byRoot = {},
		_active = 1,
		_reset = nil :: any,
		_note = nil :: any,
		_hints = nil :: any,
		_connections = {},
		_drag = nil,
	}

	local order = 0
	for groupIndex, group in app.Settings.Groups do
		table.insert(self._groupIds, group.Id)
		local tab = Kit.button({
			Name = group.Id .. "Tab",
			Text = group.Label,
			Icon = group.Icon,
			Variant = "Tab",
			Size = UDim2.fromOffset(210, 60),
			TextSize = 20,
			LayoutOrder = groupIndex,
			Parent = tabBar,
			OnActivate = function()
				app.Cue("Toggle")
				selectTab(self, groupIndex)
			end,
		})
		local icon = tab.Icon
		local label = tab.Label
		if icon ~= nil and label ~= nil then
			icon.Position = UDim2.new(0, 16, 0.5, 0)
			icon.Size = UDim2.fromOffset(28, 28)
			label.Position = UDim2.new(0, 50, 0.5, 0)
			label.Size = UDim2.new(1, -58, 0, 28)
			label.TextXAlignment = Enum.TextXAlignment.Left
		end
		table.insert(self._tabs, tab)
		for _, row in group.Rows do
			order += 1
			local view = buildRow(self, row, group.Id, order)
			table.insert(self._rows, view)
			self._byRoot[view.Button.Root] = view
		end
	end
	local tabRoots: { GuiObject } = {}
	for _, tab in self._tabs do
		table.insert(tabRoots, tab.Root)
	end
	Kit.chain(tabRoots, true, true)

	self._reset = Kit.button({
		Name = "ResetButton",
		Text = "RESET THIS TAB",
		Icon = "Rematch",
		Variant = "Ghost",
		Size = UDim2.fromOffset(340, 64),
		TextSize = 26,
		LayoutOrder = 10000,
		Parent = list,
		OnActivate = function()
			app.Cue("Back")
			local groupId = self._groupIds[self._active]
			-- (2026-10-11) only the rows this player sees (a hidden row keeps its value)
			local count = app.Settings:ResetGroup(groupId, function(row: Row): boolean
				return SettingsLayout.isRowShown(row, app.GetDevice(), studioOf(app))
			end)
			app.Toast(if count > 0 then "Defaults restored" else "Already on the defaults", nil)
		end,
	})
	self._note = Kit.body({
		Name = "Note",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(900, 30),
		TextSize = 20,
		TextColor3 = COLOR.Muted,
		Text = "Changes apply at once and are saved to your profile.",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = root,
	})
	self._hints = Common.hintRow(app, root, {
		{ Action = "Confirm", Text = "Change" },
		{ Key = if app.GetDevice() == "Gamepad" then "LB RB" else "Q E", Text = "Tabs" },
		{ Action = "Back", Text = "Back" },
	})
	table.insert(self._connections, app.Settings.RowChanged:Connect(function(key: string, value: any)
		for _, view in self._rows do
			if view.Row.Key == key then
				paintRow(view, value, app)
			end
		end
	end))
	table.insert(self._connections, app.DeviceChanged:Connect(function()
		for _, view in self._rows do
			paintRow(view, app.Settings:Value(view.Row.Key), app)
		end
		selectTab(self, self._active) -- (2026-10-11) the device's rows: shown / hidden, focus kept on a row
		self._hints:SetHints({
			{ Action = "Confirm", Text = "Change" },
			{ Key = if app.GetDevice() == "Gamepad" then "LB RB" else "Q E", Text = "Tabs" },
			{ Action = "Back", Text = "Back" },
		})
	end))
	selectTab(self, 1)
	return self
end

function Settings.Layout(self: Settings, size: Vector2, compact: boolean)
	local margin = Common.margin(compact)
	self._header:Layout(size, compact)
	local top = if compact then margin * 0.6 + 96 else margin * 0.7 + 118
	local tabs = self.Root:FindFirstChild("Tabs") :: Frame
	Common.place(tabs, UDim2.fromOffset(margin, top))
	-- Touch-sized tabs and one-line rows on phones (the hint line would be ~10 px there).
	local tabHeight = if compact then 84 else 60
	tabs.Size = UDim2.fromOffset(ROW_WIDTH + 200, tabHeight)
	for _, tab in self._tabs do
		tab.Root.Size = UDim2.fromOffset(if compact then 236 else 210, tabHeight)
		local label = tab.Label
		if label ~= nil then
			label.TextSize = if compact then 24 else 20
		end
	end
	for _, view in self._rows do
		local content = view.Button.Content
		local label = content:FindFirstChild("Label")
		local hint = content:FindFirstChild("Hint")
		if label ~= nil and label:IsA("TextLabel") then
			label.TextSize = if compact then 34 else 30
			label.Position = UDim2.fromOffset(28, if compact then 26 else 14)
		end
		if hint ~= nil and hint:IsA("GuiObject") then
			hint.Visible = not compact
		end
	end
	local listTop = top + tabHeight + 16
	local bottom = size.Y - margin * 0.55 - (if compact then 52 else 70)
	Common.place(self._list, UDim2.fromOffset(margin - 8, listTop))
	self._list.Size = UDim2.fromOffset(math.min(ROW_WIDTH + 40, size.X - 2 * margin + 16), math.max(200, bottom - listTop))
	self._note.Position = UDim2.fromOffset(margin, size.Y - margin * 0.55)
	self._note.Visible = not compact
	self._hints:Layout(size, compact)
end

function Settings.Show(self: Settings)
	self.Root.Visible = true
	self._app.Settings:Refresh()
	for _, view in self._rows do
		paintRow(view, self._app.Settings:Value(view.Row.Key), self._app)
	end
	Common.enter(self._list, Vector2.new(60, 0))
end

function Settings.Hide(self: Settings)
	stopDrag(self)
	self.Root.Visible = false
end

function Settings.DefaultFocus(self: Settings): GuiObject?
	local groupId = self._groupIds[self._active]
	for _, view in self._rows do
		if view.GroupId == groupId and isShown(self, view) then
			return view.Button.Root
		end
	end
	return self._tabs[self._active].Root
end

function Settings.HandleAdjust(self: Settings, object: GuiObject, direction: number): boolean
	local view = self._byRoot[object]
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

function Settings.HandleTab(self: Settings, direction: number): boolean
	local step = if direction < 0 then -1 else 1
	selectTab(self, self._active + step, step)
	self._app.Cue("Toggle")
	local focus = Settings.DefaultFocus(self)
	if focus ~= nil and GuiService.SelectedObject ~= nil then
		Kit.select(focus)
	end
	return true
end

function Settings.Destroy(self: Settings)
	stopDrag(self)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	self._hints:Destroy()
	self.Root:Destroy()
end

return Settings
