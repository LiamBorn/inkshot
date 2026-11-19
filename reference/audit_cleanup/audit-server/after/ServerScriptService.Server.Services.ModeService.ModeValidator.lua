--!strict
--[[
	ModeValidator — checks a ModeDefinition against the Mode contract (Documentation/MODE_API.md §4).
	Pure functions; used by ModeService:Register and by tests.

	Rules:
	  * Id unique (checked by the registry), Id/DisplayName/Description non-empty strings
	  * TeamType "Teams" with 2 <= TeamCount <= TeamConfig.MaxTeams, or "FreeForAll" with TeamCount 0
	  * 1 <= MinPlayers <= MaxPlayers (integers)
	  * Duration > 0, 0 <= FinalPhaseDuration < Duration, ScoreLimit nil or > 0 (finite numbers)
	  * boolean flags, RespawnRules, SpawnRules and WeaponRules well-formed
	  * WeaponRules.Mode "Fixed" requires FixedWeaponId
	  * every callback present (a mode that does not care implements a no-op)
	Owner: Chat 09.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)

local ModeValidator = {}

ModeValidator.Callbacks = table.freeze({
	"CreateState",
	"OnMatchStarted",
	"OnPlayerJoined",
	"OnPlayerLeft",
	"OnPlayerKilled",
	"OnPlayerRespawned",
	"OnObjectiveEvent",
	"Update",
	"CheckEndCondition",
	"ShouldEnterOvertime",
	"DetermineWinner",
	"BuildResults",
})

ModeValidator.Flags = table.freeze({ "AllowOvertime", "HideScoreDuringMatch", "UsesTurf", "UsesObjectives" })

-- (2026-11-07, FFA on Testing Map) + Random: a random free-for-all spawn point (SpawnModel)
local SPAWN_STRATEGIES = require(script.Parent.Parent.SpawnService.SpawnModel).Strategies -- (audit 2026-11-12, modular) the one set: SpawnModel
local WEAPON_MODES = table.freeze({ Loadout = true, Fixed = true, Progression = true })

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isInteger(value: any): boolean
	return isFiniteNumber(value) and value % 1 == 0
end

local function isNonEmptyString(value: any): boolean
	return type(value) == "string" and string.find(value, "%S") ~= nil
end

local function describe(value: any): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

local function checkRespawnRules(rules: any, fail: (string) -> ())
	if type(rules) ~= "table" then
		fail("RespawnRules must be a table")
		return
	end
	if type(rules.Enabled) ~= "boolean" then
		fail("RespawnRules.Enabled must be a boolean")
	end
	if not isFiniteNumber(rules.Delay) or rules.Delay < 0 then
		fail("RespawnRules.Delay must be a finite number >= 0 (got " .. describe(rules.Delay) .. ")")
	end
	if not isFiniteNumber(rules.SpawnProtection) or rules.SpawnProtection < 0 then
		fail("RespawnRules.SpawnProtection must be a finite number >= 0 (got " .. describe(rules.SpawnProtection) .. ")")
	end
	if type(rules.SuperJumpOnRespawn) ~= "boolean" then
		fail("RespawnRules.SuperJumpOnRespawn must be a boolean")
	end
	-- (2026-11-07) optional
	if rules.ProtectionEndsOnAttack ~= nil and type(rules.ProtectionEndsOnAttack) ~= "boolean" then
		fail("RespawnRules.ProtectionEndsOnAttack must be nil or a boolean (got " .. describe(rules.ProtectionEndsOnAttack) .. ")")
	end
end

-- (2026-11-07, FFA on Testing Map) optional MapRules = { RemoveFolders = { folder name } }
local function checkMapRules(rules: any, fail: (string) -> ())
	if rules == nil then
		return
	end
	if type(rules) ~= "table" then
		fail("MapRules must be nil or a table")
		return
	end
	local remove = rules.RemoveFolders
	if remove ~= nil then
		if type(remove) ~= "table" then
			fail("MapRules.RemoveFolders must be nil or a list of folder names")
			return
		end
		for _, name in remove do
			if not isNonEmptyString(name) then
				fail("MapRules.RemoveFolders must hold folder names (got " .. describe(name) .. ")")
			end
		end
	end
end

local function checkSpawnRules(rules: any, fail: (string) -> ())
	if type(rules) ~= "table" then
		fail("SpawnRules must be a table")
		return
	end
	if type(rules.Strategy) ~= "string" or not SPAWN_STRATEGIES[rules.Strategy] then
		fail("SpawnRules.Strategy must be TeamBase, Dispersed, FarthestFromEnemies or Random (got " .. describe(rules.Strategy) .. ")")
	end
	if not isFiniteNumber(rules.DropHeight) or rules.DropHeight < 0 then
		fail("SpawnRules.DropHeight must be a finite number >= 0 (got " .. describe(rules.DropHeight) .. ")")
	end
end

local function checkWeaponRules(rules: any, fail: (string) -> ())
	if type(rules) ~= "table" then
		fail("WeaponRules must be a table")
		return
	end
	if type(rules.Mode) ~= "string" or not WEAPON_MODES[rules.Mode] then
		fail("WeaponRules.Mode must be Loadout, Fixed or Progression (got " .. describe(rules.Mode) .. ")")
	end
	if rules.FixedWeaponId ~= nil and not isNonEmptyString(rules.FixedWeaponId) then
		fail("WeaponRules.FixedWeaponId must be a non-empty string when present")
	end
	if rules.Mode == "Fixed" and not isNonEmptyString(rules.FixedWeaponId) then
		fail('WeaponRules.Mode "Fixed" requires WeaponRules.FixedWeaponId')
	end
	if rules.AllowedWeapons ~= nil then
		local allowed = rules.AllowedWeapons
		if type(allowed) ~= "table" or #allowed == 0 then
			fail("WeaponRules.AllowedWeapons must be nil (all weapons) or a non-empty array of weapon ids")
		else
			local count = 0
			for key, weaponId in allowed do
				count += 1
				if type(key) ~= "number" or not isNonEmptyString(weaponId) then
					fail("WeaponRules.AllowedWeapons must contain only weapon id strings")
					break
				end
			end
			if count ~= #allowed then
				fail("WeaponRules.AllowedWeapons must be a contiguous array")
			end
		end
	end
	if type(rules.AllowSubWeapons) ~= "boolean" then
		fail("WeaponRules.AllowSubWeapons must be a boolean")
	end
	if type(rules.AllowSpecials) ~= "boolean" then
		fail("WeaponRules.AllowSpecials must be a boolean")
	end
end

--[[
	Returns every contract problem found in `definition` (empty when valid). Does not check Id
	uniqueness; that needs the registry.
]]
function ModeValidator.Collect(definition: any): { string }
	local problems: { string } = {}
	local function fail(message: string)
		table.insert(problems, message)
	end

	if type(definition) ~= "table" then
		return { "definition must be a table (got " .. typeof(definition) .. ")" }
	end

	-- Identity
	if not isNonEmptyString(definition.Id) then
		fail("Id must be a non-empty string")
	elseif string.match(definition.Id, "^[%a][%w_]*$") == nil then
		fail("Id " .. describe(definition.Id) .. " must start with a letter and contain only letters, digits and _")
	end
	if not isNonEmptyString(definition.DisplayName) then
		fail("DisplayName must be a non-empty string")
	end
	if not isNonEmptyString(definition.Description) then
		fail("Description must be a non-empty string")
	end

	-- Teams
	local teamType, teamCount = definition.TeamType, definition.TeamCount
	if teamType ~= "Teams" and teamType ~= "FreeForAll" then
		fail('TeamType must be "Teams" or "FreeForAll" (got ' .. describe(teamType) .. ")")
	elseif not isInteger(teamCount) then
		fail("TeamCount must be an integer (got " .. describe(teamCount) .. ")")
	elseif teamType == "Teams" and (teamCount < 2 or teamCount > TeamConfig.MaxTeams) then
		fail(string.format("TeamCount must be 2..%d for TeamType Teams (got %d)", TeamConfig.MaxTeams, teamCount))
	elseif teamType == "FreeForAll" and teamCount ~= 0 then
		fail(string.format("TeamCount must be 0 for TeamType FreeForAll (got %d)", teamCount))
	end

	-- Players
	local minPlayers, maxPlayers = definition.MinPlayers, definition.MaxPlayers
	local minValid = isInteger(minPlayers) and minPlayers >= 1
	if not minValid then
		fail("MinPlayers must be an integer >= 1 (got " .. describe(minPlayers) .. ")")
	end
	if not isInteger(maxPlayers) then
		fail("MaxPlayers must be an integer (got " .. describe(maxPlayers) .. ")")
	elseif minValid and maxPlayers < minPlayers then
		fail(string.format("MaxPlayers (%d) must be >= MinPlayers (%d)", maxPlayers, minPlayers))
	elseif teamType == "FreeForAll" and maxPlayers > TeamConfig.MaxPaintOwnerId then
		fail(string.format("MaxPlayers must be <= %d for FreeForAll (one paint owner each)", TeamConfig.MaxPaintOwnerId))
	end

	-- Time and score
	local duration = definition.Duration
	local durationValid = isFiniteNumber(duration) and duration > 0
	if not durationValid then
		fail("Duration must be a finite number > 0 (got " .. describe(duration) .. ")")
	end
	local finalPhase = definition.FinalPhaseDuration
	if not isFiniteNumber(finalPhase) or finalPhase < 0 then
		fail("FinalPhaseDuration must be a finite number >= 0 (got " .. describe(finalPhase) .. ")")
	elseif durationValid and finalPhase >= duration then
		fail(string.format("FinalPhaseDuration (%s) must be < Duration (%s)", tostring(finalPhase), tostring(duration)))
	end
	local scoreLimit = definition.ScoreLimit
	if scoreLimit ~= nil and (not isFiniteNumber(scoreLimit) or scoreLimit <= 0) then
		fail("ScoreLimit must be nil or a finite number > 0 (got " .. describe(scoreLimit) .. ")")
	end

	-- Flags
	for _, flag in ModeValidator.Flags do
		if type(definition[flag]) ~= "boolean" then
			fail(flag .. " must be a boolean (got " .. describe(definition[flag]) .. ")")
		end
	end

	-- Rules
	checkRespawnRules(definition.RespawnRules, fail)
	checkSpawnRules(definition.SpawnRules, fail)
	checkWeaponRules(definition.WeaponRules, fail)
	checkMapRules(definition.MapRules, fail)

	-- Callbacks
	for _, name in ModeValidator.Callbacks do
		if type(definition[name]) ~= "function" then
			fail("callback " .. name .. " must be a function (got " .. typeof(definition[name]) .. ")")
		end
	end

	return problems
end

-- (true, nil) when valid, else (false, "ModeDefinition \"Id\" is invalid: problem; problem").
function ModeValidator.Validate(definition: any): (boolean, string?)
	local problems = ModeValidator.Collect(definition)
	if #problems == 0 then
		return true, nil
	end
	local id = if type(definition) == "table" and type(definition.Id) == "string" then definition.Id else "?"
	return false, string.format("ModeDefinition %q is invalid: %s", id, table.concat(problems, "; "))
end

return table.freeze(ModeValidator)
