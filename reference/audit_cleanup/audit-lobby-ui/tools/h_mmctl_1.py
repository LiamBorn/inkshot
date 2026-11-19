# client_ui_lobby#7 #8 #9 #10, MatchmakingController: the watchdog's outcome, Done resets the teleport flags, a dropped
# wipe record still opens (and swap checks the model), an unconfirmed leave is sent again.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchmakingController"
HUNKS = [
    (
        """-- under the wipe's cover: the banner leaves, then the teleport screen goes up (TeleportScreen.Show hides every screen""",
        """-- (2026-11-12, audit client_ui_lobby#9) a wipe record dropped before its time still opens (its cover never stays up)
local function releaseWipe()
    local current = wipe
    wipe = nil
    local handle = if current ~= nil then current.Handle else nil
    if handle ~= nil then
        pcall(function()
            handle:Release()
        end)
    end
end

-- under the wipe's cover: the banner leaves, then the teleport screen goes up (TeleportScreen.Show hides every screen""",
    ),
    (
        """    if wipe ~= current or current.CoveredAt ~= nil then
        return
    end
    current.CoveredAt = now""",
        """    if wipe ~= current or current.CoveredAt ~= nil then
        return
    end
    -- (2026-11-12, audit client_ui_lobby#9) the match went away while the wipe closed (a failed teleport, the server's
    -- Idle): no teleport screen over a search; the wipe just opens again
    local state = model.State
    if state ~= "Found" and state ~= "Teleporting" and state ~= "Starting" then
        releaseWipe()
        return
    end
    current.CoveredAt = now""",
    ),
    (
        """            teleportShown = false
            wipe = nil
            clearBanner()""",
        """            teleportShown = false
            releaseWipe() -- (audit client_ui_lobby#9) the lime cover still opens
            clearBanner()""",
    ),
    (
        """        else
            if landed then
                call("ShowCancel")
            else
                scheduleLand(now)
            end
        end
    elseif kind == "Done" then
        wipeAt = nil
        if landed and not teleportShown then
            call("HideCancel")
            call("Dry", 0)
        elseif not teleportShown then
            clearBanner()
        end
    elseif kind == "Gone" then""",
        """        else
            releaseWipe() -- (audit client_ui_lobby#9) a lime wipe still closing opens again (no teleport screen)
            if landed then
                call("ShowCancel")
            else
                scheduleLand(now)
            end
        end
    elseif kind == "Done" then
        wipeAt = nil
        if landed and not teleportShown then
            call("HideCancel")
            call("Dry", 0)
        elseif not teleportShown then
            clearBanner()
        end
        -- (2026-11-12, audit client_ui_lobby#8) the run is over: the next search prepares and wipes again. A given-up
        -- teleport (a reason) also takes the teleport screen down through its own wipe; a match that goes on (no reason:
        -- the Studio trip, the teleport itself) keeps it for its arrival.
        prepared = false
        local current = wipe
        if current ~= nil and current.CoveredAt == nil then
            releaseWipe()
        end
        if teleportShown then
            teleportShown = false
            if out.Reason ~= nil then
                teleportCall("SetPhase", "Failed", {})
            end
        end
    elseif kind == "TimedOut" then
        -- (2026-11-12, audit client_ui_lobby#7) no word from the server in TELEPORTING...: the teleport screen and the
        -- banner go; the player can search again
        wipeAt = nil
        prepared = false
        releaseWipe()
        if teleportShown then
            teleportShown = false
            teleportCall("SetPhase", "Failed", {})
        end
        clearBanner()
    elseif kind == "LeaveAgain" then
        -- (2026-11-12, audit client_ui_lobby#10) the leave was not confirmed (no Idle): sent once more
        local ok, problem = pcall(env.Fire, "RequestLeaveQueue", {})
        if not ok then
            warnOnce("FireLeave", "RequestLeaveQueue failed: " .. tostring(problem))
        end
    elseif kind == "Gone" then""",
    ),
    (
        """        Model.reset(model, env.Clock())
        wipeAt = nil
        wipe = nil
        prepared = false""",
        """        Model.reset(model, env.Clock())
        wipeAt = nil
        releaseWipe() -- (audit client_ui_lobby#9) the lime cover still opens
        prepared = false""",
    ),
]
