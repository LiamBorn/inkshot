--!strict
--[[
	SettingsRules — validates and clamps custom lobby settings (Types/Match.MatchSettings) coming
	from a host's client. Never trusts the payload:

	  ModeId            must be an allowed, registered mode that has at least one map
	  MapId             must support the (resulting) mode; a mode change keeps a compatible map
	  Duration          finite number, rounded, clamped to Custom.DurationMin..DurationMax (60..600 s)
	  ScoreLimit        finite number, rounded, clamped to ScoreLimitMin..Max; <= 0 = mode default
	  BotFill, FriendlyFire, SpecialsEnabled   booleans
	  BotDifficulty     one of QueueConfig.BotDifficulties
	  TimeOfDay         "Day" | "Dusk"
	  WeaponRestrictions  array (<= MaxWeaponRestrictions) of known weapon ids, de-duplicated;
	                      empty = no restriction
	  TeamAssignments   never accepted from a client (teams come from AssignTeam)
	  Ranked            customs are never ranked (true is rejected)

	Apply() returns the new settings and the list of rejected field names; accepted fields apply
	even when others are rejected.
	Owner: Chat 21.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Validate = require(script.Parent.Parent.PartyService.SocialKit.Validate)
local Catalog = require(script.Parent.Catalog)

type MatchSettings = MatchTypes.MatchSettings
export type CustomConfig = typeof(QueueConfig.Custom)

local SettingsRules = {}

local KNOWN_FIELDS = {
	"ModeId",
	"MapId",
	"Duration",
	"ScoreLimit",
	"BotFill",
	"BotDifficulty",
	"FriendlyFire",
	"TimeOfDay",
	"WeaponRestrictions",
	"SpecialsEnabled",
	"TeamAssignments",
	"Ranked",
}
local TIMES_OF_DAY = { "Day", "Dusk" }
local MAX_PATCH_KEYS = 16

function SettingsRules.Copy(settings: MatchSettings): MatchSettings
	return {
		ModeId = settings.ModeId,
		MapId = settings.MapId,
		Duration = settings.Duration,
		ScoreLimit = settings.ScoreLimit,
		BotFill = settings.BotFill,
		BotDifficulty = settings.BotDifficulty,
		FriendlyFire = settings.FriendlyFire,
		TimeOfDay = settings.TimeOfDay,
		WeaponRestrictions = if settings.WeaponRestrictions then table.clone(settings.WeaponRestrictions) else nil,
		SpecialsEnabled = settings.SpecialsEnabled,
		TeamAssignments = if settings.TeamAssignments then table.clone(settings.TeamAssignments) else nil,
		Ranked = settings.Ranked,
	}
end

function SettingsRules.Equal(a: MatchSettings, b: MatchSettings): boolean
	if
		a.ModeId ~= b.ModeId
		or a.MapId ~= b.MapId
		or a.Duration ~= b.Duration
		or a.ScoreLimit ~= b.ScoreLimit
		or a.BotFill ~= b.BotFill
		or a.BotDifficulty ~= b.BotDifficulty
		or a.FriendlyFire ~= b.FriendlyFire
		or a.TimeOfDay ~= b.TimeOfDay
		or a.SpecialsEnabled ~= b.SpecialsEnabled
		or a.Ranked ~= b.Ranked
	then
		return false
	end
	local weaponsA: { string } = a.WeaponRestrictions or {}
	local weaponsB: { string } = b.WeaponRestrictions or {}
	if #weaponsA ~= #weaponsB then
		return false
	end
	for index, weaponId in weaponsA do
		if weaponsB[index] ~= weaponId then
			return false
		end
	end
	return true
end

-- The defaults (QueueConfig.Custom.Defaults) made valid for this catalog.
function SettingsRules.Defaults(catalog: Catalog.Catalog, config: CustomConfig?): MatchSettings
	local custom = config or QueueConfig.Custom
	local defaults = custom.Defaults
	local modeId = defaults.ModeId
	if not catalog.IsModeAllowed(modeId) or #catalog.GetMapsForMode(modeId) == 0 then
		modeId = defaults.ModeId
		for _, candidate in catalog.GetAllowedModes() do
			if #catalog.GetMapsForMode(candidate) > 0 then
				modeId = candidate
				break
			end
		end
	end
	local maps = catalog.GetMapsForMode(modeId)
	local mapId = if table.find(maps, defaults.MapId) then defaults.MapId else (maps[1] or defaults.MapId)
	return {
		ModeId = modeId,
		MapId = mapId,
		Duration = defaults.Duration,
		ScoreLimit = nil,
		BotFill = defaults.BotFill,
		BotDifficulty = defaults.BotDifficulty,
		FriendlyFire = defaults.FriendlyFire,
		TimeOfDay = defaults.TimeOfDay,
		WeaponRestrictions = nil,
		SpecialsEnabled = defaults.SpecialsEnabled,
		TeamAssignments = nil,
		Ranked = false,
	}
end

local function roundedNumber(value: any): number?
	if not Validate.isFiniteNumber(value) then
		return nil
	end
	return math.floor(value + 0.5)
end

--[[
	Applies an untrusted `patch` on top of `current`. Returns (newSettings, rejectedFieldNames).
]]
function SettingsRules.Apply(
	current: MatchSettings,
	patch: any,
	catalog: Catalog.Catalog,
	config: CustomConfig?
): (MatchSettings, { string })
	local custom = config or QueueConfig.Custom
	local result = SettingsRules.Copy(current)
	result.TeamAssignments = nil
	result.Ranked = false
	local rejected: { string } = {}

	if type(patch) ~= "table" or Validate.countKeys(patch, MAX_PATCH_KEYS) == nil then
		return result, { "Settings" }
	end
	for key in patch do
		if type(key) ~= "string" or table.find(KNOWN_FIELDS, key) == nil then
			table.insert(rejected, "UnknownField")
			break
		end
	end

	local modeId = patch.ModeId
	if modeId ~= nil then
		if
			Validate.isId(modeId, custom.MaxIdLength)
			and catalog.IsModeAllowed(modeId)
			and #catalog.GetMapsForMode(modeId) > 0
		then
			result.ModeId = modeId
		else
			table.insert(rejected, "ModeId")
		end
	end

	local maps = catalog.GetMapsForMode(result.ModeId)
	local mapId = patch.MapId
	if mapId ~= nil then
		if Validate.isId(mapId, custom.MaxIdLength) and table.find(maps, mapId) ~= nil then
			result.MapId = mapId
		else
			table.insert(rejected, "MapId")
		end
	end
	if table.find(maps, result.MapId) == nil and maps[1] ~= nil then
		result.MapId = maps[1] -- the mode changed and the old map does not support it
	end

	if patch.Duration ~= nil then
		local seconds = roundedNumber(patch.Duration)
		if seconds then
			result.Duration = math.clamp(seconds, custom.DurationMin, custom.DurationMax)
		else
			table.insert(rejected, "Duration")
		end
	end

	if patch.ScoreLimit ~= nil then
		local limit = roundedNumber(patch.ScoreLimit)
		if limit == nil then
			table.insert(rejected, "ScoreLimit")
		elseif limit <= 0 then
			result.ScoreLimit = nil
		else
			result.ScoreLimit = math.clamp(limit, custom.ScoreLimitMin, custom.ScoreLimitMax)
		end
	end

	if patch.BotFill ~= nil then
		if type(patch.BotFill) == "boolean" then
			result.BotFill = patch.BotFill
		else
			table.insert(rejected, "BotFill")
		end
	end
	if patch.FriendlyFire ~= nil then
		if type(patch.FriendlyFire) == "boolean" then
			result.FriendlyFire = patch.FriendlyFire
		else
			table.insert(rejected, "FriendlyFire")
		end
	end
	if patch.SpecialsEnabled ~= nil then
		if type(patch.SpecialsEnabled) == "boolean" then
			result.SpecialsEnabled = patch.SpecialsEnabled
		else
			table.insert(rejected, "SpecialsEnabled")
		end
	end

	if patch.BotDifficulty ~= nil then
		if Validate.isOneOf(patch.BotDifficulty, catalog.BotDifficulties) then
			result.BotDifficulty = patch.BotDifficulty
		else
			table.insert(rejected, "BotDifficulty")
		end
	end

	if patch.TimeOfDay ~= nil then
		if patch.TimeOfDay == "Day" or patch.TimeOfDay == "Dusk" then
			result.TimeOfDay = patch.TimeOfDay
		else
			table.insert(rejected, "TimeOfDay")
		end
	end

	local weapons = patch.WeaponRestrictions
	if weapons ~= nil then
		local valid = Validate.isArrayOf(weapons, custom.MaxWeaponRestrictions, function(value: any): boolean
			return Validate.isId(value, custom.MaxIdLength) and catalog.IsWeaponKnown(value)
		end)
		if valid then
			local unique: { string } = {}
			for _, weaponId in weapons do
				if table.find(unique, weaponId) == nil then
					table.insert(unique, weaponId)
				end
			end
			result.WeaponRestrictions = if #unique > 0 then unique else nil
		else
			table.insert(rejected, "WeaponRestrictions")
		end
	end

	if patch.TeamAssignments ~= nil then
		table.insert(rejected, "TeamAssignments")
	end
	if patch.Ranked ~= nil and patch.Ranked ~= false then
		table.insert(rejected, "Ranked")
	end

	return result, rejected
end

--[[
	MemoryStore / JSON-safe form (phase 2 match records): TeamAssignments uses string keys because
	sparse numeric keys do not serialise.
]]
function SettingsRules.ToStorable(settings: MatchSettings): { [string]: any }
	local teams: { [string]: number }? = nil
	if settings.TeamAssignments then
		local encoded: { [string]: number } = {}
		for userId, teamId in settings.TeamAssignments do
			encoded[tostring(userId)] = teamId
		end
		teams = encoded
	end
	return {
		ModeId = settings.ModeId,
		MapId = settings.MapId,
		Duration = settings.Duration,
		ScoreLimit = settings.ScoreLimit,
		BotFill = settings.BotFill,
		BotDifficulty = settings.BotDifficulty,
		FriendlyFire = settings.FriendlyFire,
		TimeOfDay = settings.TimeOfDay,
		WeaponRestrictions = if settings.WeaponRestrictions then table.clone(settings.WeaponRestrictions) else nil,
		SpecialsEnabled = settings.SpecialsEnabled,
		TeamAssignments = teams,
		Ranked = settings.Ranked,
		Source = settings.Source, -- Chat 24B (L1): server-stamped match source
		-- (matchmaking 2026-10-20) a queued duel's size (else the match server fills to the mode's MaxPlayers) and the
		-- no-rewards flag survive the trip to the match server
		TeamSize = settings.TeamSize,
		NoRewards = settings.NoRewards,
	}
end

-- Inverse of ToStorable; validates every field (store data is not trusted blindly). nil if malformed.
function SettingsRules.FromStorable(value: any): MatchSettings?
	if type(value) ~= "table" or type(value.ModeId) ~= "string" or type(value.MapId) ~= "string" then
		return nil
	end
	local function optionalNumber(field: any): number?
		return if Validate.isFiniteNumber(field) then field else nil
	end
	local function optionalBoolean(field: any): boolean?
		return if type(field) == "boolean" then field else nil
	end
	local teams: { [number]: number }? = nil
	if type(value.TeamAssignments) == "table" then
		local decoded: { [number]: number } = {}
		for key, teamId in value.TeamAssignments do
			local userId = tonumber(key)
			if userId ~= nil and Validate.isUserId(userId) and Validate.isInteger(teamId) then
				decoded[userId] = teamId
			end
		end
		teams = decoded
	end
	local weapons: { string }? = nil
	if Validate.isArrayOf(value.WeaponRestrictions, 64, function(item: any): boolean
		return type(item) == "string"
	end) then
		weapons = table.clone(value.WeaponRestrictions)
	end
	local timeOfDay: ("Day" | "Dusk")? = nil
	if value.TimeOfDay == "Day" then
		timeOfDay = "Day"
	elseif value.TimeOfDay == "Dusk" then
		timeOfDay = "Dusk"
	end
	return {
		ModeId = value.ModeId,
		MapId = value.MapId,
		Duration = optionalNumber(value.Duration),
		ScoreLimit = optionalNumber(value.ScoreLimit),
		BotFill = optionalBoolean(value.BotFill),
		BotDifficulty = if type(value.BotDifficulty) == "string" then value.BotDifficulty else nil,
		FriendlyFire = optionalBoolean(value.FriendlyFire),
		TimeOfDay = timeOfDay,
		WeaponRestrictions = weapons,
		SpecialsEnabled = optionalBoolean(value.SpecialsEnabled),
		TeamAssignments = teams,
		Ranked = optionalBoolean(value.Ranked),
		-- (matchmaking 2026-10-20) players per team: an integer 1-8, anything else is dropped
		TeamSize = if Validate.isInteger(value.TeamSize) and value.TeamSize >= 1 and value.TeamSize <= 8
			then value.TeamSize
			else nil,
		NoRewards = optionalBoolean(value.NoRewards),
		-- Chat 24B (L1): the match source a lobby server stamped (anything unknown stays "Queue" in
		-- MatchService, which grants rewards; a custom lobby always stamps "Custom").
		Source = if value.Source == "Custom" then "Custom" elseif value.Source == "Test" then "Test" else nil,
	}
end

SettingsRules.TimesOfDay = TIMES_OF_DAY

return SettingsRules
