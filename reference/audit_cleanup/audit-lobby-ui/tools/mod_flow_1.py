# Modular (2026-11-13, client_ui_meta#35), InventoryController.Flow: the request size limits read their owners
# (PassiveConfig.MaxSeenPerRequest, ItemCatalog.MaxIdLength) instead of copies; 32 and 64 today.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController.Flow"
HUNKS = [
    (
        """Flow.MaxKeyLength = 64 -- ids and Seen keys (ItemCatalog.MaxIdLength, ProfileSchema.SeenKeyLength)""",
        """Flow.MaxKeyLength = ItemCatalog.MaxIdLength -- ids and Seen keys (64; ProfileSchema.SeenKeyLength); (2026-11-13, audit Modular client_ui_meta#35) read, not copied""",
    ),
    (
        """Flow.SeenPerRequest = 32 -- PassiveConfig.MaxSeenPerRequest (RequestSchemas refuses more)""",
        """-- (2026-11-13, audit Modular client_ui_meta#35) read, not copied: 32 today (RequestSchemas refuses more)
Flow.SeenPerRequest = (require(ReplicatedStorage.Shared.Config.PassiveConfig) :: any).MaxSeenPerRequest""",
    ),
]
