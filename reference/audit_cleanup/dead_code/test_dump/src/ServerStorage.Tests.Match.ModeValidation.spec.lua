--!strict
-- ModeDefinition contract validation (Documentation/MODE_API.md §4): one failing fixture per rule.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local ModeRegistry = require(Services.ModeService.ModeRegistry)
local ModeValidator = require(Services.ModeService.ModeValidator)
local DummyMode = require(ServerScriptService.Server.Modes.DummyMode)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local NIL = MatchFakes.NIL

type Case = { Name: string, Overrides: { [string]: any }, Expect: string }

local function respawn(overrides: { [string]: any }): { [string]: any }
	local rules: { [string]: any } = { Enabled = true, Delay = 2, SpawnProtection = 1, SuperJumpOnRespawn = false }
	for key, value in overrides do
		rules[key] = if value == NIL then nil else value
	end
	return rules
end

local function spawnRules(overrides: { [string]: any }): { [string]: any }
	local rules: { [string]: any } = { Strategy = "TeamBase", DropHeight = 0 }
	for key, value in overrides do
		rules[key] = if value == NIL then nil else value
	end
	return rules
end

local function weapons(overrides: { [string]: any }): { [string]: any }
	local rules: { [string]: any } = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true }
	for key, value in overrides do
		rules[key] = if value == NIL then nil else value
	end
	return rules
end

