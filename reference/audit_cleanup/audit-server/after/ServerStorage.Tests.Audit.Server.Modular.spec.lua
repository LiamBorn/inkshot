--!strict
-- Audit/Server (2026-11-12) Modular: one owner for each server constant (MODULAR.md, audit-server), same behaviour.
--   L1 the admin command groups: AdminService.Registry.GroupOrder (Commands/help reads it)
--   L2 the spawn strategies: SpawnService.SpawnModel.Strategies (ModeValidator reads it)
--   L3 the DataStore codes never retried: DataService.Util.isRetryable (ProfileManager and ItemExists use it)
--   L4 the legacy accessory properties: AvatarService.AssetVetting.LegacyAccessoryProperties (AvatarPool reads it)
--   server_match#35 RewardPolicy.UnrewardedSources is the one list; Environment logs a missing method at Error, once
--   server_match#39 the combatant attribute is Keys.PlayerAttributes.CombatantId
--   server_match#54 the spec hooks still run in Studio; RefillAmmo no longer goes through _SetAmmo
--   client_ui_meta#34 every crate carries its Icon and Rarity (the one copy)
--   shared#47 the ranked DataStore names and key prefixes are server-only (RankedService.RankedStoreNames)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)
local Registry = require(Services.AdminService.Registry)
local SpawnModel = require(Services.SpawnService.SpawnModel)
local ModeValidator = require(Services.ModeService.ModeValidator)
local Util = require(Services.DataService.Util)
local AssetVetting = require(Services.AvatarService.AssetVetting)
local RewardPolicy = require(Services.ProgressionService.RewardPolicy)
local Environment = require(Services.MatchService.Environment)
local RankedStoreNames = require(Services.RankedService.RankedStoreNames)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local function strategyProblems(strategy: any): { string }
	local found = {}
	for _, problem in ModeValidator.Collect({ SpawnRules = { Strategy = strategy, DropHeight = 0 } }) do
		if string.find(problem, "SpawnRules.Strategy", 1, true) then
			table.insert(found, problem)
		end
	end
	return found
end

