# audit-server's new StoreService refusal "BalanceFull" (server_meta #29, 2026-11-12 22:2xZ: a coin / gem pack that would
# pass the balance cap is refused before its prompt) gets the page's existing Full line ("You can't hold any more of
# these"; the lead: no new wording) instead of the generic "Purchase didn't go through". ShopController.ShopView, round 3
# (after batch H's meta#5 and D5).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.ShopView"
HUNKS = [
    (
        """ShopView.PageReasons = table.freeze(PAGE_REASONS)""",
        """-- (2026-11-12, audit: StoreService's "BalanceFull", server_meta #29) a pack that would pass the balance cap: the Full line
PAGE_REASONS.BalanceFull = PAGE_REASONS.Full
ShopView.PageReasons = table.freeze(PAGE_REASONS)""",
    ),
]
