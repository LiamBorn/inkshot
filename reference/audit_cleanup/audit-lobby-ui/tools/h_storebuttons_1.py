# client_ui_lobby#46 (the tween part), StoreButtons: the price button's light band (a RepeatCount -1 tween) goes with
# the handle's Destroy (it kept sweeping a re-bound or rolled-back card).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.StoreButtons"
HUNKS = [
    (
        """    if priceBtn ~= nil then
        StoreButtons.Band(priceBtn, StoreButtons.ShinePeriod, 2)
    end
    show(false)""",
        """    -- (2026-11-12, audit client_ui_lobby#46) kept: its endless sweep goes with Destroy
    local band: Frame? = nil
    if priceBtn ~= nil then
        band = StoreButtons.Band(priceBtn, StoreButtons.ShinePeriod, 2)
    end
    show(false)""",
    ),
    (
        """        for _, connection in connections do
            connection:Disconnect()
        end
        table.clear(connections)
    end

    return self
end

return StoreButtons""",
        """        for _, connection in connections do
            connection:Disconnect()
        end
        table.clear(connections)
        if band ~= nil then
            band:Destroy() -- (audit client_ui_lobby#46) its RepeatCount -1 tween goes with it
            band = nil
        end
    end

    return self
end

return StoreButtons""",
    ),
]
