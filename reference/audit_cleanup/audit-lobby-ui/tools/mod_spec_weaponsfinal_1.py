# Modular (2026-11-13, client_ui_lobby#37), ServerStorage.Tests.Lobby.WeaponsScreenFinal.spec: BUY's request is the item
# and skin only now (Price / Owned were never read by the buy path; the price is the server's), so the test pins that
# the entry carries no Price instead of today's price.
PATH = "ServerStorage.Tests.Lobby.WeaponsScreenFinal.spec"
HUNKS = [
    (
        """        t.it("one press buys: exactly one purchase goes out, with the item and its price", function()""",
        """        t.it("one press buys: exactly one purchase goes out, with the item (no price: the server's, audit #37)", function()""",
    ),
    (
        """            t.expect(r.Sent[1].Price).toBe(M.price("InkBurstRifle", r.Ctx))""",
        """            t.expect(r.Sent[1].Price).toBeNil() -- (2026-11-13, audit Modular client_ui_lobby#37) was M.price(...): never read""",
    ),
]
