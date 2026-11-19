--!strict
-- Audit/Server (2026-11-13) team rule "server-only numbers stay on the server" (RULES_AND_SCALE.md):
--   no server-only config module sits in ReplicatedStorage (SecurityConfig anywhere; ValidationConfig, RankedStoreNames,
--   RigAccess in Shared.Config) and each one lives under ServerScriptService; none of the fields shared #3 moved to
--   SecurityService.ValidationConfig is back in its Shared config (SpeedWindow and IntervalTolerance stay Shared on
--   purpose: client / Shared code reads them); the ranked store names stay out of RankedConfig (shared#47).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Config = ReplicatedStorage.Shared.Config
local PlayerConfig = require(Config.PlayerConfig) :: any
local WeaponConfig = require(Config.WeaponConfig) :: any
local SubWeaponConfig = require(Config.SubWeaponConfig) :: any
local MeleeConfig = require(Config.MeleeConfig) :: any
local NetworkConfig = require(Config.NetworkConfig) :: any
local RankedConfig = require(Config.RankedConfig) :: any
local ValidationConfig = require(Services.SecurityService.ValidationConfig) :: any
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local SERVER_ONLY = {
	SecurityConfig = Services.SecurityService,
	ValidationConfig = Services.SecurityService,
	RankedStoreNames = Services.RankedService,
	RigAccess = Services.AvatarService,
}
-- read by client / Shared code, so they stay in Shared; ValidationConfig re-reads them
local SHARED_ALIASES = { SpeedWindow = true, IntervalTolerance = true }

local function at(root: any, ...: string): any
	local node = root
	for _, key in { ... } do
		if type(node) ~= "table" then
			return nil
		end
		node = rawget(node, key)
	end
	return node
end

return function(t: TestKit.Context)
	t.describe("server-only numbers stay on the server (team rule)", function()
		t.it("no server-only config module is in ReplicatedStorage; each lives under ServerScriptService", function()
			local found = ReplicatedStorage:FindFirstChild("SecurityConfig", true)
			t.expect(if found ~= nil then found:GetFullName() else "none").toBe("none")
			for name, home in SERVER_ONLY do
				t.expect(Config:FindFirstChild(name) == nil).toBe(true)
				local module = home:FindFirstChild(name)
				t.expect(module ~= nil and module:IsA("ModuleScript")).toBe(true)
			end
		end)

		t.it("no field shared #3 moved is back in its Shared config", function()
			local homes = {
				Movement = at(PlayerConfig, "Movement", "Validation"),
				Squid = at(PlayerConfig, "Squid", "Validation"),
				Weapon = at(WeaponConfig, "Framework", "Validation"),
				SubWeapon = at(SubWeaponConfig, "Framework", "Validation"),
				Melee = at(MeleeConfig, "Server"),
				Network = NetworkConfig,
			}
			local back = {}
			for block, fields in ValidationConfig do
				local home = homes[block]
				if type(home) == "table" and type(fields) == "table" then
					for key in fields do
						if not SHARED_ALIASES[key] and rawget(home, key) ~= nil then
							table.insert(back, block .. "." .. tostring(key))
						end
					end
				end
			end
			table.sort(back)
			t.expect(table.concat(back, ", ")).toBe("")
			t.expect(at(MeleeConfig, "Server")).toBeNil()
			t.expect(rawget(NetworkConfig, "MaxMuzzleOffset")).toBeNil()
		end)

		t.it("the ranked store names stay out of the replicated RankedConfig (shared#47)", function()
			for _, key in { "StoreName", "StudioStoreName", "KeyPrefix", "StudioKeyPrefix" } do
				t.expect(at(RankedConfig, "Storage", key)).toBeNil()
			end
			for _, key in { "StorePrefix", "StudioStorePrefix" } do
				t.expect(at(RankedConfig, "Leaderboard", key)).toBeNil()
			end
		end)
	end)
end
