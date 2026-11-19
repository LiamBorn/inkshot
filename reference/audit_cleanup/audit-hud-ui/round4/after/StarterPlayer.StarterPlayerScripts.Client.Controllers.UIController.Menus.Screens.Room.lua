--!strict
--[[
	Room — private rooms (Chat 21 custom lobbies, INKWAVE_Systems.md §10.3-§10.4): CREATE A ROOM or
	JOIN with a 5-character code; inside a room the code tiles, the members with host / ready
	marks, the host's MODE / STAGE / BOTS picks and START, READY for guests, and LEAVE ROOM. Every
	action is a RequestCustomLobbyAction / RequestSetReady; the screen only shows what
	CustomLobbyUpdated says (full MatchSettings are echoed back with the edit, never
	TeamAssignments).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(script.Parent.Parent.Parent.Catalog)
local Create = require(script.Parent.Parent.Parent.UI.Create)
local Common = require(script.Parent.Common)
local Kit = require(script.Parent.Parent.Kit)
local MenuTheme = require(script.Parent.Parent.MenuTheme)
local MenuTypes = require(script.Parent.Parent.MenuTypes)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig) -- (2026-11-13) Enabled: the user's "Remove Ranked"

type App = MenuTypes.App

local COLOR = MenuTheme.Color
local FONT = MenuTheme.Font

-- (2026-10-18) TestArena removed from play; (2026-10-20, matchmaking) + the Duels starter arenas
local MAPS = { "TidewaterPlaza", "TestingMap", "Starter1v1", "Starter2v2", "Starter3v3", "Starter4v4" }
-- (2026-10-20) Maps that host only some modes (their SupportedModes attribute; the others host "*"). The server keeps
-- the old stage when the room's mode cannot use the new one (SettingsRules), so STAGE skips them (Room.nextMap).
local MAP_MODES: { [string]: { string } } = {
	-- (2026-11-07) FFA is Testing Map only (TidewaterPlaza's SupportedModes; reference/ffa_testing_map)
	TidewaterPlaza = { "TurfWar", "TeamDeathmatch", "CaptureTheFlag", "GunGame", "Duel", "Dummy" },
	Starter1v1 = { "Duel" },
	Starter2v2 = { "Duel" },
	Starter3v3 = { "Duel" },
	Starter4v4 = { "Duel" },
}
local CODE_LENGTH = QueueConfig.Custom.CodeLength
local MAX_MEMBERS = QueueConfig.Custom.MaxPlayers

export type Room = MenuTypes.Screen & {
	_app: App,
	_header: Common.Header,
	_entry: Frame,
	_room: Frame,
	_create: Kit.Button,
	_codeBox: TextBox,
	_join: Kit.Button,
	_tiles: { TextLabel },
	_memberRows: { Frame },
	_mode: Kit.Button,
	_map: Kit.Button,
	_bots: Kit.Button,
	_start: Kit.Button,
	_leave: Kit.Button,
	_status: TextLabel,
	_hints: Common.HintRow,
	_connections: { any },
	_ready: boolean,
}

local Room = {}

local MAX_ID_LENGTH = QueueConfig.Custom.MaxIdLength

--[[
	Client-side checks before anything is sent (SECURITY.md item 9: honest clients must never trip
	the server's schema): a join code is exactly CodeLength characters from the code alphabet, and
	lobby settings always carry non-empty ModeId / MapId and never TeamAssignments.
]]
function Room.cleanCode(text: string): string
	local cleaned = string.upper((string.gsub(text, "[^%w]", "")))
	return string.sub(cleaned, 1, CODE_LENGTH)
end

function Room.isValidCode(code: string): boolean
	if #code ~= CODE_LENGTH then
		return false
	end
	local alphabet = QueueConfig.Custom.CodeAlphabet
	for index = 1, #code do
		if string.find(alphabet, string.sub(code, index, index), 1, true) == nil then
			return false
		end
	end
	return true
end

function Room.isValidSettings(settings: { [string]: any }?): boolean
	if type(settings) ~= "table" then
		return false
	end
	for _, key in { "ModeId", "MapId" } do
		local value = settings[key]
		if type(value) ~= "string" or value == "" or #value > MAX_ID_LENGTH then
			return false
		end
	end
	return settings.TeamAssignments == nil
end

local function lobby(self: Room): NetTypes.CustomLobbyUpdated?
	local current = self._app.GetLobby()
	if current == nil or current.LobbyId == nil then
		return nil
	end
	return current
end

local function isHost(self: Room, current: NetTypes.CustomLobbyUpdated): boolean
	return current.HostUserId == self._app.UserId
end

local function sendSettings(self: Room, edit: (settings: { [string]: any }) -> ())
	local current = lobby(self)
	if current == nil or current.Settings == nil then
		return
	end
	local settings: { [string]: any } = table.clone(current.Settings :: any)
	settings.TeamAssignments = nil
	edit(settings)
	if not Room.isValidSettings(settings) then
		self._app.Cue("Error")
		return
	end
	self._app.LobbyAction({ Action = "UpdateSettings", Settings = settings })
end

local function cycle(list: { string }, value: string?): string
	local index = if value ~= nil then table.find(list, value) else nil
	return list[((index or 0) % #list) + 1]
end

-- (2026-10-20) The stage after `mapId` in MAPS that the room's `modeId` can be played on (MAP_MODES), wrapping round.
function Room.nextMap(mapId: string?, modeId: string?): string
	local index = if mapId ~= nil then table.find(MAPS, mapId) else nil
	for step = 1, #MAPS do
		local candidate = MAPS[(((index or 0) + step - 1) % #MAPS) + 1]
		local modes = MAP_MODES[candidate]
		if modes == nil or (modeId ~= nil and table.find(modes, modeId) ~= nil) then
			return candidate
		end
	end
	return cycle(MAPS, mapId)
end

local function refresh(self: Room)
	local current = lobby(self)
	self._entry.Visible = current == nil
	self._room.Visible = current ~= nil
	if current == nil then
		self._header:SetTitle("PRIVATE ROOM")
		return
	end
	self._header:SetTitle("ROOM")
	local code = current.LobbyId or ""
	for index, tile in self._tiles do
		tile.Text = string.sub(code, index, index)
	end
	local host = isHost(self, current)
	local members: { NetTypes.PartyMember } = current.Members or {}
	for index, row in self._memberRows do
		local member = members[index]
		row.Visible = member ~= nil
		if member ~= nil then
			local name = row:FindFirstChild("MemberName") :: TextLabel
			name.Text = member.DisplayName
			local tag = row:FindFirstChild("Tag") :: TextLabel
			if member.UserId == current.HostUserId then
				tag.Text = "HOST"
				tag.TextColor3 = COLOR.Gold
			elseif member.Ready then
				tag.Text = "READY"
				tag.TextColor3 = COLOR.Accent
			else
				tag.Text = "NOT READY"
				tag.TextColor3 = COLOR.Muted
			end
		end
	end
	local settings: any = current.Settings or {}
	self._mode:SetText("MODE: " .. string.upper(Catalog.modeName(settings.ModeId or "TurfWar")))
	self._map:SetText("STAGE: " .. string.upper(Catalog.mapName(settings.MapId or QueueConfig.Custom.Defaults.MapId)))
	self._bots:SetText(if settings.BotFill == false then "BOTS: OFF" else "BOTS: ON")
	for _, button in { self._mode, self._map, self._bots } do
		button:SetEnabled(host)
	end
	local me: NetTypes.PartyMember? = nil
	for _, member in members do
		if member.UserId == self._app.UserId then
			me = member
		end
	end
	self._ready = me ~= nil and me.Ready
	if host then
		self._start:SetText("START!")
		self._status.Text = string.format("%d / %d players  ·  share the code, then start", #members, MAX_MEMBERS)
	else
		self._start:SetText(if self._ready then "NOT READY" else "READY!")
		self._status.Text = if settings.ModeId ~= nil then "The host picks the mode and stage" else ""
	end
end

local function buildRoom(self: Room, parent: Frame)
	local app = self._app
	local room = Create.frame({ Name = "InRoom", Size = UDim2.fromOffset(1500, 760), Visible = false, Parent = parent })
	self._room = room
	-- Code tiles.
	Create.label({
		Size = UDim2.fromOffset(600, 30),
		FontFace = FONT.BodyHeavy,
		TextSize = 20,
		TextColor3 = COLOR.Muted,
		Text = "ROOM CODE",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = room,
	})
	for index = 1, CODE_LENGTH do
		local tile = Create.box(COLOR.White, { Position = UDim2.fromOffset((index - 1) * 104, 36), Size = UDim2.fromOffset(92, 110), Rotation = if index % 2 == 0 then 2 else -2, Parent = room })
		Create.corner(18).Parent = tile
		Create.stroke(5, COLOR.Outline, 0).Parent = tile
		local letter = Create.label({ Size = UDim2.fromScale(1, 1), FontFace = FONT.Display, TextSize = 72, TextColor3 = COLOR.Ink, Parent = tile })
		table.insert(self._tiles, letter)
	end
	self._status = Kit.body({
		Position = UDim2.fromOffset(0, 164),
		Size = UDim2.fromOffset(700, 30),
		TextSize = 22,
		TextColor3 = COLOR.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = room,
	})
	-- Members.
	local list = Kit.panel({ Name = "Members", Position = UDim2.fromOffset(0, 214), Size = UDim2.fromOffset(620, 520), Parent = room })
	for index = 1, MAX_MEMBERS do
		local row = Create.box(COLOR.InkSoft, { Position = UDim2.fromOffset(20, 20 + (index - 1) * 61), Size = UDim2.fromOffset(580, 52), Visible = false, Parent = list })
		Create.corner(12).Parent = row
		Create.label({ Name = "MemberName", Position = UDim2.fromOffset(18, 0), Size = UDim2.fromOffset(380, 52), FontFace = FONT.Display, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		Create.label({ Name = "Tag", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 0), Size = UDim2.fromOffset(160, 52), FontFace = FONT.BodyHeavy, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
		table.insert(self._memberRows, row)
	end
	-- Host picks + start / ready + leave.
	local controls = Create.frame({ Name = "Controls", Position = UDim2.fromOffset(700, 214), Size = UDim2.fromOffset(520, 520), Parent = room })
	local function control(name: string, text: string, y: number, icon: string, onActivate: () -> ()): Kit.Button
		return Kit.button({ Name = name, Text = text, Icon = icon, Variant = "Menu", Size = UDim2.fromOffset(520, 80), Position = UDim2.fromOffset(0, y), TextSize = 30, Parent = controls, OnActivate = onActivate })
	end
	self._mode = control("ModeButton", "MODE", 0, "Play", function()
		app.Cue("Toggle")
		sendSettings(self, function(settings)
			settings.ModeId = cycle(QueueConfig.Custom.Modes, settings.ModeId)
		end)
	end)
	self._map = control("MapButton", "STAGE", 96, "Flag", function()
		app.Cue("Toggle")
		sendSettings(self, function(settings)
			settings.MapId = Room.nextMap(settings.MapId, settings.ModeId)
		end)
	end)
	self._bots = control("BotsButton", "BOTS", 192, "Bot", function()
		app.Cue("Toggle")
		sendSettings(self, function(settings)
			settings.BotFill = settings.BotFill == false
		end)
	end)
	self._start = Kit.button({
		Name = "StartButton",
		Text = "START!",
		Icon = "Play",
		Variant = "Primary",
		Size = UDim2.fromOffset(520, 104),
		Position = UDim2.fromOffset(0, 300),
		Parent = controls,
		OnActivate = function()
			local current = lobby(self)
			if current == nil then
				return
			end
			app.Cue("Start")
			if isHost(self, current) then
				app.LobbyAction({ Action = "Start" })
			else
				app.SetReady(not self._ready)
			end
		end,
	})
	self._leave = Kit.button({
		Name = "LeaveButton",
		Text = "LEAVE ROOM",
		Icon = "Door",
		Variant = "Ghost",
		Size = UDim2.fromOffset(520, 76),
		Position = UDim2.fromOffset(0, 420),
		TextSize = 28,
		Parent = controls,
		OnActivate = function()
			app.Cue("Back")
			app.LobbyAction({ Action = "Leave" })
		end,
	})
	Kit.chain({ self._mode.Root, self._map.Root, self._bots.Root, self._start.Root, self._leave.Root }, false, true)
end

local function buildEntry(self: Room, parent: Frame)
	local app = self._app
	local entry = Create.frame({ Name = "Entry", Size = UDim2.fromOffset(1300, 600), Parent = parent })
	self._entry = entry
	self._create = Kit.button({
		Name = "CreateButton",
		Text = "CREATE A ROOM",
		Sub = "You pick the mode and stage; friends join with your code",
		Icon = "Plus",
		Variant = "Primary",
		Size = UDim2.fromOffset(620, 150),
		Position = UDim2.fromOffset(0, 0),
		Parent = entry,
		OnActivate = function()
			app.Cue("Start")
			app.LobbyAction({ Action = "Create" })
		end,
	})
	local joinPanel = Kit.panel({ Name = "JoinPanel", Position = UDim2.fromOffset(680, 0), Size = UDim2.fromOffset(600, 300), Parent = entry })
	Kit.display({ Position = UDim2.fromOffset(30, 24), Size = UDim2.fromOffset(540, 50), TextSize = 42, Text = "JOIN A ROOM", TextXAlignment = Enum.TextXAlignment.Left, Parent = joinPanel })
	local box: TextBox = Create.new("TextBox", {
		Name = "CodeBox",
		Position = UDim2.fromOffset(30, 96),
		Size = UDim2.fromOffset(540, 84),
		BackgroundColor3 = COLOR.White,
		FontFace = FONT.Display,
		TextSize = 54,
		TextColor3 = COLOR.Ink,
		PlaceholderText = "CODE",
		PlaceholderColor3 = COLOR.Dim,
		Text = "",
		ClearTextOnFocus = false,
		Parent = joinPanel,
	})
	Create.corner(16).Parent = box
	Create.stroke(4, COLOR.Outline, 0).Parent = box
	self._codeBox = box
	self._join = Kit.button({
		Name = "JoinButton",
		Text = "JOIN",
		Icon = "Door",
		Variant = "Menu",
		Size = UDim2.fromOffset(540, 80),
		Position = UDim2.fromOffset(30, 200),
		Parent = joinPanel,
		OnActivate = function()
			local code = Room.cleanCode(box.Text)
			if not Room.isValidCode(code) then
				app.Cue("Error")
				app.Toast(string.format("Room codes have %d letters or digits", CODE_LENGTH), "Error")
				return
			end
			app.Cue("Start")
			app.LobbyAction({ Action = "Join", Code = code })
		end,
	})
	local join = self._join
	join:SetEnabled(false)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local cleaned = Room.cleanCode(box.Text)
		if cleaned ~= box.Text then
			box.Text = cleaned
			return
		end
		-- JOIN stays dimmed until the code is complete and valid.
		join:SetEnabled(Room.isValidCode(cleaned))
	end)
	Kit.body({
		Position = UDim2.fromOffset(0, 330),
		Size = UDim2.fromOffset(1280, 60),
		TextSize = 22,
		TextColor3 = COLOR.Muted,
		TextWrapped = true,
		-- (2026-11-13, the user: "Remove Ranked") no word about ranked while RankedConfig.Enabled = false
		Text = if (RankedConfig :: any).Enabled == false
			then "Private rooms hold up to 8 players. Bots can fill the empty slots."
			else "Private rooms hold up to 8 players. Bots can fill the empty slots; rooms never count for ranked play.",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = entry,
	})
	self._create.Root.NextSelectionRight = box
	box.NextSelectionLeft = self._create.Root
	box.NextSelectionDown = self._join.Root
	self._join.Root.NextSelectionUp = box
	self._join.Root.NextSelectionLeft = self._create.Root
end

function Room.new(app: App, parent: Frame): Room
	local root = Create.frame({ Name = "Room", Size = UDim2.fromScale(1, 1), Visible = false, Parent = parent })
	local header = Common.header(app, root, "PRIVATE ROOM")
	local body = Create.frame({ Name = "Body", Size = UDim2.fromOffset(1500, 760), Parent = root })
	local self: Room = {
		Id = "Room",
		Root = root,
		Show = function(self: Room)
			self.Root.Visible = true
			refresh(self)
			Common.enter(self.Root:FindFirstChild("Body") :: Frame, Vector2.new(60, 0))
		end,
		Hide = function(self: Room)
			self.Root.Visible = false
			if self._codeBox:IsFocused() then
				self._codeBox:ReleaseFocus()
			end
		end,
		Layout = Room.Layout,
		Step = function() end,
		DefaultFocus = function(self: Room): GuiObject?
			return if self._room.Visible then self._start.Root else self._create.Root
		end,
		HandleBack = nil,
		HandleAdjust = nil,
		HandleTab = nil,
		Destroy = function(self: Room)
			for _, connection in self._connections do
				connection:Disconnect()
			end
			self._hints:Destroy()
			self.Root:Destroy()
		end,
		_app = app,
		_header = header,
		_entry = nil :: any,
		_room = nil :: any,
		_create = nil :: any,
		_codeBox = nil :: any,
		_join = nil :: any,
		_tiles = {},
		_memberRows = {},
		_mode = nil :: any,
		_map = nil :: any,
		_bots = nil :: any,
		_start = nil :: any,
		_leave = nil :: any,
		_status = nil :: any,
		_hints = Common.hintRow(app, root, { { Action = "Confirm", Text = "Select" }, { Action = "Back", Text = "Back" } }),
		_connections = {},
		_ready = false,
	}
	buildEntry(self, body)
	buildRoom(self, body)
	table.insert(self._connections, app.LobbyChanged:Connect(function()
		if root.Visible then
			refresh(self)
		end
	end))
	refresh(self)
	return self
end

function Room.Layout(self: Room, size: Vector2, compact: boolean)
	local margin = Common.margin(compact)
	self._header:Layout(size, compact)
	local top = if compact then margin * 0.6 + 80 else margin * 0.7 + 130
	local body = self.Root:FindFirstChild("Body") :: Frame
	local scale = math.min(1, (size.Y - top - margin) / 760, (size.X - 2 * margin) / 1300)
	local found = body:FindFirstChildOfClass("UIScale")
	local uiScale: UIScale = if found ~= nil then found else Create.new("UIScale", { Parent = body })
	uiScale.Scale = scale
	Common.place(body, UDim2.fromOffset(margin, top))
	self._hints:Layout(size, compact)
end

return Room
