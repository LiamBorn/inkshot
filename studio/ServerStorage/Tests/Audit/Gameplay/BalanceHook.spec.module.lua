--!strict
--[[
	Audit/Gameplay/BalanceHook (audit 2026-11-13, shared#5, overnight decision 10; reference/audit_cleanup/audit-gameplay/
	CHANGES.md "Overnight decisions") The eight balance configs reach BalanceConfig.Apply through Core/BalanceHook. Pins:
	  * the real configs still find the real Apply (the Balance Editor's path is unchanged)
	  * a config in the home folder (Shared.Config) whose BalanceConfig.Apply is missing keeps its numbers and warns once
	    in Studio; a copy outside it (a spec's clone, no parent) stays silent
	  * with an Apply next to it, Apply.apply(name, tbl) runs and nothing warns
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local BalanceHook = require(ReplicatedStorage.Shared.Core.BalanceHook) :: any

return function(t: TestKit.Context)
	t.describe("Audit: balance configs reach BalanceConfig.Apply through Core/BalanceHook (shared#5)", function()
		t.it("the real configs find the real Apply", function()
			local config = ReplicatedStorage.Shared.Config
			local apply = config.BalanceConfig.Apply
			for _, name in { "WeaponConfig", "SubWeaponConfig", "SpecialConfig", "PlayerConfig", "MeleeConfig", "SlideConfig", "PassiveConfig", "ItemCatalog" } do
				t.expect(BalanceHook.find(config[name])).toBe(apply)
			end
			t.expect(BalanceHook._home).toBe(config)
		end)

		t.it("a config without BalanceConfig warns once in Studio; a copy stays silent; an Apply runs", function()
			local home = Instance.new("Folder")
			home.Name = "Config"
			local configScript = Instance.new("ModuleScript")
			configScript.Name = "FakeConfig"
			configScript.Parent = home
			local warnings: { string } = {}
			local savedHome, savedWarn = BalanceHook._home, BalanceHook._warn
			BalanceHook._home = home
			BalanceHook._warn = function(text: string)
				table.insert(warnings, text)
			end
			BalanceHook._reset()
			local ok, problem = pcall(function()
				local tbl = { X = 1 }
				BalanceHook.apply(configScript, "FakeConfig", tbl)
				BalanceHook.apply(configScript, "FakeConfig", tbl)
				t.expect(#warnings).toBe(1)
				t.expect(string.find(warnings[1], "FakeConfig", 1, true) ~= nil).toBe(true)
				t.expect(tbl.X).toBe(1)

				BalanceHook.apply(configScript:Clone(), "CopyConfig", {})
				t.expect(#warnings).toBe(1)

				local balance = Instance.new("ModuleScript")
				balance.Name = "BalanceConfig"
				balance.Source = "return {}"
				balance.Parent = home
				local apply = Instance.new("ModuleScript")
				apply.Name = "Apply"
				apply.Source = "return { apply = function(name, tbl) tbl.AppliedAs = name end }"
				apply.Parent = balance
				local applied: { [string]: any } = {}
				BalanceHook.apply(configScript, "OtherConfig", applied)
				t.expect(applied.AppliedAs).toBe("OtherConfig")
				t.expect(#warnings).toBe(1)
			end)
			BalanceHook._home, BalanceHook._warn = savedHome, savedWarn
			BalanceHook._reset()
			home:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
