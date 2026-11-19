# Overnight decisions (2026-11-13, via the lead: the ShopView fallback price tables are emptied),
# ServerStorage.Tests.Shop.ShopControllerPage.spec: a catalog without offers or coin packs now shows no rows for them
# (the plan's old rows with their prices are gone); the catalog's own gem packs still sell.
PATH = "ServerStorage.Tests.Shop.ShopControllerPage.spec"
HUNKS = [
    (
        """        t.it("falls back to SOON rows while ShopCatalog has no offers or coin packs", function()
            local w = world()
            w.Catalog = catalog(false)
            local view = page(w)
            t.expect(#section(view, "Offers").Cards).toBe(3) -- the plan's three rows, SOON until the server sells them
            for _, card in section(view, "Offers").Cards do
                t.expect(card.Price.State).toBe("Soon")
            end
            local coins = section(view, "CoinPacks").Cards
            t.expect(#coins).toBe(5)
            t.expect(coins[1].Price.State).toBe("Soon")
            t.expect(coins[5].Wide).toBe(true)
            t.expect(section(view, "GemPacks").Cards[3].Price.Text).toBe("R$ 479") -- the three 11-05 packs still sell""",
        """        t.it("shows no offer / coin rows while ShopCatalog has none (no old fallback prices, 2026-11-13)", function()
            local w = world()
            w.Catalog = catalog(false)
            local view = page(w)
            -- (2026-11-13, overnight decision via the lead) ShopView's fallback rows are emptied: ShopCatalog owns them
            t.expect(#section(view, "Offers").Cards).toBe(0)
            t.expect(#section(view, "CoinPacks").Cards).toBe(0)
            t.expect(section(view, "GemPacks").Cards[3].Price.Text).toBe("R$ 479") -- the three 11-05 packs still sell""",
    ),
]
