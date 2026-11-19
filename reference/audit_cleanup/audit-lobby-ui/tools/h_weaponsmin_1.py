# client_ui_lobby#25: WeaponsScreenMin's Up / Down on an empty search result returned math.clamp(x, 1, 0) (an error per
# key press): nothing to move to, so nothing happens.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenMin"
HUNKS = [
    (
        """        if (k == Enum.KeyCode.Up or k == Enum.KeyCode.Down) and GuiService.SelectedObject == nil then
            local at = table.find(shownRows, item or "") or 1""",
        """        if (k == Enum.KeyCode.Up or k == Enum.KeyCode.Down) and GuiService.SelectedObject == nil then
            if #shownRows == 0 then
                return -- (2026-11-12, audit client_ui_lobby#25) an empty search: math.clamp(x, 1, 0) threw here
            end
            local at = table.find(shownRows, item or "") or 1""",
    ),
]
