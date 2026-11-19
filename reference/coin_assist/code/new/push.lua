--!strict
-- Pushes the coin-assist / coin-splat sources (code/new, served on http://127.0.0.1:8827/) into the WIP place, Edit
-- mode. Every source is fetched, checksum-checked and compiled first; every target's Studio checksum must still be
-- the baseline (no other session's edit is overwritten). Nothing is written unless all checks pass.
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")

local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local BASE = "http://127.0.0.1:8827/"
local C = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers
local RS = game:GetService("ReplicatedStorage")
local T = game:GetService("ServerStorage").Tests

type Job = { Target: Instance, File: string, Old: number, New: number }
local JOBS: { Job } = {
	{ Target = RS.Shared.Config.ProgressionConfig, File = "ProgressionConfig.lua", Old = 3494374196, New = 70132331 },
	{ Target = RS.Shared.Modes.KillRewards, File = "KillRewards.lua", Old = 701702982, New = 212662395 },
	{ Target = T.Data["KillRewards.spec"], File = "KillRewards.spec.lua", Old = 857599665, New = 3965269499 },
	{ Target = C.UIController.MatchHud.Screens.CombatTextScreen, File = "CombatTextScreen.lua", Old = 4112358020, New = 2388117943 },
	{ Target = C.UIController.MatchHud, File = "MatchHud.lua", Old = 1406114322, New = 1306480297 },
	{ Target = T.Hud["HudScreens.spec"], File = "HudScreens.spec.lua", Old = 2528646201, New = 564320764 },
	{ Target = C.FXController, File = "FXController.lua", Old = 2520528568, New = 3948215672 },
	{ Target = C.FXController.CoinDrop, File = "CoinDrop.lua", Old = 924832543, New = 2648657910 },
	{ Target = RS.Shared.Config.FXConfig, File = "FXConfig.lua", Old = 3187577158, New = 1158884051 },
	{ Target = T.AudioFX["CoinDrop.spec"], File = "CoinDrop.spec.lua", Old = 1997165089, New = 3770457352 },
}

local sources: { [string]: string } = {}
local problems: { string } = {}
for _, job in JOBS do
	local ok, body = pcall(Http.GetAsync, Http, BASE .. job.File, true)
	if not ok then
		table.insert(problems, job.File .. ": fetch failed " .. tostring(body))
		continue
	end
	if checksum(body) ~= job.New then
		table.insert(problems, string.format("%s: fetched checksum %d, expected %d", job.File, checksum(body), job.New))
		continue
	end
	local compiled, err = loadstring(body)
	if compiled == nil then
		table.insert(problems, job.File .. ": does not compile: " .. tostring(err))
		continue
	end
	sources[job.File] = body
	local current = checksum((job.Target :: any).Source)
	if current ~= job.Old then
		table.insert(problems, string.format("%s: Studio checksum %d is not the baseline %d", job.Target:GetFullName(), current, job.Old))
	end
end
if #problems > 0 then
	return "NOTHING WRITTEN:\n" .. table.concat(problems, "\n")
end
local done: { string } = {}
for _, job in JOBS do
	local body = sources[job.File]
	SES:UpdateSourceAsync(job.Target, function()
		return body
	end)
	table.insert(done, string.format("%s -> %d", job.Target:GetFullName(), checksum((job.Target :: any).Source)))
end
return table.concat(done, "\n")
