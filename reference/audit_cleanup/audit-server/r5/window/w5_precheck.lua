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
local function sum(s)
	local h = 0
	for k = 1, #s do h = (h * 31 + string.byte(s, k)) % 4294967296 end
	return h
end
local out, bad = {}, 0
local expect = {
	{ "ReplicatedStorage.Shared.Config.RankedConfig", 10355, 3419598432 },
	{ "ReplicatedStorage.Shared.Config.QueueConfig", 29559, 2743267598 },
	{ "ServerScriptService.Server.Services.MatchmakingService.QueueRules", 4261, 3736841389 },
	{ "ServerScriptService.Server.Services.RankedService", 60963, 1038178322 },
	{ "ServerStorage.Tests.Ranked.Structure.spec", 4267, 3027427469 },
	{ "ServerStorage.Tests.Social.Structure.spec", 10752, 3977902898 },
	{ "ServerStorage.Tests.Audit.Server.RankedQueue.spec", 2659, 1030655645 },
	{ "ServerStorage.Tests.Ranked.Integration.RankedFlow.spec", 15838, 2298132988 },
	{ "ServerStorage.Tests.Audit.Server.RemoveRanked.spec", -1, -1 },
	{ "ReplicatedStorage.Shared.Config.ShopCatalog", 36711, 2063095439 },
	{ "ReplicatedStorage.Shared.Config.BundleCatalog", 4414, 4125122377 },
	{ "ServerStorage.Tests.Shop.ShopGems.spec", 19766, 419541658 },
	{ "ServerStorage.Tests.Audit.Server.ProductIds.spec", -1, -1 },
	{ "ServerScriptService.Server.Services.SecurityService.ValidationConfig", 9240, 269411899 },
	{ "ServerScriptService.Server.Services.BombService", 32514, 2756854562 },
	{ "ServerStorage.Tests.Audit.Server.ThrowArrival.spec", -1, -1 },
	{ "ServerScriptService.Server.Services.MatchmakingService.CustomLobbyCore", 39188, 1243559097 },
	{ "ServerScriptService.Server.Services.PartyService.PartyCore", 45138, 3759084752 },
	{ "ServerStorage.Tests.Audit.Server.LimitsOnRejoin.spec", -1, -1 },
	{ "ServerScriptService.Server.Bootstrap", 8592, 1802670811 },
	{ "ServerScriptService.Server.ShutdownChain", -1, -1 },
	{ "ServerStorage.Tests.Audit.Server.ShutdownChain.spec", -1, -1 },
	{ "ServerScriptService.Server.Services.WeaponService", 111953, 2114639296 },
	{ "ServerScriptService.Server.Modes.GunGameMode", 17549, 1380399236 },
}
for _, e in expect do
	local inst = resolve(e[1])
	if e[2] == -1 then
		if inst ~= nil then bad += 1; table.insert(out, "EXISTS " .. e[1]) end
	elseif inst == nil then
		bad += 1; table.insert(out, "MISSING " .. e[1])
	else
		local s = inst.Source
		if #s ~= e[2] or sum(s) ~= e[3] then bad += 1; table.insert(out, string.format("CHANGED %s %d %d (want %d %d)", e[1], #s, sum(s), e[2], e[3])) end
	end
end

-- round 4 (windows A / B) after-checksums, re-verified after the 13:59Z disconnect
for _, e in {
	{ "ServerScriptService.Server.Services.MatchService.MatchMachine", 3537311669 },
	{ "ServerStorage.Tests.Audit.Server.SplatPayout.spec", 3791573361 },
	{ "ServerScriptService.Server.Services.MatchmakingService.CodeRegistry", 504848874 },
	{ "ReplicatedStorage.Shared.Config.MissionsConfig", 1490306824 },
	{ "ServerScriptService.Server.Services.MissionsService.MissionsCore", 61437808 },
	{ "ServerStorage.Tests.Audit.Server.CodesAndAutoPay.spec", 1748538310 },
	{ "ServerScriptService.Server.Services.MatchmakingService.TeleportAdapter", 4197673162 },
	{ "ServerScriptService.Server.Services.MatchmakingService.Launcher", 57581931 },
	{ "ServerScriptService.Server.Services.MatchmakingService.MatchPlaceReceiver", 4199742282 },
	{ "ServerStorage.Tests.Audit.Server.ReserveFlow.spec", 1892581124 },
	{ "ServerStorage.Tests.Lobby.WeaponsModel.spec", 2065361253 },
	{ "ServerStorage.Tests.Lobby.WeaponsFinalModel.spec", 4261987687 },
	{ "ServerScriptService.Server.Services.MatchmakingService", 3842270745 },
	{ "ServerScriptService.Server.Services.RankedService.RankedStop", 1860654421 },
	{ "ServerStorage.Tests.Audit.Server.RankedStop.spec", 265903666 },
} do
	local inst = resolve(e[1])
	if inst == nil then bad += 1; table.insert(out, "R4 MISSING " .. e[1])
	elseif sum(inst.Source) ~= e[2] then bad += 1; table.insert(out, string.format("R4 CHANGED %s %d (want %d)", e[1], sum(inst.Source), e[2])) end
end
-- anything that walks ServerScriptService.Server's children (a new module there must not surprise it)
local walkers, n, targetReaders = {}, 0, {} -- targetReaders: server_match #45 (who mentions the special requests' TargetPosition)
for _, root in { game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("StarterPlayer"), game:GetService("ReplicatedFirst"), game:GetService("StarterGui") } do
for _, d in root:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		n += 1
		local ok, s = pcall(function() return d.Source end)
		if ok and (string.find(s, "serverRoot:GetChildren", 1, true) or string.find(s, "serverRoot:GetDescendants", 1, true) or string.find(s, "Server:GetChildren()", 1, true) or string.find(s, "Server:GetDescendants()", 1, true)) then table.insert(walkers, d:GetFullName()) end
		if ok and string.find(s, "TargetPosition", 1, true) then table.insert(targetReaders, d:GetFullName()) end
		if n % 40 == 0 then task.wait() end
	end
end
end
-- round 5 API check (server_match #53, server_meta #53): do the names the audit suggests exist here?
local function has(obj, name)
	local ok, v = pcall(function() return obj[name] end)
	return ok and v ~= nil
end
local P, M, rp = game:GetService("Players"), game:GetService("MarketplaceService"), RaycastParams.new()
local api = string.format("API: Players.GetHumanoidDescriptionFromUserIdAsync %s, Players.CreateHumanoidModelFromDescriptionAsync %s, MarketplaceService.GetProductInfoAsync %s, RaycastParams.IncludeInstances %s, RaycastParams.ExcludeInstances %s",
	tostring(has(P, "GetHumanoidDescriptionFromUserIdAsync")), tostring(has(P, "CreateHumanoidModelFromDescriptionAsync")),
	tostring(has(M, "GetProductInfoAsync")), tostring(has(rp, "IncludeInstances")), tostring(has(rp, "ExcludeInstances")))
local dt = game.ServerStorage:FindFirstChild("DevTools")
return string.format("precheck: %d expected, %d problem(s)\n%s\nwalkers of Server (%d scripts): %s\nEditLib %s\n%s", #expect, bad, table.concat(out, "\n"), n, table.concat(walkers, ", "), tostring(dt and dt:FindFirstChild("AuditServerEditLib")), api .. "\nTargetPosition in: " .. table.concat(targetReaders, ", "))
