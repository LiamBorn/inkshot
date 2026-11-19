--[[
	run_spec_local.lua (2026-10-11, HUD redesign, helper A1) — runs specs in Studio EDIT mode against LOCAL sources
	served from reference/hud_redesign/code/ (http://127.0.0.1:8872/), without pushing anything: a FreshRequire-style
	loader compiles every module from its current Source, except GameplayScreen (GAMEPLAY_PATH) and MatchHud.HudMotion
	(HUDMOTION_PATH), which come from the local files. Specs work on detached copies, so nothing in the place changes.
	Paste the whole file into execute_luau (Edit DataModel). Returns one summary line per spec + the failures.

	SPECS entries: { Url = "a1/specs/HudRedesignTop.spec.lua" } (a local spec; its `script` is a stand-in under
	ServerStorage.Tests.Hud) or { Path = { "Tests", "Hud", "HudScreens.spec" } } (a spec in the place).
	DRAFT_AS_LIVE = true: ScreenCloner.CloneScreen hands out StarterGui.UI.Drafts.GameplayHUDScreen_Redesign wherever a
	spec clones the live GameplayHUDScreen (what the existing specs will see after the swap).
	Used on 2026-10-11: HudRedesignTop 7/7 on the draft; HudScreens 39, HudPolish 19, HudText 7, Leaderboard 12,
	HudData 12, DeathFlow 25, TouchLayout 21, MapHint 4 all passing with A1's GameplayScreen (Redesign off).
]]
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local BASE = "http://127.0.0.1:8872/"
local GAMEPLAY_PATH = "merged/Client.Controllers.UIController.MatchHud.Screens.GameplayScreen.lua"
local HUDMOTION_PATH = "core/HudMotion.lua"
local DRAFT_AS_LIVE = false
local SPECS = {
	{ Url = "a1/specs/HudRedesignTop.spec.lua" },
	{ Url = "a2/specs/HudRedesignAim.spec.lua" },
	{ Path = { "Tests", "Hud", "HudScreens.spec" } },
	{ Path = { "Tests", "Hud", "HudPolish.spec" } },
	{ Path = { "Tests", "Hud", "HudText.spec" } },
	{ Path = { "Tests", "Hud", "DeathFlow.spec" } },
	{ Path = { "Tests", "Hud", "Leaderboard.spec" } },
}

local function fetch(path: string): string
	return HttpService:GetAsync(BASE .. path, true)
end
local gsSource = fetch(GAMEPLAY_PATH)
local hmSource = fetch(HUDMOTION_PATH)
local MatchHud = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud
local realGameplay = MatchHud.Screens.GameplayScreen
local realCloner = StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.ScreenCloner
local draft = StarterGui.UI.Drafts:FindFirstChild("GameplayHUDScreen_Redesign")
local baseEnv = getfenv(1)

local function runSpec(entry): string
	local HUDMOTION = newproxy(false)
	local cache = {}
	local load
	local function req(target)
		if target == HUDMOTION then
			return load("HudMotion")
		end
		if typeof(target) == "Instance" and target:IsA("ModuleScript") then
			if target == realGameplay then
				return load("GameplayScreen")
			end
			if target == realCloner and DRAFT_AS_LIVE and draft ~= nil then
				local cloner = load(target)
				local stand = table.clone(cloner)
				stand.CloneScreen = function(template, parent, order)
					local clone = cloner.CloneScreen(if template.Name == "GameplayHUDScreen" then draft else template, parent, order)
					clone.Name = template.Name
					return clone
				end
				cache[target] = stand
				return stand
			end
			return load(target)
		end
		return require(target)
	end
	local matchHudProxy = setmetatable({}, {
		__index = function(_, k)
			if k == "HudMotion" then
				return HUDMOTION
			elseif k == "Parent" then
				return MatchHud.Parent
			end
			return (MatchHud :: any)[k]
		end,
	})
	local screensProxy = setmetatable({}, {
		__index = function(_, k)
			return if k == "Parent" then matchHudProxy else (MatchHud.Screens :: any)[k]
		end,
	})
	local gameplayScript = setmetatable({}, {
		__index = function(_, k)
			return if k == "Parent" then screensProxy else (realGameplay :: any)[k]
		end,
	})
	load = function(key)
		local cached = cache[key]
		if cached ~= nil then
			return cached
		end
		local source, scriptValue, name
		if key == "GameplayScreen" then
			source, scriptValue, name = gsSource, gameplayScript, "GameplayScreen(local)"
		elseif key == "HudMotion" then
			source, scriptValue, name = hmSource, { Parent = MatchHud }, "HudMotion(local)"
		else
			source, scriptValue, name = key.Source, key, key:GetFullName()
		end
		local chunk, err = loadstring(source, "=" .. name)
		if not chunk then
			error("compile " .. name .. ": " .. tostring(err), 0)
		end
		setfenv(chunk, setmetatable({ script = scriptValue, require = req }, { __index = baseEnv }))
		local ok, result = xpcall(chunk, debug.traceback)
		if not ok then
			error("run " .. name .. ": " .. tostring(result), 0)
		end
		cache[key] = result
		return result
	end
	local source, specScript, label
	if entry.Url ~= nil then
		source = string.gsub(fetch(entry.Url), "require%(MatchHudFolder%.HudMotion%)", "require(__HUDMOTION)")
		specScript = { Parent = { Parent = { Parent = ServerStorage }, Name = "Hud" }, Name = "LocalSpec" }
		label = entry.Url
	else
		local node: Instance = ServerStorage
		for _, name in entry.Path do
			node = (node :: any):FindFirstChild(name)
			if node == nil then
				return "missing " .. table.concat(entry.Path, ".")
			end
		end
		source = string.gsub((node :: any).Source, "require%(MatchHudFolder%.HudMotion%)", "require(__HUDMOTION)")
		specScript = node
		label = node.Name
	end
	local chunk, err = loadstring(source, "=" .. label)
	if not chunk then
		return label .. ": compile " .. tostring(err)
	end
	setfenv(chunk, setmetatable({ script = specScript, require = req, __HUDMOTION = HUDMOTION }, { __index = baseEnv }))
	local okSpec, specFn = xpcall(chunk, debug.traceback)
	if not okSpec then
		return label .. ": load " .. string.sub(tostring(specFn), 1, 600)
	end
	local TestKit = load(ServerStorage.DevTools.TestKit)
	local cases = TestKit.collect(specFn)
	local lines, passed, failed, skipped = {}, 0, 0, 0
	for _, case in cases do
		if case.Skipped then
			skipped += 1
			table.insert(lines, "  SKIP " .. case.Name)
			continue
		end
		local ok, failure = true, nil
		for _, hook in case.Before or {} do
			local hookOk, hookErr = xpcall(hook, debug.traceback)
			if not hookOk then
				ok, failure = false, hookErr
			end
		end
		if ok then
			ok, failure = xpcall(case.Body, debug.traceback)
		end
		for _, hook in case.After or {} do
			local hookOk, hookErr = xpcall(hook, debug.traceback)
			if not hookOk and ok then
				ok, failure = false, hookErr
			end
		end
		if ok then
			passed += 1
		else
			failed += 1
			table.insert(lines, "  FAIL " .. case.Name .. "\n      " .. string.sub(tostring(failure), 1, 600))
		end
	end
	return string.format("%s: passed %d, failed %d, skipped %d", label, passed, failed, skipped)
		.. (if #lines > 0 then "\n" .. table.concat(lines, "\n") else "")
end

local out = {}
for _, entry in SPECS do
	local ok, result = pcall(runSpec, entry)
	table.insert(out, if ok then result else ("ERROR: " .. tostring(result)))
end
return table.concat(out, "\n")
