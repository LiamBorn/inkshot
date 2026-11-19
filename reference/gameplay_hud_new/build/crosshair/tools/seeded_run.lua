-- Runs a filtered spec in Edit mode with CrosshairConfig / CrosshairRig / CrosshairRig.spec loaded from this session's
-- local files (http://127.0.0.1:8863/after/...) instead of their Studio Source: nothing in the place changes.
-- The report is POSTed to /results/<tag>.txt. Edit FILTER / TAG / SEED before running.
local FILTER, TAG = "Hud/CrosshairRig", "rig_local"
local H = game:GetService("HttpService")
local DevTools = game.ServerStorage.DevTools
local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
local loader = FreshRequire.new()
local base = getfenv(1)
local BASE_URL = "http://127.0.0.1:8863/"
local function seed(module, path)
	local src = H:GetAsync(BASE_URL .. path .. "?t=" .. os.clock())
	local chunk = assert(loadstring(src, "=" .. module:GetFullName()))
	setfenv(chunk, setmetatable({
		script = module,
		require = function(target)
			if typeof(target) == "Instance" and target:IsA("ModuleScript") then
				return loader:Require(target)
			end
			return require(target)
		end,
	}, { __index = base }))
	loader._cache[module] = { value = chunk() }
end
local Screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
local SEED = {
	{ game.ReplicatedStorage.Shared.Config.CrosshairConfig, "after/CrosshairConfig.lua" },
	{ Screens.CrosshairRig, "after/CrosshairRig.lua" },
	{ game.ServerStorage.Tests.Hud["CrosshairRig.spec"], "after/CrosshairRig.spec.lua" },
}
task.spawn(function()
	local ok, report = pcall(function()
		for _, item in SEED do
			seed(item[1], item[2])
		end
		local summary = loader:Require(DevTools.TestRunner).RunDetailed({ Filter = FILTER })
		return string.format("passed %d failed %d skipped %d (%d ms)\n", summary.Passed, summary.Failed, summary.Skipped, summary.DurationMs) .. summary.Report
	end)
	H:PostAsync(BASE_URL .. "results/" .. TAG .. ".txt", (if ok then "" else "ERROR ") .. tostring(report), Enum.HttpContentType.TextPlain)
end)
return "started"
