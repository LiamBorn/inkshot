-- Live leaderboard (2026-10-10): pushes the scripts in checksums.json from 127.0.0.1:8854/code. Every existing script
-- must still be at its "before" (or "after") checksum, else nothing is written; every source must compile. Creates
-- MatchHud.Screens.LeaderboardScreen (ModuleScript). Leaderboard.spec is created separately (multi_edit: the MCP
-- sandbox can't parent into ServerStorage.Tests).
local HttpService = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local BASE = "http://127.0.0.1:8854/code/"
local SUMS = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "checksums.json", true))
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local MH = C.UIController.MatchHud
local RS = game.ReplicatedStorage.Shared
local T = game.ServerStorage.Tests
local TARGETS: { [string]: Instance? } = {
	MatchHud = MH,
	GameplayScreen = MH.Screens.GameplayScreen,
	KeyHints = MH.KeyHints,
	InputConfig = RS.Config.InputConfig,
	Keys = RS.Types.Keys,
	ScreenPolicy = C.UiScreens.ScreenPolicy,
	["UiScreens.spec"] = T.UIKit["UiScreens.spec"],
	["Contracts.spec"] = T.UIKit["Contracts.spec"],
	["UiTemplatesLive.spec"] = T.UIKit.Integration["UiTemplatesLive.spec"],
	["DeathFlow.spec"] = T.Hud["DeathFlow.spec"],
	["HudPolish.spec"] = T.Hud["HudPolish.spec"],
	["HudScreens.spec"] = T.Hud["HudScreens.spec"],
	["InputProcessor.spec"] = T.InputCamera["InputProcessor.spec"],
	["TouchParity.spec"] = T.CrossPlatform["TouchParity.spec"],
	LeaderboardScreen = MH.Screens:FindFirstChild("LeaderboardScreen"),
}

local function checksum(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 4294967296
	end
	return h
end

local sources = {}
for name, entry in SUMS do
	if name ~= "Leaderboard.spec" then
		local target = TARGETS[name]
		if entry.before ~= nil then
			assert(target ~= nil, name .. ": no target")
			local current = checksum((target :: any).Source)
			if current ~= entry.before and current ~= entry.after then
				error(string.format("%s changed in Studio (%d, expected %d): nothing pushed", (target :: Instance):GetFullName(), current, entry.before))
			end
		elseif target ~= nil then
			local current = checksum((target :: any).Source)
			if current ~= entry.after then
				error(name .. " already exists with another source: nothing pushed")
			end
		end
		local source = HttpService:GetAsync(BASE .. entry.file, true)
		assert(checksum(source) == entry.after, name .. ": the served file is not the expected one")
		local ok, err = loadstring(source)
		assert(ok, name .. " does not compile: " .. tostring(err))
		sources[name] = source
	end
end
local out = {}
for name, source in sources do
	local target = TARGETS[name]
	if target == nil then
		local module = Instance.new("ModuleScript")
		module.Name = name
		module.Parent = MH.Screens
		target = module
	end
	if checksum((target :: any).Source) ~= SUMS[name].after then
		SES:UpdateSourceAsync(target :: any, function()
			return source
		end)
	end
	table.insert(out, string.format("%s %d", (target :: Instance):GetFullName(), checksum((target :: any).Source)))
end
table.sort(out)
return table.concat(out, "\n")
