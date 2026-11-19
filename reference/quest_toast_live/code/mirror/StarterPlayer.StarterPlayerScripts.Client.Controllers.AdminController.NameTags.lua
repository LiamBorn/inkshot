--!strict
--[[
	AdminController.NameTags: name tags above characters, for the `nametags` admin command
	(AdminService.Commands.nametags). Roblox's own name displays stay off (DisplayDistanceType None).
	Owner: nametags helper, admin panel 2026-10-08. CONTRACT.md §7 (client).

	Only the server writes the two switches:
	  * the Player attribute AdminNameTags (Keys.PlayerAttributes) on the LOCAL player, honoured only while
	    IsAdmin is true. This is "Admin" mode: this admin alone sees a tag over every other character (players
	    and bots, allies, enemies and swimmers), AlwaysOnTop through walls, out to AdminMaxDistance studs.
	  * the attribute NameTagsForAll (Keys.AdminAttributes) on ReplicatedStorage. This is "Everyone" mode:
	    ordinary tags for every player. Walls hide them (not AlwaysOnTop), they reach MaxDistance studs, and an
	    enemy swimming hidden in its ink gets none (EnemyBars' rule: CharacterState.GetInfo(state).Submerged).
	  Admin mode wins when both are on. No tag for the viewer's own character, a splatted one, or one without
	  a puppet.
	A tag shows the DisplayName (Builder Sans Bold, white, dark outline) and, for players whose user name
	differs, a smaller "@Name" under it, above a thin line in the character's ink colour. It is adorned to the
	puppet's HeadTop attachment (SquidTop in squid form) through the EnemyBars lookup
	(CharacterVisualController:GetAttachment, passed in as options.Attachment).
	Cost: BillboardGuis pooled in PlayerGui.AdminNameTags, rebuilt Rate times a second (records, attachments,
	form) only while a mode is on, never per frame. A BillboardGui follows its attachment by itself.

		NameTags.new(options) -> NameTags
		:Start()   watches the two switches (and IsAdmin), turns the rebuilds on and off
		:Stop()    every tag away, listeners off (the pool is kept)
		:SetMode("Off" | "Admin" | "Everyone")   (Start drives it from the switches; specs call it)
		:GetMode()   :Refresh()   one rebuild now   :Inspect()   :Destroy()
	Nothing yields; requiring has no side effects.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)

export type Mode = "Off" | "Admin" | "Everyone"

export type Options = {
	Player: Instance?, -- the local player: its IsAdmin, AdminNameTags and CombatantId attributes
	Host: Instance?, -- where NameTagsForAll lives (ReplicatedStorage)
	GetParent: (() -> Instance?)?, -- where the tags' folder goes (PlayerGui)
	Attachment: ((combatantId: number, name: string) -> Attachment?)?, -- the puppet lookup
	Records: Instance?, -- ReplicatedStorage.Combatants (looked up at each rebuild when nil)
	PaintOwners: Instance?, -- ReplicatedStorage.PaintOwners (ink colours; looked up when nil)
	FindPlayer: ((userId: number) -> any)?, -- Players:GetPlayerByUserId
	Camera: (() -> Camera?)?, -- for the nearest-first cut past Max (Workspace.CurrentCamera)
	Heartbeat: any?, -- RBXScriptSignal / Signal driving the rebuilds; false = Refresh by hand (specs)
}

type Tag = {
	Gui: BillboardGui,
	Name: TextLabel,
	User: TextLabel,
	Accent: Frame,
	Id: number?,
	Text: string,
	UserText: string,
	Color: Color3?,
}

type Candidate = {
	Id: number,
	Anchor: Attachment,
	Text: string,
	UserText: string,
	Color: Color3?,
	Distance: number,
}

local NameTags = {}
NameTags.__index = NameTags

NameTags.Rate = 5 -- rebuilds per second while a mode is on
NameTags.Max = 40 -- tags at once (nearest first past it)
NameTags.MaxDistance = 150 -- studs, Everyone mode
NameTags.AdminMaxDistance = 1000 -- studs, Admin mode
NameTags.Lift = 0.9 -- studs above the head-top attachment (clear of the enemy health bar at 0.55)
NameTags.Size = UDim2.fromOffset(240, 56)
NameTags.FolderName = "AdminNameTags"

local FONT_FAMILY = "rbxasset://fonts/families/BuilderSans.json"
local NAME_SIZE = 20
local USER_SIZE = 14
local OUTLINE = Color3.fromRGB(18, 18, 26)
local USER_COLOR = Color3.fromRGB(222, 222, 232)

local IS_ADMIN = Keys.PlayerAttributes.IsAdmin
local MINE = Keys.PlayerAttributes.AdminNameTags
local COMBATANT_ID = Keys.PlayerAttributes.CombatantId
local FOR_ALL = Keys.AdminAttributes.NameTagsForAll
local ATTR = Keys.CombatantAttributes

type Fields = {
	_options: Options,
	_mode: Mode,
	_folder: Folder?,
	_tags: { Tag },
	_connections: { any },
	_beat: any?,
	_elapsed: number,
	_started: boolean,
	_warned: boolean,
}

export type NameTags = typeof(setmetatable({} :: Fields, NameTags))

export type Inspection = {
	Mode: Mode,
	Pool: number,
	Tags: { { Id: number, Text: string, User: string?, Anchor: string, AlwaysOnTop: boolean, MaxDistance: number } },
}

function NameTags.new(options: Options?): NameTags
	local fields: Fields = {
		_options = options or {},
		_mode = "Off",
		_folder = nil,
		_tags = {},
		_connections = {},
		_beat = nil,
		_elapsed = 0,
		_started = false,
		_warned = false,
	}
	return setmetatable(fields, NameTags)
end

local function attribute(instance: Instance?, name: string): any
	if instance == nil then
		return nil
	end
	local ok, value = pcall(function(): any
		return (instance :: Instance):GetAttribute(name)
	end)
	return if ok then value else nil
end

-- What the switches ask for: Admin mode wins (and needs IsAdmin), then Everyone.
function NameTags.Wanted(self: NameTags): Mode
	local player = self._options.Player
	if attribute(player, IS_ADMIN) == true and attribute(player, MINE) == true then
		return "Admin"
	end
	if attribute(self._options.Host, FOR_ALL) == true then
		return "Everyone"
	end
	return "Off"
end

------------------------------------------------------------------------------------------------
-- The tags
------------------------------------------------------------------------------------------------

local function label(name: string, size: number, weight: Enum.FontWeight, color: Color3, order: number, stroke: number): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.Size = UDim2.new(1, 0, 0, size + 4)
	text.FontFace = Font.new(FONT_FAMILY, weight)
	text.TextSize = size
	text.TextColor3 = color
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextYAlignment = Enum.TextYAlignment.Center
	text.TextTruncate = Enum.TextTruncate.AtEnd
	text.LayoutOrder = order
	text.Text = ""
	local outline = Instance.new("UIStroke")
	outline.Color = OUTLINE
	outline.Thickness = stroke
	outline.Transparency = 0.1
	outline.LineJoinMode = Enum.LineJoinMode.Round
	outline.Parent = text
	return text
end

local function folderOf(self: NameTags): Folder?
	local folder = self._folder
	if folder ~= nil and folder.Parent ~= nil then
		return folder
	end
	-- the folder went away (or never existed): its tags went with it
	for _, tag in self._tags do
		tag.Gui:Destroy()
	end
	table.clear(self._tags)
	self._folder = nil
	local getParent = self._options.GetParent
	local parent = if getParent ~= nil then getParent() else nil
	if parent == nil then
		return nil
	end
	local made = Instance.new("Folder")
	made.Name = NameTags.FolderName
	made.Archivable = false
	made.Parent = parent
	self._folder = made
	return made
end

local function newTag(folder: Folder, index: number): Tag
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag" .. index
	gui.Size = NameTags.Size
	gui.SizeOffset = Vector2.new(0, 0.5) -- the tag's bottom edge sits on the anchor
	gui.StudsOffsetWorldSpace = Vector3.new(0, NameTags.Lift, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = NameTags.MaxDistance
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false
	gui.Active = false
	gui.Enabled = false
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 1)
	layout.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = gui
	local name = label("DisplayName", NAME_SIZE, Enum.FontWeight.Bold, Color3.new(1, 1, 1), 1, 2)
	name.Parent = gui
	local user = label("UserName", USER_SIZE, Enum.FontWeight.SemiBold, USER_COLOR, 2, 1.5)
	user.Visible = false
	user.Parent = gui
	local accent = Instance.new("Frame")
	accent.Name = "Accent"
	accent.BorderSizePixel = 0
	accent.Size = UDim2.fromOffset(34, 3)
	accent.LayoutOrder = 3
	accent.BackgroundColor3 = Color3.new(1, 1, 1)
	accent.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = accent
	local edge = Instance.new("UIStroke")
	edge.Color = OUTLINE
	edge.Thickness = 1
	edge.Transparency = 0.25
	edge.Parent = accent
	accent.Parent = gui
	gui.Parent = folder
	return { Gui = gui, Name = name, User = user, Accent = accent, Id = nil, Text = "", UserText = "", Color = nil }
end

local function hideTag(tag: Tag)
	tag.Id = nil
	if tag.Gui.Adornee ~= nil then
		tag.Gui.Adornee = nil
	end
	if tag.Gui.Enabled then
		tag.Gui.Enabled = false
	end
end

local function dress(tag: Tag, candidate: Candidate, mode: Mode)
	local gui = tag.Gui
	tag.Id = candidate.Id
	if gui.Adornee ~= candidate.Anchor then
		gui.Adornee = candidate.Anchor
	end
	local through = mode == "Admin"
	if gui.AlwaysOnTop ~= through then
		gui.AlwaysOnTop = through
	end
	local reach = if through then NameTags.AdminMaxDistance else NameTags.MaxDistance
	if gui.MaxDistance ~= reach then
		gui.MaxDistance = reach
	end
	if tag.Text ~= candidate.Text then
		tag.Text = candidate.Text
		tag.Name.Text = candidate.Text
	end
	if tag.UserText ~= candidate.UserText then
		tag.UserText = candidate.UserText
		tag.User.Text = candidate.UserText
		tag.User.Visible = candidate.UserText ~= ""
	end
	if tag.Color ~= candidate.Color then
		tag.Color = candidate.Color
		local color = candidate.Color
		tag.Accent.Visible = color ~= nil
		if color ~= nil then
			tag.Accent.BackgroundColor3 = color
		end
	end
	if not gui.Enabled then
		gui.Enabled = true
	end
end

------------------------------------------------------------------------------------------------
-- Who gets a tag
------------------------------------------------------------------------------------------------

local function recordId(record: Instance): number?
	local id = attribute(record, ATTR.Id)
	if type(id) ~= "number" then
		id = tonumber(record.Name)
	end
	return if type(id) == "number" then id else nil
end

local function inkColor(self: NameTags, record: Instance): Color3?
	local owners = self._options.PaintOwners or ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
	local owner = attribute(record, ATTR.PaintOwnerId)
	if owners ~= nil and type(owner) == "number" then
		local value = owners:FindFirstChild(tostring(owner))
		if value ~= nil and value:IsA("Color3Value") then
			return value.Value
		end
	end
	return nil
end

local function names(self: NameTags, record: Instance): (string, string)
	local display = attribute(record, ATTR.DisplayName)
	local text = if type(display) == "string" and display ~= "" then display else record.Name
	if attribute(record, ATTR.Kind) ~= "Player" then
		return text, ""
	end
	local userId = attribute(record, ATTR.UserId)
	local find = self._options.FindPlayer or function(id: number): any
		return Players:GetPlayerByUserId(id)
	end
	local player: any = nil
	if type(userId) == "number" then
		local ok, found = pcall(find, userId)
		player = if ok then found else nil
	end
	if player == nil then
		return text, ""
	end
	local ok, shown, name = pcall(function(): (any, any)
		return player.DisplayName, player.Name
	end)
	if not ok then
		return text, ""
	end
	if type(shown) == "string" and shown ~= "" then
		text = shown
	end
	local user = if type(name) == "string" and name ~= "" and name ~= text then "@" .. name else ""
	return text, user
end

local function candidates(self: NameTags, mode: Mode): { Candidate }
	local list: { Candidate } = {}
	local attach = self._options.Attachment
	local records = self._options.Records or ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
	if attach == nil or records == nil then
		return list
	end
	local viewerId = attribute(self._options.Player, COMBATANT_ID)
	local viewerTeam = 0
	if type(viewerId) == "number" then
		local own = records:FindFirstChild(tostring(viewerId))
		local team = attribute(own, ATTR.TeamId)
		viewerTeam = if type(team) == "number" then team else 0
	end
	local getCamera = self._options.Camera
	local camera = if getCamera ~= nil then getCamera() else Workspace.CurrentCamera
	local eye = if camera ~= nil then camera.CFrame.Position else nil
	for _, record in records:GetChildren() do
		local id = recordId(record)
		if id == nil or id == viewerId or attribute(record, ATTR.Alive) ~= true then
			continue
		end
		local state = attribute(record, ATTR.State)
		local ok, info = pcall(CharacterState.GetInfo, state)
		local squid = ok and info ~= nil and info.Form == "Squid"
		if mode == "Everyone" and ok and info ~= nil and info.Submerged then
			local team = attribute(record, ATTR.TeamId)
			if viewerTeam == 0 or team ~= viewerTeam then
				continue -- an enemy swimming hidden in its ink
			end
		end
		local found, anchor = pcall(function(): Attachment?
			return (if squid then attach(id, "SquidTop") else nil) or attach(id, "HeadTop")
		end)
		if not found or anchor == nil then
			continue
		end
		local text, user = names(self, record)
		table.insert(list, {
			Id = id,
			Anchor = anchor,
			Text = text,
			UserText = user,
			Color = inkColor(self, record),
			Distance = if eye ~= nil then ((anchor :: Attachment).WorldPosition - eye).Magnitude else 0,
		})
	end
	if #list > NameTags.Max then
		table.sort(list, function(a: Candidate, b: Candidate): boolean
			return a.Distance < b.Distance
		end)
		for index = #list, NameTags.Max + 1, -1 do
			table.remove(list, index)
		end
	end
	return list
end

-- One rebuild: the shown set, each tag keeping its character, free tags taking new ones.
function NameTags.Refresh(self: NameTags)
	local mode = self._mode
	if mode == "Off" then
		for _, tag in self._tags do
			hideTag(tag)
		end
		return
	end
	local folder = folderOf(self)
	if folder == nil then
		return
	end
	local wanted: { [number]: Candidate } = {}
	for _, candidate in candidates(self, mode) do
		wanted[candidate.Id] = candidate
	end
	local held: { [number]: Tag } = {}
	for _, tag in self._tags do
		local id = tag.Id
		if id ~= nil and wanted[id] ~= nil and held[id] == nil then
			held[id] = tag
		else
			hideTag(tag)
		end
	end
	for id, candidate in wanted do
		local tag = held[id]
		if tag == nil then
			for _, free in self._tags do
				if free.Id == nil then
					tag = free
					break
				end
			end
			if tag == nil then
				local made = newTag(folder, #self._tags + 1)
				table.insert(self._tags, made)
				tag = made
			end
		end
		dress(tag :: Tag, candidate, mode)
	end
end

------------------------------------------------------------------------------------------------
-- Mode and lifecycle
------------------------------------------------------------------------------------------------

local function beat(self: NameTags, dt: number)
	self._elapsed += dt
	if self._elapsed < 1 / NameTags.Rate then
		return
	end
	self._elapsed = 0
	local ok, problem = pcall(NameTags.Refresh, self)
	if not ok and not self._warned then
		self._warned = true
		warn("[Admin] name tags: " .. tostring(problem))
	end
end

function NameTags.SetMode(self: NameTags, mode: Mode)
	if mode ~= "Off" and mode ~= "Admin" and mode ~= "Everyone" then
		error("NameTags:SetMode: unknown mode " .. tostring(mode), 2)
	end
	self._mode = mode
	self._elapsed = 0
	local signal = self._options.Heartbeat
	if signal == nil then
		signal = RunService.Heartbeat
	end
	if mode ~= "Off" and self._beat == nil and signal ~= false then
		self._beat = (signal :: any):Connect(function(dt: number)
			beat(self, dt)
		end)
	elseif mode == "Off" and self._beat ~= nil then
		self._beat:Disconnect()
		self._beat = nil
	end
	self:Refresh()
end

function NameTags.GetMode(self: NameTags): Mode
	return self._mode
end

function NameTags.Start(self: NameTags)
	if self._started then
		return
	end
	self._started = true
	local function update()
		local wanted = self:Wanted()
		if wanted ~= self._mode then
			self:SetMode(wanted)
		end
	end
	local function watch(instance: Instance?, name: string)
		if instance ~= nil then
			local ok, signal = pcall(function(): any
				return (instance :: Instance):GetAttributeChangedSignal(name)
			end)
			if ok then
				table.insert(self._connections, signal:Connect(update))
			end
		end
	end
	watch(self._options.Player, IS_ADMIN)
	watch(self._options.Player, MINE)
	watch(self._options.Host, FOR_ALL)
	update()
end

function NameTags.Stop(self: NameTags)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self._started = false
	if self._mode ~= "Off" then
		self:SetMode("Off")
	end
end

function NameTags.Inspect(self: NameTags): Inspection
	local tags = {}
	for _, tag in self._tags do
		local adornee = tag.Gui.Adornee
		if tag.Id ~= nil and tag.Gui.Enabled and adornee ~= nil then
			table.insert(tags, {
				Id = tag.Id :: number,
				Text = tag.Text,
				User = if tag.UserText ~= "" then tag.UserText else nil,
				Anchor = adornee.Name,
				AlwaysOnTop = tag.Gui.AlwaysOnTop,
				MaxDistance = tag.Gui.MaxDistance,
			})
		end
	end
	table.sort(tags, function(a, b)
		return a.Id < b.Id
	end)
	return { Mode = self._mode, Pool = #self._tags, Tags = tags }
end

function NameTags.Destroy(self: NameTags)
	self:Stop()
	local folder = self._folder
	if folder ~= nil then
		folder:Destroy()
		self._folder = nil
	end
	table.clear(self._tags)
end

return NameTags
