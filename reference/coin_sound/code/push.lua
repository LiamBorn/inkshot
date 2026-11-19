--!strict
-- Pushes the coin-pickup-sound sources (code/new, served on http://127.0.0.1:8827/) into the WIP place, Edit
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
	{ Target = RS.Shared.Config.AudioConfig, File = "AudioConfig.lua", Old = 2796854919, New = 1206374508 },
	{ Target = RS.Shared.Config.FXConfig, File = "FXConfig.lua", Old = 2595356846, New = 2610694578 },
	{ Target = T.AudioFX["CoinDrop.spec"], File = "CoinDrop.spec.lua", Old = 2728358273, New = 375454630 },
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
