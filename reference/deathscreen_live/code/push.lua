--!strict
-- Pushes the live-DeathScreen sources (code/new, served on http://127.0.0.1:8795/) into the WIP place, Edit
-- mode: for re-applying them after an InkSync / Rojo overwrite. Every new source is fetched, its checksum
-- checked and compiled first; every target's checksum must still be the baseline (no other session's edit is
-- overwritten). Nothing is written unless all checks pass. The template swap is make_live.lua (run it after).
-- Serve first: cd reference/deathscreen_live/code/new && python3 -m http.server 8795 --bind 127.0.0.1
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")

local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local BASE = "http://127.0.0.1:8795/"
local MH = game:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.UIController.MatchHud

type Job = { Target: LuaSourceContainer, File: string, Old: number, New: number }
local JOBS: { Job } = {
	{ Target = MH.Screens.SplattedScreen, File = "SplattedScreen.lua", Old = 1790327860, New = 3923430146 },
	{ Target = MH, File = "MatchHud.lua", Old = 3355425528, New = 1962660691 },
	{ Target = game.ServerStorage.Tests.Hud["SplattedScreen.spec"], File = "SplattedScreen.spec.lua", Old = 2978428458, New = 4231074381 },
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
	if current == job.New then
		table.insert(problems, job.Target:GetFullName() .. " already has the new source")
	elseif current ~= job.Old then
		table.insert(problems, string.format("%s: Studio checksum %d is not the baseline %d (someone edited it: apply code/patches instead)", job.Target:GetFullName(), current, job.Old))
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
	local after = checksum((job.Target :: any).Source)
	table.insert(done, string.format("%s %s", job.Target:GetFullName(), if after == job.New then "ok " .. after else "MISMATCH " .. after))
end
return "written:\n" .. table.concat(done, "\n")
