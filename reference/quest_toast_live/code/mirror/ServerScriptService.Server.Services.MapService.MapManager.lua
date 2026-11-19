--!strict
--[[
	MapManager — map metadata and loading for MapService (Documentation/CONTRACTS.md §MapService,
	ARCHITECTURE.md §15). Maps are Models under a maps folder (ServerStorage.Maps); loading clones
	one into the target (Workspace) named "ActiveMap". Exactly one active map exists at a time: a
	load unloads the previous map first and removes any stray "ActiveMap" left in the target.

	Map attributes (Keys.MapAttributes): DisplayName (default: the map id), SupportedModes
	(comma-separated mode ids or "*"; default "*"), MaxPlayers (default from options), IsTestMap
	(default false).

	Template stash: when configured (live servers only), the place's template Workspace.Baseplate and
	Workspace.SpawnLocation are moved into ServerStorage the first time a map loads. This happens in
	the running session only; the saved place is never edited.
	Owner: Chat 09 (validation and authoring tools: Chat 16).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SurfaceMapping = require(ReplicatedStorage.Shared.Paint.SurfaceMapping)

local MAP_ATTRIBUTES = Keys.MapAttributes
local STASH_FOLDER_NAME = "TemplateStash"

export type MapInfo = {
	Id: string,
	DisplayName: string,
	SupportedModes: { string },
	MaxPlayers: number,
	IsTestMap: boolean,
}

export type TemplateStash = {
	Container: Instance, -- where the template lives (Workspace)
	Parent: Instance, -- where it is moved (ServerStorage); a "TemplateStash" folder is created there
	Names: { string }, -- e.g. { "Baseplate", "SpawnLocation" }
}

export type MapManagerOptions = {
	GetMapsFolder: () -> Instance?,
	TargetParent: Instance,
	ActiveName: string?,
	TemplateStash: TemplateStash?,
	DefaultMaxPlayers: number,
	OnLoaded: ((mapId: string, map: Model) -> ())?,
	OnUnloading: ((mapId: string, map: Model) -> ())?,
}

type ManagerData = {
	_getMapsFolder: () -> Instance?,
	_target: Instance,
	_activeName: string,
	_stash: TemplateStash?,
	_stashed: boolean,
	_defaultMaxPlayers: number,
	_onLoaded: ((string, Model) -> ())?,
	_onUnloading: ((string, Model) -> ())?,
	_active: Model?,
	_activeId: string?,
}

local MapManager = {}
MapManager.__index = MapManager

export type MapManager = typeof(setmetatable({} :: ManagerData, MapManager))

local function parseModes(value: any): { string }
	if type(value) ~= "string" then
		return { "*" }
	end
	local modes: { string } = {}
	for _, part in string.split(value, ",") do
		local trimmed = string.match(part, "^%s*(.-)%s*$") or ""
		if trimmed ~= "" then
			table.insert(modes, trimmed)
		end
	end
	if #modes == 0 then
		return { "*" }
	end
	return modes
end

local function checkMapId(mapId: any, method: string)
	if type(mapId) ~= "string" or mapId == "" then
		error(string.format("MapService:%s: mapId must be a non-empty string (got %s)", method, tostring(mapId)), 3)
	end
end

function MapManager.new(options: MapManagerOptions): MapManager
	assert(type(options) == "table", "MapManager.new: options are required")
	assert(typeof(options.TargetParent) == "Instance", "MapManager.new: TargetParent must be an Instance")
	return setmetatable({
		_getMapsFolder = options.GetMapsFolder,
		_target = options.TargetParent,
		_activeName = options.ActiveName or Keys.Instances.ActiveMap,
		_stash = options.TemplateStash,
		_stashed = false,
		_defaultMaxPlayers = options.DefaultMaxPlayers,
		_onLoaded = options.OnLoaded,
		_onUnloading = options.OnUnloading,
		_active = nil,
		_activeId = nil,
	} :: ManagerData, MapManager)
end

function MapManager._findTemplate(self: MapManager, mapId: string): Model?
	local folder = self._getMapsFolder()
	if folder == nil then
		return nil
	end
	local template = folder:FindFirstChild(mapId)
	if template ~= nil and template:IsA("Model") then
		return template
	end
	return nil
end

-- Ids of every map Model in the maps folder, sorted.
function MapManager.GetMapIds(self: MapManager): { string }
	local ids: { string } = {}
	local folder = self._getMapsFolder()
	if folder == nil then
		return ids
	end
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			table.insert(ids, child.Name)
		end
	end
	table.sort(ids)
	return ids
end

function MapManager.HasMap(self: MapManager, mapId: string): boolean
	return type(mapId) == "string" and self:_findTemplate(mapId) ~= nil
end

function MapManager.GetMapInfo(self: MapManager, mapId: string): MapInfo?
	checkMapId(mapId, "GetMapInfo")
	local template = self:_findTemplate(mapId)
	if template == nil then
		return nil
	end
	local displayName = template:GetAttribute(MAP_ATTRIBUTES.DisplayName)
	local maxPlayers = template:GetAttribute(MAP_ATTRIBUTES.MaxPlayers)
	local isTestMap = template:GetAttribute(MAP_ATTRIBUTES.IsTestMap)
	return {
		Id = mapId,
		DisplayName = if type(displayName) == "string" and displayName ~= "" then displayName else mapId,
		SupportedModes = parseModes(template:GetAttribute(MAP_ATTRIBUTES.SupportedModes)),
		MaxPlayers = if type(maxPlayers) == "number" and maxPlayers >= 1 then math.floor(maxPlayers) else self._defaultMaxPlayers,
		IsTestMap = isTestMap == true,
	}
end

-- True when the map lists `modeId` (or "*") in SupportedModes.
function MapManager.SupportsMode(self: MapManager, mapId: string, modeId: string): boolean
	local info = if type(mapId) == "string" and mapId ~= "" then self:GetMapInfo(mapId) else nil
	if info == nil then
		return false
	end
	for _, supported in info.SupportedModes do
		if supported == "*" or supported == modeId then
			return true
		end
	end
	return false
end

function MapManager._stashTemplates(self: MapManager)
	local stash = self._stash
	if stash == nil or self._stashed then
		return
	end
	self._stashed = true
	local folder = stash.Parent:FindFirstChild(STASH_FOLDER_NAME)
	for _, name in stash.Names do
		local item = stash.Container:FindFirstChild(name)
		if item ~= nil then
			if folder == nil then
				local created = Instance.new("Folder")
				created.Name = STASH_FOLDER_NAME
				created.Parent = stash.Parent
				folder = created
			end
			item.Parent = folder
		end
	end
end

function MapManager._removeStrays(self: MapManager): number
	local removed = 0
	for _, child in self._target:GetChildren() do
		if child.Name == self._activeName and child ~= self._active then
			child:Destroy()
			removed += 1
		end
	end
	return removed
end

--[[
	Clones the map into the target as "ActiveMap" (unloading the current map first) and returns it.
	Raises for an unknown map or a template that cannot be cloned (Archivable = false).
]]
function MapManager.LoadMap(self: MapManager, mapId: string): Model
	checkMapId(mapId, "LoadMap")
	local template = self:_findTemplate(mapId)
	if template == nil then
		error(string.format("MapService:LoadMap: unknown map %q (no Model named %q in the maps folder)", mapId, mapId), 2)
	end
	self:UnloadMap()
	self:_stashTemplates()
	self:_removeStrays()

	-- Clone returns nil at runtime when the template is not Archivable.
	local clone: Model? = template:Clone()
	if clone == nil then
		error(string.format("MapService:LoadMap: map %q cannot be cloned (is Archivable false?)", mapId), 2)
	end
	clone.Name = self._activeName
	-- The gameplay paint grid needs every surface on every client, so the map never streams out.
	clone.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- (Chat 28, QA-03) exact part frames as attributes BEFORE the map replicates: clients build their
	-- paint grid from them (Roblox replicates off-axis rotations lossily)
	SurfaceMapping.StampCanonicalFrames(clone)
	clone.Parent = self._target
	self._active = clone
	self._activeId = mapId

	local onLoaded = self._onLoaded
	if onLoaded ~= nil then
		onLoaded(mapId, clone)
	end
	return clone
end

-- Fires OnUnloading (the map is still in place while handlers run), then destroys the map.
function MapManager.UnloadMap(self: MapManager)
	local map, mapId = self._active, self._activeId
	if map == nil or mapId == nil then
		return
	end
	self._active = nil
	self._activeId = nil
	local onUnloading = self._onUnloading
	if onUnloading ~= nil then
		onUnloading(mapId, map)
	end
	map:Destroy()
end

function MapManager.GetActiveMap(self: MapManager): Model?
	local map = self._active
	if map ~= nil and map.Parent == nil then
		-- Destroyed behind our back: forget it so the next load starts clean.
		self._active = nil
		self._activeId = nil
		return nil
	end
	return map
end

function MapManager.GetActiveMapId(self: MapManager): string?
	if self:GetActiveMap() == nil then
		return nil
	end
	return self._activeId
end

function MapManager.Destroy(self: MapManager)
	self:UnloadMap()
end

return MapManager
