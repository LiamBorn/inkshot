--[[
	Respawn grace (2026-10-11): re-apply or roll back this change's exact-text edits in the WIP place (Edit mode,
	execute_luau). Serve this folder first:  cd reference/respawn_grace/code && python3 -m http.server 8863
	Set MODE to "apply" (after an InkSync / Rojo overwrite) or "rollback". Every edit of a script must match exactly
	once in the LIVE source or that script is left untouched and reported, so other sessions' edits are never lost.
	The two new specs are separate: rollback deletes them, apply pushes after/<name> (see CHANGES.md).
]]

local MODE = "rollback" -- "apply" | "rollback"
local BASE = "http://127.0.0.1:8863/edits/"

local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local SP = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local SSS = game.ServerScriptService.Server
local T = game.ServerStorage.Tests

local TARGETS: { [string]: Instance } = {
	PlayerConfig = game.ReplicatedStorage.Shared.Config.PlayerConfig,
	Keys = game.ReplicatedStorage.Shared.Types.Keys,
	RespawnService = SSS.Services.RespawnService,
	RespawnModel = SSS.Services.RespawnService.RespawnModel,
	Adapter = SSS.Services.RespawnService.Adapter,
	MatchService = SSS.Services.MatchService,
	RespawnNowRules = SSS.Services.MatchService.RespawnNowRules,
	TeamDeathmatchMode = SSS.Modes.TeamDeathmatchMode,
	CaptureTheFlagMode = SSS.Modes.CaptureTheFlagMode,
	MatchHud = SP.UIController.MatchHud,
	["MatchHud.Store"] = SP.UIController.MatchHud.Store,
	["MatchHud.Preview"] = SP.UIController.MatchHud.Preview,
	RespawnFlow = SP.UIController.MatchHud.RespawnFlow,
	SplattedScreen = SP.UIController.MatchHud.Screens.SplattedScreen,
	StageMapScreen = SP.UIController.MatchHud.Screens.StageMapScreen,
	AudioController = SP.AudioController,
	["Match.RespawnNow.spec"] = T.Match["RespawnNow.spec"],
	["Hud.SplattedScreen.spec"] = T.Hud["SplattedScreen.spec"],
	["Menus.Integration.QuitMatchLive.spec"] = T.Menus.Integration["QuitMatchLive.spec"],
}

local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local report = {}
for name, target in TARGETS do
	local edits = Http:JSONDecode(Http:GetAsync(BASE .. name .. "." .. MODE .. ".json"))
	local src = (target :: any).Source :: string
	local before = checksum(src)
	local problem: string? = nil
	for i, e in edits do
		local s, f = string.find(src, e.old, 1, true)
		if s == nil then
			problem = "edit " .. i .. " not found"
			break
		end
		if string.find(src, e.old, (f :: number) + 1, true) then
			problem = "edit " .. i .. " not unique"
			break
		end
		src = string.sub(src, 1, s - 1) .. e.new .. string.sub(src, (f :: number) + 1)
	end
	if problem ~= nil then
		table.insert(report, name .. ": SKIPPED (" .. problem .. ")")
	else
		SES:UpdateSourceAsync(target :: any, function()
			return src
		end)
		table.insert(report, string.format("%s: %d edits, %d -> %d", name, #edits, before, checksum((target :: any).Source)))
	end
end
if MODE == "rollback" then
	for _, path in { { "Damage", "RespawnGrace.spec" }, { "Hud", "RespawnGrace.spec" } } do
		local spec = T[path[1]]:FindFirstChild(path[2])
		if spec ~= nil then
			spec:Destroy()
			table.insert(report, "deleted Tests." .. path[1] .. "." .. path[2])
		end
	end
end
table.sort(report)
return table.concat(report, "\n")
