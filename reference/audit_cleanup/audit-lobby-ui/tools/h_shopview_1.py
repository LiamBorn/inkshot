# client_ui_meta#5, ShopController.ShopView (Shop v2's file, its session archived): a real product's button shows only
# the store's price (the server's PriceRobux); without one it says NoPriceText ("R$ —"), never the catalog's ListPrice,
# which can differ from the price in Roblox's prompt. Studio test purchases (product id 0) keep the ListPrice.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.ShopView"
HUNKS = [
    (
        """    local robux = if not test and entry ~= nil and entry.PriceRobux ~= nil then entry.PriceRobux else args.ListPrice""",
        """    -- (2026-11-12, audit client_ui_meta#5) the store's price or none ("R$ —"); the catalog's ListPrice only for a Studio
    -- test purchase (it could differ from the price in Roblox's own prompt)
    local robux = if test then args.ListPrice elseif entry ~= nil then entry.PriceRobux else nil""",
    ),
]
