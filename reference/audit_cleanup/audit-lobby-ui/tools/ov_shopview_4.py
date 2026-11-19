# Overnight decisions (2026-11-13, via the lead: "ShopView fallback price tables: empty them"), ShopController.ShopView,
# round 4 (after BalanceFull): the fallbacks used only while ShopCatalog lacks a section no longer carry the plan's old
# prices: the old shop's fallback Featured / three packs keep their slots (its layout needs three) but no ListPrice or
# price texts (product id 0 reads SOON); the page's fallback offers and coin / gem pack rows are gone (a missing section
# shows no rows). Live ShopCatalog has every section, so nothing live changes.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.ShopView"
HUNKS = [
    (
        """    Featured = table.freeze({
        BundleId = "TestBundle",
        OldPriceText = "1,149",
        DiscountText = "-30%",
        IncludesText = "INCLUDES 2 WEAPON SKINS",
        ListPrice = 799,
    }),
    DealPool = table.freeze({}),
    Packs = table.freeze({
        table.freeze({ Id = "Gems500", Gems = 500, Sub = "Currency", ProductId = 0, ListPrice = 99 }),
        table.freeze({ Id = "Gems1200", Gems = 1200, Sub = "+20% bonus", Tag = "POPULAR", ProductId = 0, ListPrice = 219 }),
        table.freeze({ Id = "Gems3000", Gems = 3000, Sub = "+50% bonus", Tag = "BEST VALUE", ProductId = 0, ListPrice = 479 }),
    }),""",
        """    -- (2026-11-13, overnight decision via the lead) no prices here: ShopCatalog owns them (these read SOON)
    Featured = table.freeze({
        BundleId = "TestBundle",
        IncludesText = "INCLUDES 2 WEAPON SKINS",
    }),
    DealPool = table.freeze({}),
    Packs = table.freeze({
        table.freeze({ Id = "Gems500", Gems = 500, Sub = "Currency", ProductId = 0 }),
        table.freeze({ Id = "Gems1200", Gems = 1200, Sub = "+20% bonus", Tag = "POPULAR", ProductId = 0 }),
        table.freeze({ Id = "Gems3000", Gems = 3000, Sub = "+50% bonus", Tag = "BEST VALUE", ProductId = 0 }),
    }),""",
    ),
    (
        """local FALLBACK_OFFERS = {
    { Id = "NeonArcade", Kind = "Crate", ItemId = "NeonArcade", Count = 1, Gems = 300, Name = "Neon Arcade Crate", Sub = "Weapon Skin Crate", Rarity = "Uncommon", Random = true },
    { Id = "CosmicVault", Kind = "Crate", ItemId = "CosmicVault", Count = 1, Gems = 600, Name = "Cosmic Vault Crate", Sub = "Weapon Skin Crate", Rarity = "Epic", Tag = "POPULAR", Random = true },
    { Id = "QuestReroll5", Kind = "Consumable", ItemId = "QuestReroll", Count = 5, Gems = 250, Name = "Quest Reroll", Sub = "Swaps a weekly quest", Rarity = "Rare", Tag = "BEST VALUE", Random = false },
}""",
        """-- (2026-11-13, overnight decision via the lead) emptied: ShopCatalog.Offers is the one owner (no old prices in the client)
local FALLBACK_OFFERS = {}""",
    ),
    (
        """local FALLBACK_PACKS: { [string]: { { any } } } = {
    Gems = {
        { "Gems500", 500, 99, "Gem Pack" },
        { "Gems1200", 1200, 219, "+8% Bonus" },
        { "Gems3000", 3000, 479, "+24% Bonus", "POPULAR" },
        { "Gems6500", 6500, 899, "+43% Bonus" },
        { "Gems15000", 15000, 1799, "+65% Bonus", "BEST VALUE" },
    },
    Coins = {
        { "Coins5000", 5000, 99, "Coin Pack" },
        { "Coins12000", 12000, 219, "+8% Bonus" },
        { "Coins30000", 30000, 479, "+24% Bonus", "POPULAR" },
        { "Coins65000", 65000, 899, "+43% Bonus" },
        { "Coins150000", 150000, 1799, "+65% Bonus", "BEST VALUE" },
    },
}""",
        """-- (2026-11-13, overnight decision via the lead) emptied: ShopCatalog's packs are the one owner (no old prices in the client)
local FALLBACK_PACKS: { [string]: { { any } } } = {
    Gems = {},
    Coins = {},
}""",
    ),
]
