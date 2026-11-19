# client_ui_lobby#35 for the LIVE shop (Shop v2's ShopPage, the clone of ShopFinal), round 3 after D5: when the page's
# close finishes (from its Step or from the close's own timer, so also when nobody steps the page any more), whatever
# ink is left is cleared at once, as ShopFinal._finishClose (h_shopfinal_2.py).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage"
HUNKS = [
    (
        """    self._phase = "Closed"
    self:_bindPad(false)
    local done = self._closeDone""",
        """    self._phase = "Closed"
    self:_bindPad(false)
    self:_inkCall("Clear") -- (2026-11-12, audit client_ui_lobby#35) nothing of the ink outlives the close
    local done = self._closeDone""",
    ),
]
