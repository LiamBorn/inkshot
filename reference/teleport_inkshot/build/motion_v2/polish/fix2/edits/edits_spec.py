# polish fix round 2: MapDiorama.spec edit pairs ('»' = tab). The new test's body is edits/spec_test.lua (tabs as is).
import os
def T(s):
    return s.replace('»', '\t')

HERE = os.path.dirname(os.path.abspath(__file__))
TEST = open(os.path.join(HERE, 'spec_test.lua'), encoding='utf-8').read()

EDITS = [
    # 1. the header: a fix round 2 bullet
    (T('''»    springs through them (a source contract).
]]
'''), T('''»    springs through them (a source contract).
»  * (motion v2 polish fix round 2; motion_v2/CHANGES.md "Polish fix round 2") A Super Jump launch that comes mid-crane
»    (a peek let go during the charge, damage closing the map, a launch while the crane still opens) never flips the
»    view: seedTurn takes closeTurn's seed only where the switch moves the view no faster than SeedSpeed (600
»    degrees/s) over its frame (the top, just off it, nearly down) and keeps the crane's way otherwise; launches at k
»    0.9..0.3 while closing and 0.5 / 0.8 while opening, at 30 / 60 / 144 fps, turn at most 1500 degrees/s past the
»    flight camera's own turn in every frame (round 1's seed: up to about 26000), and a launch one frame after
»    letting go still closes the short way; MapController takes the seed through seedTurn with the crane it showed
»    before this frame's step (the source contract).
]]
''')),
    # 2. the new test, before the flick test
    (T('''»»-- (motion v2 polish) issue 3: a flick glides; slower moves pass straight through
'''), TEST + T('''»»-- (motion v2 polish) issue 3: a flick glides; slower moves pass straight through
''')),
    # 3. the source contract: the seed goes through seedTurn with the crane shown before the step
    (T('''»»-- lookFilter, the crane's turn is fed back every frame and seeded once per Super Jump launch. A source contract, read
»»-- in Edit mode (skipped where Source can't be read)
'''), T('''»»-- lookFilter, the crane's turn is fed back every frame and seeded once per Super Jump launch (fix round 2: through
»»-- seedTurn, with the crane the player saw before this frame's step). A source contract, read in Edit mode (skipped
»»-- where Source can't be read)
''')),
    (T('''»»»»"craneTurn = MapCamera.closeTurn(camera.CFrame, pose, launchTurn(camera.CFrame))",
'''), T('''»»»»"local seed = MapCamera.closeTurn(camera.CFrame, pose, launchTurn(camera.CFrame))",
»»»»"local way = MapCamera.seedTurn(camera.CFrame, camera.FieldOfView, pose, look, MapCursor.ease(craneShown), craneTurn, seed, dt)",
»»»»"craneTurn = way",
''')),
    (T('''»»»-- the old inline choices are gone (one place picks the aim and the springs)
'''), T('''»»»-- (fix round 2) the seed checks the crane shown before this frame's step; round 1's direct seed is gone
»»»local shown = string.find(source, "local craneShown = cameraK", 1, true)
»»»local step = string.find(source, "cameraK = MapCursor.stepOpen(cameraK, craneOpen", 1, true)
»»»t.expect(shown ~= nil and step ~= nil and (shown :: number) < (step :: number)).toBe(true)
»»»t.expect(has("craneTurn = MapCamera.closeTurn(")).toBe(false)
»»»-- the old inline choices are gone (one place picks the aim and the springs)
''')),
]
