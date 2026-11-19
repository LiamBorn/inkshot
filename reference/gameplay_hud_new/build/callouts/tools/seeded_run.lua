-- Runs filtered specs in Edit mode, optionally with some modules loaded from this session's local files
-- (http://127.0.0.1:8866/<dir>/<file>) instead of their Studio Source: nothing in the place changes.
-- (adapted from build/crosshair/tools/seeded_run.lua) Each filter's report is POSTed to /results/<TAG>_<n>.txt and a
-- one-line summary per filter to /results/<TAG>.txt. Edit FILTERS / TAG / SEED before running.
local TAG = "baseline"
local FILTERS = { "Hud/HudRedesignCallouts", "Hud/HudPolish", "Hud/HudOverlays", "Hud/HudScreens", "Hud/DeathFlow",
	"Quests/QuestBurst", "Quests/QuestToast", "Data/KillRewards" }
local H = game:GetService("HttpService")
local DevTools = game.ServerStorage.DevTools
local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
local BASE_URL = "http://127.0.0.1:8866/"
local Screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
local SEED = {
	-- { Screens.HudCallouts, "new/HudCallouts.lua" },
}
local base = getfenv(1)
local function seed(loader, module, path)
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
task.spawn(function()
	local lines = {}
	for index, filter in FILTERS do
		local ok, report = pcall(function()
			local loader = FreshRequire.new()
			for _, item in SEED do
				seed(loader, item[1], item[2])
			end
			local summary = loader:Require(DevTools.TestRunner).RunDetailed({ Filter = filter })
			table.insert(lines, string.format("%s: passed %d failed %d skipped %d (%d ms)", filter, summary.Passed, summary.Failed, summary.Skipped, summary.DurationMs))
			return summary.Report
		end)
		if not ok then
			table.insert(lines, filter .. ": ERROR " .. tostring(report))
		end
		pcall(function()
			H:PostAsync(BASE_URL .. "results/" .. TAG .. "_" .. index .. ".txt", filter .. "\n" .. tostring(report), Enum.HttpContentType.TextPlain)
		end)
	end
	H:PostAsync(BASE_URL .. "results/" .. TAG .. ".txt", table.concat(lines, "\n"), Enum.HttpContentType.TextPlain)
end)
return "started"
