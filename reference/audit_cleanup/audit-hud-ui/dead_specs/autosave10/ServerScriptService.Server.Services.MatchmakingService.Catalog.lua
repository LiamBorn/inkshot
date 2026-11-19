--!strict
--[[
	Catalog — what matchmaking may offer: modes (custom lobby list + registered ModeDefinitions),
	their team limits, the maps supporting each mode, and known weapon ids.

	Sources, in order: ModeService:Get / :ResolveSettings and MapService:GetMapIds / :GetMapInfo /
	:SupportsMode / :HasMap (Chat 09) and Shared/Config/WeaponConfig (Chat 07) when they are
	implemented; otherwise the QueueConfig fallbacks (Custom.ModeLimits, Matchmaking.FallbackMapId,
	FallbackWeaponIds). Methods are feature-detected and pcall-wrapped, never assumed, so this works
	while a service is a skeleton or not initialised. Modes ModeService does not know (only Dummy is
	registered today) are simply unavailable. `Catalog.static` builds a fixed catalog for specs.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)

type Playlist = QueueConfig.Playlist
type MatchSettings = MatchTypes.MatchSettings
export type ModeLimits = QueueConfig.ModeLimits

export type Catalog = {
	GetAllowedModes: () -> { string },
	IsModeAllowed: (modeId: string) -> boolean,
	GetModeLimits: (modeId: string) -> ModeLimits?,
	GetMapsForMode: (modeId: string) -> { string },
	-- Quick play prefers real maps: test maps only when a mode has nothing else.
	GetQuickPlayMaps: (modeId: string) -> { string },
	IsWeaponKnown: (weaponId: string) -> boolean,
	IsPlaylistAvailable: (playlist: Playlist) -> (boolean, string?),
	-- Final check before StartMatch: ModeService:ResolveSettings, and the map exists and supports the mode.
	ValidateSettings: (settings: MatchSettings) -> (boolean, string?),
	BotDifficulties: { string },
}

export type LiveOptions = {
	ModeService: any?,
	MapService: any?,
	ExtraModes: { string }?, -- e.g. { "Dummy" } in Studio
}

export type StaticSpec = {
	Modes: { [string]: ModeLimits },
	Maps: { [string]: { string } },
	TestMaps: { string }?,
	Weapons: { string },
	Unavailable: { string }?, -- mode ids whose playlists report unavailable
	Validate: ((settings: MatchSettings) -> (boolean, string?))?, -- default: always valid
}

local Catalog = {}

local CUSTOM = QueueConfig.Custom

local function supportsMode(info: any, modeId: string): boolean
	if type(info) ~= "table" then
		return true -- no info: assume the map is generic
	end
	local modes = info.SupportedModes
	if type(modes) ~= "table" then
		return true
	end
	for _, supported in modes do
		if supported == modeId or supported == "*" then
			return true
		end
	end
	return false
end

local function findWeaponIds(): { [string]: boolean }
	local set: { [string]: boolean } = {}
	local sharedRoot = ReplicatedStorage:FindFirstChild("Shared")
	local config = sharedRoot and sharedRoot:FindFirstChild("Config")
	local module = config and config:FindFirstChild("WeaponConfig")
	if module and module:IsA("ModuleScript") then
		local ok, weaponConfig = pcall(function()
			return (require :: any)(module)
		end)
		if ok and type(weaponConfig) == "table" and type(weaponConfig.Weapons) == "table" then
			for weaponId in weaponConfig.Weapons do
				if type(weaponId) == "string" then
					set[weaponId] = true
				end
			end
			if next(set) ~= nil then
				return set
			end
		end
	end
	for _, weaponId in QueueConfig.FallbackWeaponIds do
		set[weaponId] = true
	end
	return set
end

function Catalog.new(options: LiveOptions?): Catalog
	local modeService = if options then options.ModeService else nil
	local mapService = if options then options.MapService else nil
	local allowed: { string } = table.clone(CUSTOM.Modes)
	if options and options.ExtraModes then
		for _, modeId in options.ExtraModes do
			if table.find(allowed, modeId) == nil then
				table.insert(allowed, modeId)
			end
		end
	end
	local weaponSet: { [string]: boolean }? = nil

	-- A ModeDefinition table, false when ModeService is implemented but does not know the mode,
	-- or nil when ModeService cannot answer (skeleton).
	local function definition(modeId: string): any
		if modeService ~= nil and type(modeService.Get) == "function" then
			local ok, found = pcall(modeService.Get, modeService, modeId)
			if ok and type(found) == "table" then
				return found
			end
			return false
		end
		return nil
	end

	local function mapInfo(mapId: string): any
		if mapService ~= nil and type(mapService.GetMapInfo) == "function" then
			local ok, info = pcall(mapService.GetMapInfo, mapService, mapId)
			if ok then
				return info
			end
		end
		return nil
	end

	local function allMapIds(): { string }?
		if mapService ~= nil and type(mapService.GetMapIds) == "function" then
			local ok, ids = pcall(mapService.GetMapIds, mapService)
			if ok and type(ids) == "table" then
				local list: { string } = {}
				for _, mapId in ids do
					if type(mapId) == "string" then
						table.insert(list, mapId)
					end
				end
				table.sort(list)
				return list
			end
		end
		return nil
	end

	local catalog = { BotDifficulties = QueueConfig.BotDifficulties }

	function catalog.GetAllowedModes(): { string }
		local list: { string } = {}
		for _, modeId in allowed do
			if definition(modeId) ~= false then
				table.insert(list, modeId)
			end
		end
		return list
	end

	function catalog.IsModeAllowed(modeId: string): boolean
		return table.find(allowed, modeId) ~= nil and definition(modeId) ~= false
	end

	function catalog.GetModeLimits(modeId: string): ModeLimits?
		local found = definition(modeId)
		if type(found) == "table" and type(found.MaxPlayers) == "number" then
			local teamCount = if found.TeamType == "FreeForAll"
				then 0
				elseif type(found.TeamCount) == "number" then math.max(0, math.floor(found.TeamCount))
				else 2
			local maxPlayers = math.clamp(math.floor(found.MaxPlayers), 1, CUSTOM.MaxPlayers)
			return {
				TeamCount = teamCount,
				MaxPerTeam = if teamCount > 0 then math.max(1, math.floor(maxPlayers / teamCount)) else 0,
				MaxPlayers = maxPlayers,
			}
		end
		return CUSTOM.ModeLimits[modeId]
	end

	-- MapService:SupportsMode when it exists (the rule StartMatch enforces), else SupportedModes.
	local function mapSupports(mapId: string, modeId: string): boolean
		if mapService ~= nil and type(mapService.SupportsMode) == "function" then
			local ok, supported = pcall(mapService.SupportsMode, mapService, mapId, modeId)
			if ok then
				return supported == true
			end
		end
		return supportsMode(mapInfo(mapId), modeId)
	end

	function catalog.GetMapsForMode(modeId: string): { string }
		local ids = allMapIds()
		if ids == nil then
			return { QueueConfig.Matchmaking.FallbackMapId }
		end
		local list: { string } = {}
		for _, mapId in ids do
			if mapSupports(mapId, modeId) then
				table.insert(list, mapId)
			end
		end
		return list
	end

	function catalog.GetQuickPlayMaps(modeId: string): { string }
		local maps = catalog.GetMapsForMode(modeId)
		local real: { string } = {}
		for _, mapId in maps do
			local info = mapInfo(mapId)
			if not (type(info) == "table" and info.IsTestMap == true) then
				table.insert(real, mapId)
			end
		end
		return if #real > 0 then real else maps
	end

	function catalog.IsWeaponKnown(weaponId: string): boolean
		local set = weaponSet
		if set == nil then
			set = findWeaponIds()
			weaponSet = set
		end
		return (set :: { [string]: boolean })[weaponId] == true
	end

	function catalog.IsPlaylistAvailable(playlist: Playlist): (boolean, string?)
		local modeId = playlist.ModeId
		if modeId == nil then
			return false, "NotQueueable"
		end
		if definition(modeId) == false then
			return false, "ModeUnavailable"
		end
		if #catalog.GetMapsForMode(modeId) == 0 then
			return false, "NoMapForMode"
		end
		return true, nil
	end

	function catalog.ValidateSettings(settings: MatchSettings): (boolean, string?)
		if modeService ~= nil and type(modeService.ResolveSettings) == "function" then
			local ok, problem = pcall(modeService.ResolveSettings, modeService, settings)
			if not ok then
				return false, tostring(problem)
			end
		elseif not catalog.IsModeAllowed(settings.ModeId) then
			return false, "unknown mode " .. tostring(settings.ModeId)
		end
		if mapService ~= nil and type(mapService.HasMap) == "function" then
			local ok, exists = pcall(mapService.HasMap, mapService, settings.MapId)
			if ok and exists ~= true then
				return false, "unknown map " .. tostring(settings.MapId)
			end
		end
		if not mapSupports(settings.MapId, settings.ModeId) then
			return false, string.format("map %s does not support mode %s", tostring(settings.MapId), tostring(settings.ModeId))
		end
		return true, nil
	end

	return catalog :: any
end

function Catalog.static(spec: StaticSpec): Catalog
	local testMaps: { string } = spec.TestMaps or {}
	local catalog = { BotDifficulties = QueueConfig.BotDifficulties }

	function catalog.GetAllowedModes(): { string }
		local list: { string } = {}
		for modeId in spec.Modes do
			table.insert(list, modeId)
		end
		table.sort(list)
		return list
	end

	function catalog.IsModeAllowed(modeId: string): boolean
		return spec.Modes[modeId] ~= nil
	end

	function catalog.GetModeLimits(modeId: string): ModeLimits?
		return spec.Modes[modeId]
	end

	function catalog.GetMapsForMode(modeId: string): { string }
		return table.clone(spec.Maps[modeId] or {})
	end

	function catalog.GetQuickPlayMaps(modeId: string): { string }
		local maps: { string } = spec.Maps[modeId] or {}
		local real: { string } = {}
		for _, mapId in maps do
			if table.find(testMaps, mapId) == nil then
				table.insert(real, mapId)
			end
		end
		return if #real > 0 then real else table.clone(maps)
	end

	function catalog.IsWeaponKnown(weaponId: string): boolean
		return table.find(spec.Weapons, weaponId) ~= nil
	end

	function catalog.IsPlaylistAvailable(playlist: Playlist): (boolean, string?)
		local modeId = playlist.ModeId
		if modeId == nil then
			return false, "NotQueueable"
		end
		if spec.Unavailable and table.find(spec.Unavailable, modeId) then
			return false, "ModeUnavailable"
		end
		local maps: { string } = spec.Maps[modeId] or {}
		if #maps == 0 then
			return false, "NoMapForMode"
		end
		return true, nil
	end

	function catalog.ValidateSettings(settings: MatchSettings): (boolean, string?)
		local validate = spec.Validate
		if validate then
			return validate(settings)
		end
		return true, nil
	end

	return catalog :: any
end

return Catalog
