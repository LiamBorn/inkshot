-- Round 4 pre-check (read-only): every perf base still at its expected live checksum (= the push's LIVE CHANGED gate),
-- plus the two modules the Pass proof read from the 01:08Z autosave (SoonMinimal, MinimalKit).
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(path) local segs = string.split(path, ".") local cur = game local i = 1 while i <= #segs do local found = nil for j = #segs, i, -1 do local child = cur:FindFirstChild(table.concat(segs, ".", i, j)) if child ~= nil then found = child i = j + 1 break end end if found == nil then return nil end cur = found end return cur end
local R = {
	{ "pf_adminctl", "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController", 930296612, 17122, 1607823742, 17612 },
	{ "pf_dashview", "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.DashView", 2901984627, 55415, 2351779021, 56803 },
	{ "pf_equipctl", "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController", 3403118935, 66560, 988862406, 66762 },
	{ "pf_equipv5", "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipViewV5", 14339846, 54679, 334877282, 59822 },
	{ "pf_gamemodes", "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController", 1846114106, 46300, 2344598069, 46469 },
	{ "pf_gmminimal", "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesMinimal", 1181266009, 45457, 3297024529, 48638 },
	{ "pf_hudentry", "StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminDashboardController.HudEntry", 4108808300, 11425, 167701241, 12686 },
	{ "pf_invpages", "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.InventoryScreenPages", 159784829, 211068, 1458893588, 217952 },
	{ "pf_loadoutstage", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LoadoutStage", 2982723002, 32409, 1867253271, 34951 },
	{ "pf_lobbyctl", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController", 2152711346, 145540, 481068313, 145796 },
	{ "pf_lobbywalk", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.LobbyWalk", 4138629143, 58162, 2738556818, 59289 },
	{ "pf_matchingbar", "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.Banner.MatchingBar", 2533874687, 54831, 3993987339, 55458 },
	{ "pf_missions", "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions", 2857012143, 161087, 203999892, 163260 },
	{ "pf_mmctl", "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController", 1131421136, 45023, 4242150175, 46499 },
	{ "pf_partyscreen", "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyScreen", 4079468230, 39532, 1427682608, 42192 },
	{ "pf_partytoast", "StarterPlayer.StarterPlayerScripts.Client.Controllers.PartyController.PartyToast", 677149352, 22262, 2365296761, 23233 },
	{ "pf_passctl", "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController", 4034644779, 47720, 1136556118, 51311 },
	{ "pf_questctl", "StarterPlayer.StarterPlayerScripts.Client.Controllers.QuestController", 1288602542, 14719, 2901691687, 15060 },
	{ "pf_range", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range", 2722054186, 54038, 206704828, 57095 },
	{ "pf_rangedummies", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range.Dummies", 2819624083, 32556, 3709552512, 33381 },
	{ "pf_rangehud", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range.Hud", 3475341511, 30837, 3293280454, 33646 },
	{ "pf_shopink", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopInk", 1046524508, 72553, 1626869771, 73388 },
	{ "pf_shoplayout", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopLayout", 40560562, 85699, 4190459389, 86546 },
	{ "pf_shoppage", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage", 272975067, 204154, 3733627472, 210054 },
	{ "pf_showroom", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom", 1081294904, 45447, 1977451496, 45869 },
	{ "pf_titlerender", "StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleRender", 2382384731, 11639, 4059064662, 12536 },
	{ "pf_titletext", "StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleText", 3682972233, 32149, 2634141672, 40657 },
	{ "pf_weaponsfinal", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenFinal", 1110887420, 151253, 3874939943, 154427 },
	{ "pf_weaponsmin", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenMin", 3984465776, 64442, 3749591405, 65403 },
	{ "pf_weaponsmotion", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.WeaponsMotion", 1180045459, 37341, 866248651, 39838 },
	{ "soonminimal(autosave)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.SoonMinimal", 3898701489, 12322, 0, 0 },
	{ "minimalkit(autosave)", "StarterPlayer.StarterPlayerScripts.Client.UI.MinimalKit", 3124902407, 52084, 0, 0 },
}
local ok, out = 0, {}
for _, r in R do
	local inst = resolve(r[2])
	local src = if inst ~= nil and inst:IsA("LuaSourceContainer") then inst.Source else nil
	if src == nil then table.insert(out, "MISSING " .. r[1])
	elseif sum(src) == r[3] and #src == r[4] then ok += 1
	elseif r[5] ~= 0 and sum(src) == r[5] then table.insert(out, "ALREADY AFTER " .. r[1])
	else table.insert(out, "CHANGED " .. r[1] .. " live=" .. sum(src) .. " " .. #src) end
end
return string.format("%d of %d at base\n%s", ok, #R, table.concat(out, "\n"))