return function(t: TestKit.Context)
	t.describe("one owner per constant (modular)", function()
		t.it("L1: the admin groups come from Registry.GroupOrder, in display order", function()
			t.expect(table.concat(Registry.GroupOrder, ",")).toBe("Movement,Players,Match,Data,Moderation,Tools")
			t.expect(table.isfrozen(Registry.GroupOrder)).toBe(true)
			local count = 0
			for group, on in Registry.Groups do
				count += 1
				t.expect(on).toBe(true)
				t.expect(table.find(Registry.GroupOrder, group) ~= nil).toBe(true)
			end
			t.expect(count).toBe(#Registry.GroupOrder)
		end)

		t.it("L2: SpawnModel.Strategies is the set ModeValidator accepts", function()
			local names = {}
			for name, on in SpawnModel.Strategies do
				t.expect(on).toBe(true)
				table.insert(names, name)
				t.expect(#strategyProblems(name)).toBe(0)
			end
			table.sort(names)
			t.expect(table.concat(names, ",")).toBe("Dispersed,FarthestFromEnemies,Random,TeamBase")
			t.expect(table.isfrozen(SpawnModel.Strategies)).toBe(true)
			t.expect(#strategyProblems("Bogus")).toBe(1)
		end)

		t.it("L3: the never-retried DataStore codes are Util.isRetryable's", function()
			for code = 101, 106 do
				t.expect(Util.isRetryable(tostring(code) .. ": the key name exceeds the limit")).toBe(false)
			end
			t.expect(Util.isRetryable("502: API Services rejected request")).toBe(true)
			t.expect(Util.isRetryable("Request was throttled. Try sending fewer requests.")).toBe(true)
			t.expect(Util.isRetryable("")).toBe(true)
		end)

		t.it("L4: AssetVetting owns the legacy accessory properties (real HumanoidDescription fields)", function()
			local list = AssetVetting.LegacyAccessoryProperties
			t.expect(table.isfrozen(list)).toBe(true)
			t.expect(table.concat(list, ",")).toBe(
				"HatAccessory,HairAccessory,FaceAccessory,NeckAccessory,ShouldersAccessory,FrontAccessory,BackAccessory,WaistAccessory"
			)
			local description = Instance.new("HumanoidDescription")
			for _, property in list do
				t.expect(type((description :: any)[property])).toBe("string")
			end
			description:Destroy()
		end)

		t.it("server_match#35: the unrewarded sources are RewardPolicy's; a missing method is one Error line", function()
			local sources = {}
			for source, on in RewardPolicy.UnrewardedSources do
				t.expect(on).toBe(true)
				table.insert(sources, source)
			end
			table.sort(sources)
			t.expect(table.concat(sources, ",")).toBe("Custom,Test")
			local errors: { string } = {}
			local function quiet() end
			local log = {
				Debug = quiet,
				Info = quiet,
				Warn = quiet,
				Error = function(_self: any, format: string, ...: any)
					table.insert(errors, string.format(format, ...))
				end,
				IsEnabled = function()
					return true
				end,
			}
			local root = Instance.new("Folder")
			local env = Environment.live({ MapService = {} } :: any, log :: any, root) :: any
			t.expect(env.HasMap("Nowhere")).toBe(false)
			t.expect(env.HasMap("Nowhere")).toBe(false)
			local missing = 0
			for _, line in errors do
				if line == "MapService:HasMap is not implemented; skipped" then
					missing += 1
				end
			end
			t.expect(missing).toBe(1)
			root:Destroy()
		end)

		t.it("server_match#39: the combatant attribute name is the Keys one", function()
			t.expect(Keys.PlayerAttributes.CombatantId).toBe("CombatantId")
		end)

		t.it("server_match#54: the spec hooks still run in Studio; RefillAmmo does not need them", function()
			t.expect(RunService:IsStudio()).toBe(true)
			local WeaponService = require(Services.WeaponService) :: any
			local ProjectileService = require(Services.ProjectileService) :: any
			ProjectileService:_SetDamageSink(nil)
			WeaponService:_SetAmmo(-1, 0)
			t.expect(WeaponService:RefillAmmo(-1)).toBe(false)
		end)

		t.it("client_ui_meta#34: every crate carries its Icon and Rarity", function()
			local expected = {
				StreetPaint = { "rbxassetid://103799298909626", "Common" },
				NeonArcade = { "rbxassetid://103735045190258", "Uncommon" },
				CosmicVault = { "rbxassetid://78237156454492", "Epic" },
				KoiCrate = { "rbxassetid://84947905280829", "Legendary" },
			}
			local seen = 0
			for _, crate in CrateConfig.List do
				t.expect(type(crate.Icon) == "string" and string.match(crate.Icon, "^rbxassetid://%d+$") ~= nil).toBe(true)
				t.expect(table.find(CrateConfig.Tiers, crate.Rarity) ~= nil).toBe(true)
				local want = expected[crate.Id]
				if want ~= nil then
					seen += 1
					t.expect(crate.Icon).toBe(want[1])
					t.expect(crate.Rarity).toBe(want[2])
				end
			end
			t.expect(seen).toBe(4)
		end)

		t.it("shared#47: the ranked DataStore names are server-only", function()
			t.expect(RankedStoreNames.StoreName).toBe("InkwaveRanked")
			t.expect(RankedStoreNames.StudioStoreName).toBe("InkwaveRanked_Studio")
			t.expect(RankedStoreNames.KeyPrefix).toBe("Ranked_")
			t.expect(RankedStoreNames.StudioKeyPrefix).toBe("Sandbox_")
			t.expect(RankedStoreNames.LadderPrefix).toBe("InkwaveRankedLadder_S")
			t.expect(RankedStoreNames.StudioLadderPrefix).toBe("InkwaveRankedLadder_Studio_S")
			t.expect(table.isfrozen(RankedStoreNames)).toBe(true)
			for _, key in { "StoreName", "StudioStoreName", "KeyPrefix", "StudioKeyPrefix" } do
				t.expect(rawget(RankedConfig.Storage :: any, key)).toBeNil()
			end
			for _, key in { "StorePrefix", "StudioStorePrefix" } do
				t.expect(rawget(RankedConfig.Leaderboard :: any, key)).toBeNil()
			end
		end)
	end)
end
