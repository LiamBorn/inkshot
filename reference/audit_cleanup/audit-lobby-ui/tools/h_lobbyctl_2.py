# client_ui_lobby#40 (the deploy-wipe part), LobbyController: a deploy splatter whose Done never came is dropped once the
# flow's EnterTimeout has passed, so the next spawn gets its wipe (each later spawn waited out the 6 s timeout).
# The start time is a module field: this script's top level is at Luau's 200-local limit. Applied on after/ (round 2).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController"
HUNKS = [
    (
        """local function startSplatter()
    if splatter ~= nil then
        return
    end""",
        """local function startSplatter()
    if splatter ~= nil then
        -- (2026-11-12, audit client_ui_lobby#40) a splatter whose Done never came (a wipe that could not finish) is
        -- dropped after the flow's EnterTimeout: every later spawn used to skip its wipe and wait out the timeout
        if os.clock() - ((LobbyController :: any).SplatterAt or -math.huge) <= LobbyFlow.EnterTimeout then
            return
        end
        local stale = splatter
        splatter = nil
        pcall(function()
            stale:Cancel()
        end)
    end""",
    ),
    (
        """    splatter = handle
    handle.Covered:Connect(function()""",
        """    splatter = handle
    ;(LobbyController :: any).SplatterAt = os.clock() -- (audit client_ui_lobby#40) a module field, not a local
    handle.Covered:Connect(function()""",
    ),
    (
        """    else
        task.delay(SELECT_SPACING - (now - lastSelectAt), function()
            local selection = pendingSelect
            if selection ~= nil and selection.Index == index then
                lastSelectAt = os.clock()
                fire("RequestSelectLoadout", { Index = index })
            end
        end)
    end""",
        """    else
        -- (2026-11-12, audit client_ui_lobby#39) only the latest click's timer sends (each click inside the spacing used
        -- to schedule its own, so A, B, A sent A twice)
        local mine = pendingSelect
        task.delay(SELECT_SPACING - (now - lastSelectAt), function()
            local selection = pendingSelect
            if selection ~= nil and selection == mine and selection.Index == index then
                lastSelectAt = os.clock()
                fire("RequestSelectLoadout", { Index = index })
            end
        end)
    end""",
    ),
]
