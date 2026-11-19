# D5 (2026-11-12): ServerStorage.Tests.Inventory.InventoryModelFinal.spec (FinalInventory's): a tier row's skins line now
# gives each skin's chance from CrateConfig.finalOdds (Koi: 6% / 2 = 3%, 18% / 2 = 9%, 30% / 3 = 10%, 35% / 4 = 8.75%;
# one skin: no "each", its chance is the row's).
PATH = "ServerStorage.Tests.Inventory.InventoryModelFinal.spec"
HUNKS = [
    (
        r"""            t.expect(field(tiers, "SkinsText")).toEqual({
                "2 skins \u{00B7} 0 owned",
                "1 skin \u{00B7} 0 owned",
                "2 skins \u{00B7} 1 owned",
                "3 skins \u{00B7} 1 owned",
                "4 skins \u{00B7} 2 owned",
            })""",
        r"""            -- (2026-11-12, audit D5) each skin's chance from CrateConfig.finalOdds in the skins line
            t.expect(field(tiers, "SkinsText")).toEqual({
                "3% each \u{00B7} 0/2 owned",
                "1 skin \u{00B7} 0 owned",
                "9% each \u{00B7} 1/2 owned",
                "10% each \u{00B7} 1/3 owned",
                "8.75% each \u{00B7} 2/4 owned",
            })""",
    ),
]
