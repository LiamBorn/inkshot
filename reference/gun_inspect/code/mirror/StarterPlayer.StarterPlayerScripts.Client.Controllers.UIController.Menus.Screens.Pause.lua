--!strict
--[[
	Pause — the in-match pause overlay (INKWAVE_Systems.md §10.7, video sheet 1): PAUSED with
	RESUME, SETTINGS and HOW TO PLAY on the left, and on the right the match card (mode, stage, time
	left, your turf / splats / splatted) and the controls with key caps for the current device.
	Online rules: the match keeps running behind it (INKWAVE online). It opens when the Roblox menu
	opens (Escape / Start) or with P, and closes with RESUME, P or Back.
	QUIT MATCH (Chat 27B): the first press arms it ("PRESS AGAIN TO QUIT", QUIT_CONFIRM_TIME seconds),
	the second sends the request (App.QuitMatch); the server's answer moves the flow to the menu.
]]

local Create = require(script.Parent.Parent.Parent.UI.Create)
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Parent.Kit)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local MenuTypes = require(script.Parent.Parent.MenuTypes)
local QueueModel = require(script.Parent.Parent.Model.QueueModel)

type App = MenuTypes.App

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font

local QUIT_TEXT = "QUIT MATCH"
local QUIT_CONFIRM_TEXT = "PRESS AGAIN TO QUIT"
local QUIT_PENDING_TEXT = "LEAVING..."
local QUIT_CONFIRM_TIME = 3 -- seconds the armed button waits for the second press

local CONTROLS: { { Action: string, Text: string } } = {
	{ Action = "Fire", Text = "Fire" },
	{ Action = "Squid", Text = "Swim (squid)" },
	{ Action = "Jump", Text = "Jump" },
	{ Action = "SubWeapon", Text = "Bomb" },
	{ Action = "Special", Text = "Special" },
	{ Action = "Map", Text = "Map / Super Jump" },
}

export type MatchInfo = {
	ModeName: string,
	MapName: string,
	Remaining: number?,
	Turf: number,
	Kills: number,
	Deaths: number,
	SpecialReady: boolean,
}

export type Pause = MenuTypes.Screen & {
	_app: App,
	_getInfo: () -> MatchInfo,
	_buttons: { Kit.Button },
	_left: Frame,
	_card: Frame,
	_refs: { [string]: Instance },
	_controlRows: { { Cap: Frame, Action: string } },
	_hints: Common.HintRow,
	_connections: { any },
	_lastTick: number,
	_quitButton: Kit.Button,
	_quitArmedUntil: number, -- os.clock() deadline of the confirm press (0 = not armed)
}

local Pause = {}

-- The QUIT MATCH button's look for its state: idle, armed (confirm) or waiting for the server.
local function refreshQuit(self: Pause)
	local button = self._quitButton
	if self._app.IsQuitting() then
		button:SetText(QUIT_PENDING_TEXT)
		button:SetEnabled(false)
	elseif self._quitArmedUntil > os.clock() then
		button:SetText(QUIT_CONFIRM_TEXT)
		button:SetEnabled(true)
	else
		self._quitArmedUntil = 0
		button:SetText(QUIT_TEXT)
		button:SetEnabled(true)
	end
end

-- First press arms, second press (within QUIT_CONFIRM_TIME) quits.
local function pressQuit(self: Pause)
	local app = self._app
	if app.IsQuitting() then
		return
	end
	if self._quitArmedUntil > os.clock() then
		self._quitArmedUntil = 0
		app.Cue("Select")
		app.QuitMatch()
	else
		self._quitArmedUntil = os.clock() + QUIT_CONFIRM_TIME
		app.Cue("Error")
	end
	refreshQuit(self)
end

local function refreshInfo(self: Pause)
	local info = self._getInfo()
	local refs = self._refs
	;(refs.Mode :: TextLabel).Text = string.upper(info.ModeName)
	;(refs.Map :: TextLabel).Text = info.MapName
	local remaining = info.Remaining
	;(refs.Time :: TextLabel).Text = if remaining ~= nil then QueueModel.clock(remaining) else "--:--"
	;(refs.Turf :: TextLabel).Text = tostring(math.floor(info.Turf + 0.5)) .. "p"
	;(refs.Kills :: TextLabel).Text = tostring(info.Kills)
	;(refs.Deaths :: TextLabel).Text = tostring(info.Deaths)
	;(refs.Special :: TextLabel).Text = if info.SpecialReady then "READY!" else "CHARGING"
	;(refs.Special :: TextLabel).TextColor3 = if info.SpecialReady then COLOR.Accent else COLOR.Muted
