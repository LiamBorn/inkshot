local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
for _, e in {
	{ "ServerScriptService.Server.Services.AvatarService", 2838181057, "R6A" },
	{ "ServerScriptService.Server.Services.AvatarService.AvatarPool", 941170802, "R6A" },
	{ "ServerScriptService.Server.Services.AvatarService.TemplateBuilder", 1174263028, "R6A" },
	{ "ServerScriptService.Server.Services.AvatarService.AssetVetting", 236673353, "R6A" },
	{ "ServerScriptService.Server.Services.StoreService", 429278419, "R6A" },
	{ "ServerScriptService.Server.Services.DataService", 178972332, "R6A" },
	{ "ServerScriptService.Server.Services.DataService.ProfileSchema", 1991424106, "R6A" },
	{ "ServerScriptService.Server.Services.CrateService", 2091525502, "R6A" },
	{ "ServerScriptService.Server.Services.AdminService.Commands.resetdata", 1300992856, "R6A" },
	{ "ReplicatedStorage.Shared.Config.CrateConfig", 633672226, "R6A" },
	{ "ReplicatedStorage.Shared.Config.ShopCatalog", 3409985849, "R6A" },
	{ "ServerScriptService.Server.Services.SecurityService.ValidationConfig", 2555863884, "R6B" },
	{ "ServerStorage.Tests.Audit.Server.ProjectileCap.spec", nil, "R6B" },
	{ "ServerScriptService.Server.Services.ProjectileService", 865124768, "R6B" },
	{ "ServerScriptService.Server.Services.SuperJumpService.SuperJumpModel", 2107395774, "R6C" },
	{ "ServerStorage.Tests.Audit.Server.SuperJumpCooldown.spec", nil, "R6C" },
	{ "ReplicatedStorage.Shared.Config.MatchConfig", 1667121803, "R6D" },
	{ "ServerStorage.Tests.Audit.Server.QuitResults.spec", nil, "R6D" },
	{ "ServerScriptService.Server.Services.MatchService.MatchMachine", 3537311669, "R6D" },
	{ "ServerScriptService.Server.Services.DamageService.DamageModel", 637474744, "R6E" },
	{ "ServerStorage.Tests.Audit.Server.LeaveKillCredit.spec", nil, "R6E" },
	{ "ReplicatedStorage.Shared.Config.MissionsConfig", 1490306824, "R6F" },
	{ "ServerStorage.Tests.Audit.Server.SeasonTiers.spec", nil, "R6F" },
	{ "ServerScriptService.Server.Services.MissionsService.MissionsCore", 79944721, "R6F" },
	{ "ServerScriptService.Server.Services.SecurityService.SecurityConfig", 3778025639, "R6G" },
	{ "ServerStorage.Tests.Audit.Server.KickRecord.spec", nil, "R6G" },
	{ "ServerScriptService.Server.Services.SecurityService", 565121721, "R6G" },
	{ "ServerStorage.Tests.Audit.Server.SettleAtShutdown.spec", nil, "R6H" },
	{ "ServerScriptService.Server.Services.MatchService", 1119049915, "R6H" },
	{ "ServerScriptService.Server.ShutdownChain", 1017060289, "R6H" },
} do
	local inst = H.resolve(e[1])
	if e[2] == nil then
		table.insert(out, (if inst == nil then "free " else "EXISTS ") .. e[3] .. " " .. e[1])
	elseif inst == nil then
		table.insert(out, "MISSING " .. e[3] .. " " .. e[1])
	else
		local s = H.sum((inst :: any).Source)
		table.insert(out, (if s == e[2] then "ok " else "DIFF ") .. e[3] .. " " .. e[1] .. " " .. s .. (if s == e[2] then "" else " want " .. e[2]))
	end
end
return table.concat(out, "\n")
