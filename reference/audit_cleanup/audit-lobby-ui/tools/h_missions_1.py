# client_ui_meta#22, PassController.Missions: RESET lets go after the Claim timeout when the server never answers (one lost
# answer disabled RESET for the session), and the size / input-kind handlers skip a hidden screen (Shown re-lays it out).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.PassController.Missions"
HUNKS = [
    (
        """    -- claims the server never answered let go
    for _, card in self._cards do""",
        """    -- (2026-11-12, audit client_ui_meta#22) a RESET the server never answered lets go after the Claim timeout too (its
    -- Sending flag was cleared only by the answer: one lost answer disabled RESET for the session)
    if rs.Sending and t - rs.At > (T.Claim.Timeout or 4) then
        self:ResetResult({ Ok = false, Reason = "Timeout" })
    end
    -- claims the server never answered let go
    for _, card in self._cards do""",
    ),
    (
        """    table.insert(self._conns, (root :: GuiObject):GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if self._sizeOverride == nil then
            self:_relayout(false)
        end
    end))
    table.insert(self._conns, UserInputService.LastInputTypeChanged:Connect(function()
        if self._override == nil then""",
        """    -- (2026-11-12, audit client_ui_meta#22) not while hidden: Shown re-lays it out (a gamepad / keyboard switch in a
    -- match re-laid out all 27 cards of a hidden screen)
    table.insert(self._conns, (root :: GuiObject):GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if self._sizeOverride == nil and self._shown then
            self:_relayout(false)
        end
    end))
    table.insert(self._conns, UserInputService.LastInputTypeChanged:Connect(function()
        if self._override == nil and self._shown then""",
    ),
]