-- stylua: ignore
local FAILING: { Case } = {
	-- Identity: Id, DisplayName, Description non-empty
	{ Name = "Id missing", Overrides = { Id = NIL }, Expect = "Id must be a non-empty string" },
	{ Name = "Id empty", Overrides = { Id = "" }, Expect = "Id must be a non-empty string" },
	{ Name = "Id not a string", Overrides = { Id = 42 }, Expect = "Id must be a non-empty string" },
	{ Name = "Id with spaces", Overrides = { Id = "Turf War" }, Expect = "must start with a letter" },
	{ Name = "DisplayName missing", Overrides = { DisplayName = NIL }, Expect = "DisplayName must be a non-empty string" },
	{ Name = "DisplayName blank", Overrides = { DisplayName = "   " }, Expect = "DisplayName must be a non-empty string" },
	{ Name = "Description missing", Overrides = { Description = NIL }, Expect = "Description must be a non-empty string" },
	{ Name = "Description empty", Overrides = { Description = "" }, Expect = "Description must be a non-empty string" },
	-- TeamType "Teams" (TeamCount >= 2) or "FreeForAll" (TeamCount 0)
	{ Name = "TeamType unknown", Overrides = { TeamType = "Squads" }, Expect = 'TeamType must be "Teams" or "FreeForAll"' },
	{ Name = "TeamType missing", Overrides = { TeamType = NIL }, Expect = 'TeamType must be "Teams" or "FreeForAll"' },
	{ Name = "Teams with TeamCount 1", Overrides = { TeamCount = 1 }, Expect = "TeamCount must be 2..2 for TeamType Teams" },
	{ Name = "Teams with TeamCount 0", Overrides = { TeamCount = 0 }, Expect = "TeamCount must be 2..2 for TeamType Teams" },
	{ Name = "Teams with more teams than palettes support", Overrides = { TeamCount = 3 }, Expect = "TeamCount must be 2..2" },
	{ Name = "TeamCount fractional", Overrides = { TeamCount = 2.5 }, Expect = "TeamCount must be an integer" },
	{ Name = "TeamCount missing", Overrides = { TeamCount = NIL }, Expect = "TeamCount must be an integer" },
	{ Name = "FreeForAll with teams", Overrides = { TeamType = "FreeForAll", TeamCount = 2 }, Expect = "TeamCount must be 0 for TeamType FreeForAll" },
	-- 1 <= MinPlayers <= MaxPlayers
	{ Name = "MinPlayers 0", Overrides = { MinPlayers = 0 }, Expect = "MinPlayers must be an integer >= 1" },
	{ Name = "MinPlayers fractional", Overrides = { MinPlayers = 1.5 }, Expect = "MinPlayers must be an integer >= 1" },
	{ Name = "MinPlayers missing", Overrides = { MinPlayers = NIL }, Expect = "MinPlayers must be an integer >= 1" },
	{ Name = "MaxPlayers below MinPlayers", Overrides = { MinPlayers = 4, MaxPlayers = 2 }, Expect = "MaxPlayers (2) must be >= MinPlayers (4)" },
	{ Name = "MaxPlayers missing", Overrides = { MaxPlayers = NIL }, Expect = "MaxPlayers must be an integer" },
	{ Name = "FreeForAll with more players than paint owners", Overrides = { TeamType = "FreeForAll", TeamCount = 0, MaxPlayers = 300 }, Expect = "MaxPlayers must be <= 255 for FreeForAll" },
	-- Duration > 0
	{ Name = "Duration 0", Overrides = { Duration = 0 }, Expect = "Duration must be a finite number > 0" },
	{ Name = "Duration negative", Overrides = { Duration = -30 }, Expect = "Duration must be a finite number > 0" },
	{ Name = "Duration NaN", Overrides = { Duration = 0 / 0 }, Expect = "Duration must be a finite number > 0" },
	{ Name = "Duration infinite", Overrides = { Duration = math.huge }, Expect = "Duration must be a finite number > 0" },
	{ Name = "Duration not a number", Overrides = { Duration = "180" }, Expect = "Duration must be a finite number > 0" },
	-- 0 <= FinalPhaseDuration < Duration
	{ Name = "FinalPhaseDuration negative", Overrides = { FinalPhaseDuration = -1 }, Expect = "FinalPhaseDuration must be a finite number >= 0" },
	{ Name = "FinalPhaseDuration missing", Overrides = { FinalPhaseDuration = NIL }, Expect = "FinalPhaseDuration must be a finite number >= 0" },
	{ Name = "FinalPhaseDuration equal to Duration", Overrides = { Duration = 30, FinalPhaseDuration = 30 }, Expect = "FinalPhaseDuration (30) must be < Duration (30)" },
	{ Name = "FinalPhaseDuration above Duration", Overrides = { Duration = 30, FinalPhaseDuration = 45 }, Expect = "must be < Duration" },
	-- ScoreLimit nil or > 0
	{ Name = "ScoreLimit 0", Overrides = { ScoreLimit = 0 }, Expect = "ScoreLimit must be nil or a finite number > 0" },
	{ Name = "ScoreLimit negative", Overrides = { ScoreLimit = -3 }, Expect = "ScoreLimit must be nil or a finite number > 0" },
	{ Name = "ScoreLimit not a number", Overrides = { ScoreLimit = "3" }, Expect = "ScoreLimit must be nil or a finite number > 0" },
	{ Name = "ScoreLimit infinite", Overrides = { ScoreLimit = math.huge }, Expect = "ScoreLimit must be nil or a finite number > 0" },
	-- Boolean flags
	{ Name = "AllowOvertime not boolean", Overrides = { AllowOvertime = "yes" }, Expect = "AllowOvertime must be a boolean" },
	{ Name = "HideScoreDuringMatch missing", Overrides = { HideScoreDuringMatch = NIL }, Expect = "HideScoreDuringMatch must be a boolean" },
	{ Name = "UsesTurf not boolean", Overrides = { UsesTurf = 1 }, Expect = "UsesTurf must be a boolean" },
	{ Name = "UsesObjectives missing", Overrides = { UsesObjectives = NIL }, Expect = "UsesObjectives must be a boolean" },
	-- RespawnRules
	{ Name = "RespawnRules missing", Overrides = { RespawnRules = NIL }, Expect = "RespawnRules must be a table" },
	{ Name = "RespawnRules.Enabled missing", Overrides = { RespawnRules = respawn({ Enabled = NIL }) }, Expect = "RespawnRules.Enabled must be a boolean" },
	{ Name = "RespawnRules.Delay negative", Overrides = { RespawnRules = respawn({ Delay = -1 }) }, Expect = "RespawnRules.Delay must be a finite number >= 0" },
	{ Name = "RespawnRules.SpawnProtection NaN", Overrides = { RespawnRules = respawn({ SpawnProtection = 0 / 0 }) }, Expect = "RespawnRules.SpawnProtection" },
	{ Name = "RespawnRules.SuperJumpOnRespawn missing", Overrides = { RespawnRules = respawn({ SuperJumpOnRespawn = NIL }) }, Expect = "RespawnRules.SuperJumpOnRespawn must be a boolean" },
	-- SpawnRules
	{ Name = "SpawnRules missing", Overrides = { SpawnRules = NIL }, Expect = "SpawnRules must be a table" },
	-- (2026-11-07) "Random" is a real strategy now (FFA random spawn points): the unknown one is "Teleporter"
	{ Name = "SpawnRules.Strategy unknown", Overrides = { SpawnRules = spawnRules({ Strategy = "Teleporter" }) }, Expect = "SpawnRules.Strategy must be TeamBase, Dispersed, FarthestFromEnemies or Random" },
	{ Name = "SpawnRules.DropHeight negative", Overrides = { SpawnRules = spawnRules({ DropHeight = -4 }) }, Expect = "SpawnRules.DropHeight must be a finite number >= 0" },
	-- WeaponRules: Mode, Fixed requires FixedWeaponId, lists and flags
	{ Name = "WeaponRules missing", Overrides = { WeaponRules = NIL }, Expect = "WeaponRules must be a table" },
	{ Name = "WeaponRules.Mode unknown", Overrides = { WeaponRules = weapons({ Mode = "Random" }) }, Expect = "WeaponRules.Mode must be Loadout, Fixed or Progression" },
	{ Name = "Fixed without FixedWeaponId", Overrides = { WeaponRules = weapons({ Mode = "Fixed" }) }, Expect = 'WeaponRules.Mode "Fixed" requires WeaponRules.FixedWeaponId' },
	{ Name = "Fixed with an empty FixedWeaponId", Overrides = { WeaponRules = weapons({ Mode = "Fixed", FixedWeaponId = "" }) }, Expect = "FixedWeaponId must be a non-empty string" },
	{ Name = "AllowedWeapons empty", Overrides = { WeaponRules = weapons({ AllowedWeapons = {} }) }, Expect = "WeaponRules.AllowedWeapons must be nil" },
	{ Name = "AllowedWeapons with a non-string", Overrides = { WeaponRules = weapons({ AllowedWeapons = { "InkAK", 5 :: any } }) }, Expect = "AllowedWeapons must contain only weapon id strings" },
	{ Name = "AllowSubWeapons missing", Overrides = { WeaponRules = weapons({ AllowSubWeapons = NIL }) }, Expect = "WeaponRules.AllowSubWeapons must be a boolean" },
	{ Name = "AllowSpecials not boolean", Overrides = { WeaponRules = weapons({ AllowSpecials = "no" }) }, Expect = "WeaponRules.AllowSpecials must be a boolean" },
}

