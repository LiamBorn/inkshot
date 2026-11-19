# client_ui_lobby#38 (the wheel part), LobbyController.Screens.ShopPage.ShopLayout (Shop v2's file, its session archived):
# the page's wheel does nothing while the binder says so (WheelBlocked: Roblox's purchase prompt is up), so the page no
# longer scrolls under the prompt. Without the option nothing changes.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopLayout"
HUNKS = [
    (
        """    local pop = self._p.Pop
    if pop ~= nil and pop.Visible then
        return false
    end
    local ok, focused = pcall(function(): TextBox?""",
        """    local pop = self._p.Pop
    if pop ~= nil and pop.Visible then
        return false
    end
    -- (2026-11-12, audit client_ui_lobby#38) not under Roblox's purchase prompt (the binder's WheelBlocked option)
    local blocked = self._opts.WheelBlocked
    if type(blocked) == "function" and blocked() == true then
        return false
    end
    local ok, focused = pcall(function(): TextBox?""",
    ),
]
