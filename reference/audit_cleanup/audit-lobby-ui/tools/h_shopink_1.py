# client_ui_lobby#35: ShopFinal.ShopInk — Clear finishes the gem flights WITH their onEach (the counter got too few after a
# quick reopen), and a Close still ends when nobody steps the ink any more (the hidden screen kept its droplets).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal.ShopInk"
HUNKS = [
    (
        """    table.clear(self._shakes)
    table.clear(self._timers)
    self:_finishGems(true)
    self._closeAt = now + within
end""",
        """    table.clear(self._shakes)
    table.clear(self._timers)
    self:_finishGems(true)
    local closeAt = now + within
    self._closeAt = closeAt
    -- (2026-11-12, audit client_ui_lobby#35) the close ends even when nobody steps the ink any more (the screen hid): what
    -- is left goes once the close time has passed (a Step that got there first cleared _closeAt)
    task.delay(within + 0.05, function()
        if not self._destroyed and self._closeAt == closeAt then
            self:_purge()
        end
    end)
end""",
    ),
    (
        """    table.clear(self._shakes)
    self:_finishGems(false)
    table.clear(self._timers)
    self._closeAt = nil
end""",
        """    table.clear(self._shakes)
    self:_finishGems(true) -- (2026-11-12, audit client_ui_lobby#35) with onEach: the counter gets every gem
    table.clear(self._timers)
    self._closeAt = nil
end""",
    ),
]
