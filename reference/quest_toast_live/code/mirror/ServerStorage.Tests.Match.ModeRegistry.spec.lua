--!strict
-- ModeService registry and MatchSettings resolution (Documentation/MODE_API.md §4–§5).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local QueueConfig = require(ReplicatedStorage.Shared.Config.QueueConfig)
local Services = ServerScriptService.Server.Services
local ModeRegistry = require(Services.ModeService.ModeRegistry)
local DummyMode = require(ServerScriptService.Server.Modes.DummyMode)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function registryWith(...: any): ModeRegistry.ModeRegistry
	local registry = ModeRegistry.new()
	for _, definition in { ... } do
		registry:Register(definition)
	end
	return registry
end

local function resolve(registry: ModeRegistry.ModeRegistry, settings: any): (any, any)
	return registry:ResolveSettings(settings)
end

return function(t: TestKit.Context)
	t.describe("registry", function()
		t.it("registers, looks up and lists modes sorted by Id", function()
			local registry = registryWith(MatchFakes.validMode({ Id = "Zeta" }), DummyMode, MatchFakes.validMode({ Id = "Alpha" }))
			t.expect(registry:Get("Dummy")).toBe(DummyMode)
			t.expect(registry:Get("Nope")).toBeNil()
			t.expect(registry:Get(42 :: any)).toBeNil()
			local ids = {}
			for _, definition in registry:GetAll() do
				table.insert(ids, definition.Id)
			end
			t.expect(ids).toEqual({ "Alpha", "Dummy", "Zeta" })
		end)

		t.it("freezes registered definitions so nobody can mutate a running mode", function()
			local definition = MatchFakes.validMode({ Id = "Frozen" })
			registryWith(definition)
			t.expect(table.isfrozen(definition)).toBe(true)
			t.expect(table.isfrozen(definition.RespawnRules)).toBe(true)
			t.expect(function()
				definition.Duration = 5
			end).toThrow()
		end)

		t.it("unregisters", function()
			local registry = registryWith(MatchFakes.validMode({ Id = "Gone" }))
			t.expect(registry:Unregister("Gone")).toBe(true)
			t.expect(registry:Unregister("Gone")).toBe(false)
			t.expect(registry:Get("Gone")).toBeNil()
		end)

		-- Writing ModuleScript.Source needs plugin permissions: Edit mode only (the DevBridge runs this
		-- spec inside the game VM during playtests).
		local loadFolderCase: (string, () -> ()) -> () = if RunService:IsRunning() then t.skip else t.it
		loadFolderCase("loads every module of a modes folder and skips broken ones without failing", function()
			local folder = Instance.new("Folder")
			local good = Instance.new("ModuleScript")
			good.Name = "GoodMode"
			good.Source = [[
				local mode = {
					Id = "Good", DisplayName = "Good", Description = "Loads fine.", TeamType = "Teams", TeamCount = 2,
					MinPlayers = 1, MaxPlayers = 8, Duration = 60, FinalPhaseDuration = 10, AllowOvertime = false,
					HideScoreDuringMatch = false, UsesTurf = false, UsesObjectives = false,
					RespawnRules = { Enabled = true, Delay = 2, SpawnProtection = 1, SuperJumpOnRespawn = false },
					SpawnRules = { Strategy = "TeamBase", DropHeight = 0 },
					WeaponRules = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = true },
				}
				for _, name in { "CreateState", "OnMatchStarted", "OnPlayerJoined", "OnPlayerLeft", "OnPlayerKilled",
					"OnPlayerRespawned", "OnObjectiveEvent", "Update", "CheckEndCondition", "ShouldEnterOvertime",
					"DetermineWinner", "BuildResults" } do
					mode[name] = function() end
				end
				return mode
			]]
			good.Parent = folder
			local invalid = Instance.new("ModuleScript")
			invalid.Name = "InvalidMode"
			invalid.Source = [[return { Id = "Invalid" }]]
			invalid.Parent = folder
			local crashing = Instance.new("ModuleScript")
			crashing.Name = "CrashingMode"
			crashing.Source = [[error("boom at require")]]
			crashing.Parent = folder

			local logger, lines = MatchFakes.logger()
			local registry = ModeRegistry.new()
			local count = registry:LoadFolder(folder, logger :: any)
			folder:Destroy()

			t.expect(count).toBe(1)
			t.expect(registry:Get("Good")).never.toBeNil()
			t.expect(registry:Get("Invalid")).toBeNil()
			local errors = 0
			for _, line in lines do
				if string.sub(line, 1, 5) == "ERROR" then
					errors += 1
				end
			end
			t.expect(errors).toBe(2)
		end)
	end)

	t.describe("ResolveSettings", function()
		t.it("fills every field from the definition and MatchConfig.Defaults", function()
			local registry = registryWith(DummyMode)
			local definition, settings = resolve(registry, { ModeId = "Dummy", MapId = "TestArena" })
			t.expect(definition).toBe(DummyMode)
			t.expect(settings.ModeId).toBe("Dummy")
			t.expect(settings.MapId).toBe("TestArena")
			t.expect(settings.Duration).toBe(DummyMode.Duration)
			t.expect(settings.ScoreLimit).toBe(DummyMode.ScoreLimit)
			t.expect(settings.BotFill).toBe(MatchConfig.Defaults.BotFill)
			t.expect(settings.BotDifficulty).toBe(MatchConfig.Defaults.BotDifficulty)
			t.expect(settings.FriendlyFire).toBe(false)
			t.expect(settings.TimeOfDay).toBe("Day")
			t.expect(settings.SpecialsEnabled).toBe(true)
			t.expect(settings.Ranked).toBe(false)
			t.expect(settings.WeaponRestrictions).toBeNil()
			t.expect(settings.TeamAssignments).toBeNil()
			t.expect(table.isfrozen(settings)).toBe(true)
		end)

		t.it("applies overrides from the match settings", function()
			local registry = registryWith(DummyMode)
			local _, settings = resolve(registry, {
				ModeId = "Dummy",
				MapId = "TestArena",
				Duration = 90,
				ScoreLimit = 10,
				BotFill = true,
				BotDifficulty = "Fierce",
				FriendlyFire = true,
				TimeOfDay = "Dusk",
				WeaponRestrictions = { "InkAK" },
				SpecialsEnabled = false,
				TeamAssignments = { [111] = 2, [222] = 1 },
				Ranked = true,
			})
			t.expect(settings.Duration).toBe(90)
			t.expect(settings.ScoreLimit).toBe(10)
			t.expect(settings.BotFill).toBe(true)
			t.expect(settings.BotDifficulty).toBe("Fierce")
			t.expect(settings.FriendlyFire).toBe(true)
			t.expect(settings.TimeOfDay).toBe("Dusk")
			t.expect(settings.WeaponRestrictions).toEqual({ "InkAK" })
			t.expect(settings.SpecialsEnabled).toBe(false)
			t.expect(settings.TeamAssignments).toEqual({ [111] = 2, [222] = 1 })
			t.expect(settings.Ranked).toBe(true)
		end)

		t.it("takes the definition's weapon allow-list when the settings have none", function()
			local registry = registryWith(MatchFakes.validMode({
				Id = "Restricted",
				WeaponRules = { Mode = "Loadout", AllowedWeapons = { "InkAK", "InkSniper" }, AllowSubWeapons = true, AllowSpecials = false },
			}))
			local _, settings = resolve(registry, { ModeId = "Restricted", MapId = "TestArena" })
			t.expect(settings.WeaponRestrictions).toEqual({ "InkAK", "InkSniper" })
			t.expect(settings.SpecialsEnabled).toBe(false)
		end)

		t.it("rejects invalid settings with clear messages", function()
			local registry = registryWith(DummyMode, MatchFakes.validMode({ Id = "Ffa", TeamType = "FreeForAll", TeamCount = 0 }))
			local cases: { { any } } = {
				{ "not a table" :: any, "settings must be a table" },
				{ { MapId = "TestArena" }, "ModeId must be a non-empty string" },
				{ { ModeId = "Nope", MapId = "TestArena" }, 'unknown mode "Nope"' },
				{ { ModeId = "Dummy" }, "MapId must be a non-empty string" },
				{ { ModeId = "Dummy", MapId = "TestArena", Duration = 0 }, "Duration must be a number in (0, 3600]" },
				{ { ModeId = "Dummy", MapId = "TestArena", Duration = 7200 }, "Duration must be a number in (0, 3600]" },
				{ { ModeId = "Dummy", MapId = "TestArena", Duration = 0 / 0 }, "Duration must be a number" },
				{ { ModeId = "Dummy", MapId = "TestArena", ScoreLimit = -1 }, "ScoreLimit must be a finite number > 0" },
				{ { ModeId = "Dummy", MapId = "TestArena", BotFill = "yes" }, "BotFill must be a boolean" },
				{ { ModeId = "Dummy", MapId = "TestArena", TimeOfDay = "Night" }, 'TimeOfDay must be "Day" or "Dusk"' },
				{ { ModeId = "Dummy", MapId = "TestArena", WeaponRestrictions = {} }, "WeaponRestrictions must be a non-empty array" },
				{ { ModeId = "Dummy", MapId = "TestArena", TeamAssignments = { [5] = 3 } }, "TeamAssignments[5] must be a TeamId 1..2" },
				{ { ModeId = "Dummy", MapId = "TestArena", TeamAssignments = { Alice = 1 } }, "TeamAssignments keys must be integer UserIds" },
				{ { ModeId = "Ffa", MapId = "TestArena", TeamAssignments = { [5] = 1 } }, "is free-for-all and takes no TeamAssignments" },
				{ { ModeId = "Dummy", MapId = "TestArena", Cheats = true }, "unknown settings field Cheats" },
			}
			for _, case in cases do
				t.expect(function()
					resolve(registry, case[1])
				end).toThrow(case[2])
			end
		end)

		-- Chat 28 (handoff 17 §7): one canonical difficulty list (BotConfig.DifficultyOrder).
		t.it("accepts exactly BotConfig.DifficultyOrder as BotDifficulty; Match/QueueConfig share the list", function()
			t.expect(MatchConfig.BotDifficulties).toBe(BotConfig.DifficultyOrder)
			t.expect(QueueConfig.BotDifficulties).toBe(BotConfig.DifficultyOrder)
			t.expect(MatchConfig.Defaults.BotDifficulty).toBe(BotConfig.DefaultDifficulty)
			t.expect(QueueConfig.DefaultBotDifficulty).toBe(BotConfig.DefaultDifficulty)
			t.expect(table.find(BotConfig.DifficultyOrder, BotConfig.DefaultDifficulty)).never.toBeNil()
			local registry = registryWith(DummyMode)
			for _, name in BotConfig.DifficultyOrder do
				local _, settings = resolve(registry, { ModeId = "Dummy", MapId = "TestArena", BotDifficulty = name })
				t.expect(settings.BotDifficulty).toBe(name)
			end
			for _, bad in { "easy", "Hard", "" } do
				t.expect(function()
					resolve(registry, { ModeId = "Dummy", MapId = "TestArena", BotDifficulty = bad })
				end).toThrow('BotDifficulty must be one of "Chill", "Fresh", "Fierce"')
			end
		end)
	end)
end
