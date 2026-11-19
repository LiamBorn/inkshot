local out = {}
table.insert(out, _G.ALU.push("StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.ShopView", 4220906053, 62657, {
	{ "ShopView.PageReasons = table.freeze(PAGE_REASONS)", "-- (2026-11-12, audit: StoreService's \"BalanceFull\", server_meta #29) a pack that would pass the balance cap: the Full line\nPAGE_REASONS.BalanceFull = PAGE_REASONS.Full\nShopView.PageReasons = table.freeze(PAGE_REASONS)" }
}, 1860536681, 62826))
return table.concat(out, "\n")