end

local function refreshControls(self: Pause)
	for _, row in self._controlRows do
		Kit.setKeycap(row.Cap, Common.key(self._app, row.Action))
	end
	local touch = self._app.GetDevice() == "Touch"
	local list = self._refs.Controls :: Frame
	list.Visible = not touch
end

function Pause.new(app: App, parent: Frame, getInfo: () -> MatchInfo): Pause
	local root = Create.frame({ Name = "Pause", Size = UDim2.fromScale(1, 1), Visible = false, Parent = parent })
	local left = Create.frame({ Name = "Left", Size = UDim2.fromOffset(620, 640), Parent = root })
	Common.blob(left, COLOR.Accent, UDim2.fromOffset(70, 64), 130, 0, 17)
	Kit.title(left, "PAUSED", 120, { Position = UDim2.fromOffset(10, 0) })
	local self: Pause
	local buttons: { Kit.Button } = {}
	local specs: { { Id: string, Text: string, Icon: string, Primary: boolean?, Danger: boolean? } } = {
		{ Id = "Resume", Text = "RESUME", Icon = "Play", Primary = true },
		{ Id = "Settings", Text = "SETTINGS", Icon = "Gear" },
		{ Id = "HowToPlay", Text = "HOW TO PLAY", Icon = "Question" },
		{ Id = "Quit", Text = QUIT_TEXT, Icon = "Door", Danger = true }, -- (Chat 27B)
	}
	for index, spec in specs do
		local button = Kit.button({
			Name = spec.Id .. "Button",
			Text = spec.Text,
			Icon = spec.Icon,
			Variant = if spec.Primary then "Primary" elseif spec.Danger then "Danger" else "Menu",
			Size = UDim2.fromOffset(460, if spec.Primary then 100 else 84),
			Position = UDim2.fromOffset(0, 170 + (index - 1) * 104 + (if index > 1 then 16 else 0)),
			Tilt = MenuTheme.Tilts[index],
			Parent = left,
			OnActivate = function()
				if spec.Id == "Resume" then
					app.Cue("Back")
					app.Resume()
				elseif spec.Id == "Quit" then
					pressQuit(self)
				else
					app.Cue("Select")
					app.Open(spec.Id)
				end
			end,
		})
		table.insert(buttons, button)
	end
	local roots: { GuiObject } = {}
	for _, button in buttons do
		table.insert(roots, button.Root)
	end
	Kit.chain(roots, false, true)

	local card = Kit.panel({ Name = "MatchCard", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(640, 700), Parent = root })
	local refs: { [string]: Instance } = {}
	refs.Mode = Common.chip(card, "TURF WAR", COLOR.Accent, COLOR.Ink, { Position = UDim2.fromOffset(28, 28) })
	refs.Map = Kit.display({
		Name = "MapName",
		Position = UDim2.fromOffset(28, 72),
		Size = UDim2.fromOffset(420, 50),
		TextSize = 40,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	local timeBox = Create.box(COLOR.InkSoft, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 28), Size = UDim2.fromOffset(150, 96), Parent = card })
	Create.corner(18).Parent = timeBox
	refs.Time = Kit.display({ Name = "Time", Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 52), TextSize = 44, Parent = timeBox })
	Create.label({
		Position = UDim2.fromOffset(0, 60),
		Size = UDim2.new(1, 0, 0, 26),
		FontFace = FONT.BodyHeavy,
		TextSize = 17,
		TextColor3 = COLOR.Muted,
		Text = "LEFT",
		Parent = timeBox,
	})
	local statsRow = Create.frame({ Position = UDim2.fromOffset(28, 150), Size = UDim2.fromOffset(584, 110), Parent = card })
	local function stat(index: number, key: string, label: string)
		local box = Create.box(COLOR.InkSoft, { Position = UDim2.fromOffset((index - 1) * 148, 0), Size = UDim2.fromOffset(136, 106), Parent = statsRow })
		Create.corner(16).Parent = box
		refs[key] = Kit.display({ Name = key, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 48), TextSize = if key == "Special" then 26 else 40, Parent = box })
		Create.label({
			Position = UDim2.fromOffset(0, 66),
			Size = UDim2.new(1, 0, 0, 26),
			FontFace = FONT.BodyHeavy,
			TextSize = 16,
			TextColor3 = COLOR.Muted,
			Text = label,
			Parent = box,
		})
	end
	stat(1, "Turf", "TURF")
	stat(2, "Kills", "SPLATS")
	stat(3, "Deaths", "SPLATTED")
	stat(4, "Special", "SPECIAL")
	local controls = Create.frame({ Name = "Controls", Position = UDim2.fromOffset(28, 290), Size = UDim2.fromOffset(584, 390), Parent = card })
	refs.Controls = controls
	Create.label({
		Size = UDim2.fromOffset(584, 30),
		FontFace = FONT.BodyHeavy,
		TextSize = 19,
		TextColor3 = COLOR.Muted,
		Text = "CONTROLS",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = controls,
	})
	local controlRows: { { Cap: Frame, Action: string } } = {}
	for index, control in CONTROLS do
		local row = Create.frame({ Position = UDim2.fromOffset(0, 40 + (index - 1) * 56), Size = UDim2.fromOffset(584, 48), Parent = controls })
		Create.label({
			Size = UDim2.fromOffset(380, 48),
			FontFace = FONT.Body,
			TextSize = 24,
			Text = control.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = row,
		})
		local capHolder = Create.frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(200, 40), Parent = row })
		Create.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Parent = capHolder,
		})
		local cap = Kit.keycap(capHolder, "", 38)
		table.insert(controlRows, { Cap = cap, Action = control.Action })
	end

	self = {
		Id = "Pause",
		Root = root,
		Show = Pause.Show,
		Hide = Pause.Hide,
		Layout = Pause.Layout,
		Step = Pause.Step,
		DefaultFocus = function(self: Pause): GuiObject?
			return self._buttons[1].Root
		end,
		HandleBack = nil,
		HandleAdjust = nil,
		HandleTab = nil,
		Destroy = Pause.Destroy,
		_app = app,
		_getInfo = getInfo,
		_buttons = buttons,
		_left = left,
		_card = card,
		_refs = refs,
		_controlRows = controlRows,
		_hints = Common.hintRow(app, root, {
			{ Action = "Confirm", Text = "Select" },
			{ Action = "Back", Text = "Resume" },
		}),
		_connections = {},
		_lastTick = 0,
		_quitButton = buttons[4],
		_quitArmedUntil = 0,
	}
	table.insert(self._connections, app.DeviceChanged:Connect(function()
		refreshControls(self)
	end))
	refreshControls(self)
	refreshQuit(self)
	return self
