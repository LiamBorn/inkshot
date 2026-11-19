# polish 2: MapDiorama.spec edit pairs ('»' = tab).
def T(s):
    return s.replace('»', '\t')


BEFORE = open('/Users/liamsantos/Roblox Splatoon/reference/teleport_inkshot/build/motion_v2/polish2/before/spec__SuperJump__Map__MapDiorama__spec.lua', encoding='utf-8').read()


def turns_once():
    head = T("""»»»if MapCamera.Crane.Path ~= "Arc" then
»»»»t.expect(MapCamera.Crane.Path).toBe("LookAt") -- V1 / Lean: the look-at crane, unchanged
""")
    a = BEFORE.index(head)
    tail = T("""»»»-- no speed step anywhere along the crane""")
    b = BEFORE.index(tail, a)
    old = BEFORE[a:b]
    new = old.replace(T('»»»if MapCamera.Crane.Path ~= "Arc" then\n'), T('»»»if MapCamera.Crane.Path ~= "Framed" then\n'), 1)
    new = new.replace(T("""»»»-- 16 facings x 3 spots (the own base's end, the middle, a side) x 3 cursors x 30 / 60 / 144 fps
"""), T("""»»»-- 16 facings x 3 spots (the own base's end, the middle, a side) x 3 cursors x 30 / 60 / 144 fps, the gameplay
»»»-- camera looking 60 degrees down to 66 up
"""), 1)
    new = new.replace(T("""»»»-- (fix round 1) the "Arc" crane tips the view down with the climbing lens to keep the stage in frame, so facing
»»»-- the stage's way turns faster than the polish build's "Turn" crane (about 240), still well under the look-at
»»»-- crane's 900-1100; the half-turn's peak is unchanged
»»»local MAX_SPEED = math.rad(900) -- per second: a half-turn crane (facing the own base) peaks at about 815
»»»local MAX_AWAY = math.rad(500) -- facing the stage shot's way (about 400)
»»»local MAX_ACCEL = math.rad(16000) -- per second squared (about 13400 at worst; the look-at crane: 140k-3M)
"""), T("""»»»-- (polish 2) the "Framed" crane keeps the look-at crane's framing, so it tips the view down onto the stage as the
»»»-- lens starts climbing and turns a sideways view toward it early: about 1060 deg/s at worst (17.7 degrees a frame
»»»-- at 60 fps; the look-at crane: 9300, and 155 degrees in one frame facing the own base), about 630 facing the
»»»-- stage's way; a half-turn (facing the own base) swings round evenly at about 960
»»»local MAX_SPEED = math.rad(1300) -- per second (under 22 degrees a frame at 60 fps)
»»»local MAX_AWAY = math.rad(800) -- facing the stage shot's way, 12 degrees down (about 630)
»»»local MAX_ACCEL = math.rad(32000) -- per second squared (about 24900 at worst; the look-at crane: 140k-3M)
"""), 1)
    # the pitch loop: everything from "local gameplay = gameplayFacing(spot, 22.5 * i)" to the end of the facing loop
    inner_start = new.index(T("»»»»»»local gameplay = gameplayFacing(spot, 22.5 * i)\n"))
    inner_end = new.index(T("»»»»»end\n»»»»end\n»»»end\n"), inner_start)
    body = new[inner_start:inner_end]
    body = body.replace(T("»»»»»»local gameplay = gameplayFacing(spot, 22.5 * i)\n"), T("»»»»»»local gameplay = gameplayFacing(spot, 22.5 * i, pitch)\n"), 1)
    body = body.replace('string.format("%d fps, spot %d, facing %.1f, cursor %d", fps, s, 22.5 * i, c)',
                        'string.format("%d fps, spot %d, facing %.1f, pitch %d, cursor %d", fps, s, 22.5 * i, pitch, c)', 1)
    body = body.replace("if speedPeak > (if i == 0 then MAX_AWAY else MAX_SPEED) then",
                        "if speedPeak > (if i == 0 and pitch == -12 then MAX_AWAY else MAX_SPEED) then", 1)
    lines = body.split('\n')
    body = '\n'.join(('\t' + ln) if ln else ln for ln in lines)
    body = T("»»»»»»for _, pitch in { -60, -12, 30, 66 } do\n") + body + T("»»»»»»end\n")
    new = new[:inner_start] + body + new[inner_end:]
    assert new.count('pitch') >= 4
    return (old, new)


