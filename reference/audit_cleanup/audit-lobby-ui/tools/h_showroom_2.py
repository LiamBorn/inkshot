# client_ui_lobby#27, the room: Exit works in Opening / Open even when the room has no frames (a failed scene), and
# every Close during "Opening" is answered (a list, not one slot). Applied on after/.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom"
HUNKS = [
    (
        """        Action = function(action: Input.Action, began: boolean)
            if not isOpenForInput() then
                return
            end""",
        """        Action = function(action: Input.Action, began: boolean)
            -- (2026-11-12, audit client_ui_lobby#27) Exit also without a room (a scene that failed to open): Esc / B could
            -- not leave a dead showroom screen
            if not isOpenForInput() and not (action == "Exit" and (phase == "Open" or phase == "Opening")) then
                return
            end""",
    ),
    (
        """        if phase == "Opening" then
            pendingClose = request -- the TV-on finishes first, then the TV-off plays
            state.Open = false
            return
        end""",
        """        if phase == "Opening" then
            -- (2026-11-12, audit client_ui_lobby#27) every caller is answered (a second Close used to replace the first)
            table.insert(closeCallbacks, request)
            pendingClose = pendingClose or {} -- the TV-on finishes first, then the TV-off plays
            state.Open = false
            return
        end""",
    ),
]
