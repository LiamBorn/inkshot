# ServerStorage.Tests.Inventory.InventoryController.spec (FinalInventory's spec, its session archived), with
# client_ui_meta#4 (batch H): a paid open / use now waits ResultTimeout x PaidWaitFactor (30 s) before "Try again", so the
# two timeout tests step past that, and the open test also checks the open is still pending at 10 s (a late Ok plays).
PATH = "ServerStorage.Tests.Inventory.InventoryController.spec"
HUNKS = [
    (
        """        t.it("gives up on a missing answer after ResultTimeout", function()
            ready()
            InventoryController:RequestOpen(CRATE, 1)
            InventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout - 0.1)
            t.expect(InventoryController:Inspect().Opening).never.toBeNil()
            InventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)
            t.expect(InventoryController:Inspect().Opening).toBeNil()""",
        """        t.it("gives up on a missing answer after ResultTimeout x PaidWaitFactor (audit client_ui_meta#4: still pending at 10 s)", function()
            ready()
            InventoryController:RequestOpen(CRATE, 1)
            local wait = InventoryController.ResultTimeout * InventoryController.PaidWaitFactor
            InventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)
            t.expect(InventoryController:Inspect().Opening).never.toBeNil() -- (2026-11-12) a slow server's Ok can still land
            InventoryController:Step(1 / 60, w.Now + wait - 0.1)
            t.expect(InventoryController:Inspect().Opening).never.toBeNil()
            InventoryController:Step(1 / 60, w.Now + wait + 0.1)
            t.expect(InventoryController:Inspect().Opening).toBeNil()""",
    ),
    (
        """            InventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)
            t.expect(binder:last("Feedback")).toEqual({ "Feedback", "UseRefused", "XpBoost", Flow.notice("Use", "Timeout") })""",
        """            -- (2026-11-12, audit client_ui_meta#4) a use waits ResultTimeout x PaidWaitFactor before it times out
            InventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout + 0.1)
            t.expect(InventoryController:Inspect().PendingUse).never.toBeNil()
            InventoryController:Step(1 / 60, w.Now + InventoryController.ResultTimeout * InventoryController.PaidWaitFactor + 0.1)
            t.expect(binder:last("Feedback")).toEqual({ "Feedback", "UseRefused", "XpBoost", Flow.notice("Use", "Timeout") })""",
    ),
]