end

function Pause.Layout(self: Pause, size: Vector2, compact: boolean)
	local margin = Common.margin(compact)
	local scale = if compact then math.min(0.74, (size.Y - margin) / 720) else math.min(1, (size.Y - 2 * margin) / 720)
	for _, object in { self._left, self._card } do
		local found = object:FindFirstChildOfClass("UIScale")
		local uiScale: UIScale = if found ~= nil then found else Create.new("UIScale", { Parent = object })
		uiScale.Scale = scale
	end
	Common.place(self._left, UDim2.fromOffset(margin, if compact then margin * 0.4 else margin))
	-- The card starts below the HUD's top-right special orb and points pill (visible, dimmed).
	local cardTop = if compact then 170 else math.max(margin + 10, 230)
	scale = math.min(scale, (size.Y - cardTop - margin * 0.5) / 700)
	for _, object in { self._left, self._card } do
		local uiScale = object:FindFirstChildOfClass("UIScale")
		if uiScale ~= nil then
			uiScale.Scale = scale
		end
	end
	Common.place(self._card, UDim2.fromOffset(size.X - margin, cardTop))
	self._hints:Layout(size, compact)
end

function Pause.Show(self: Pause)
	self.Root.Visible = true
	self._quitArmedUntil = 0
	refreshInfo(self)
	refreshControls(self)
	refreshQuit(self)
	local roots: { GuiObject } = {}
	for _, button in self._buttons do
		table.insert(roots, button.Root)
	end
	Common.stagger(roots, -80)
	Common.enter(self._card, Vector2.new(80, 0))
end

function Pause.Hide(self: Pause)
	self.Root.Visible = false
	self._quitArmedUntil = 0
end

function Pause.Step(self: Pause, _dt: number, now: number)
	if now - self._lastTick >= 0.25 then
		self._lastTick = now
		refreshInfo(self)
		refreshQuit(self)
	end
end

-- (Chat 27B) Dev / specs: the QUIT MATCH button's current text.
function Pause.GetQuitText(self: Pause): string
	local label = self._quitButton.Label
	return if label ~= nil then label.Text else ""
end

function Pause.Destroy(self: Pause)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	self._hints:Destroy()
	self.Root:Destroy()
end

return Pause
