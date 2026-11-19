local r = _G.ALU.check({
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashView"] = 2901984627,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.HudEntry"] = 4108808300,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController"] = 644555213,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipSender"] = 3318735829,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController"] = 2984489573,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController"] = 4011263004,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.GiftPicker"] = 160313234,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk"] = 4138629143,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.GunPreviewScreen"] = 1282881401,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.MonetizationPackScreen"] = 2991415602,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal"] = 747218118,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal.ShopInk"] = 3274991487,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenFinal"] = 1846394097,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenMin"] = 1380817795,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom"] = 4254872187,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"] = 1998141081,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Scene"] = 3039378933,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.StoreButtons"] = 3731087062,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController"] = 4105396933,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.MatchmakingModel"] = 1815290092,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController"] = 1100401365,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyScreen"] = 4079468230,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyToast"] = 677149352,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController"] = 3109356763,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions"] = 2104072318,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.TitleController.LobbyTitle"] = 3936659872,
	["StarterPlayer.StarterPlayerScripts.Client.Controllers.TitleController.OverheadTitles"] = 2761626106,
	["StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleRender"] = 2382384731,
})
local s = {}
for name, want in {["EquipSends.spec"] = 3901117424, ["GiftGuards.spec"] = 413651755, ["PartyCards.spec"] = 1637382603, ["RangeGuards.spec"] = 3057685523, ["TeleportWatch.spec"] = 526825409, ["TitleDecline.spec"] = 1521112951, ["WalkerRetry.spec"] = 2253264659} do
	local m = game.ServerStorage.Tests.Audit.Lobby:FindFirstChild(name)
	table.insert(s, (if m and _G.ALU.sum(m.Source) == want then "ok " else "DIFF ") .. name)
end
table.sort(s)
return r .. "\n" .. table.concat(s, "\n")
