# client_ui_lobby#15 (the ShopPage part; Shop v2's file, its session archived): a 0.3 s per-price cooldown on OWNED /
# SOON clicks (they reach ShopController.OnBuy before the one-purchase guard), as in ShopFinal.
# client_ui_lobby#38 (the wheel part): the layout's wheel is blocked while Roblox's purchase prompt is up (the purchase
# record's Phase "Prompt"), so the page no longer scrolls under the prompt.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage"
HUNKS = [
    (
        """    self:_note("Click:" .. rec.Key)
    local state = rec.State
    if state == "Owned" then
        self:_ctlCall("OnBuy", rec.Key) -- the controller says it is owned (a notice)
        return
    end""",
        """    self:_note("Click:" .. rec.Key)
    local state = rec.State
    if state == "Owned" or state == "Soon" then
        -- (2026-11-12, audit client_ui_lobby#15) 0.3 s per price between these answers (no purchase guard covers them)
        if t - (rec.NoticeAt or -math.huge) < 0.3 then
            return
        end
        rec.NoticeAt = t
    end
    if state == "Owned" then
        self:_ctlCall("OnBuy", rec.Key) -- the controller says it is owned (a notice)
        return
    end""",
    ),
    (
        """            TenFoot = self._ctx.TenFoot,
            OnTouchArea = function(plus: any, which: any)""",
        """            TenFoot = self._ctx.TenFoot,
            -- (2026-11-12, audit client_ui_lobby#38) no page scroll while Roblox's purchase prompt is up
            WheelBlocked = function(): boolean
                local open = self._purchase
                return open ~= nil and open.Phase == "Prompt"
            end,
            OnTouchArea = function(plus: any, which: any)""",
    ),
]
