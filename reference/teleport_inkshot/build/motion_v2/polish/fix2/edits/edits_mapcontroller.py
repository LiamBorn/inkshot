# polish fix round 2: MapController edit pairs ('»' = tab). Kept clear of the lines another in-flight session
# ("polish2") plans to replace (the header's "so it never spins the long way." / Rollbacks lines, the look-source block,
# the seed's "V2's "Arc" crane only" comment line and the DevBridge Slew line).
def T(s):
    return s.replace('»', '\t')


EDITS = [
    # 1. the header
    (T('''»    camera will be (MapCamera.closeTurn / flightTurn with CameraConfig.Flight, once per launch: craneLaunchSeeded),
'''), T('''»    camera will be (MapCamera.closeTurn / flightTurn with CameraConfig.Flight, once per launch: craneLaunchSeeded;
»    polish fix round 2: only where the switch barely shows, MapCamera.seedTurn; mid-crane it keeps its way),
''')),
    # 2. state
    (T('''local craneLaunchSeeded = false
'''), T('''local craneLaunchSeeded = false
-- (polish fix round 2) whether that launch came mid-crane, so the crane kept its own way round (MapCamera.seedTurn)
local craneLaunchKept = false
''')),
    # 3. reset with the seed flag
    (T('''»»craneLaunchSeeded = false -- (polish fix round 1) the next launch seeds its close again
'''), T('''»»craneLaunchSeeded = false -- (polish fix round 1) the next launch seeds its close again
»»craneLaunchKept = false
''')),
    # 4. the crane the player sees, before this frame's step
    (T('''»local craneOpen = openFactor > 0 and mapHeld() and not travelling
»cameraK = MapCursor.stepOpen(cameraK, craneOpen, MapCamera.craneDt(dt, craneOpen))
'''), T('''»local craneOpen = openFactor > 0 and mapHeld() and not travelling
»local craneShown = cameraK -- (polish fix round 2) the crane the player saw last frame (the launch seed's check)
»cameraK = MapCursor.stepOpen(cameraK, craneOpen, MapCamera.craneDt(dt, craneOpen))
''')),
    # 5. the seed, gated
    (T('''»if travelling and not craneLaunchSeeded and MapCamera.Crane.Path ~= "LookAt" then
»»craneLaunchSeeded = true
»»craneTurn = MapCamera.closeTurn(camera.CFrame, pose, launchTurn(camera.CFrame))
»end
'''), T('''»if travelling and not craneLaunchSeeded and MapCamera.Crane.Path ~= "LookAt" then
»»craneLaunchSeeded = true
»»-- (polish fix round 2) only where the switch moves the view no faster than MapCamera.SeedSpeed this frame (the
»»-- crane at the top, just off it, or nearly down): a launch mid-crane (a peek let go during the charge, damage
»»-- closing the map, a launch while it still opens) keeps the crane's own way round; fix round 1 swung the view up
»»-- to 180 degrees in one frame there
»»local seed = MapCamera.closeTurn(camera.CFrame, pose, launchTurn(camera.CFrame))
»»local way = MapCamera.seedTurn(camera.CFrame, camera.FieldOfView, pose, look, MapCursor.ease(craneShown), craneTurn, seed, dt)
»»craneLaunchKept = way ~= seed
»»craneTurn = way
»end
''')),
    # 6. DevBridge
    (T('''»»»LaunchSeeded = craneLaunchSeeded, -- (polish fix round 1) this launch's close has its way round seeded
'''), T('''»»»LaunchSeeded = craneLaunchSeeded, -- (polish fix round 1) this launch's close has its way round seeded
»»»LaunchKept = craneLaunchKept, -- (polish fix round 2) it came mid-crane: the crane kept its own way round
''')),
]
