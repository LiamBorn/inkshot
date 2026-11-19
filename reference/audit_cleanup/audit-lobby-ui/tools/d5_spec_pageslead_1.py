# D5 (2026-11-12): ServerStorage.Tests.Inventory.InventoryPagesLead.spec (FinalInventory's), the shipped switches: CONTENTS
# is back on (the user's D5 reverses the 11-11 removal).
PATH = "ServerStorage.Tests.Inventory.InventoryPagesLead.spec"
HUNKS = [
    (
        """        t.it("ships with counts on every card, the Selected pop, CONTENTS off, wrap and the 0.30 s turn", function()
            local P = InventoryMotion.Pages
            t.expect(P.CountOnAll).toBe(true)
            t.expect(P.SelectPop).toBe(true)
            t.expect(P.Contents).toBe(false)""",
        """        t.it("ships with counts on every card, the Selected pop, CONTENTS on (D5, 11-12), wrap and the 0.30 s turn", function()
            local P = InventoryMotion.Pages
            t.expect(P.CountOnAll).toBe(true)
            t.expect(P.SelectPop).toBe(true)
            t.expect(P.Contents).toBe(true) -- (2026-11-12, audit D5) was false: the user removed CONTENTS on 11-11""",
    ),
]
