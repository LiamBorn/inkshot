local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
for _, e in {
	{ "ServerScriptService.Server.Services.CrateService.CrateCore", 1656282736 },
	{ "ServerScriptService.Server.Services.CrateService", 903765179 },
	{ "ServerStorage.Tests.Inventory.RequestOpenCrate.spec", 349843195 },
	{ "ReplicatedStorage.Shared.Config.BotConfig", 585552970 },
	{ "ServerScriptService.Server.Bots.BotActions", 2583505220 },
	{ "ServerScriptService.Server.Bots.BotBrain", 147722990 },
	{ "ServerScriptService.Server.Services.BotService", 118444804 },
	{ "ServerStorage.Tests.Audit.Server.BotQuirks.spec", nil },
	{ "ReplicatedStorage.Shared.Config.QueueConfig", 2503762813 },
	{ "ServerScriptService.Server.Services.MatchmakingService.TeleportWatch", 3324853829 },
	{ "ServerScriptService.Server.Services.MatchmakingService.Launcher", 57581931 },
	{ "ServerScriptService.Server.Services.MatchmakingService", 3842270745 },
	{ "ServerStorage.Tests.Audit.Server.TeleportWatchAll.spec", nil },
} do
	local inst = H.resolve(e[1])
	if e[2] == nil then
		table.insert(out, (if inst == nil then "free " else "EXISTS ") .. e[1])
	elseif inst == nil then
		table.insert(out, "MISSING " .. e[1])
	else
		local s = H.sum((inst :: any).Source)
		table.insert(out, (if s == e[2] then "ok " else "DIFF ") .. e[1] .. " " .. s)
	end
end
return table.concat(out, "\n")