TURNS_ONCE = turns_once()


EDITS = [
    # 1. the header
    (T('''»    long way); closeTurn / flightTurn / craneEase themselves.
]]
'''), T('''»    long way); closeTurn / flightTurn themselves.
»  * (motion v2 polish 2; motion_v2/CHANGES.md "Polish 2") The crane is Crane.Path "Framed": the look-at crane's framing
»    (the whole stage box in view for at least 65 % (the stage's way) / 60 % (sideways) of the moving open, the look-at
»    crane's own 70-74 %; the stage centre on screen from k 0.4) with a continuous heading and the roll applied once
»    (roll x craneWeight); from 16 facings, gameplay pitch -60..+66, 30 / 60 / 144 fps it turns at most 1300 degrees
»    per second (under 22 degrees a frame at 60 fps) with no speed step at e 0.85; the launch close's way round holds
»    for it. The mouse and the DevBridge cursor drive Look.Mouse (about 60 ms behind a clip-speed cursor, a 3 px jitter
»    under 0.01 degrees), the pad Look.Pad, a touch drag Look's own springs (lookFilter); the DevBridge cursor and a
»    touch drag are not slewed (aimFor); MapController's source feeds the crane's turn back and picks the aim and the
»    springs through them (a source contract).
]]
''')),
    # 2. gameplayFacing takes a pitch
    (T('''-- (motion v2 polish) a gameplay camera behind a player at `spot` facing `headingDeg` (0 = the stage shot's way, away
-- from the own base for Down +Z; 180 = toward the own base), looking 12 degrees down
local function gameplayFacing(spot: Vector3, headingDeg: number): CFrame
»local h = math.rad(headingDeg)
»local flat = Vector3.new(-math.sin(h), 0, -math.cos(h))
»local eye = spot + Vector3.new(0, 5, 0) - flat * 11
»return CFrame.lookAt(eye, eye + flat * math.cos(math.rad(12)) - Vector3.new(0, math.sin(math.rad(12)), 0))
end
'''), T('''-- (motion v2 polish) a gameplay camera behind a player at `spot` facing `headingDeg` (0 = the stage shot's way, away
-- from the own base for Down +Z; 180 = toward the own base), looking 12 degrees down ((polish 2) or `pitchDeg`)
local function gameplayFacing(spot: Vector3, headingDeg: number, pitchDeg: number?): CFrame
»local h = math.rad(headingDeg)
»local p = math.rad(pitchDeg or -12)
»local flat = Vector3.new(-math.sin(h), 0, -math.cos(h))
»local eye = spot + Vector3.new(0, 5, 0) - flat * 11
»return CFrame.lookAt(eye, eye + flat * math.cos(p) + Vector3.new(0, math.sin(p), 0))
end
''')),
    # 3. the roll test
    (T('''»»»-- (polish, fix round 1) the "Arc" crane turns the roll in with the lens and the look (craneEase), once, no late
»»»-- twist; the look-at crane (LookStyle "Lean" with a banked pose) carries it as roll x e
»»»local turnPath = MapCamera.Crane.Path == "Arc"
»»»for _, e in { 0.3, 0.5, 0.7 } do
»»»»local cframe = MapCamera.blend(gameplay, 70, tilted, tiltedLook, e)
»»»»local expected = roll * (if turnPath then MapCamera.craneEase(e) else e)
'''), T('''»»»-- (polish 2) the "Framed" crane turns the roll in once, by craneWeight (no late lerp closing it again: no twist);
»»»-- the look-at crane (LookStyle "Lean" with a banked pose) carries it as roll x e
»»»local turnPath = MapCamera.Crane.Path == "Framed"
»»»for _, e in { 0.3, 0.5, 0.7 } do
»»»»local cframe = MapCamera.blend(gameplay, 70, tilted, tiltedLook, e)
»»»»local expected = roll * (if turnPath then MapCamera.craneWeight(e) else e)
''')),
    # 4. the turns-once test: the "Framed" crane, pitches -60..+66 (generated from the before copy: the loop body
    #    re-indented under a pitch loop)
    TURNS_ONCE,
    (T('''»»»-- no speed step anywhere along the crane (the look-at crane's roll carry and its e > 0.85 lerp closed the
»»»-- last 15 % twice: x1.9 at e 0.85): the speed sampled densely along the open factor, a settled tilted tray
»»»local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(1, 0), room))
»»»for _, heading in { 0, 45, 90, 135, 180 } do
»»»»local gameplay = gameplayFacing(Vector3.new(0, 4, 0), heading)
'''), T('''»»»-- no speed step anywhere along the crane (the look-at crane's roll carry and its e > 0.85 lerp closed the
»»»-- last 15 % twice: x1.9 at e 0.85; (polish 2) "Framed" has no joins at all): the speed sampled densely along the
»»»-- open factor, a settled tilted tray, the gameplay camera 12 degrees down or 66 up
»»»local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(1, 0), room))
»»»for _, sample in { 0, 45, 90, 135, 180, 1000, 1045, 1090, 1135, 1180 } do
»»»»local heading = sample % 1000
»»»»local gameplay = gameplayFacing(Vector3.new(0, 4, 0), heading, if sample >= 1000 then 66 else -12)
''')),
    # 5. the way-round test
    (T('''»»t.it("(motion v2 polish) the crane keeps its way round while the stage heading crosses the half-turn", function()
»»»if MapCamera.Crane.Path ~= "Arc" then
'''), T('''»»t.it("(motion v2 polish) the crane keeps its way round while the stage heading crosses the half-turn", function()
»»»if MapCamera.Crane.Path ~= "Framed" then
''')),
    # 6. the framing test
    (T('''»»»if MapCamera.Crane.Path ~= "Arc" then
»»»»t.expect(MapCamera.Crane.Path).toBe("LookAt")
»»»»return
»»»end
»»»local crane = MapCamera.Crane
»»»t.expect(crane.Ahead).toBe(150)
»»»t.expect(crane.TipMax).toBe(4)
»»»t.expect(crane.LeadFrom).toBe(96)
»»»t.expect(crane.LeadMax).toBe(4)
»»»t.expect(crane.BigTurn).toBeCloseTo(math.rad(60), 1e-9)
»»»t.expect(crane.FullTurn).toBeCloseTo(math.pi, 1e-9)
»»»local failures: { string } = {}
»»»local dt = 1 / 60
»»»local aspect = 16 / 9
»»»local GROUPS = {
»»»»{ Name = "the stage's way", Headings = { 0, 22.5, -22.5, 45, -45 }, Box = 0.55 },
»»»»{ Name = "sideways", Headings = { 90, -90 }, Box = 0.45 },
»»»}
'''), T('''»»»if MapCamera.Crane.Path ~= "Framed" then
»»»»t.expect(MapCamera.Crane.Path).toBe("LookAt")
»»»»return
»»»end
»»»-- (polish 2) the "Framed" crane's knobs
»»»local crane = MapCamera.Crane
»»»t.expect(crane.LeadMax).toBe(4)
»»»t.expect(crane.BigTurn).toBeCloseTo(math.rad(90), 1e-9)
»»»t.expect(crane.FullTurn).toBeCloseTo(math.rad(135), 1e-9)
»»»t.expect(crane.UpFrom).toBeCloseTo(math.rad(-15), 1e-9)
»»»t.expect(crane.UpTo).toBeCloseTo(math.rad(30), 1e-9)
»»»local failures: { string } = {}
»»»local dt = 1 / 60
»»»local aspect = 16 / 9
»»»-- (polish 2) the look-at crane's own framing: it had the whole box in view in 70-74 % of these frames (the "Turn"
»»»-- crane 25 %, fix round 1's "Arc" 48-66 %); "Framed" measured 73 % / 67 %
»»»local GROUPS = {
»»»»{ Name = "the stage's way", Headings = { 0, 22.5, -22.5, 45, -45 }, Box = 0.65 },
»»»»{ Name = "sideways", Headings = { 90, -90 }, Box = 0.6 },
»»»}
''')),
    # 7. the launch test
    (T('''»»»if MapCamera.Crane.Path ~= "Arc" then
»»»»t.expect(MapCamera.Crane.Path).toBe("LookAt") -- V1 / Lean: MapController never seeds (blend ignores it)
'''), T('''»»»if MapCamera.Crane.Path ~= "Framed" then
»»»»t.expect(MapCamera.Crane.Path).toBe("LookAt") -- V1 / Lean: MapController never seeds (blend ignores it)
''')),
    # 8. the flick test replays MapController's mouse path (aimFor + lookFilter)
    (T('''»»»-- MapController's order: the cursor, slewAim, lookGoal, stepLook; the rendered stage pose's turn per second
»»»local function replay(fps: number, seconds: number, cursorAt: (number) -> Vector2, slew: boolean): { { number } }
»»»»local dt = 1 / fps
»»»»local aim = cursorAt(0)
»»»»local state = MapCamera.newLook()
»»»»for _ = 1, 600 do
»»»»»state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), 1 / 120)
»»»»end
»»»»local last = MapCamera.lookPose(fit, state.Pose)
»»»»local rows: { { number } } = {}
»»»»for frame = 1, math.round(seconds * fps) do
»»»»»local cursor = cursorAt(frame * dt)
»»»»»aim = if slew then MapCamera.slewAim(aim, cursor, dt) else cursor
»»»»»state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), dt)
'''), T('''»»»-- MapController's order: the cursor, the aim (aimFor: the mouse slews), lookGoal, stepLook with the mouse's springs
»»»-- ((polish 2) lookFilter: Look.Mouse); the rendered stage pose's turn per second
»»»local filter = MapCamera.lookFilter("Mouse")
»»»local function replay(fps: number, seconds: number, cursorAt: (number) -> Vector2, slew: boolean): { { number } }
»»»»local dt = 1 / fps
»»»»local aim = cursorAt(0)
»»»»local state = MapCamera.newLook()
»»»»for _ = 1, 600 do
»»»»»state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), 1 / 120, filter)
»»»»end
»»»»local last = MapCamera.lookPose(fit, state.Pose)
»»»»local rows: { { number } } = {}
»»»»for frame = 1, math.round(seconds * fps) do
»»»»»local cursor = cursorAt(frame * dt)
»»»»»aim = if slew then MapCamera.aimFor("Mouse", aim, cursor, dt) else cursor
»»»»»state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), dt, filter)
''')),
    # 9. the pad test: the comparison is Look's own springs (a touch drag's; the mouse's before polish 2)
    (T('''»»»»-- the mouse's one-pole + springs on the same stick (the double smoothing): about 4 degrees, 0.32 s
'''), T('''»»»»-- Look's own one-pole + springs on the same stick (the double smoothing; the mouse's before polish 2, a touch
»»»»-- drag's now): about 4 degrees, 0.32 s
''')),
    # 10. the NaN test
    (T('''»»»for _, choice in { false, MapCamera.Look.Pad or false } do
'''), T('''»»»for _, choice in { false, MapCamera.Look.Pad or false, MapCamera.Look.Mouse or false } do
''')),
    (T('''»»»-- the "Arc" crane: a NaN open factor reads as 0 (the gameplay camera), a non-finite turn as the short way
»»»if MapCamera.Crane.Path == "Arc" then
»»»»local pose, look = MapCamera.lookPose(fit, good)
»»»»local gameplay = CFrame.lookAt(Vector3.new(0, 9, 100), Vector3.new(0, 7, 110))
»»»»t.expect((MapCamera.blend(gameplay, 70, pose, look, nan, nil, nan))).toBe(gameplay)
»»»»t.expect(MapCamera.craneWeight(nan)).toBe(0)
»»»»t.expect(MapCamera.craneEase(nan)).toBe(0) -- (fix round 1)
'''), T('''»»»-- (polish 2) the DevBridge cursor and a touch drag hand a non-finite target through (lookGoal reads it as the middle)
»»»for _, source in { "Dev", "Touch", "Mouse", "Pad" } do
»»»»t.expect(finitePose(MapCamera.lookGoal(fit, MapCamera.aimFor(source, Vector2.zero, Vector2.new(nan, inf), 1 / 60)))).toBe(true)
»»»end
»»»-- the "Framed" crane: a NaN open factor reads as 0 (the gameplay camera), a non-finite turn as the short way
»»»if MapCamera.Crane.Path == "Framed" then
»»»»local pose, look = MapCamera.lookPose(fit, good)
»»»»local gameplay = CFrame.lookAt(Vector3.new(0, 9, 100), Vector3.new(0, 7, 110))
»»»»t.expect((MapCamera.blend(gameplay, 70, pose, look, nan, nil, nan))).toBe(gameplay)
»»»»t.expect(MapCamera.craneWeight(nan)).toBe(0)
''')),
    # 11. the rollback test
    (T('''»»»»t.expect(MapCamera.Crane.Path).toBe("Arc") -- (fix round 1; the polish build's "Turn")
»»»»t.expect(look.Slew).toBeCloseTo(2.4, 1e-9)
»»»»t.expect(look.Pad ~= nil).toBe(true)
»»»»return
»»»end
»»»t.expect(MapCamera.Crane.Path).toBe("LookAt")
'''), T('''»»»»t.expect(MapCamera.Crane.Path).toBe("Framed") -- (polish 2; fix round 1's "Arc", the polish build's "Turn")
»»»»t.expect(look.Slew).toBeCloseTo(2.4, 1e-9)
»»»»t.expect(look.Pad ~= nil).toBe(true)
»»»»t.expect(look.Mouse ~= nil).toBe(true) -- (polish 2)
»»»»return
»»»end
»»»t.expect(MapCamera.Crane.Path).toBe("LookAt")
»»»if look.Tuning == "V1" then
»»»»t.expect(look.Mouse).toBeNil() -- (polish 2) V1: every source on Look's own springs
»»»end
''')),
    # 12. new tests: the mouse's springs + the DevBridge aim; MapController's source contract
    (T('''»»t.it("takes the floors and rooftops from the geometry's tops", function()
'''), T('''»»-- (polish 2) item C / D: the mouse's stiffer springs, the DevBridge cursor not slewed
»»t.it("(motion v2 polish 2) the mouse's springs follow the cursor about 60 ms behind and hide a 3 px jitter; the DevBridge cursor is not slewed", function()
»»»local look = MapCamera.Look
»»»local reach = Vector2.new(1, 0)
»»»local slewed = MapCamera.slewAim(Vector2.zero, reach, 1 / 60)
»»»-- every tuning: a touch drag and the DevBridge cursor (Studio captures) go straight through; the mouse and the stick
»»»-- slew (V1: slewAim hands the target through as well)
»»»t.expect(MapCamera.aimFor("Dev", Vector2.zero, reach, 1 / 60)).toBe(reach)
»»»t.expect(MapCamera.aimFor("Touch", Vector2.zero, reach, 1 / 60)).toBe(reach)
»»»t.expect(MapCamera.aimFor("Mouse", Vector2.zero, reach, 1 / 60)).toBe(slewed)
»»»t.expect(MapCamera.aimFor("Pad", Vector2.zero, reach, 1 / 60)).toBe(slewed)
»»»t.expect(MapCamera.lookFilter("Touch")).toBeNil()
»»»if look.Tuning ~= "V2" then
»»»»t.expect(look.Mouse).toBeNil()
»»»»for _, source in { "Mouse", "Pad", "Dev", "Touch" } do
»»»»»t.expect(MapCamera.lookFilter(source)).toBeNil() -- V1: Look's own springs for every source
»»»»end
»»»»return
»»»end
»»»t.expect(slewed.X < 0.05).toBe(true) -- (V2: the mouse's aim did slew)
»»»local mouse = look.Mouse :: any
»»»t.expect(mouse.SpringK).toBe(1024)
»»»t.expect(mouse.SpringC).toBe(64) -- critically damped (omega 32: 2 / omega = 62.5 ms behind a steady sweep)
»»»t.expect(mouse.Smooth).toBe(0)
»»»t.expect(MapCamera.lookFilter("Mouse")).toBe(look.Mouse)
»»»t.expect(MapCamera.lookFilter("Dev")).toBe(look.Mouse)
»»»t.expect(MapCamera.lookFilter("Pad")).toBe(look.Pad)
»»»local stage = stageOf(STAGES[1])
»»»local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
»»»local room = MapCamera.lookRoom(fit, stage)
»»»-- MapController's mouse path (aimFor, lookGoal, stepLook with the source's springs); rows: time, bank, cursor's bank
»»»local function replay(fps: number, seconds: number, cursorAt: (number) -> Vector2, filter: any?): { { number } }
»»»»local dt = 1 / fps
»»»»local aim = cursorAt(0)
»»»»local state = MapCamera.newLook()
»»»»for _ = 1, 600 do
»»»»»state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), 1 / 120, filter)
»»»»end
»»»»local rows: { { number } } = {}
»»»»for frame = 1, math.round(seconds * fps) do
»»»»»local cursor = cursorAt(frame * dt)
»»»»»aim = MapCamera.aimFor("Mouse", aim, cursor, dt)
»»»»»state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), dt, filter)
»»»»»table.insert(rows, { frame * dt, state.Pose.Bank, MapCamera.lookGoal(fit, cursor, room).Bank })
»»»»end
»»»»return rows
»»»end
»»»-- the time shift that best fits the bank to the cursor's own bank (quarter-frame steps, from `from` s on)
»»»local function lagOf(rows: { { number } }, fps: number, from: number): number
»»»»local best, bestShift = math.huge, 0
»»»»for step = 0, math.round(0.3 * fps * 4) do
»»»»»local shift = step / (fps * 4)
»»»»»local sum = 0
»»»»»for _, row in rows do
»»»»»»if row[1] >= from then
»»»»»»»local at = (row[1] - shift) * fps
»»»»»»»local i0 = math.floor(at)
»»»»»»»local a, b = rows[i0], rows[i0 + 1]
»»»»»»»if a ~= nil and b ~= nil then
»»»»»»»»sum += (row[2] - (a[3] + (b[3] - a[3]) * (at - i0))) ^ 2
»»»»»»»end
»»»»»»end
»»»»»end
»»»»»if sum < best then
»»»»»»best, bestShift = sum, shift
»»»»»end
»»»»end
»»»»return bestShift
»»»end
»»»-- a clip-speed sweep (0.6 x sin(pi t): 1.9 units/s at the middle, under the slew's 2.4, like the clip's stick cursor):
»»»-- about 50 ms behind (it was about 150 on Look's own springs)
»»»local function sweep(time: number): Vector2
»»»»return Vector2.new(0.6 * math.sin(math.pi * time), 0)
»»»end
»»»for _, fps in { 30, 60, 144 } do
»»»»local lag = lagOf(replay(fps, 4, sweep, mouse), fps, 1)
»»»»if lag < 0.03 or lag > 0.075 then
»»»»»t.fail(string.format("%d fps: the mouse's look is %.0f ms behind the cursor (want 30-75)", fps, lag * 1000))
»»»»end
»»»»t.expect(lagOf(replay(fps, 4, sweep, nil), fps, 1) > 0.12).toBe(true) -- Look's own springs (a touch drag's)
»»»end
»»»-- a +-3 px jitter (of 1920) every frame around x 0.3 (the slew passes it): the bank moves under 0.01 degrees (the
»»»-- cursor's own swing is 0.11)
»»»for _, fps in { 60, 144 } do
»»»»local amp = 2 * 3 / 1920
»»»»local rows = replay(fps, 2, function(time: number): Vector2
»»»»»return Vector2.new(0.3 + (if math.round(time * fps) % 2 == 0 then amp else -amp), 0)
»»»»end, mouse)
»»»»local low, high = math.huge, -math.huge
»»»»for _, row in rows do
»»»»»if row[1] >= 1 then
»»»»»»low, high = math.min(low, row[2]), math.max(high, row[2])
»»»»»end
»»»»end
»»»»if high - low > math.rad(0.01) then
»»»»»t.fail(string.format("%d fps: a 3 px jitter swings the tray %.4f degrees", fps, math.deg(high - low)))
»»»»end
»»»end
»»end)

»»-- (polish 2) MapController itself (not pure): the look's aim and springs come from the source through aimFor /
»»-- lookFilter, the crane's turn is fed back every frame and seeded once per Super Jump launch. A source contract, read
»»-- in Edit mode (skipped where Source can't be read)
»»t.it("(motion v2 polish 2) MapController feeds the crane's turn back and picks the look's aim and springs by source", function()
»»»local ok, source = pcall(function(): string
»»»»return (Folder :: any).Source
»»»end)
»»»if not ok or type(source) ~= "string" then
»»»»return
»»»end
»»»local function has(text: string): boolean
»»»»return string.find(source, text, 1, true) ~= nil
»»»end
»»»for _, text in {
»»»»'return MapCamera.lookTarget(devCursor, viewport), "Dev"',
»»»»'"Touch"',
»»»»'if InputController:GetDevice() == "Gamepad" then "Pad" else "Mouse"',
»»»»"cameraAim = MapCamera.aimFor(source, cameraAim, target, dt)",
»»»»"cameraLook = MapCamera.stepLook(cameraLook, cameraGoal, dt, MapCamera.lookFilter(source))",
»»»»"local cframe, fov, turn = MapCamera.blend(camera.CFrame, camera.FieldOfView, pose, look, MapCursor.ease(cameraK), nil, craneTurn)",
»»»»"craneTurn = MapCamera.closeTurn(camera.CFrame, pose, launchTurn(camera.CFrame))",
»»»} do
»»»»if not has(text) then
»»»»»t.fail("MapController no longer has: " .. text)
»»»»end
»»»end
»»»-- the turn the blend took is stored right after it (fed back next frame)
»»»local at = string.find(source, "MapCursor.ease(cameraK), nil, craneTurn)", 1, true)
»»»local stored = string.find(source, "craneTurn = turn", 1, true)
»»»t.expect(at ~= nil and stored ~= nil and (stored :: number) > (at :: number) and (stored :: number) - (at :: number) < 80).toBe(true)
»»»-- the old inline choices are gone (one place picks the aim and the springs)
»»»t.expect(has('if source == "Pad" then MapCamera.Look.Pad else nil')).toBe(false)
»»»t.expect(has('if source == "Touch" then target else MapCamera.slewAim')).toBe(false)
»»end)

»»t.it("takes the floors and rooftops from the geometry's tops", function()
''')),
]
