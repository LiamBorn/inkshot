# client_ui_lobby#35, the close part (2026-11-12 21:45Z, moved here from ShopInk, whose spec forbids its own timers): when
# the screen's close finishes (from its Step or from the close's own timer, so also when nobody steps the screen any
# more), whatever ink is left is cleared at once (Clear finishes the gem flights with their onEach), instead of pooled
# droplets staying under the hidden gui until the next open.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal"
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
