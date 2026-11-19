# Modular (2026-11-13, client_ui_lobby#37), LobbyController.Screens.WeaponsScreenFinal, round 2 (after #24): BUY's entry
# carries only the item and skin (Price / Owned were never read).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenFinal"
HUNKS = [
    (
        """        local entry = { ItemId = item.Id, SkinId = Model.DefaultSkin, Group = "ForSale", Owned = false, Price = item.Price }""",
        """        local entry = { ItemId = item.Id, SkinId = Model.DefaultSkin } -- (2026-11-13, audit Modular client_ui_lobby#37)""",
    ),
]
