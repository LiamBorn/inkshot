# Modular (2026-11-13, client_ui_lobby#37), LobbyController, round 3 (after #12 #13 #39 #40): buy() takes a BuyRef and the
# range's BUY no longer sends Price / Owned along (nothing read them: the request is { ItemId, SkinId? }).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController"
HUNKS = [
    (
        """local function buy(entry: ShopModel.Entry)""",
        """local function buy(entry: ShopModel.BuyRef) -- (2026-11-13, audit Modular client_ui_lobby#37) the item and skin only""",
    ),
    (
        """                    buy({ ItemId = first.ItemId, SkinId = LoadoutRules.DefaultSkin, Group = "ForSale", Owned = false, Price = itemPrice(first.ItemId) })""",
        """                    buy({ ItemId = first.ItemId, SkinId = LoadoutRules.DefaultSkin }) -- (audit Modular client_ui_lobby#37)""",
    ),
]
