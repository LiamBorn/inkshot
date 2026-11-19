local SS = game:GetService("ServerStorage")
local holder = SS.DevTools
local function resolve(path)
	local segs = string.split(path, ".")
	local cur = game
	local i = 1
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then found = child; i = j + 1; break end
		end
		if found == nil then return nil end
		cur = found
	end
	return cur
end
local out = {}
for _, path in {
	"ServerScriptService.Server.Bots.BotIdentity",
	"ServerScriptService.Server.Bots.BotNames",
	"ServerScriptService.Server.Bots.BotUse",
	"ServerScriptService.Server.Bots.BotWeapon",
	"ServerScriptService.Server.Bots.UtilityAI",
	"ServerScriptService.Server.Modes.CaptureTheFlagMode",
	"ServerScriptService.Server.Modes.DuelMode",
	"ServerScriptService.Server.Modes.FreeForAllMode",
	"ServerScriptService.Server.Modes.GunGameMode",
	"ServerScriptService.Server.Modes.GunGameMode.GunGameConfig",
	"ServerScriptService.Server.Modes.TeamDeathmatchMode",
	"ServerScriptService.Server.Modes.TurfWarMode",
	"ServerScriptService.Server.Services.DataService.ProfileSchema",
	"ServerScriptService.Server.Services.MissionsService.MissionsCore",
	"ServerScriptService.Server.Services.MissionsService.MissionsDraw",
	"ServerScriptService.Server.Services.MissionsService.MissionsRules",
	"ServerScriptService.Server.Services.MissionsService.MissionsStore",
	"ServerScriptService.Server.Services.ModeService.Awards",
	"ServerScriptService.Server.Services.ObjectiveService",
	"ServerScriptService.Server.Services.ObjectiveService.FlagConfig",
	"ServerScriptService.Server.Services.ObjectiveService.FlagRules",
	"ServerScriptService.Server.Services.ObjectiveService.FlagSetup",
	"ServerScriptService.Server.Services.ObjectiveService.FlagVisual",
	"ServerScriptService.Server.Services.ObjectiveService.Participants",
	"ServerScriptService.Server.Services.RankedService",
	"ServerScriptService.Server.Services.RankedService.Glicko2",
	"ServerScriptService.Server.Services.RankedService.PartyRules",
	"ServerScriptService.Server.Services.RankedService.Penalty",
	"ServerScriptService.Server.Services.RankedService.Placement",
	"ServerScriptService.Server.Services.RankedService.RankedFormer",
	"ServerScriptService.Server.Services.RankedService.RankedRecord",
	"ServerScriptService.Server.Services.RankedService.ResultResolver",
	"ServerScriptService.Server.Services.RankedService.Search",
	"ServerScriptService.Server.Services.RankedService.Season",
	"ServerScriptService.Server.Services.RankedService.TeamRating",
	"ServerScriptService.Server.Services.RotationService.MapSupport",
	"ServerStorage.DevTools.MapBuilders.MapCheck",
	"ServerStorage.DevTools.MapBuilders.SpecArena",
	"ServerStorage.DevTools.MapBuilders.StarterArena",
	"ServerStorage.DevTools.MapBuilders.TidewaterPlaza",
	"ServerStorage.DevTools.MapReachability",
	"ServerStorage.DevTools.MapValidator",
	"ServerStorage.DevTools.MapValidator.BaseFieldRules",
	"ServerStorage.DevTools.MapValidator.Context",
	"ServerStorage.DevTools.MapValidator.GeometryRules",
	"ServerStorage.DevTools.MapValidator.GrateRules",
	"ServerStorage.DevTools.MapValidator.PaintRules",
	"ServerStorage.DevTools.MapValidator.SpawnRules",
	"ServerStorage.DevTools.MapValidator.StructureRules",
	"ServerStorage.DevTools.MapValidator.SymmetryRules",
	"ServerStorage.DevTools.MapValidator.VolumeRules",
	"ServerStorage.DevTools.Perf.StressBots",
	"ServerStorage.Tests.Audit.Server.CodesAndAutoPay.spec",
	"ServerStorage.Tests.Audit.Server.LowsData.spec",
	"ServerStorage.Tests.Audit.Server.ServerOnlyMoves.spec",
	"ServerStorage.Tests.Bots.BotBrainTactics.spec",
	"ServerStorage.Tests.Bots.BotWeapon.spec",
	"ServerStorage.Tests.Bots.UtilityAI.spec",
	"ServerStorage.Tests.Grates.GrateMaps.spec",
	"ServerStorage.Tests.Identity.BotNames.spec",
	"ServerStorage.Tests.Maps.BaseFields.spec",
	"ServerStorage.Tests.Maps.MapValidator.spec",
	"ServerStorage.Tests.Maps.StarterArenas.spec",
	"ServerStorage.Tests.Maps.TidewaterPlaza.spec",
	"ServerStorage.Tests.Match.FlagBases.spec",
	"ServerStorage.Tests.MatchEnd.Top3Spots.spec",
	"ServerStorage.Tests.Missions.MissionsRules.spec",
	"ServerStorage.Tests.Missions.MissionsService.spec",
	"ServerStorage.Tests.Modes.CaptureTheFlag.CaptureTheFlagMatchFlow.spec",
	"ServerStorage.Tests.Modes.CaptureTheFlag.Integration.CaptureTheFlagLive.spec",
	"ServerStorage.Tests.Modes.GunGame.GunGameMatchFlow.spec",
	"ServerStorage.Tests.Modes.GunGame.GunGameRules.spec",
	"ServerStorage.Tests.Modes.GunGame.Integration.GunGameLive.spec",
	"ServerStorage.Tests.Movement.LagStalls.spec",
	"ServerStorage.Tests.Objectives.FlagRules.spec",
	"ServerStorage.Tests.Objectives.FlagSetup.spec",
	"ServerStorage.Tests.Paint.TidewaterPlaza.spec",
	"ServerStorage.Tests.QA.Regression.DodgeRollReequip.spec",
	"ServerStorage.Tests.QA.Scenario.ModeEdges.spec",
	"ServerStorage.Tests.Ranked.Glicko2.spec",
	"ServerStorage.Tests.Ranked.Placement.spec",
	"ServerStorage.Tests.Ranked.QueueRules.spec",
	"ServerStorage.Tests.Ranked.RankedFormer.spec",
	"ServerStorage.Tests.Ranked.TeamRating.spec",
	"ServerStorage.Tests.Weapons.Archetypes.ArchetypeConfig.spec",
	"ServerStorage.Tests.Weapons.Archetypes.Integration.ArchetypesLive.spec",
	"ServerStorage.Tests.Weapons.Integration.ArsenalLive.spec",
	"ServerStorage.Tests.Weapons.Playtest.RangeProbe.spec",
	"ServerStorage.Tests.Weapons.WeaponRange.spec",
} do
	local inst = resolve(path)
	if inst == nil then
		table.insert(out, "MISSING " .. path)
	else
		local f, err = loadstring(inst.Source)
		if not f then table.insert(out, "SYNTAX " .. path .. " " .. tostring(err)) end
	end
