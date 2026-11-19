# client_ui_lobby#3 (High), the room: a render step that throws closes the room and gives the camera back.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom"
HUNKS = [
    (
        """        local ok, problem = pcall(stepRoom, dt)
        if not ok then
            stepFailed = true -- report once; the transition and the close path keep working
            warn("[Showroom] render step failed: " .. tostring(problem))
        end""",
        """        local ok, problem = pcall(stepRoom, dt)
        if not ok then
            stepFailed = true -- report once; the transition and the close path keep working
            warn("[Showroom] render step failed: " .. tostring(problem))
            -- (2026-11-12, audit client_ui_lobby#3) the room step is the only thing that moves the camera and notices the
            -- lobby view stopping: a room that cannot step closes at once and gives the camera back (it froze for good)
            if phase == "Open" or phase == "Opening" then
                emergencyClose()
            end
        end""",
    ),
]
