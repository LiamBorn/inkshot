--!strict
--[[
	ModeRegistry — the set of registered ModeDefinitions plus MatchSettings resolution
	(Documentation/MODE_API.md §4–§5). ModeService owns one registry; tests create their own.
	Owner: Chat 09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local Match = require(ReplicatedStorage.Shared.Types.Match)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local ModeValidator = require(script.Parent.ModeValidator)

type ModeDefinition = Match.ModeDefinition
type MatchSettings = Match.MatchSettings
type Logger = Log.Logger

local SETTINGS_FIELDS = table.freeze({
	ModeId = true,
	MapId = true,
	Duration = true,
	ScoreLimit = true,
	BotFill = true,
	BotDifficulty = true,
	FriendlyFire = true,
	TimeOfDay = true,
	WeaponRestrictions = true,
	SpecialsEnabled = true,
	TeamAssignments = true,
	Ranked = true,
	TeamSize = true,
	NoRewards = true, -- (Chat 09B) test / practice matches grant no XP or currency
})

-- (Chat 28) Valid BotDifficulty names: MatchConfig.BotDifficulties (BotConfig.DifficultyOrder).
local BOT_DIFFICULTIES: { [string]: boolean } = {}
for _, name in MatchConfig.BotDifficulties do
	BOT_DIFFICULTIES[name] = true
end
table.freeze(BOT_DIFFICULTIES)
local BOT_DIFFICULTY_NAMES = '"' .. table.concat(MatchConfig.BotDifficulties, '", "') .. '"'
local MAX_TEAM_SIZE = 8

local MAX_ID_LENGTH = 64
-- (audit 2026-11-13, Lows: server_match#48) sanity bounds for every caller: they refuse absurd or malformed values
-- only. Custom lobbies clamp tighter before this (SettingsRules: ScoreLimit 1..100, 16 weapon ids); server configs
-- stay free well beyond any real setting (the rotation's Team Deathmatch limit has been 500, 250 and now 100), so a
-- config raise never stops a round from starting.
local MAX_SCORE_LIMIT = 10000 -- a ScoreLimit is also a whole number > 0
local MAX_WEAPON_RESTRICTIONS = 64 -- weapon ids in WeaponRestrictions

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isNonEmptyString(value: any, maxLength: number?): boolean
	return type(value) == "string" and string.find(value, "%S") ~= nil and #value <= (maxLength or MAX_ID_LENGTH)
end

local function optionalBoolean(settings: any, field: string)
	local value = settings[field]
	if value ~= nil and type(value) ~= "boolean" then
		error(string.format("ModeService:ResolveSettings: %s must be a boolean", field), 3)
	end
end

local ModeRegistry = {}
ModeRegistry.__index = ModeRegistry

type RegistryData = {
	_modes: { [string]: ModeDefinition },
}

export type ModeRegistry = typeof(setmetatable({} :: RegistryData, ModeRegistry))

function ModeRegistry.new(): ModeRegistry
	return setmetatable({ _modes = {} } :: RegistryData, ModeRegistry)
end

--[[
	Validates `definition` against the Mode contract and registers it. Raises with every problem
	found (or a duplicate-Id message). The registered definition is deep-frozen.
]]
function ModeRegistry.Register(self: ModeRegistry, definition: ModeDefinition)
	local ok, problem = ModeValidator.Validate(definition)
	if not ok then
		error("ModeService:Register: " .. tostring(problem), 2)
	end
	if self._modes[definition.Id] ~= nil then
		error(string.format("ModeService:Register: a mode with Id %q is already registered", definition.Id), 2)
	end
	self._modes[definition.Id] = Immutable.deepFreeze(definition)
end

function ModeRegistry.Unregister(self: ModeRegistry, modeId: string): boolean
	if self._modes[modeId] == nil then
		return false
	end
	self._modes[modeId] = nil
	return true
end

function ModeRegistry.Get(self: ModeRegistry, modeId: string): ModeDefinition?
	if type(modeId) ~= "string" then
		return nil
	end
	return self._modes[modeId]
end

-- Every registered definition, sorted by Id.
function ModeRegistry.GetAll(self: ModeRegistry): { ModeDefinition }
	local list: { ModeDefinition } = {}
	for _, definition in self._modes do
		table.insert(list, definition)
	end
	table.sort(list, function(a, b)
		return a.Id < b.Id
	end)
	return list
end

--[[
	Requires every ModuleScript directly inside `folder` (sorted by name) and registers it. A module
	that fails to load or validate is logged and skipped so one broken mode cannot take the server
	down; returns the number of modes registered.
]]
function ModeRegistry.LoadFolder(self: ModeRegistry, folder: Instance, logger: Logger): number
	local modules: { ModuleScript } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end
	table.sort(modules, function(a, b)
		return a.Name < b.Name
	end)

	local registered = 0
	for _, module in modules do
		local loaded, definition = pcall(function()
			return (require :: any)(module)
		end)
		if not loaded then
			logger:Error("mode module %s failed to load: %s", module:GetFullName(), tostring(definition))
			continue
		end
		-- The wrapper returns a value so pcall's second result (the error) is typed.
		local ok, problem = pcall(function(): string?
			self:Register(definition)
			return nil
		end)
		if ok then
			registered += 1
		else
			logger:Error("mode module %s rejected: %s", module:GetFullName(), tostring(problem))
		end
	end
	return registered
end

local function copyArray<T>(list: { T }?): { T }?
	if list == nil then
		return nil
	end
	return table.clone(list)
end

local function checkWeaponList(list: any)
	if type(list) ~= "table" or #list == 0 then
		error("ModeService:ResolveSettings: WeaponRestrictions must be a non-empty array of weapon ids", 3)
	end
	local count = 0
	for key, weaponId in list do
		count += 1
		if count > MAX_WEAPON_RESTRICTIONS then -- (audit 2026-11-13, Lows: server_match#48) a sanity bound
			error(string.format("ModeService:ResolveSettings: WeaponRestrictions must list at most %d weapon ids", MAX_WEAPON_RESTRICTIONS), 3)
		end
		if type(key) ~= "number" or not isNonEmptyString(weaponId) then
			error("ModeService:ResolveSettings: WeaponRestrictions must contain only weapon id strings", 3)
		end
	end
	if count ~= #list then
		error("ModeService:ResolveSettings: WeaponRestrictions must be a contiguous array", 3)
	end
end

local function checkTeamAssignments(assignments: any, definition: ModeDefinition)
	if type(assignments) ~= "table" then
		error("ModeService:ResolveSettings: TeamAssignments must be a table of UserId -> TeamId", 3)
	end
	for userId, teamId in assignments do
		if type(userId) ~= "number" or userId % 1 ~= 0 or not isFiniteNumber(userId) then
			error("ModeService:ResolveSettings: TeamAssignments keys must be integer UserIds", 3)
		end
		if definition.TeamType == "FreeForAll" then
			error(string.format("ModeService:ResolveSettings: mode %q is free-for-all and takes no TeamAssignments", definition.Id), 3)
		end
		if type(teamId) ~= "number" or teamId % 1 ~= 0 or teamId < 1 or teamId > definition.TeamCount then
			error(
				string.format(
					"ModeService:ResolveSettings: TeamAssignments[%d] must be a TeamId 1..%d (got %s)",
					userId,
					definition.TeamCount,
					tostring(teamId)
				),
				3
			)
		end
	end
end

--[[
	Validates MatchSettings (custom lobbies and playlists are untrusted) and returns the mode plus
	the resolved, frozen settings: every override field filled from the settings, the definition or
	MatchConfig.Defaults. The map id is only checked for shape here (MatchService checks that the map
	exists and supports the mode).
]]
function ModeRegistry.ResolveSettings(self: ModeRegistry, settings: MatchSettings): (ModeDefinition, MatchSettings)
	if type(settings) ~= "table" then
		error("ModeService:ResolveSettings: settings must be a table", 2)
	end
	for key in settings :: any do
		if type(key) ~= "string" or not SETTINGS_FIELDS[key] then
			error("ModeService:ResolveSettings: unknown settings field " .. tostring(key), 2)
		end
	end
	if not isNonEmptyString(settings.ModeId) then
		error("ModeService:ResolveSettings: ModeId must be a non-empty string", 2)
	end
	local definition = self._modes[settings.ModeId]
	if definition == nil then
		error(string.format("ModeService:ResolveSettings: unknown mode %q", settings.ModeId), 2)
	end
	if not isNonEmptyString(settings.MapId) then
		error("ModeService:ResolveSettings: MapId must be a non-empty string", 2)
	end

	local duration = settings.Duration
	if duration ~= nil and (not isFiniteNumber(duration) or duration <= 0 or duration > MatchConfig.MaxMatchDuration) then
		error(
			string.format(
				"ModeService:ResolveSettings: Duration must be a number in (0, %d] (got %s)",
				MatchConfig.MaxMatchDuration,
				tostring(duration)
			),
			2
		)
	end
	local scoreLimit = settings.ScoreLimit
	-- (audit 2026-11-13, Lows: server_match#48) and a whole number up to the sanity bound MAX_SCORE_LIMIT
	if scoreLimit ~= nil and (not isFiniteNumber(scoreLimit) or scoreLimit <= 0 or scoreLimit % 1 ~= 0 or scoreLimit > MAX_SCORE_LIMIT) then
		error(
			string.format(
				"ModeService:ResolveSettings: ScoreLimit must be a finite number > 0, a whole number up to %d (got %s)",
				MAX_SCORE_LIMIT,
				tostring(scoreLimit)
			),
			2
		)
	end
	optionalBoolean(settings, "BotFill")
	optionalBoolean(settings, "FriendlyFire")
	optionalBoolean(settings, "SpecialsEnabled")
	optionalBoolean(settings, "Ranked")
	optionalBoolean(settings, "NoRewards")
	if settings.BotDifficulty ~= nil and not (isNonEmptyString(settings.BotDifficulty) and BOT_DIFFICULTIES[settings.BotDifficulty]) then
		error("ModeService:ResolveSettings: BotDifficulty must be one of " .. BOT_DIFFICULTY_NAMES, 2)
	end
	local teamSize = settings.TeamSize
	if teamSize ~= nil and (not isFiniteNumber(teamSize) or teamSize % 1 ~= 0 or teamSize < 1 or teamSize > MAX_TEAM_SIZE) then
		error(
			string.format("ModeService:ResolveSettings: TeamSize must be an integer 1..%d (got %s)", MAX_TEAM_SIZE, tostring(teamSize)),
			2
		)
	end
	if settings.TimeOfDay ~= nil and settings.TimeOfDay ~= "Day" and settings.TimeOfDay ~= "Dusk" then
		error('ModeService:ResolveSettings: TimeOfDay must be "Day" or "Dusk"', 2)
	end
	if settings.WeaponRestrictions ~= nil then
		checkWeaponList(settings.WeaponRestrictions)
	end
	if settings.TeamAssignments ~= nil then
		checkTeamAssignments(settings.TeamAssignments, definition)
	end

	local defaults = MatchConfig.Defaults
	local assignments: { [number]: number }? = nil
	if settings.TeamAssignments ~= nil then
		assignments = table.clone(settings.TeamAssignments)
	end
	local resolved: MatchSettings = {
		ModeId = definition.Id,
		MapId = settings.MapId,
		Duration = if duration ~= nil then duration else definition.Duration,
		ScoreLimit = if scoreLimit ~= nil then scoreLimit else definition.ScoreLimit,
		BotFill = if settings.BotFill ~= nil then settings.BotFill else defaults.BotFill,
		BotDifficulty = settings.BotDifficulty or defaults.BotDifficulty,
		FriendlyFire = if settings.FriendlyFire ~= nil then settings.FriendlyFire else defaults.FriendlyFire,
		TimeOfDay = settings.TimeOfDay or defaults.TimeOfDay,
		WeaponRestrictions = copyArray(settings.WeaponRestrictions) or copyArray(definition.WeaponRules.AllowedWeapons),
		SpecialsEnabled = if settings.SpecialsEnabled ~= nil
			then settings.SpecialsEnabled
			else definition.WeaponRules.AllowSpecials,
		TeamAssignments = assignments,
		Ranked = if settings.Ranked ~= nil then settings.Ranked else defaults.Ranked,
		TeamSize = teamSize,
		NoRewards = settings.NoRewards == true,
	}
	return definition, Immutable.deepFreeze(resolved)
end

return ModeRegistry
