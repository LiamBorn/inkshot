--!strict
-- Pushes the Gameplay Polishing sources (code/new, served on http://127.0.0.1:8796/) into the WIP place, Edit
-- mode. Every new source is fetched, its checksum checked and compiled first; every existing target's
-- checksum must still be the baseline (no other session's edit is overwritten). Nothing is written unless all
-- checks pass. New modules: Screens.HudCallouts, Screens.EnemyBars, Models.KillFeats (the HudPolish spec is
-- created separately: ServerStorage.Tests refuses new instances from here).
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")

local function checksum(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local BASE = "http://127.0.0.1:8796/"
local SPS = game:GetService("StarterPlayer").StarterPlayerScripts
local C = SPS.Client.Controllers
local MH = C.UIController.MatchHud

type Job = { Target: Instance?, Parent: Instance?, Name: string?, File: string, Old: number?, New: number }
local JOBS: { Job } = {
	{ Parent = MH.Models, Name = "KillFeats", File = "KillFeats.lua", New = 2407579280 },
	{ Parent = MH.Screens, Name = "HudCallouts", File = "HudCallouts.lua", New = 742340411 },
	{ Parent = MH.Screens, Name = "EnemyBars", File = "EnemyBars.lua", New = 2605839286 },
	{ Target = MH.Store, File = "Store.lua", Old = 3848997976, New = 544883104 },
	{ Target = MH.Screens.DamageArcs, File = "DamageArcs.lua", Old = 3913441635, New = 3037827662 },
	{ Target = MH.Screens.GameplayScreen, File = "GameplayScreen.lua", Old = 3912324827, New = 588496103 },
	{ Target = MH, File = "MatchHud.lua", Old = 3012679288, New = 3355425528 },
	{ Target = MH.Preview, File = "Preview.lua", Old = 3211479904, New = 1462228349 },
	{ Target = C.UIController, File = "UIController.lua", Old = 703686011, New = 3653609899 },
	{ Target = C.MobileController, File = "MobileController.lua", Old = 3463669657, New = 2602499880 },
	{ Target = C.MobileController.TouchLayout, File = "TouchLayout.lua", Old = 2815731644, New = 2787617108 },
	{ Target = C.MapController, File = "MapController.lua", Old = 1060101465, New = 3447942516 },
	{ Target = game.ServerStorage.Tests.CrossPlatform["TouchLayout.spec"], File = "TouchLayout.spec.lua", Old = 1498155421, New = 2857269343 },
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
	local target = job.Target
	if target ~= nil then
		local current = (target :: any).Source :: string
		if checksum(current) ~= job.Old then
			table.insert(problems, string.format("%s: Studio checksum %d is not the baseline %d (someone edited it)", target:GetFullName(), checksum(current), job.Old :: number))
		end
	else
		local parent = job.Parent :: Instance
		if parent:FindFirstChild(job.Name :: string) ~= nil then
			table.insert(problems, parent:GetFullName() .. "." .. (job.Name :: string) .. " already exists")
		end
	end
end
if #problems > 0 then
	return "NOTHING WRITTEN:\n" .. table.concat(problems, "\n")
end

local done: { string } = {}
for _, job in JOBS do
	local body = sources[job.File]
	local target = job.Target
	if target == nil then
		local module = Instance.new("ModuleScript")
		module.Name = job.Name :: string
		module.Parent = job.Parent
		target = module
	end
	SES:UpdateSourceAsync(target :: LuaSourceContainer, function()
		return body
	end)
	local after = checksum((target :: any).Source)
	table.insert(done, string.format("%s %s", (target :: Instance):GetFullName(), if after == job.New then "ok " .. after else "MISMATCH " .. after))
end
return "written:\n" .. table.concat(done, "\n")
