"""The two team-rule specs (RULES_AND_SCALE.md, audit-server): imported by make_batch_r.py. "⇥" = tab."""

SERVER_ONLY_SPEC = """--!strict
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
⇥SecurityConfig = Services.SecurityService,
⇥ValidationConfig = Services.SecurityService,
⇥RankedStoreNames = Services.RankedService,
⇥RigAccess = Services.AvatarService,
}
-- read by client / Shared code, so they stay in Shared; ValidationConfig re-reads them
local SHARED_ALIASES = { SpeedWindow = true, IntervalTolerance = true }

local function at(root: any, ...: string): any
⇥local node = root
⇥for _, key in { ... } do
⇥⇥if type(node) ~= "table" then
⇥⇥⇥return nil
⇥⇥end
⇥⇥node = rawget(node, key)
⇥end
⇥return node
end

return function(t: TestKit.Context)
⇥t.describe("server-only numbers stay on the server (team rule)", function()
⇥⇥t.it("no server-only config module is in ReplicatedStorage; each lives under ServerScriptService", function()
⇥⇥⇥local found = ReplicatedStorage:FindFirstChild("SecurityConfig", true)
⇥⇥⇥t.expect(if found ~= nil then found:GetFullName() else "none").toBe("none")
⇥⇥⇥for name, home in SERVER_ONLY do
⇥⇥⇥⇥t.expect(Config:FindFirstChild(name) == nil).toBe(true)
⇥⇥⇥⇥local module = home:FindFirstChild(name)
⇥⇥⇥⇥t.expect(module ~= nil and module:IsA("ModuleScript")).toBe(true)
⇥⇥⇥end
⇥⇥end)

⇥⇥t.it("no field shared #3 moved is back in its Shared config", function()
⇥⇥⇥local homes = {
⇥⇥⇥⇥Movement = at(PlayerConfig, "Movement", "Validation"),
⇥⇥⇥⇥Squid = at(PlayerConfig, "Squid", "Validation"),
⇥⇥⇥⇥Weapon = at(WeaponConfig, "Framework", "Validation"),
⇥⇥⇥⇥SubWeapon = at(SubWeaponConfig, "Framework", "Validation"),
⇥⇥⇥⇥Melee = at(MeleeConfig, "Server"),
⇥⇥⇥⇥Network = NetworkConfig,
⇥⇥⇥}
⇥⇥⇥local back = {}
⇥⇥⇥for block, fields in ValidationConfig do
⇥⇥⇥⇥local home = homes[block]
⇥⇥⇥⇥if type(home) == "table" and type(fields) == "table" then
⇥⇥⇥⇥⇥for key in fields do
⇥⇥⇥⇥⇥⇥if not SHARED_ALIASES[key] and rawget(home, key) ~= nil then
⇥⇥⇥⇥⇥⇥⇥table.insert(back, block .. "." .. tostring(key))
⇥⇥⇥⇥⇥⇥end
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥table.sort(back)
⇥⇥⇥t.expect(table.concat(back, ", ")).toBe("")
⇥⇥⇥t.expect(at(MeleeConfig, "Server")).toBeNil()
⇥⇥⇥t.expect(rawget(NetworkConfig, "MaxMuzzleOffset")).toBeNil()
⇥⇥end)

⇥⇥t.it("the ranked store names stay out of the replicated RankedConfig (shared#47)", function()
⇥⇥⇥for _, key in { "StoreName", "StudioStoreName", "KeyPrefix", "StudioKeyPrefix" } do
⇥⇥⇥⇥t.expect(at(RankedConfig, "Storage", key)).toBeNil()
⇥⇥⇥end
⇥⇥⇥for _, key in { "StorePrefix", "StudioStorePrefix" } do
⇥⇥⇥⇥t.expect(at(RankedConfig, "Leaderboard", key)).toBeNil()
⇥⇥⇥end
⇥⇥end)
⇥end)
end
"""

HOOKS_SPEC = """--!strict
-- Audit/Server (2026-11-13) server_match#54 pinned (RULES_AND_SCALE.md): every spec-only hook of the five services starts
-- with the Studio-only assert, and the live admin paths (RefillAmmo, Infinite Ink, ClearLock) no longer go through a hook.
-- Reads the services' Source, which needs a plugin / command-bar context (the suite's Edit-mode runs); skipped elsewhere.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local HOOKS: { [string]: { string } } = {
⇥BombService = { "_SetThrowSequence", "_SetCooldownEnforced", "_SetGrenadeLockedUntil", "_SetDamageSink", "_SetLatencyOverride" },
⇥SpecialService = { "_LockAfter", "_SetLockEnforced", "_SetLockedUntil", "_SetUseSequence", "_SetDamageSink" },
⇥BotService = { "_SetGoal" },
⇥WeaponService = { "_StepMelee", "_SetFireSequence", "SetLatencyOverride", "_SetSequence", "_StepInspects", "_SetAmmo" },
⇥ProjectileService = { "_SetDamageSink" },
}

local function sourceOf(name: string): string?
⇥local ok, source = pcall(function()
⇥⇥return (Services[name] :: any).Source
⇥end)
⇥return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
⇥t.describe("spec hooks are Studio-only (server_match#54)", function()
⇥⇥if sourceOf("BotService") == nil then
⇥⇥⇥t.skip("reads Source: needs a plugin / command-bar context", function() end)
⇥⇥⇥return
⇥⇥end

⇥⇥t.it("each hook's first line is the Studio-only assert", function()
⇥⇥⇥local missing = {}
⇥⇥⇥for service, hooks in HOOKS do
⇥⇥⇥⇥local source = sourceOf(service) or ""
⇥⇥⇥⇥for _, hook in hooks do
⇥⇥⇥⇥⇥local header = "function " .. service .. ":" .. hook .. "("
⇥⇥⇥⇥⇥local start = string.find(source, header, 1, true)
⇥⇥⇥⇥⇥local lineEnd = if start ~= nil then string.find(source, "\\n", start, true) else nil
⇥⇥⇥⇥⇥local nextLine = if lineEnd ~= nil then string.match(source, "^[^\\n]*", lineEnd + 1) else nil
⇥⇥⇥⇥⇥local guard = 'assert(RunService:IsStudio(), "' .. service .. ":" .. hook .. ' is a spec hook (Studio only)")'
⇥⇥⇥⇥⇥if nextLine == nil or string.find(nextLine, guard, 1, true) == nil then
⇥⇥⇥⇥⇥⇥table.insert(missing, service .. ":" .. hook)
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥table.sort(missing)
⇥⇥⇥t.expect(table.concat(missing, ", ")).toBe("")
⇥⇥end)

⇥⇥t.it("the live admin paths do not call a hook", function()
⇥⇥⇥local weapon = sourceOf("WeaponService") or ""
⇥⇥⇥local special = sourceOf("SpecialService") or ""
⇥⇥⇥t.expect(string.find(weapon, "self:_SetAmmo(", 1, true)).toBeNil()
⇥⇥⇥t.expect(string.find(weapon, "WeaponService:_SetAmmo(combatantId, math.huge", 1, true)).toBeNil()
⇥⇥⇥t.expect(string.find(special, "self:_SetLockedUntil(", 1, true)).toBeNil()
⇥⇥end)
⇥end)
end
"""
