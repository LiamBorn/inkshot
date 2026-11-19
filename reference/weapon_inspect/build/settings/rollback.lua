--[[
	rollback.lua: takes the Settings LOBBY button out again (weapon inspect build, decision D2, settings piece, 2026-11-10).

	HOW: paste this whole file into Studio's execute_luau (Edit mode, no playtest running). No HTTP is needed: the
	untouched sources are parked in ServerStorage.WeaponInspect_Rollback_Settings (made before the first edit).

	The softer way out, with no code change: set the gui attribute LobbyButton = false on StarterGui.UI.SettingsScreen
	(the button is then hidden everywhere). Use this file only to remove the code as well.

	WHAT IT DOES
	  1. The four scripts go back to their parked "before" sources:
	       UIController.Menus.Screens.SettingsFinal, UIController.Menus, Menus.MenuTypes, Menus.Model.QuitModel.
	  2. The template: StarterGui.UI.SettingsScreen.Screen.Board.Footer.Lobby is removed and the gui attributes
	     LobbyButton / LobbyConfirm are cleared.
	  3. The spec ServerStorage.Tests.Menus["SettingsLobby.spec"] is removed.

	SAFETY (it can never wipe someone else's later edit)
	  * A script is restored ONLY when its live checksum still equals the "after" checksum recorded below. One that
	    already equals its "before" checksum is left alone (already rolled back).
	  * If ANY of the four scripts is neither (someone edited it since), NOTHING is changed: the four depend on each
	    other (SettingsFinal calls QuitModel's new functions), so a partial rollback could break the Settings screen.
	    The report names the script; turn the feature off with LobbyButton = false instead and merge by hand.
	  * The spec is removed only when it is still the one this build wrote.
	  * DRY_RUN = true only reports.

	The parked folder is left in place.
]]

local DRY_RUN = false

local ServerStorage = game:GetService("ServerStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")

local function sum(source: string): number
	local h = 0
	for i = 1, #source do
		h = (h * 31 + string.byte(source, i)) % 4294967296
	end
	return h
end

local function find(path: string): Instance?
	local current: Instance? = game
	for part in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(part) else nil
	end
	return current
end

local MENUS = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus"
-- restore order: the screen first (it is the one that needs the new QuitModel), the model last
local SCRIPTS = {
	{ Name = "SettingsFinal", Path = MENUS .. ".Screens.SettingsFinal", Before = 1016641697, After = 197109708 },
	{ Name = "Menus", Path = MENUS, Before = 1688783434, After = 2582331186 },
	{ Name = "MenuTypes", Path = MENUS .. ".MenuTypes", Before = 1182778033, After = 60815891 },
	{ Name = "QuitModel", Path = MENUS .. ".Model.QuitModel", Before = 1960768730, After = 435344653 },
}
local SPEC_SUM = 577115752
local PARK = "WeaponInspect_Rollback_Settings"

local report = { if DRY_RUN then "DRY RUN: nothing is changed" else "ROLLBACK of the Settings LOBBY button" }
local function say(text: string)
	table.insert(report, text)
end

if game:GetService("RunService"):IsRunning() then
	return "refused: a playtest is running; run this in Edit mode"
end
local park = ServerStorage:FindFirstChild(PARK)
if park == nil then
	return "refused: ServerStorage." .. PARK .. " is missing (the parked before-copies)"
end

-- 1. pre-flight: every script must be this build's version (or already rolled back), every parked copy untouched
local plan = {}
local blocked = false
for _, entry in SCRIPTS do
	local live = find(entry.Path)
	local parked = park:FindFirstChild(entry.Name .. "_before")
	if live == nil or not live:IsA("LuaSourceContainer") then
		say("  BLOCKED " .. entry.Name .. ": not found at " .. entry.Path)
		blocked = true
	elseif parked == nil or not parked:IsA("LuaSourceContainer") or sum((parked :: any).Source) ~= entry.Before then
		say("  BLOCKED " .. entry.Name .. ": the parked copy is missing or is not the before version")
		blocked = true
	else
		local now = sum((live :: any).Source)
		if now == entry.After then
			table.insert(plan, { Entry = entry, Live = live, Parked = parked })
			say(string.format("  %s: %d (this build's) -> %d", entry.Name, now, entry.Before))
		elseif now == entry.Before then
			say(string.format("  %s: %d already the before version, left alone", entry.Name, now))
		else
			say(string.format("  BLOCKED %s: live checksum %d is neither this build's %d nor the before %d: someone edited it since", entry.Name, now, entry.After, entry.Before))
			blocked = true
		end
	end
end
if blocked then
	say("NOTHING WAS CHANGED. Set LobbyButton = false on StarterGui.UI.SettingsScreen to hide the button, and merge by hand.")
	return table.concat(report, "\n")
end

-- 2. the scripts
for _, step in plan do
	if not DRY_RUN then
		local source = (step.Parked :: any).Source :: string
		local ok, problem = pcall(function()
			ScriptEditorService:UpdateSourceAsync(step.Live, function()
				return source
			end)
		end)
		if not ok or sum((step.Live :: any).Source) ~= step.Entry.Before then
			(step.Live :: any).Source = source -- (no open editor document: the property write)
		end
		local now = sum((step.Live :: any).Source)
		say(string.format("  restored %s: %d %s%s", step.Entry.Name, now, if now == step.Entry.Before then "ok" else "MISMATCH", if ok then "" else " (" .. tostring(problem) .. ")"))
	end
end

-- 3. the template
local gui = find("StarterGui.UI.SettingsScreen")
local footer = find("StarterGui.UI.SettingsScreen.Screen.Board.Footer")
local part = if footer ~= nil then footer:FindFirstChild("Lobby") else nil
if part ~= nil then
	say("  template: Footer.Lobby removed")
	if not DRY_RUN then
		part:Destroy()
	end
else
	say("  template: no Footer.Lobby (nothing to remove)")
end
if gui ~= nil then
	say("  template: gui attributes LobbyButton (" .. tostring(gui:GetAttribute("LobbyButton")) .. ") and LobbyConfirm (" .. tostring(gui:GetAttribute("LobbyConfirm")) .. ") cleared")
	if not DRY_RUN then
		gui:SetAttribute("LobbyButton", nil)
		gui:SetAttribute("LobbyConfirm", nil)
	end
end
local parkedFooter = park:FindFirstChild("SettingsFooter_before")
if footer ~= nil and parkedFooter ~= nil then
	local names, parkedNames = {}, {}
	for _, child in footer:GetChildren() do
		if child.Name ~= "Lobby" then
			table.insert(names, child.Name)
		end
	end
	for _, child in parkedFooter:GetChildren() do
		table.insert(parkedNames, child.Name)
	end
	table.sort(names)
	table.sort(parkedNames)
	say("  template: the rest of the Footer is " .. table.concat(names, ", ") .. (if table.concat(names, ",") == table.concat(parkedNames, ",") then " (as parked)" else " (parked: " .. table.concat(parkedNames, ", ") .. ")"))
end

-- 4. the spec
local tests = find("ServerStorage.Tests.Menus")
local spec = if tests ~= nil then tests:FindFirstChild("SettingsLobby.spec") else nil
if spec ~= nil and spec:IsA("LuaSourceContainer") then
	if sum((spec :: any).Source) == SPEC_SUM then
		say("  spec: Tests.Menus.SettingsLobby.spec removed")
		if not DRY_RUN then
			spec:Destroy()
		end
	else
		say("  spec: Tests.Menus.SettingsLobby.spec was edited since (left in place; it will fail without the button)")
	end
else
	say("  spec: no Tests.Menus.SettingsLobby.spec")
end

say(if DRY_RUN then "DRY RUN done." else "Done. The parked copies stay in ServerStorage." .. PARK .. ".")
return table.concat(report, "\n")
