# client_ui_lobby#35 for the LIVE shop (Shop v2; ShopPage.ShopInk is ShopFinal.ShopInk's clone with the same Clear): Clear
# finishes the gem flights WITH their onEach, so the counter gets every gem after a quick reopen (as ShopFinal.ShopInk).
# No timer: ShopInk runs only from Step (its spec); the close part is ShopPage._finishClose's (d5_shoppage_3.py).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopInk"
HUNKS = [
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
