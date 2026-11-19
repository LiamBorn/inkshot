# polish 2: MapController edit pairs ('»' = tab).
def T(s):
    return s.replace('»', '\t')


EDITS = [
    # 1. the module header
    (T('''»    so it never spins the long way.
»    Rollbacks: MapCamera's LookTuning attribute "V1" = the first 2026-10-16 Look-to exactly (yaw,
'''), T('''»    so it never spins the long way. (polish 2; motion_v2/CHANGES.md "Polish 2") The crane is MapCamera.blend's
»    "Framed" path: the look-at crane's framing with a continuous heading (craneTurn still fed back) and the roll
»    applied once; the mouse and the DevBridge cursor drive stiffer springs (MapCamera.lookFilter: Look.Mouse, about
»    60 ms behind the cursor; the pad Look.Pad, a touch drag Look's own) and the DevBridge cursor is not slewed
»    (MapCamera.aimFor), so Studio captures reach the look.
»    Rollbacks: MapCamera's LookTuning attribute "V1" = the first 2026-10-16 Look-to exactly (yaw,
''')),
    # 2. the look source's aim and springs
    (T('''»»-- (2026-10-16, Teleporting D3 / D13 / M1) look toward the cursor or the dragging finger, on springs; the goal holds
»»-- while a pick waits for the server or charges (and through the flight's hand-over). (motion v2 polish) The mouse /
»»-- stick target slews (Look.Slew: a flick glides; V1 none) and a touch drag follows as it was; the pad's stick
»»-- cursor is already smooth, so it drives lighter springs (Look.Pad; V1 nil = the same springs)
»»local target, source = lookTargetNow(viewport)
»»cameraSource = source
»»if pending == nil and localJump == nil then
»»»cameraAim = if source == "Touch" then target else MapCamera.slewAim(cameraAim, target, dt)
»»»cameraGoal = MapCamera.lookGoal(fit :: MapCamera.Fit, cameraAim, cameraRoom)
»»end
»»cameraLook = MapCamera.stepLook(cameraLook, cameraGoal, dt, if source == "Pad" then MapCamera.Look.Pad else nil)
'''), T('''»»-- (2026-10-16, Teleporting D3 / D13 / M1) look toward the cursor or the dragging finger, on springs; the goal holds
»»-- while a pick waits for the server or charges (and through the flight's hand-over). (motion v2 polish) The mouse /
»»-- stick target slews (Look.Slew: a flick glides; V1 none) and a touch drag follows as it was; the pad's stick
»»-- cursor is already smooth, so it drives lighter springs (Look.Pad; V1 nil = the same springs). (polish 2) The
»»-- DevBridge cursor is not slewed either, and the mouse / DevBridge cursor drive Look.Mouse (MapCamera.aimFor /
»»-- lookFilter; V1: every source as before)
»»local target, source = lookTargetNow(viewport)
»»cameraSource = source
»»if pending == nil and localJump == nil then
»»»cameraAim = MapCamera.aimFor(source, cameraAim, target, dt)
»»»cameraGoal = MapCamera.lookGoal(fit :: MapCamera.Fit, cameraAim, cameraRoom)
»»end
»»cameraLook = MapCamera.stepLook(cameraLook, cameraGoal, dt, MapCamera.lookFilter(source))
''')),
    # 3. the launch seed's comment
    (T('''»-- V2's "Arc" crane only (blend ignores the turn on the V1 / Lean look-at crane)
'''), T('''»-- V2's crane only (the "Framed" path; blend ignores the turn on the V1 / Lean look-at crane)
''')),
    # 4. DevBridge: which springs the look runs
    (T('''»»»Slew = MapCamera.Look.Slew,
'''), T('''»»»Slew = MapCamera.Look.Slew,
»»»-- (polish 2) the springs this source drives: "Mouse" (Look.Mouse: the mouse, the DevBridge cursor), "Pad", "Look"
»»»Filter = if MapCamera.lookFilter(cameraSource) == nil
»»»»then "Look"
»»»»elseif MapCamera.lookFilter(cameraSource) == MapCamera.Look.Pad then "Pad"
»»»»else "Mouse",
''')),
]
