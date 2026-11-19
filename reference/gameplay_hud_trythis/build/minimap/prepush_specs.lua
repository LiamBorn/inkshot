-- Edit-mode pre-push check (no push): runs code/specs/MinimapRound.spec.lua against code/MinimapView.lua, both fetched
-- from the build server. The spec runs with `script` = an existing Tests.Hud spec (so its relative requires resolve as
-- they will once pushed) and `require` = FreshRequire, except MapController.MinimapView, which is the build copy.
local Http = game:GetService("HttpService")
local folder = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = FreshRequire.new()

local viewSrc = Http:GetAsync("http://127.0.0.1:8868/code/MinimapView.lua?t=" .. os.clock(), true)
local viewFn, viewErr = loadstring(viewSrc, "=MinimapView(build)")
if viewFn == nil then
	return "MinimapView COMPILE ERROR " .. tostring(viewErr)
end
setfenv(viewFn, setmetatable({ script = folder.MinimapView, require = function(m: any): any
	return loader:Require(m)
end }, { __index = getfenv() }))
local BuildView = viewFn()

local specSrc = Http:GetAsync("http://127.0.0.1:8868/code/specs/MinimapRound.spec.lua?t=" .. os.clock(), true)
local specFn, specErr = loadstring(specSrc, "=MinimapRound.spec(build)")
if specFn == nil then
	return "spec COMPILE ERROR " .. tostring(specErr)
end
local anchor = game.ServerStorage.Tests.Hud:FindFirstChild("HudPolish.spec")
setfenv(specFn, setmetatable({ script = anchor, require = function(m: any): any
	if m == folder.MinimapView then
		return BuildView
	end
	return loader:Require(m)
end }, { __index = getfenv() }))
local spec = specFn()
local TestKit = loader:Require(game.ServerStorage.DevTools.TestKit)
local cases = TestKit.collect(spec)
local passed, failed, lines = 0, 0, {}
for _, case in cases do
	local ok, problem = pcall(function()
		for _, hook in case.Before do
			hook()
		end
		case.Body()
		for _, hook in case.After do
			hook()
		end
	end)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(lines, "FAIL " .. case.Name .. "\n    " .. string.sub(tostring(problem), 1, 500))
	end
end
return string.format("%d passed, %d failed of %d\n%s", passed, failed, #cases, table.concat(lines, "\n"))
