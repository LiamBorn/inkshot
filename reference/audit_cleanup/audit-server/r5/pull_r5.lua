local paths = {
	"ServerStorage.Tests.Ranked.Structure.spec",
	"ServerStorage.Tests.Social.Structure.spec",
	"ServerStorage.Tests.Social.QueueCore.spec",
	"ServerStorage.Tests.Social.QueueRules.spec",
	"ServerStorage.Tests.Social.MatchFormer.spec",
	"ServerStorage.Tests.Social.MatchVote.spec",
	"ServerStorage.Tests.Ranked.MatchResolution.spec",
	"ServerStorage.Tests.Ranked.RankedFormer.spec",
	"ServerStorage.Tests.Ranked.QueueRules.spec",
	"ServerStorage.Tests.Ranked.Integration.RankedFlow.spec",
	"ServerStorage.Tests.Ranked.Storage.spec",
	"ServerStorage.Tests.Audit.Server.RankedQueue.spec",
	"ServerStorage.Tests.Lobby.Matchmaking.spec",
	"ServerStorage.Tests.Menus.PlaylistQueue.spec",
	"ServerStorage.Tests.Menus.QueueReasons.spec",
	"ServerStorage.Tests.Menus.RankedPanel.spec",
	"ServerStorage.Tests.Rotation.MatchServerBoot.spec",
	"ServerStorage.Tests.Admin.MatchCommands.spec",
	"ServerStorage.Tests.Audit.Server.RankedStop.spec",
	"ServerStorage.Tests.Shop.ShopCatalog.spec",
	"ServerStorage.Tests.Shop.StorePacks.spec",
	"ServerStorage.Tests.Shop.ShopGifts.spec",
	"ServerStorage.Tests.Shop.ShopGems.spec",
	"ServerStorage.Tests.Shop.ShopController.spec",
	"ServerStorage.Tests.Shop.ShopControllerPage.spec",
	"ServerStorage.Tests.Shop.ShopPage.spec",
	"ServerStorage.Tests.Data.BundleCatalog.spec",
	"ServerStorage.Tests.Data.StoreService.spec",
	"ServerStorage.Tests.Lobby.BundleCard.spec",
	"ServerStorage.Tests.Audit.Server.PurchaseLog.spec",
	"ServerStorage.Tests.Audit.Server.ResetData.spec",
	"ServerStorage.Tests.Social.CustomLobbyCore.spec",
	"ServerStorage.Tests.Social.PartyCore.spec",
	"ServerStorage.Tests.Audit.Server.ShutdownNotice.spec",
	"ServerStorage.Tests.Core.Loader.spec",
	"ServerStorage.Tests.Bombs.ThrowAndBlast.spec",
	"ServerScriptService.Server.Services.MatchmakingService.MatchFormer",
	"ServerScriptService.Server.Services.RankedService.RankedFormer",
	"ServerScriptService.Server.Services.RankedService.RankedStop",
	"ServerScriptService.Server.Services.StoreService",
	"ServerScriptService.Server.Services.StoreService.Store",
	"ServerScriptService.Server.Services.AdminService.Commands.weapon",
	"ServerScriptService.Server.Services.AdminService.PowerEffects",
	"ServerScriptService.Server.Services.BotService",
	"ServerScriptService.Server.Services.MatchService.Environment",
	"ServerScriptService.Server.Services.SpecialService",
	"ServerScriptService.Server.Services.SecurityService.ValidationConfig",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesModel",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.MatchmakingModel",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.RankedController",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.PlaylistModel",
	"StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.RankedModel",
	"ReplicatedStorage.Shared.Admin.ArgTypes.Weapon",
}
local TAG = "ASRVPULL9"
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
local function esc(s)
	s = string.gsub(s, "[\\|]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	s = string.gsub(s, "[^ -~]", function(c) return string.format("\\x%02X", string.byte(c)) end)
	return s
end
local missing, lines, n = {}, 0, 0
for id, p in paths do
	local inst = resolve(p)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		table.insert(missing, p)
		continue
	end
	n += 1
	local src = inst.Source
	local chunks, cur = {}, ""
	for at = 1, #src, 64 do
		local piece = esc(string.sub(src, at, at + 63))
		if #cur + #piece > 840 then table.insert(chunks, cur); cur = "" end
		cur ..= piece
	end
	if cur ~= "" or #chunks == 0 then table.insert(chunks, cur) end
	print(string.format("[%s] B %d %d %d %d %s", TAG, id, #chunks, #src, sum(src), p))
	for i, c in chunks do
		print(string.format("[%s] C %d %d %s|", TAG, id, i, c))
		lines += 1
		if lines % 50 == 0 then task.wait() end
	end
	task.wait()
end
return string.format("%s printed %d scripts, %d lines; missing: %s", TAG, n, lines, table.concat(missing, ", "))
