-- audit-gameplay overnight decision 10 (shared#5), one hold: check every config's before, create Core/BalanceHook, push the
-- eight one-line hooks (AgEdit dry run of all first), create the spec. Nothing is written unless every check passes.
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local E = loadstring(game.ServerStorage.DevTools.AgEdit.Value)()
local Config = game.ReplicatedStorage.Shared.Config
local Core = game.ReplicatedStorage.Shared.Core
local gameplay = game.ServerStorage.Tests.Audit.Gameplay
local HOOK, HOOK_SUM = [=====[
--!strict
--[[
	BalanceHook — how a balance config reaches Shared.Config.BalanceConfig.Apply while it loads (audit 2026-11-13,
	shared#5, overnight decision 10: keep Apply, the Balance Editor depends on it). The eight balance configs carried the
	same lookup; it lives here now, and a config in Shared.Config whose BalanceConfig (or its Apply) cannot be found keeps
	its own numbers, as before, and says so once in Studio (a live game stays silent: no live behaviour change). A copy
	of a config outside Shared.Config (a spec's clone) keeps its own numbers silently, as before.

		BalanceHook.apply(configScript, configName, tbl)   BalanceConfig.Apply.apply(configName, tbl) when found
		BalanceHook.find(configScript) -> Instance?        the Apply next to the config (its folder's BalanceConfig.Apply)
	Specs: _home (the folder whose configs must find it; default Shared.Config), _warn, _reset().
	Owner: audit-gameplay (2026-11-13; reference/audit_cleanup/audit-gameplay/CHANGES.md "Overnight decisions").
]]

local RunService = game:GetService("RunService")

local BalanceHook = {}

local shared = (script.Parent :: Instance).Parent
BalanceHook._home = if shared ~= nil then shared:FindFirstChild("Config") else nil :: Instance?
BalanceHook._warn = warn

local warned: { [string]: boolean } = {}

function BalanceHook.find(configScript: Instance): Instance?
	local folder = configScript.Parent
	local balanceConfig = if folder ~= nil then folder:FindFirstChild("BalanceConfig") else nil
	return if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
end

function BalanceHook.apply(configScript: Instance, configName: string, tbl: any)
	local apply = BalanceHook.find(configScript)
	if apply ~= nil then
		(require :: any)(apply).apply(configName, tbl)
		return
	end
	local folder = configScript.Parent
	if folder ~= nil and folder == BalanceHook._home and not warned[configName] and RunService:IsStudio() then
		warned[configName] = true
		BalanceHook._warn(string.format(
			"[%s] %s.BalanceConfig.Apply is missing: the Balance Editor's numbers are not applied (%s keeps its own)",
			configName,
			folder:GetFullName(),
			configName
		))
	end
end

function BalanceHook._reset()
	table.clear(warned)
end

return BalanceHook
]=====], 2541693996
local SPEC, SPEC_SUM = [=====[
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
]=====], 3112065906
if Core:FindFirstChild("BalanceHook") ~= nil then return "NOTHING WRITTEN: Core.BalanceHook exists" end
if gameplay:FindFirstChild("BalanceHook.spec") ~= nil then return "NOTHING WRITTEN: the spec exists" end
for _, pair in { { HOOK, HOOK_SUM }, { SPEC, SPEC_SUM } } do
	if sum(pair[1]) ~= pair[2] or loadstring(pair[1]) == nil then return "NOTHING WRITTEN: a new module arrived changed / does not compile" end
end
local EDITS = {
	{ Name = "WeaponConfig", Expect = 3220521057, Spec = function()
-- shared#5 / overnight decision 10: the BalanceConfig lookup (the same four lines in eight configs) -> Core/BalanceHook
return "ReplicatedStorage.Shared.Config.WeaponConfig", 3620812282, {
{ [==[local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("WeaponConfig", config)
end]==], [==[-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "WeaponConfig", config)]==] },
}
	end },
	{ Name = "SubWeaponConfig", Expect = 1459474972, Spec = function()
-- shared#5 / overnight decision 10: the BalanceConfig lookup (the same four lines in eight configs) -> Core/BalanceHook
return "ReplicatedStorage.Shared.Config.SubWeaponConfig", 583646947, {
{ [==[local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("SubWeaponConfig", config)
end]==], [==[-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "SubWeaponConfig", config)]==] },
}
	end },
	{ Name = "SpecialConfig", Expect = 615544496, Spec = function()
-- shared#5 / overnight decision 10: the BalanceConfig lookup (the same four lines in eight configs) -> Core/BalanceHook
return "ReplicatedStorage.Shared.Config.SpecialConfig", 3590808693, {
{ [==[local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("SpecialConfig", config)
end]==], [==[-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "SpecialConfig", config)]==] },
}
	end },
	{ Name = "PlayerConfig", Expect = 2542188683, Spec = function()
-- shared#5 / overnight decision 10: the BalanceConfig lookup (the same four lines in eight configs) -> Core/BalanceHook
return "ReplicatedStorage.Shared.Config.PlayerConfig", 1124539814, {
{ [==[local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("PlayerConfig", config)
end]==], [==[-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "PlayerConfig", config)]==] },
}
	end },
	{ Name = "MeleeConfig", Expect = 904687654, Spec = function()
-- shared#5 / overnight decision 10: the BalanceConfig lookup (the same four lines in eight configs) -> Core/BalanceHook
return "ReplicatedStorage.Shared.Config.MeleeConfig", 1350547659, {
{ [==[local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder, e.g. the rollback spec's, keeps its own numbers)
    (require :: any)(balanceApply).apply("MeleeConfig", MeleeConfig)
end]==], [==[-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "MeleeConfig", MeleeConfig)]==] },
}
	end },
	{ Name = "SlideConfig", Expect = 4047802232, Spec = function()
-- shared#5 / overnight decision 10: the BalanceConfig lookup (the same four lines in eight configs) -> Core/BalanceHook
return "ReplicatedStorage.Shared.Config.SlideConfig", 2580649021, {
{ [==[local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("SlideConfig", config)
end]==], [==[-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "SlideConfig", config)]==] },
}
	end },
	{ Name = "PassiveConfig", Expect = 4224283783, Spec = function()
-- shared#5 / overnight decision 10: the BalanceConfig lookup (the same four lines in eight configs) -> Core/BalanceHook
return "ReplicatedStorage.Shared.Config.PassiveConfig", 2206189986, {
{ [==[local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("PassiveConfig", Config)
end]==], [==[-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "PassiveConfig", Config)]==] },
}
	end },
	{ Name = "ItemCatalog", Expect = 3298159306, Spec = function()
-- shared#5 / overnight decision 10: the BalanceConfig lookup (the same four lines in eight configs) -> Core/BalanceHook
return "ReplicatedStorage.Shared.Config.ItemCatalog", 3159922223, {
{ [==[local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("ItemCatalog", { Arsenal = ARSENAL })
end]==], [==[-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "ItemCatalog", { Arsenal = ARSENAL })]==] },
}
	end },
}
-- the dry runs need BalanceHook only at run time (the hooks require it when the configs load), not to compile
for _, e in EDITS do
	local path, before, hunks = e.Spec()
	local r = E(path, before, hunks, { Expect = e.Expect, DryRun = true })
	if string.sub(r, 1, 4) ~= "DRY " then return "NOTHING WRITTEN (dry run): " .. e.Name .. ": " .. r end
end
local lines = {}
local module = Instance.new("ModuleScript")
module.Name = "BalanceHook"
module.Source = HOOK
module.Parent = Core
table.insert(lines, string.format("OK %s %d (%d B)", module:GetFullName(), sum(module.Source), #module.Source))
for _, e in EDITS do
	local path, before, hunks = e.Spec()
	local ok, r = pcall(E, path, before, hunks, { Expect = e.Expect })
	table.insert(lines, e.Name .. ": " .. tostring(r))
	if not ok or string.sub(r, 1, 3) ~= "OK " then table.insert(lines, "STOPPED at " .. e.Name .. " (the ones above are written)"); return table.concat(lines, "\n") end
end
local spec = Instance.new("ModuleScript")
spec.Name = "BalanceHook.spec"
spec.Archivable = true
spec.Source = SPEC
spec.Parent = gameplay
table.insert(lines, string.format("OK %s %d (%d B)", spec:GetFullName(), sum(spec.Source), #spec.Source))
return table.concat(lines, "\n")
