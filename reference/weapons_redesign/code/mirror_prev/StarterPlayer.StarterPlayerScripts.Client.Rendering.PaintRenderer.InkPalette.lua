--!strict
--[[
	InkPalette (Chat 27B) — the colour-blind ink remap, client side and visual only.

	Every client ink consumer (PaintRenderer, HUD, character puppets / ink tanks, FX, map, weapons)
	reads the replicated palette: ReplicatedStorage.PaintOwners.<OwnerId> Color3Values and the
	Teams.<TeamId> "Color" attributes (TeamService, CONTRACTS §4). With the ColorblindInks setting on,
	this module overrides those values on THIS client only (a client write never replicates), so all
	consumers follow without knowing about the setting:

	  * your own ink (the local combatant's PaintOwnerId)  -> TeamConfig.ColorblindPalette.Colors[1] (Sun)
	  * every other owner                                 -> ColorblindPalette.Colors[2] (Sea)
	  * without a local combatant (spectating): owner/team 1 -> Sun, 2 -> Sea (odd / even beyond)

	Yellow vs blue stays distinct for every common colour-vision deficiency, and "mine vs theirs" is
	what the ink means in play (INKWAVE / Splatoon colour lock). The server's values are remembered:
	a server update (new match palette) is recorded and re-mapped, turning the setting off restores
	them. Our own writes are recognised by reading the value back (Color3Value stores float32), so
	the Changed events they cause never loop. Gameplay never reads these colours (ownership is by id).
	OnChanged fires after every colour this module writes or restores, so baked visuals (paint
	textures) can be redrawn.
	Owner: Chat 05 (remap: Chat 27B).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)

export type Options = {
	Root: Instance, -- where PaintOwners / Teams / Combatants live (ReplicatedStorage)
	-- The local Player (its CombatantId attribute leads to its PaintOwnerId); specs may pass any
	-- Instance carrying a CombatantId attribute. nil = no local combatant (spectator mapping).
	Player: Instance?,
	Enabled: boolean?,
	OnChanged: (() -> ())?,
}

export type Stats = {
	Enabled: boolean,
	LocalOwner: number?,
	Owners: number, -- PaintOwners values tracked
	Teams: number, -- team folders tracked
	Writes: number, -- colours written or restored so far
}

type Target = {
	Instance: Instance,
	Kind: "Owner" | "Team",
	Id: number,
}

local InkPalette = {}
InkPalette.__index = InkPalette

type InkPaletteData = {
	_root: Instance,
	_player: Instance?,
	_enabled: boolean,
	_onChanged: (() -> ())?,
	_maid: any, -- Maid
	_folderMaid: { [string]: any }, -- folder name -> Maid
	_recordMaid: any, -- Maid
	_targets: { [Instance]: Target },
	_server: { [Instance]: Color3 }, -- the replicated (server) colour of each tracked target
	_written: { [Instance]: Color3 }, -- what this client last wrote (read back)
	_localOwner: number?,
	_writes: number,
	_destroyed: boolean,
}

export type InkPalette = typeof(setmetatable({} :: InkPaletteData, InkPalette))

local SUN = TeamConfig.ColorblindPalette.Colors[1]
local SEA = TeamConfig.ColorblindPalette.Colors[2]
local TEAM_COLOR = Keys.TeamAttributes.Color

--[[
	The colour-blind colour for paint owner / team `id`. `localOwner` = the viewer's PaintOwnerId
	(nil or <= 0 when it has none). Owner 0 (neutral) is never remapped: it returns nil.
]]
function InkPalette.colorFor(id: number, localOwner: number?): Color3?
	if id <= 0 or id ~= id then
		return nil
	end
	if localOwner ~= nil and localOwner > 0 then
		return if id == localOwner then SUN else SEA
	end
	return if id % 2 == 1 then SUN else SEA
end

local function readColor(target: Target): Color3?
	local instance = target.Instance
	if target.Kind == "Owner" then
		return if instance:IsA("Color3Value") then instance.Value else nil
	end
	local value = instance:GetAttribute(TEAM_COLOR)
	return if typeof(value) == "Color3" then value else nil
end

local function writeColor(target: Target, color: Color3)
	local instance = target.Instance
	if target.Kind == "Owner" then
		if instance:IsA("Color3Value") then
			instance.Value = color
		end
	else
		instance:SetAttribute(TEAM_COLOR, color)
	end
end

function InkPalette.new(options: Options): InkPalette
	assert(type(options) == "table" and typeof(options.Root) == "Instance", "InkPalette.new: options.Root is required")
	local self = setmetatable({
		_root = options.Root,
		_player = options.Player,
		_enabled = options.Enabled == true,
		_onChanged = options.OnChanged,
		_maid = Maid.new(),
		_folderMaid = {},
		_recordMaid = Maid.new(),
		_targets = {},
		_server = {},
		_written = {},
		_localOwner = nil,
		_writes = 0,
		_destroyed = false,
	} :: InkPaletteData, InkPalette)
	self:_watchRoot()
	self:_watchLocalOwner()
	return self
end

------------------------------------------------------------------------------------------------
-- Applying
------------------------------------------------------------------------------------------------

--[[
	Brings one target in line with the setting. A value different from our last write is the
	server's (recorded); while enabled the colour-blind colour is written (and read back), while
	disabled our write is replaced by the recorded server colour. Returns true when it wrote.
]]
function InkPalette._apply(self: InkPalette, target: Target): boolean
	local instance = target.Instance
	local found = readColor(target)
	if found == nil then
		return false
	end
	local current: Color3 = found
	local written = self._written[instance]
	local ours = false
	if written then
		local last: Color3 = written
		ours = current == last
	end
	if not ours then
		self._server[instance] = current
	end
	if self._enabled then
		local mapped = InkPalette.colorFor(target.Id, self._localOwner)
		if mapped == nil then
			return false
		end
		local wanted: Color3 = mapped
		if current == wanted then
			self._written[instance] = current
			return false
		end
		writeColor(target, wanted)
		self._written[instance] = readColor(target) or wanted
		self._writes += 1
		return true
	end
	self._written[instance] = nil
	local recorded = self._server[instance]
	if ours and recorded then
		local server: Color3 = recorded
		if current ~= server then
			writeColor(target, server)
			self._writes += 1
			return true
		end
	end
	return false
end

function InkPalette._changed(self: InkPalette)
	local callback = self._onChanged
	if callback ~= nil and not self._destroyed then
		local ok, problem = pcall(function()
			callback()
		end)
		if not ok then
			warn("[InkPalette] OnChanged failed: " .. tostring(problem))
		end
	end
end

-- Re-applies every tracked target (setting or local owner changed).
function InkPalette._applyAll(self: InkPalette)
	local wrote = false
	for _, target in self._targets do
		if self:_apply(target) then
			wrote = true
		end
	end
	if wrote then
		self:_changed()
	end
end

------------------------------------------------------------------------------------------------
-- Watching the replicated palette
------------------------------------------------------------------------------------------------

function InkPalette._track(self: InkPalette, instance: Instance, kind: "Owner" | "Team", maid: any)
	local id = tonumber(instance.Name)
	if id == nil or self._targets[instance] ~= nil then
		return
	end
	if kind == "Owner" and not instance:IsA("Color3Value") then
		return
	end
	local target: Target = { Instance = instance, Kind = kind, Id = id }
	self._targets[instance] = target
	local signal: RBXScriptSignal = if kind == "Owner" then (instance :: any).Changed else instance:GetAttributeChangedSignal(TEAM_COLOR)
	maid:Add(signal:Connect(function()
		if self:_apply(target) then
			self:_changed()
		end
	end))
	maid:Add(function()
		self._targets[instance] = nil
		self._server[instance] = nil
		self._written[instance] = nil
	end)
	if self:_apply(target) then
		self:_changed()
	end
end

function InkPalette._watchFolder(self: InkPalette, folder: Instance, kind: "Owner" | "Team")
	local name = folder.Name
	local existing = self._folderMaid[name]
	if existing ~= nil then
		existing:Destroy()
	end
	local maid = Maid.new()
	self._folderMaid[name] = maid
	local childMaids: { [Instance]: any } = {}
	local function add(child: Instance)
		if childMaids[child] ~= nil then
			return
		end
		local childMaid = Maid.new()
		childMaids[child] = childMaid
		self:_track(child, kind, childMaid)
	end
	for _, child in folder:GetChildren() do
		add(child)
	end
	maid:Add(folder.ChildAdded:Connect(add))
	maid:Add(folder.ChildRemoved:Connect(function(child: Instance)
		local childMaid = childMaids[child]
		childMaids[child] = nil
		if childMaid ~= nil then
			childMaid:Destroy()
		end
	end))
	maid:Add(function()
		for _, childMaid in childMaids do
			childMaid:Destroy()
		end
		table.clear(childMaids)
	end)
	maid:Add(folder.AncestryChanged:Connect(function()
		if folder.Parent ~= self._root and self._folderMaid[name] == maid then
			self._folderMaid[name] = nil
			maid:Destroy()
		end
	end))
end

function InkPalette._watchRoot(self: InkPalette)
	local root = self._root
	local owners = Keys.Instances.PaintOwnersFolder
	local teams = Keys.Instances.TeamsFolder
	local function consider(child: Instance)
		if child.Name == owners then
			self:_watchFolder(child, "Owner")
		elseif child.Name == teams then
			self:_watchFolder(child, "Team")
		end
	end
	for _, child in root:GetChildren() do
		consider(child)
	end
	self._maid:Add(root.ChildAdded:Connect(consider))
end

------------------------------------------------------------------------------------------------
-- The local combatant's paint owner
------------------------------------------------------------------------------------------------

function InkPalette._setLocalOwner(self: InkPalette, owner: number?)
	local normalised = if owner ~= nil and owner > 0 then owner else nil
	if normalised == self._localOwner then
		return
	end
	self._localOwner = normalised
	if self._enabled then
		self:_applyAll()
	end
end

function InkPalette._watchLocalOwner(self: InkPalette)
	local player = self._player
	if player == nil then
		return
	end
	local root = self._root
	local combatantsName = Keys.Instances.CombatantsFolder
	local ownerAttribute = Keys.CombatantAttributes.PaintOwnerId

	local function readRecord()
		self._recordMaid:Cleanup()
		local id = player:GetAttribute(Keys.PlayerAttributes.CombatantId)
		local folder = root:FindFirstChild(combatantsName)
		local record = if type(id) == "number" and folder ~= nil then folder:FindFirstChild(tostring(id)) else nil
		if record == nil then
			self:_setLocalOwner(nil)
			if folder ~= nil and type(id) == "number" then
				-- The record replicates after the attribute: wait for it.
				self._recordMaid:Add(folder.ChildAdded:Connect(function(child: Instance)
					if child.Name == tostring(id) then
						readRecord()
					end
				end))
			end
			return
		end
		local function readOwner()
			local owner = record:GetAttribute(ownerAttribute)
			self:_setLocalOwner(if type(owner) == "number" then owner else nil)
		end
		readOwner()
		self._recordMaid:Add(record:GetAttributeChangedSignal(ownerAttribute):Connect(readOwner))
		self._recordMaid:Add(record.AncestryChanged:Connect(function()
			if record.Parent == nil then
				readRecord()
			end
		end))
	end

	readRecord()
	self._maid:Add(player:GetAttributeChangedSignal(Keys.PlayerAttributes.CombatantId):Connect(readRecord))
	self._maid:Add(root.ChildAdded:Connect(function(child: Instance)
		if child.Name == combatantsName then
			readRecord()
		end
	end))
end

------------------------------------------------------------------------------------------------
-- API
------------------------------------------------------------------------------------------------

-- The ColorblindInks setting changed.
function InkPalette.SetEnabled(self: InkPalette, enabled: boolean)
	if type(enabled) ~= "boolean" then
		error("InkPalette:SetEnabled: enabled must be a boolean", 2)
	end
	if enabled == self._enabled then
		return
	end
	self._enabled = enabled
	self:_applyAll()
end

function InkPalette.IsEnabled(self: InkPalette): boolean
	return self._enabled
end

-- The replicated (server) colour of a PaintOwners value / team folder we track (specs, dev tools).
function InkPalette.GetServerColor(self: InkPalette, instance: Instance): Color3?
	return self._server[instance]
end

function InkPalette.GetStats(self: InkPalette): Stats
	local owners, teams = 0, 0
	for _, target in self._targets do
		if target.Kind == "Owner" then
			owners += 1
		else
			teams += 1
		end
	end
	return { Enabled = self._enabled, LocalOwner = self._localOwner, Owners = owners, Teams = teams, Writes = self._writes }
end

-- Restores every server colour this client overrode, then stops watching.
function InkPalette.Destroy(self: InkPalette)
	if self._destroyed then
		return
	end
	self._enabled = false
	self:_applyAll()
	self._destroyed = true
	self._recordMaid:Destroy()
	for _, maid in self._folderMaid do
		maid:Destroy()
	end
	table.clear(self._folderMaid)
	self._maid:Destroy()
end

return InkPalette
