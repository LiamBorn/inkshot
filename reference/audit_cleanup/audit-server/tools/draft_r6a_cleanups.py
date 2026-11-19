#!/usr/bin/env python3
"""Draft R6A (round 5, ROUND5.md "audit-server" item 1): same behaviour, cleaner code.

* server_meta #53: the current method names (checked in Studio 11-13 22:37Z: all three exist):
  Players:GetHumanoidDescriptionFromUserIdAsync (AvatarService fetch, AvatarPool prefetch),
  Players:CreateHumanoidModelFromDescriptionAsync (TemplateBuilder), MarketplaceService:GetProductInfoAsync (AssetVetting,
  StoreService prices). Same arguments, same results; every call already sits in a pcall. Log / error texts unchanged
  (specs and support notes may read them).
* server_meta #55: stale header comments: DataService (the profile is v15, not "v4"; its shutdown save runs through
  ShutdownChain), ProfileSchema (v15, not "v12" / "v10"; base: the post-#37 copy), CrateService and CrateConfig
  (players open crates from the Inventory and buy two in the Shop), Commands/resetdata (what a reset keeps),
  ShopCatalog (Shop v2 sells crates: random, PolicyService-checked).
* server_match #53: nothing to change (the server's raycasts already use Enum.RaycastFilterType.Exclude / Include; the
  IncludeInstances / ExcludeInstances properties the audit names do not exist on RaycastParams here): closed in records.

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r6a_cleanups.py
"""

NAME = "R6A"
S = "ServerScriptService.Server.Services."
N53 = "(audit 2026-11-13, round 5: server_meta#53)"
N55 = "(audit 2026-11-13, round 5: server_meta#55)"

JOBS = [
    (S + "AvatarService", "after", [
        ("⇥  * Players: Players:GetHumanoidDescriptionFromUserId (retried with backoff, cached per UserId).\n",
         f"⇥  * Players: Players:GetHumanoidDescriptionFromUserIdAsync (retried with backoff, cached per UserId; {N53[1:-1]}:\n"
         "⇥    the current name).\n"),
        ("⇥⇥local ok, result = pcall(Players.GetHumanoidDescriptionFromUserId, Players, userId)\n",
         f"⇥⇥local ok, result = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId) -- {N53}\n"),
    ]),
    (S + "AvatarService.AvatarPool", "after", [
        ("⇥(Players:GetHumanoidDescriptionFromUserId(id)), paced",
         "⇥(Players:GetHumanoidDescriptionFromUserIdAsync(id)), paced"),
        ("⇥local ok, result = pcall(Players.GetHumanoidDescriptionFromUserId, Players, userId)\n",
         f"⇥local ok, result = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, userId) -- {N53}\n"),
    ]),
    (S + "AvatarService.TemplateBuilder", "pull", [
        ("⇥Pipeline (build): clamp the description's scales -> Players:CreateHumanoidModelFromDescription\n",
         "⇥Pipeline (build): clamp the description's scales -> Players:CreateHumanoidModelFromDescriptionAsync\n"),
        ("⇥local ok, result = pcall(Players.CreateHumanoidModelFromDescription, Players, work, rigType)\n",
         f"⇥local ok, result = pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, work, rigType) -- {N53}\n"),
    ]),
    (S + "AvatarService.AssetVetting", "after", [
        ("⇥Lookups (MarketplaceService:GetProductInfo):\n",
         "⇥Lookups (MarketplaceService:GetProductInfoAsync):\n"),
        ("-- The default lookup: GetProductInfo, pcall'd.",
         "-- The default lookup: GetProductInfoAsync, pcall'd."),
        ("⇥local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, id, Enum.InfoType.Asset)\n",
         f"⇥local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, Enum.InfoType.Asset) -- {N53}\n"),
    ]),
    (S + "StoreService", "r5/pulled", [
        ("Prices: MarketplaceService:GetProductInfo(id, Product).PriceInRobux",
         "Prices: MarketplaceService:GetProductInfoAsync(id, Product).PriceInRobux"),
        ("⇥⇥⇥⇥return MarketplaceService:GetProductInfo(productId, Enum.InfoType.Product)\n",
         f"⇥⇥⇥⇥return MarketplaceService:GetProductInfoAsync(productId, Enum.InfoType.Product) -- {N53}\n"),
    ]),
    (S + "DataService", "after", [
        ("(server-only private copy of the stored v4 profile),",
         f"(server-only private copy of the stored profile; schema v15 today, ProfileSchema.CurrentVersion {N55}),"),
        ("-- Server shutdown (Loader.Stop from BindToClose): save and release every profile. Yields.\n",
         "-- Server shutdown (Bootstrap's BindToClose through ShutdownChain: after every unit that depends on DataService, at the\n"
         f"-- latest ShutdownChain.Config.BeforeSave s in; DataService has no BindToClose of its own {N55}): save and release\n"
         "-- every profile. Yields.\n"),
    ]),
    (S + "DataService.ProfileSchema", "staged_37", [
        ("⇥DataService/ProfileSchema — the stored profile (schema v12): defaults for new players, repair of\n",
         f"⇥DataService/ProfileSchema — the stored profile (schema v15: CurrentVersion = Migrations.CurrentVersion; {N55[1:-1]}):\n"
         "⇥defaults for new players, repair of\n"),
        ("⇥Stored profile v10 (server-only; the view is a subset):\n",
         "⇥Stored profile (server-only; the view is a subset; each field below says the version that added it):\n"),
    ]),
    (S + "CrateService", "after", [
        ("⇥CONTRACT.md §0, §3, §4; PLAN.md §6.1). Crates open only in the lobby and every lobby player watches the show; for\n"
         "⇥now only admin commands give (`crate`) and open (`opencrate`) them: no player request, no new remote.\n",
         "⇥CONTRACT.md §0, §3, §4; PLAN.md §6.1). Crates open only in the lobby and every lobby player watches the show. Admin\n"
         "⇥commands give (`crate`) and open (`opencrate`) them, and players open their own from the Inventory (RequestOpenCrate,\n"
         f"⇥since 2026-10-13, below) {N55}: this said \"no player request\".\n"),
    ]),
    (S + "AdminService.Commands.resetdata", "after", [
        ("⇥Commands/resetdata — resets a player's progress but keeps their Robux purchases (PLAN §6 Data).\n",
         "⇥Commands/resetdata — resets a player's progress and keeps everything paid for (Robux purchases and gifts, Gems,\n"
         "⇥Currency, Crates, Consumables, Boosts and their logs) and the ranked record: KEEP below (PLAN §6 Data;\n"
         f"⇥{N55[1:-1]}).\n"),
    ]),
    ("ReplicatedStorage.Shared.Config.CrateConfig", "after", [
        ("⇥  * for now only admin commands give and open crates (no shop, no player request).\n",
         "⇥  * admin commands give and open crates; players open their own from the Inventory (below) and buy NeonArcade /\n"
         f"⇥    CosmicVault with gems in the Shop (Shop v2) {N55}: this said \"no shop, no player request\".\n"),
    ]),
    ("ReplicatedStorage.Shared.Config.ShopCatalog", "after", [
        ("⇥Nothing on this screen is random: every price buys one known item or gem count (PolicyService not needed here).\n",
         "⇥(The 11-05 board) Nothing on that board was random: every price bought one known item or gem count. Shop v2 sells\n"
         f"⇥crates for gems, which are paid random items: StoreService asks PolicyService first (D36) {N55}.\n"),
    ]),
]

NEW_MODULES: list = []
