# Overnight decisions (2026-11-13, via the lead: "PromptTimeout: leave it, with a comment naming StoreConfig as the
# owner"), ShopController: comment only.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController"
HUNKS = [
    (
        """ShopController.PromptTimeout = 60 -- s without an answer: cancelled (ShopMotion.T.Buy.PromptTimeout when it exists)""",
        """ShopController.PromptTimeout = 60 -- s without an answer: cancelled (ShopMotion.T.Buy.PromptTimeout when it exists)
-- (2026-11-13, audit Modular client_ui_lobby#46) the number's owner is the server's StoreConfig.PromptTimeout (server-only
-- by design, D4): this client copy and ShopMotion's must follow it""",
    ),
]
