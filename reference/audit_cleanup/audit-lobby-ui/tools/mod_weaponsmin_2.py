# Modular (2026-11-13, client_ui_lobby#37), LobbyController.Screens.WeaponsScreenMin, round 2 (after #25): BUY's entry
# carries only the item and skin (Price / Owned were never read).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenMin"
HUNKS = [
    (
        """        safe(actions.Buy, { ItemId = id, SkinId = Model.DefaultSkin, Group = "ForSale", Owned = false, Price = WeaponsModel.price(id, ctx) })""",
        """        safe(actions.Buy, { ItemId = id, SkinId = Model.DefaultSkin }) -- (2026-11-13, audit Modular client_ui_lobby#37)""",
    ),
]
