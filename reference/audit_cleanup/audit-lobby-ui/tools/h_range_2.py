# client_ui_lobby#27, the Test Range: every Close during "Opening" is answered (a list, not one slot), Exit re-arms in
# Opening too, and a wipe that never reveals can't hold the player in "Opening" (OpeningTimeout). Applied on after/.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"
HUNKS = [
    (
        """Range.HudAfter = 0.9 -- s after it: the HUD fades in (the landing + 0.6, R2)
""",
        """Range.HudAfter = 0.9 -- s after it: the HUD fades in (the landing + 0.6, R2)
-- (2026-11-12, audit client_ui_lobby#27) s an open waits for its wipe's reveal before it finishes without it
Range.OpeningTimeout = 8
""",
    ),
    (
        """            if exiting and phase == "Open" and t - exitAt > 1 then""",
        """            if exiting and (phase == "Open" or phase == "Opening") and t - exitAt > 1 then -- (audit #27: Opening too)""",
    ),
    (
        """        if not wipe(tierInfo.Face, covered, revealed) then
            covered()
            revealed()
        end
        return true""",
        """        if not wipe(tierInfo.Face, covered, revealed) then
            covered()
            revealed()
        else
            -- (2026-11-12, audit client_ui_lobby#27) a wipe that never reveals can't keep the player in "Opening" (Exit
            -- only queued a close there): after OpeningTimeout s the open finishes without it
            task.delay(Range.OpeningTimeout, function()
                if not destroyed and phase == "Opening" and openArgs == args then
                    covered()
                    revealed()
                end
            end)
        end
        return true""",
    ),
    (
        """        if phase == "Opening" then
            pendingClose = request
            return
        end
        table.insert(closeCallbacks, request)
        startClose()""",
        """        if phase == "Opening" then
            -- (2026-11-12, audit client_ui_lobby#27) every caller is answered (a second Close used to replace the first);
            -- the open finishes first, then the close plays
            table.insert(closeCallbacks, request)
            pendingClose = pendingClose or {}
            return
        end
        table.insert(closeCallbacks, request)
        startClose()""",
    ),
]
