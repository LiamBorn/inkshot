--!strict
-- Audit/Server (2026-11-13) server_match#54 pinned (RULES_AND_SCALE.md): every spec-only hook of the five services starts
-- with the Studio-only assert, and the live admin paths (RefillAmmo, Infinite Ink, ClearLock) no longer go through a hook.
-- Reads the services' Source, which needs a plugin / command-bar context (the suite's Edit-mode runs); skipped elsewhere.

local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local HOOKS: { [string]: { string } } = {
	BombService = { "_SetThrowSequence", "_SetCooldownEnforced", "_SetGrenadeLockedUntil", "_SetDamageSink", "_SetLatencyOverride" },
	SpecialService = { "_LockAfter", "_SetLockEnforced", "_SetLockedUntil", "_SetUseSequence", "_SetDamageSink" },
	BotService = { "_SetGoal" },
	WeaponService = { "_StepMelee", "_SetFireSequence", "SetLatencyOverride", "_SetSequence", "_StepInspects", "_SetAmmo" },
	ProjectileService = { "_SetDamageSink" },
}

local function sourceOf(name: string): string?
	local ok, source = pcall(function()
		return (Services[name] :: any).Source
	end)
	return if ok and type(source) == "string" then source else nil
end

return function(t: TestKit.Context)
	t.describe("spec hooks are Studio-only (server_match#54)", function()
		if sourceOf("BotService") == nil then
			t.skip("reads Source: needs a plugin / command-bar context", function() end)
			return
		end

		t.it("each hook's first line is the Studio-only assert", function()
			local missing = {}
			for service, hooks in HOOKS do
				local source = sourceOf(service) or ""
				for _, hook in hooks do
					local header = "function " .. service .. ":" .. hook .. "("
					local start = string.find(source, header, 1, true)
					local lineEnd = if start ~= nil then string.find(source, "\n", start, true) else nil
					local nextLine = if lineEnd ~= nil then string.match(source, "^[^\n]*", lineEnd + 1) else nil
					local guard = 'assert(RunService:IsStudio(), "' .. service .. ":" .. hook .. ' is a spec hook (Studio only)")'
					if nextLine == nil or string.find(nextLine, guard, 1, true) == nil then
						table.insert(missing, service .. ":" .. hook)
					end
				end
			end
			table.sort(missing)
			t.expect(table.concat(missing, ", ")).toBe("")
		end)

		t.it("the live admin paths do not call a hook", function()
			local weapon = sourceOf("WeaponService") or ""
			local special = sourceOf("SpecialService") or ""
			t.expect(string.find(weapon, "self:_SetAmmo(", 1, true)).toBeNil()
			t.expect(string.find(weapon, "WeaponService:_SetAmmo(combatantId, math.huge", 1, true)).toBeNil()
			t.expect(string.find(special, "self:_SetLockedUntil(", 1, true)).toBeNil()
		end)
	end)
end