return function(t: TestKit.Context)
	t.describe("valid definitions", function()
		t.it("accepts DummyMode", function()
			local ok, problem = ModeValidator.Validate(DummyMode)
			t.expect(problem).toBeNil()
			t.expect(ok).toBe(true)
		end)

		t.it("accepts a free-for-all mode, a fixed-weapon mode, no score limit and no final phase", function()
			local variants: { { [string]: any } } = {
				{ TeamType = "FreeForAll", TeamCount = 0, MaxPlayers = 10 } :: any,
				{ WeaponRules = weapons({ Mode = "Fixed", FixedWeaponId = "InkAK" }) } :: any,
				{ WeaponRules = weapons({ Mode = "Progression" }) } :: any,
				{ WeaponRules = weapons({ AllowedWeapons = { "InkAK", "SwellRoller" } }) } :: any,
				{ ScoreLimit = NIL, FinalPhaseDuration = 0 } :: any,
				{ ScoreLimit = 50, AllowOvertime = true } :: any,
			}
			for _, overrides in variants do
				local ok, problem = ModeValidator.Validate(MatchFakes.validMode(overrides))
				t.expect(problem).toBeNil()
				t.expect(ok).toBe(true)
			end
		end)
	end)

	t.describe("every rule has a failing fixture", function()
		for _, case in FAILING do
			t.it(case.Name, function()
				local ok, problem = ModeValidator.Validate(MatchFakes.validMode(case.Overrides))
				t.expect(ok).toBe(false)
				t.expect(problem).toContain(case.Expect)
			end)
		end

		for _, callback in ModeValidator.Callbacks do
			t.it("callback " .. callback .. " missing", function()
				local ok, problem = ModeValidator.Validate(MatchFakes.validMode({ [callback] = NIL }))
				t.expect(ok).toBe(false)
				t.expect(problem).toContain("callback " .. callback .. " must be a function")
			end)
			t.it("callback " .. callback .. " not a function", function()
				local ok, problem = ModeValidator.Validate(MatchFakes.validMode({ [callback] = {} }))
				t.expect(ok).toBe(false)
				t.expect(problem).toContain("callback " .. callback .. " must be a function (got table)")
			end)
		end

		t.it("a definition that is not a table", function()
			local ok, problem = ModeValidator.Validate("TurfWar")
			t.expect(ok).toBe(false)
			t.expect(problem).toContain("definition must be a table")
		end)

		t.it("Id unique: registering a second mode with the same Id fails", function()
			local registry = ModeRegistry.new()
			registry:Register(MatchFakes.validMode({ Id = "Twice" }))
			t.expect(function()
				registry:Register(MatchFakes.validMode({ Id = "Twice", DisplayName = "Other" }))
			end).toThrow('a mode with Id "Twice" is already registered')
		end)
	end)

	t.describe("reporting", function()
		t.it("lists every problem at once and names the mode", function()
			local ok, problem = ModeValidator.Validate(MatchFakes.validMode({ Id = "Broken", Duration = 0, Update = NIL }))
			t.expect(ok).toBe(false)
			t.expect(problem).toContain('ModeDefinition "Broken" is invalid')
			t.expect(problem).toContain("Duration must be a finite number > 0")
			t.expect(problem).toContain("callback Update must be a function")
		end)

		t.it("Register raises with the validation message and registers nothing", function()
			local registry = ModeRegistry.new()
			t.expect(function()
				registry:Register(MatchFakes.validMode({ Id = "Bad", TeamCount = 7 }))
			end).toThrow("TeamCount must be 2..2")
			t.expect(registry:Get("Bad")).toBeNil()
			t.expect(#registry:GetAll()).toBe(0)
		end)
	end)
end