end
holder:SetAttribute("AuditServer37Run", "started")
task.spawn(function()
	task.wait()
	local filters = {
		"Audit/Server/ServerOnlyMoves",
		"Maps/",
		"Objectives/",
		"Ranked/",
		"Missions/",
		"Modes/GunGame",
		"Modes/CaptureTheFlag",
		"Identity/BotNames",
		"Bots/BotWeapon",
		"Bots/UtilityAI",
		"Bots/BotBrainTactics",
		"Weapons/WeaponRange",
		"Weapons/Archetypes/ArchetypeConfig",
		"Match/FlagBases",
		"Movement/LagStalls",
		"Grates/GrateMaps",
		"MatchEnd/Top3Spots",
		"Paint/TidewaterPlaza",
		"QA/Scenario/ModeEdges",
		"Data/ProfileSchema",
		"Data/Migrations",
		"Audit/Server/CodesAndAutoPay",
		"Audit/Server/LowsData",
		"Audit/Server/ServerOnly",
		"Audit/Server/Modular",
		"Match/ModeRegistry",
		"Audit/Lobby/LaunchCheck",
	}
	local lines = {}
	local totalP, totalF, totalS = 0, 0, 0
	for i, filter in filters do
		holder:SetAttribute("AuditServer37Run", string.format("running %d/%d %s", i, #filters, filter))
		local ok, r = pcall(function()
			local F = loadstring(SS.DevTools.FreshRequire.Source)()
			return F.new():Require(SS.DevTools.TestRunner).RunDetailed({ Filter = filter })
		end)
		if not ok then
			table.insert(lines, filter .. ": ERROR " .. string.sub(tostring(r), 1, 400))
		elseif type(r) ~= "table" then
			table.insert(lines, filter .. ": result " .. typeof(r))
		else
			local p = r.Passed or r.passed
			local f = r.Failed or r.failed
			local s = r.Skipped or r.skipped
			if type(p) == "number" then totalP += p end
			if type(f) == "number" then totalF += f end
			if type(s) == "number" then totalS += s end
			local line = string.format("%s: %s/%s skip %s", filter, tostring(p), tostring(f), tostring(s))
			local fails = r.Failures or r.failures
			if type(fails) == "table" then
				for n, fail in fails do
					if n > 6 then line ..= " ..." break end
					local name = if type(fail) == "table" then (fail.Name or fail.FullName or fail.Test or "?") else tostring(fail)
					local msg = if type(fail) == "table" then (fail.Error or fail.Message or fail.Reason or "") else ""
					line ..= "\n    FAIL " .. tostring(name) .. ": " .. string.sub(tostring(msg), 1, 300)
				end
			end
			table.insert(lines, line)
		end
	end
	holder:SetAttribute("AuditServer37Result", string.format("TOTAL %d/%d skip %d\n", totalP, totalF, totalS) .. table.concat(lines, "\n"))
	holder:SetAttribute("AuditServer37Run", "done " .. totalP .. "/" .. totalF)
end)
return "compile: " .. (if #out == 0 then "all ok" else table.concat(out, "\n"))
