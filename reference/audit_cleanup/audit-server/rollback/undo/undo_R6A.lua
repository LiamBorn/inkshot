local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.AvatarService", 2284858945, 2838181057, {
	{ [==[⇥⇥local ok, result = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId) -- (audit 2026-11-13, round 5: server_meta#53)
]==], [==[⇥⇥local ok, result = pcall(Players.GetHumanoidDescriptionFromUserId, Players, userId)
]==] },
	{ [==[⇥  * Players: Players:GetHumanoidDescriptionFromUserIdAsync (retried with backoff, cached per UserId; audit 2026-11-13, round 5: server_meta#53:
⇥    the current name).
]==], [==[⇥  * Players: Players:GetHumanoidDescriptionFromUserId (retried with backoff, cached per UserId).
]==] },
} },
{ "ServerScriptService.Server.Services.AvatarService.AvatarPool", 3603545897, 941170802, {
	{ [==[⇥local ok, result = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId) -- (audit 2026-11-13, round 5: server_meta#53)
]==], [==[⇥local ok, result = pcall(Players.GetHumanoidDescriptionFromUserId, Players, userId)
]==] },
	{ [==[⇥(Players:GetHumanoidDescriptionFromUserIdAsync(id)), paced]==], [==[⇥(Players:GetHumanoidDescriptionFromUserId(id)), paced]==] },
} },
{ "ServerScriptService.Server.Services.AvatarService.TemplateBuilder", 4259705553, 1174263028, {
	{ [==[⇥local ok, result = pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, work, rigType) -- (audit 2026-11-13, round 5: server_meta#53)
]==], [==[⇥local ok, result = pcall(Players.CreateHumanoidModelFromDescription, Players, work, rigType)
]==] },
	{ [==[⇥Pipeline (build): clamp the description's scales -> Players:CreateHumanoidModelFromDescriptionAsync
]==], [==[⇥Pipeline (build): clamp the description's scales -> Players:CreateHumanoidModelFromDescription
]==] },
} },
{ "ServerScriptService.Server.Services.AvatarService.AssetVetting", 128394162, 236673353, {
	{ [==[⇥local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, Enum.InfoType.Asset) -- (audit 2026-11-13, round 5: server_meta#53)
]==], [==[⇥local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, Enum.InfoType.Asset)
]==] },
	{ [==[-- The default lookup: GetProductInfoAsync, pcall'd.]==], [==[-- The default lookup: GetProductInfo, pcall'd.]==] },
	{ [==[⇥Lookups (MarketplaceService:GetProductInfoAsync):
]==], [==[⇥Lookups (MarketplaceService:GetProductInfo):
]==] },
} },
{ "ServerScriptService.Server.Services.StoreService", 2637259238, 429278419, {
	{ [==[⇥⇥⇥⇥return MarketplaceService:GetProductInfoAsync(productId, Enum.InfoType.Product) -- (audit 2026-11-13, round 5: server_meta#53)
]==], [==[⇥⇥⇥⇥return MarketplaceService:GetProductInfo(productId, Enum.InfoType.Product)
]==] },
	{ [==[Prices: MarketplaceService:GetProductInfoAsync(id, Product).PriceInRobux]==], [==[Prices: MarketplaceService:GetProductInfo(id, Product).PriceInRobux]==] },
} },
{ "ServerScriptService.Server.Services.DataService", 3640503002, 178972332, {
	{ [==[-- Server shutdown (Bootstrap's BindToClose through ShutdownChain: after every unit that depends on DataService, at the
-- latest ShutdownChain.Config.BeforeSave s in; DataService has no BindToClose of its own (audit 2026-11-13, round 5: server_meta#55)): save and release
-- every profile. Yields.
]==], [==[-- Server shutdown (Loader.Stop from BindToClose): save and release every profile. Yields.
]==] },
	{ [==[(server-only private copy of the stored profile; schema v15 today, ProfileSchema.CurrentVersion (audit 2026-11-13, round 5: server_meta#55)),]==], [==[(server-only private copy of the stored v4 profile),]==] },
} },
{ "ServerScriptService.Server.Services.DataService.ProfileSchema", 2726941604, 1991424106, {
	{ [==[⇥Stored profile (server-only; the view is a subset; each field below says the version that added it):
]==], [==[⇥Stored profile v10 (server-only; the view is a subset):
]==] },
	{ [==[⇥DataService/ProfileSchema — the stored profile (schema v15: CurrentVersion = Migrations.CurrentVersion; audit 2026-11-13, round 5: server_meta#55):
⇥defaults for new players, repair of
]==], [==[⇥DataService/ProfileSchema — the stored profile (schema v12): defaults for new players, repair of
]==] },
} },
{ "ServerScriptService.Server.Services.CrateService", 903765179, 2091525502, {
	{ [==[⇥CONTRACT.md §0, §3, §4; PLAN.md §6.1). Crates open only in the lobby and every lobby player watches the show. Admin
⇥commands give (`crate`) and open (`opencrate`) them, and players open their own from the Inventory (RequestOpenCrate,
⇥since 2026-10-13, below) (audit 2026-11-13, round 5: server_meta#55): this said "no player request".
]==], [==[⇥CONTRACT.md §0, §3, §4; PLAN.md §6.1). Crates open only in the lobby and every lobby player watches the show; for
⇥now only admin commands give (`crate`) and open (`opencrate`) them: no player request, no new remote.
]==] },
} },
{ "ServerScriptService.Server.Services.AdminService.Commands.resetdata", 1658182359, 1300992856, {
	{ [==[⇥Commands/resetdata — resets a player's progress and keeps everything paid for (Robux purchases and gifts, Gems,
⇥Currency, Crates, Consumables, Boosts and their logs) and the ranked record: KEEP below (PLAN §6 Data;
⇥audit 2026-11-13, round 5: server_meta#55).
]==], [==[⇥Commands/resetdata — resets a player's progress but keeps their Robux purchases (PLAN §6 Data).
]==] },
} },
{ "ReplicatedStorage.Shared.Config.CrateConfig", 2791116758, 633672226, {
	{ [==[⇥  * admin commands give and open crates; players open their own from the Inventory (below) and buy NeonArcade /
⇥    CosmicVault with gems in the Shop (Shop v2) (audit 2026-11-13, round 5: server_meta#55): this said "no shop, no player request".
]==], [==[⇥  * for now only admin commands give and open crates (no shop, no player request).
]==] },
} },
{ "ReplicatedStorage.Shared.Config.ShopCatalog", 1543888602, 3409985849, {
	{ [==[⇥(The 11-05 board) Nothing on that board was random: every price bought one known item or gem count. Shop v2 sells
⇥crates for gems, which are paid random items: StoreService asks PolicyService first (D36) (audit 2026-11-13, round 5: server_meta#55).
]==], [==[⇥Nothing on this screen is random: every price buys one known item or gem count (PolicyService not needed here).
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
return table.concat(out, "\n")
