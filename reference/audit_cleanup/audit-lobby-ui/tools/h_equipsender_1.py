# client_ui_meta#11, EquipSender: a pending select / equip / save is cleared only when its fire went out (a failed fire
# was lost with no retry; it now waits for the next token).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipController.EquipSender"
HUNKS = [
    (
        """    if selection ~= nil and take(self, "RequestSelectLoadout", now) then
        self._select = nil
        send(self, "RequestSelectLoadout", { Index = selection })
    end""",
        """    -- (2026-11-12, audit client_ui_meta#11) each pending request is cleared only when its fire went out (a failed fire
    -- used to lose the pick with no retry; it now tries again with the next token)
    if selection ~= nil and take(self, "RequestSelectLoadout", now) then
        if send(self, "RequestSelectLoadout", { Index = selection }) then
            self._select = nil
        end
    end""",
    ),
    (
        """    if equip ~= nil and take(self, "RequestEquipLoadout", now) then
        self._equip = nil
        send(self, "RequestEquipLoadout", equip.Payload)
    end""",
        """    if equip ~= nil and take(self, "RequestEquipLoadout", now) then
        if send(self, "RequestEquipLoadout", equip.Payload) and self._equip == equip then
            self._equip = nil
        end
    end""",
    ),
    (
        """        if (force or now >= item.Due) and take(self, "RequestSaveLoadout", now) then
            self._saves[index] = nil
            send(self, "RequestSaveLoadout", item.Payload)
        end""",
        """        if (force or now >= item.Due) and take(self, "RequestSaveLoadout", now) then
            if send(self, "RequestSaveLoadout", item.Payload) and self._saves[index] == item then
                self._saves[index] = nil
            end
        end""",
    ),
]
