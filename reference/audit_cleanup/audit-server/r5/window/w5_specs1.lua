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
	"ReplicatedStorage.Shared.Config.RankedConfig",
	"ReplicatedStorage.Shared.Config.QueueConfig",
	"ServerScriptService.Server.Services.MatchmakingService.QueueRules",
	"ServerScriptService.Server.Services.RankedService",
	"ReplicatedStorage.Shared.Config.ShopCatalog",
	"ReplicatedStorage.Shared.Config.BundleCatalog",
	"ServerScriptService.Server.Services.SecurityService.ValidationConfig",
	"ServerScriptService.Server.Services.BombService",
	"ServerScriptService.Server.Services.MatchmakingService.CustomLobbyCore",
	"ServerScriptService.Server.Services.PartyService.PartyCore",
	"ServerScriptService.Server.Bootstrap",
	"ServerScriptService.Server.ShutdownChain",
	"ServerScriptService.Server.Services.WeaponService",
	"ServerScriptService.Server.Modes.GunGameMode",
	"ServerStorage.Tests.Ranked.Structure.spec",
	"ServerStorage.Tests.Social.Structure.spec",
	"ServerStorage.Tests.Audit.Server.RankedQueue.spec",
	"ServerStorage.Tests.Ranked.Integration.RankedFlow.spec",
	"ServerStorage.Tests.Shop.ShopGems.spec",
	"ServerStorage.Tests.Audit.Server.RemoveRanked.spec",
	"ServerStorage.Tests.Audit.Server.ProductIds.spec",
	"ServerStorage.Tests.Audit.Server.ThrowArrival.spec",
	"ServerStorage.Tests.Audit.Server.LimitsOnRejoin.spec",
	"ServerStorage.Tests.Audit.Server.ShutdownChain.spec",
} do
	local inst = resolve(path)
	if inst == nil then
		table.insert(out, "MISSING " .. path)
	else
		local f, err = loadstring(inst.Source)
		if not f then table.insert(out, "SYNTAX " .. path .. " " .. tostring(err)) end
	end
end
holder:SetAttribute("AuditServerR5ARun", "started")
task.spawn(function()
	task.wait()
	local filters = {
		"Audit/Server/RemoveRanked",
		"Audit/Server/RankedQueue",
		"Ranked/",
		"Social/Structure",
		"Social/QueueRules",
		"Social/QueueCore",
		"Social/MatchFormer",
		"Audit/Server/RankedStop",
		"Audit/Server/RankedProfile",
		"Admin/MatchCommands",
		"Rotation/MatchServerBoot",
		"Audit/Server/ProductIds",
		"Shop/ShopCatalog",
		"Shop/ShopGems",
		"Shop/StorePacks",
		"Shop/ShopGifts",
		"Data/BundleCatalog",
		"Data/StoreService",
		"Audit/Server/PurchaseLog",
		"Audit/Server/ThrowArrival",
		"Bombs/GrenadeCooldown",
		"Bombs/ThrowAndBlast",
		"Audit/Server/LimitsOnRejoin",
		"Social/CustomLobbyCore",
		"Social/PartyCore",
		"Audit/Server/CodesAndAutoPay",
		"Audit/Server/LowsQueue",
		"Audit/Server/ShutdownChain",
		"Audit/Server/ShutdownNotice",
		"Core/Loader",
		"Weapons/WeaponConfig",
		"Weapons/Archetypes/ArchetypeConfig",
	}
	local lines = {}
	local totalP, totalF, totalS = 0, 0, 0
	for i, filter in filters do
		holder:SetAttribute("AuditServerR5ARun", string.format("running %d/%d %s", i, #filters, filter))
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
	holder:SetAttribute("AuditServerR5AResult", string.format("TOTAL %d/%d skip %d\n", totalP, totalF, totalS) .. table.concat(lines, "\n"))
	holder:SetAttribute("AuditServerR5ARun", "done " .. totalP .. "/" .. totalF)
end)
return "compile: " .. (if #out == 0 then "all ok" else table.concat(out, "\n"))
