--!nocheck
--[[
	harness.lua (2026-10-11, HUD redesign, lane A2) — runs code/a2/specs/HudRedesignAim.spec.lua against the LOCAL
	code/a2/new/…GameplayScreen.lua and code/core/HudMotion.lua before they are pushed (Edit mode, read only: modules
	are compiled from their sources through ServerStorage.DevTools.FreshRequire; the specs' copies are detached, the
	one drawn check mounts a non-archivable copy in CoreGui and destroys it).

		local run = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8872/a2/harness.lua", true))()
		return run("http://127.0.0.1:8872/")              -- the A2 copy; run(base, "merged/…GameplayScreen.lua") for another
]]

local HttpService = game:GetService("HttpService")

return function(base: string, gameplayPath: string?, specPath: string?): string
	local function get(path: string): string
		return HttpService:GetAsync(base .. path, true)
	end
	local F = loadstring(game:GetService("ServerStorage").DevTools.FreshRequire.Source)()
	local loader = F.new()
	local Controllers = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers
	local MatchHud = Controllers.UIController.MatchHud
	local Screens = MatchHud.Screens
	local realGameplay = Screens.GameplayScreen
	local baseEnv = getfenv(1)
	local SENTINEL = { IsA = function(_, class)
		return class == "ModuleScript"
	end }
	local loaded: { [any]: any } = {}

	local function makeRequire()
		return function(target)
			if target == SENTINEL then
				return loaded.HudMotion
			elseif target == realGameplay and loaded.Gameplay ~= nil then
				return loaded.Gameplay
			elseif typeof(target) == "Instance" and target:IsA("ModuleScript") then
				return loader:Require(target)
			end
			return require(target)
		end
	end
	local function run(source: string, name: string, scriptProxy: any, extra: { [string]: any }?)
		local chunk, err = loadstring(source, "=" .. name)
		assert(chunk, err)
		local env = { script = scriptProxy, require = makeRequire() }
		for k, v in extra or {} do
			env[k] = v
		end
		setfenv(chunk, setmetatable(env, { __index = baseEnv }))
		return chunk()
	end
	-- proxies: Screens.GameplayScreen sees MatchHud.HudMotion (not in the place yet) as the local core module
	local matchHudProxy = setmetatable({}, {
		__index = function(_, key)
			if key == "HudMotion" then
				return SENTINEL
			elseif key == "Parent" then
				return MatchHud.Parent
			end
			return MatchHud:FindFirstChild(key) or MatchHud[key]
		end,
	})
	local screensProxy = setmetatable({}, {
		__index = function(_, key)
			if key == "Parent" then
				return matchHudProxy
			end
			return Screens:FindFirstChild(key) or Screens[key]
		end,
	})
	loaded.HudMotion = run(get("core/HudMotion.lua"), "HudMotion", { Parent = MatchHud })
	loaded.Gameplay = run(
		get(gameplayPath or "a2/new/Client.Controllers.UIController.MatchHud.Screens.GameplayScreen.lua"),
		"GameplayScreen(local)",
		{ Parent = screensProxy }
	)
	local specSource = get(specPath or "a2/specs/HudRedesignAim.spec.lua")
	specSource = string.gsub(specSource, 'MatchHudFolder:FindFirstChild%("HudMotion"%)', "__HUDMOTION")
	local testsHud = game:GetService("ServerStorage").Tests.Hud
	local spec = run(specSource, "HudRedesignAim.spec(local)", { Parent = testsHud }, { __HUDMOTION = SENTINEL })
	local TestKit = loader:Require(game:GetService("ServerStorage").DevTools.TestKit)
	local cases = TestKit.collect(spec)
	local lines, passed, failed, skipped = {}, 0, 0, 0
	for _, case in cases do
		if case.Skipped then
			skipped += 1
			table.insert(lines, "SKIP " .. case.Name)
			continue
		end
		local ok, err = pcall(function()
			for _, hook in case.Before do
				hook()
			end
			case.Body()
		end)
		for _, hook in case.After do
			pcall(hook)
		end
		if ok then
			passed += 1
			table.insert(lines, "ok   " .. case.Name)
		else
			failed += 1
			table.insert(lines, "FAIL " .. case.Name .. "\n     " .. tostring(err))
		end
	end
	table.insert(lines, string.format("%d passed, %d failed, %d skipped", passed, failed, skipped))
	return table.concat(lines, "\n")
end
