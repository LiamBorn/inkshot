# client_ui_lobby#7 (watchdog in TELEPORTING...) and #10 (an unconfirmed leave is sent once more), MatchmakingModel.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController.MatchmakingModel"
HUNKS = [
    (
        """    | "Done"
    | "Gone"
""",
        """    | "Done"
    | "Gone"
    | "TimedOut" -- (2026-11-12, audit client_ui_lobby#7) TELEPORTING... with no word from the server: back to Idle
    | "LeaveAgain" -- (2026-11-12, audit client_ui_lobby#10) the leave was not confirmed: the controller sends it again
""",
    ),
    (
        """Model.DryTime = 0.32 -- s the banner takes to dry (InkSplat dry at x2)
""",
        """Model.DryTime = 0.32 -- s the banner takes to dry (InkSplat dry at x2)
-- (2026-11-12, audit client_ui_lobby#7) s in TELEPORTING... without a word from the server (a lost QueueStatus) before
-- the client gives up: the player sat behind the teleport screen and every Join was refused as "InMatch"
Model.TeleportWatchdog = 30
""",
    ),
    (
        """    elseif state == "Found" or state == "Joining" then
        if queueId ~= nil then
            m.QueueId = queueId
        end
""",
        """    elseif state == "Found" or state == "Joining" then
        if queueId ~= nil then
            m.QueueId = queueId
        end
        if m.State == "Teleporting" then
            m.Since = now -- (audit client_ui_lobby#7) the server still has the match: the watchdog starts again
        end
""",
    ),
    (
        """    if m.LeaveAt ~= nil and now - (m.LeaveAt :: number) >= Model.RequestTimeout then
        m.LeaveAt = nil
    end""",
        """    if m.LeaveAt ~= nil and now - (m.LeaveAt :: number) >= Model.RequestTimeout then
        m.LeaveAt = nil
        -- (2026-11-12, audit client_ui_lobby#10) no Idle came back for the leave (dropped?): the controller sends it once
        -- more, so a match formed for a search the player cancelled can't take them (the cancel was only on screen)
        if m.State == "Idle" or m.State == "Cancelled" then
            return { Kind = "LeaveAgain", QueueId = m.QueueId }
        end
    end""",
    ),
    (
        """    elseif state == "Cancelled" then
        local hold = if m.Note ~= nil then Model.NoteHold else Model.CancelHold""",
        """    elseif state == "Teleporting" then
        -- (2026-11-12, audit client_ui_lobby#7) no word from the server for TeleportWatchdog s: back to Idle (the
        -- controller takes the teleport screen down)
        if now - m.Since >= Model.TeleportWatchdog then
            local queueId = m.QueueId
            Model.reset(m, now)
            return { Kind = "TimedOut", QueueId = queueId }
        end
    elseif state == "Cancelled" then
        local hold = if m.Note ~= nil then Model.NoteHold else Model.CancelHold""",
    ),
]
