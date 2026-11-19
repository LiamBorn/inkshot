# ServerStorage.Tests.Shop.ShopController.spec (Shop v2's spec, its session archived), with client_ui_meta#5 (batch H): a
# real product (id <> 0) whose store answer has no PriceRobux now reads ShopView.NoPriceText ("R$ —"), never the catalog's
# ListPrice. The world's store is empty, so its real products (Featured 700, DealA 111, DealC 333, Gems500 501) read
# "R$ —"; the store-price and Studio-test checks are unchanged.
PATH = "ServerStorage.Tests.Shop.ShopController.spec"
HUNKS = [
    (
        """            t.expect(f.Price.Text).toBe("R$ 799")""",
        """            t.expect(f.Price.Text).toBe(ShopView.NoPriceText) -- (2026-11-12, audit client_ui_meta#5) no store price: no ListPrice""",
    ),
    (
        """            t.expect(view.Deals[1].Price.Text).toBe("R$ 149")
            t.expect(view.Deals[3].Price.Text).toBe("R$ 299")""",
        """            t.expect(view.Deals[1].Price.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5)
            t.expect(view.Deals[3].Price.Text).toBe(ShopView.NoPriceText)""",
    ),
    (
        """            t.expect(view.Packs[3].Tag).toBe("BEST VALUE")
            t.expect(view.Packs[1].Price.Text).toBe("R$ 99")""",
        """            t.expect(view.Packs[3].Tag).toBe("BEST VALUE")
            t.expect(view.Packs[1].Price.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5)""",
    ),
    (
        """            t.expect(view.Packs[1].Price.State).toBe("Wait")
            t.expect(view.Packs[1].Price.Text).toBe("R$ 99")""",
        """            t.expect(view.Packs[1].Price.State).toBe("Wait")
            t.expect(view.Packs[1].Price.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5)""",
    ),
    (
        """            t.expect(state.Targets.Featured.Text).toBe("R$ 799")""",
        """            t.expect(state.Targets.Featured.Text).toBe(ShopView.NoPriceText) -- (audit client_ui_meta#5) no store price yet""",
    ),
]
