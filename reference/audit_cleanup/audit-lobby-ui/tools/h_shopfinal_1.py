# ShopFinal (the 11-05 shop, today Shop v2's rollback): #15 a 0.3 s per-key cooldown on OWNED / SOON price clicks,
# #23 marked bound only after a good ShopController:Bind (a Bind error left the shop with no buy action) and a dead
# binder ignores SetCounters / Notice (ShopController keeps the last binder; it has no Unbind).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopFinal"
HUNKS = [
    (
        """    self._ctlBound = true
    local ok, result = pcall(controller.Bind, controller, self)
    if not ok then
        warn("[ShopFinal] ShopController:Bind failed: " .. tostring(result))
    elseif type(result) == "table" then
        self:SetActions(result)
    end""",
        """    local ok, result = pcall(controller.Bind, controller, self)
    if not ok then
        -- (2026-11-12, audit client_ui_lobby#23) not bound: the next Open tries again (the flag used to be set first, so
        -- one Bind error left the shop selling nothing with frozen counters)
        if not self._failed.Bind then
            self._failed.Bind = true
            warn("[ShopFinal] ShopController:Bind failed: " .. tostring(result))
        end
        return
    end
    self._ctlBound = true
    if type(result) == "table" then
        self:SetActions(result)
    end""",
    ),
    (
        """    local state = rec.State
    if state == "Owned" then
        self:_ctlCall("OnBuy", rec.Key) -- the controller says it is owned (a notice)
        return
    end
    if state == "Soon" then""",
        """    local state = rec.State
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
    end
    if state == "Soon" then""",
    ),
    (
        """function Binder.SetCounters(self: any, coins: any, gems: any)
    self:_setCounter("Coins", coins, true)""",
        """function Binder.SetCounters(self: any, coins: any, gems: any)
    if self._destroyed then
        return -- (audit client_ui_lobby#23) ShopController keeps the last binder: a dead one ignores it
    end
    self:_setCounter("Coins", coins, true)""",
    ),
    (
        """function Binder.Notice(self: any, text: any, kind: any)
    local toast = textOf(self._p.Toast)""",
        """function Binder.Notice(self: any, text: any, kind: any)
    if self._destroyed then
        return -- (audit client_ui_lobby#23)
    end
    local toast = textOf(self._p.Toast)""",
    ),
]
