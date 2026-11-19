# client_ui_lobby#3 + #4 (High), the Test Range: a throwing frame or a failed build closes the range and gives the camera
# back; the wipe's covered() builds nothing for a session destroyed or closed while the wipe ran.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range"
HUNKS = [
    (
        """        if not ok then
            warn("[TestRange] step failed: " .. tostring(problem))
        end""",
        """        if not ok then
            warn("[TestRange] step failed: " .. tostring(problem))
            -- (2026-11-12, audit client_ui_lobby#3) a frame that throws closes the range and gives the camera back (it
            -- warned every frame with the camera, the mouse lock and the input still taken)
            if phase == "Open" or phase == "Opening" then
                emergencyClose()
            end
        end""",
    ),
    (
        """            coveredDone = true
            safe(args.OnCovered, "Open OnCovered")
            local okBuild, problem = pcall(build)
            if not okBuild then
                warn("[TestRange] building the range failed: " .. tostring(problem))
            end
            changed()""",
        """            coveredDone = true
            -- (2026-11-12, audit client_ui_lobby#4) the wipe waited: build nothing for a session destroyed or closed
            -- meanwhile (the hall, render step, input, camera and mouse lock were made after a Destroy)
            if destroyed or phase ~= "Opening" then
                return
            end
            safe(args.OnCovered, "Open OnCovered")
            local okBuild, problem = pcall(build)
            if not okBuild or frames == nil then
                -- (audit client_ui_lobby#3) no hall: the camera, the mouse and the lobby view go back at once
                warn("[TestRange] building the range failed: " .. tostring(if okBuild then "no hall" else problem))
                emergencyClose()
                return
            end
            changed()""",
    ),
]
