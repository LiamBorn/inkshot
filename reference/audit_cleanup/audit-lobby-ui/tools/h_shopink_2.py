# client_ui_lobby#35, round 2 (2026-11-12 21:45Z): ShopInk's own spec pins "runs only from Step: no connections, threads,
# waits or tweens of its own", so round 1's close timer (task.delay) goes again: Close is back to its original code. The
# "a close still ends when nobody steps the ink" part moves to its caller (ShopFinal._finishClose clears the ink: the
# finding's own fix, "step until done", from the binder that owns the clock). Round 1's Clear-with-onEach stays.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal.ShopInk"
HUNKS = [
    (
        """    self:_finishGems(true)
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
        """    self:_finishGems(true)
    self._closeAt = now + within
end""",
    ),
]
