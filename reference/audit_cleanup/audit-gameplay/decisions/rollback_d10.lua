--!strict
-- audit-gameplay MODULAR rollback (tools/make_rollback_modular.py; CHANGES.md "Modular"). Run it BEFORE rollback.lua.
-- Paste into execute_luau (Edit). All or none: refuses unless every script is at its recorded after-checksum.
-- Each edit is undone by swapping its hunks back (new -> old), newest first; every step checks its checksums.
-- The Modular specs pin these edits: with REMOVE_SPECS = true they are removed too (they would fail).
local REMOVE_SPECS = true
local function sum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end
local function tabs(block: string, raw: boolean): string
	if raw then
		return (string.gsub(block, "<T>", "\t"))
	end
	local lines = {}
	for _, line in string.split(block, "\n") do
		local stripped = string.gsub(line, "^ +", "")
		local spaces = #line - #stripped
		table.insert(lines, string.rep("\t", spaces // 4) .. string.rep(" ", spaces % 4) .. stripped)
	end
	return table.concat(lines, "\n")
end
local function resolve(p: string): Instance?
	local segs = string.split(p, ".")
	local cur: Instance = game
	local i = 1
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil
		end
		cur = found
	end
	return cur
end
local FINAL: { [string]: number } = {
	["ReplicatedStorage.Shared.Config.WeaponConfig"] = 3220521057,
	["ReplicatedStorage.Shared.Config.SubWeaponConfig"] = 1459474972,
	["ReplicatedStorage.Shared.Config.SpecialConfig"] = 615544496,
	["ReplicatedStorage.Shared.Config.PlayerConfig"] = 2542188683,
	["ReplicatedStorage.Shared.Config.MeleeConfig"] = 904687654,
	["ReplicatedStorage.Shared.Config.SlideConfig"] = 4047802232,
	["ReplicatedStorage.Shared.Config.PassiveConfig"] = 4224283783,
	["ReplicatedStorage.Shared.Config.ItemCatalog"] = 3298159306,
}
for path, want in FINAL do
	local inst = resolve(path)
	if inst == nil then
		return "REFUSED: missing " .. path
	end
	local live = sum((inst :: any).Source)
	if live ~= want then
		return string.format("REFUSED: %s is %d, not the audit's %d (changed since): nothing rolled back", path, live, want)
	end
end
local EDITS: { any } = {
	{ Name = "ItemCatalog", Path = "ReplicatedStorage.Shared.Config.ItemCatalog", Raw = false, After = 3298159306, Before = 3159922223, Hunks = {
		{ [==[
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("ItemCatalog", { Arsenal = ARSENAL })
end]==], [==[
-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "ItemCatalog", { Arsenal = ARSENAL })]==] },
	} },
	{ Name = "PassiveConfig", Path = "ReplicatedStorage.Shared.Config.PassiveConfig", Raw = false, After = 4224283783, Before = 2206189986, Hunks = {
		{ [==[
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("PassiveConfig", Config)
end]==], [==[
-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "PassiveConfig", Config)]==] },
	} },
	{ Name = "SlideConfig", Path = "ReplicatedStorage.Shared.Config.SlideConfig", Raw = false, After = 4047802232, Before = 2580649021, Hunks = {
		{ [==[
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("SlideConfig", config)
end]==], [==[
-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "SlideConfig", config)]==] },
	} },
	{ Name = "MeleeConfig", Path = "ReplicatedStorage.Shared.Config.MeleeConfig", Raw = false, After = 904687654, Before = 1350547659, Hunks = {
		{ [==[
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder, e.g. the rollback spec's, keeps its own numbers)
    (require :: any)(balanceApply).apply("MeleeConfig", MeleeConfig)
end]==], [==[
-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "MeleeConfig", MeleeConfig)]==] },
	} },
	{ Name = "PlayerConfig", Path = "ReplicatedStorage.Shared.Config.PlayerConfig", Raw = false, After = 2542188683, Before = 1124539814, Hunks = {
		{ [==[
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("PlayerConfig", config)
end]==], [==[
-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "PlayerConfig", config)]==] },
	} },
	{ Name = "SpecialConfig", Path = "ReplicatedStorage.Shared.Config.SpecialConfig", Raw = false, After = 615544496, Before = 3590808693, Hunks = {
		{ [==[
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("SpecialConfig", config)
end]==], [==[
-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "SpecialConfig", config)]==] },
	} },
	{ Name = "SubWeaponConfig", Path = "ReplicatedStorage.Shared.Config.SubWeaponConfig", Raw = false, After = 1459474972, Before = 583646947, Hunks = {
		{ [==[
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("SubWeaponConfig", config)
end]==], [==[
-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "SubWeaponConfig", config)]==] },
	} },
	{ Name = "WeaponConfig", Path = "ReplicatedStorage.Shared.Config.WeaponConfig", Raw = false, After = 3220521057, Before = 3620812282, Hunks = {
		{ [==[
local balanceConfig = if script.Parent ~= nil then script.Parent:FindFirstChild("BalanceConfig") else nil
local balanceApply = if balanceConfig ~= nil then balanceConfig:FindFirstChild("Apply") else nil
if balanceApply ~= nil then -- (a copy of this module outside the Config folder keeps its own numbers)
    (require :: any)(balanceApply).apply("WeaponConfig", config)
end]==], [==[
-- (audit 2026-11-13, shared#5 / overnight decision 10) the lookup lives in Core/BalanceHook: a config in Shared.Config
-- whose BalanceConfig.Apply is missing keeps its own numbers, as before, and says so once in Studio
require(game:GetService("ReplicatedStorage").Shared.Core.BalanceHook).apply(script, "WeaponConfig", config)]==] },
	} },
}
local done = {}
for _, edit in EDITS do
	local inst = resolve(edit.Path) :: any
	local src = inst.Source
	assert(sum(src) == edit.After, edit.Name .. ": not at its after-checksum")
	local outSrc = src
	for index = #edit.Hunks, 1, -1 do
		local pair = edit.Hunks[index]
		local old, new = tabs(pair[1], edit.Raw), tabs(pair[2], edit.Raw)
		local a, b = string.find(outSrc, new, 1, true)
		assert(a ~= nil and string.find(outSrc, new, b + 1, true) == nil, edit.Name .. ": hunk " .. index .. " not found once")
		outSrc = string.sub(outSrc, 1, a - 1) .. old .. string.sub(outSrc, b + 1)
	end
	assert(sum(outSrc) == edit.Before, edit.Name .. ": result is not its before-checksum")
	assert(loadstring(outSrc) ~= nil, edit.Name .. ": does not compile")
	game:GetService("ScriptEditorService"):UpdateSourceAsync(inst, function()
		return outSrc
	end)
	table.insert(done, edit.Name .. " -> " .. edit.Before)
end
if REMOVE_SPECS then
	local folder = game.ServerStorage.Tests:FindFirstChild("Audit")
	local gameplay = if folder ~= nil then folder:FindFirstChild("Gameplay") else nil
	for _, name in { "BalanceHook.spec" } do
		local spec = if gameplay ~= nil then gameplay:FindFirstChild(name) else nil
		if spec ~= nil then
			spec:Destroy()
			table.insert(done, "removed " .. spec:GetFullName())
		end
	end
end
-- the two new modules (Shared.Utilities.Format, MapController.MapUi) stay: unused once these edits are undone
return "ROLLED BACK\n" .. table.concat(done, "\n")
