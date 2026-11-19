# Modular (2026-11-13, client_ui_lobby#37), LobbyController.ShopModel: a purchase press needs only which item and skin
# (BuyRef); the buy requests stop carrying Price / Owned, which nothing read (the request sends { ItemId, SkinId }).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.ShopModel"
HUNKS = [
    (
        """export type Grid = { Owned: { Entry }, ForSale: { Entry }, Premium: { Entry } }""",
        """-- (2026-11-13, audit Modular client_ui_lobby#37) what a buy press needs: the item and skin (an Entry is one too); the
-- price is the server's and ownership is the profile's, never the request's
export type BuyRef = { ItemId: string, SkinId: string }

export type Grid = { Owned: { Entry }, ForSale: { Entry }, Premium: { Entry } }""",
    ),
    (
        """function ShopModel.press(purchase: Purchase, entry: Entry, now: number): (Purchase, boolean)""",
        """function ShopModel.press(purchase: Purchase, entry: BuyRef, now: number): (Purchase, boolean)""",
    ),
]
