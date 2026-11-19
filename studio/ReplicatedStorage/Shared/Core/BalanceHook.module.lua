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
