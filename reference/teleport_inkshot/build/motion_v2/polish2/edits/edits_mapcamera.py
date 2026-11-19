# polish 2: MapCamera edit pairs ('»' = tab). Applied in order by apply.py (multi_edit semantics).
def T(s):
    return s.replace('»', '\t')


ARC_OLD_START = '''--[[
»(motion v2 polish, fix round 1) Crane.Path "Arc" (V2): the look-at crane's framing without its flip. The look point
'''
ARC_OLD_END = '''»local rotation = CFrame.fromEulerAnglesYXZ(pitch, fromYaw + heading * along, fromRoll + wrapAngle(toRoll - fromRoll) * v)
»return CFrame.new(position) * rotation, lerp(gameplayFov, lens, v), heading
end
'''

FRAMED = '''--[[
»(motion v2 polish 2) Crane.Path "Framed" (V2): the look-at crane's framing with a continuous heading and the roll
»applied once. The lens climbs ahead of its travel and the look point slides from LookAhead studs in front of the
»gameplay view to the stage's look point (both lerped by e), so the stage comes into view as the lens rises, as the
»look-at crane does; but the view is built from a heading, a pitch and a roll (fromEulerAnglesYXZ), not world-up
»lookAt:
»  * the heading follows the look point's flat direction from the lens (the chord between the look-ahead's flat
»    offset and the stage look's: the look-at crane's own heading), from the gameplay camera's heading to the stage
»    pose's, the short way round or, while the crane moves, the way `turn` (the heading turn the last frame took)
»    says, so a stage heading that wobbles across the half-turn never flips it; the ends reset it to the short way.
»    Its lead (the stage look's flat length over the look-ahead's) is capped at Crane.LeadMax. From Crane.BigTurn to
»    Crane.FullTurn it blends to craneWeight's even turn and the look point goes round the lens instead of over it
»    (facing the own base, world-up lookAt flipped up to 155 degrees in one frame);
»  * the pitch is the look direction's elevation; a gameplay view looking up (Crane.UpFrom..UpTo) blends it to
»    craneWeight's even tip;
»  * the roll goes from the gameplay camera's to the stage pose's by craneWeight, once: no slerp joins (the look-at
»    crane's e 0.15 / 0.85 lerps; its late one closed the roll a second time, a twist kick).
»Exact at both ends. Returns the pose, the field of view (lerped by e) and the heading turn it took.
]]
local function framedBlend(gameplay: CFrame, gameplayFov: number, stagePose: CFrame, stageLook: Vector3, t: number, lens: number, turn: number?): (CFrame, number, number?)
»local fromPitch, fromYaw, fromRoll = gameplay:ToEulerAnglesYXZ()
»local toPitch, toYaw, toRoll = stagePose:ToEulerAnglesYXZ()
»local heading = wrapAngle(toYaw - fromYaw)
»if t <= 0 then
»»return gameplay, gameplayFov, heading
»end
»if t >= 1 then
»»return stagePose, lens, heading
»end
»if turn ~= nil and turn == turn and math.abs(turn) < math.huge then
»»heading += TAU * math.round((turn - heading) / TAU) -- the same way round as the last frame
»end
»local from, to = gameplay.Position, stagePose.Position
»local ahead = gameplay.LookVector * LOOK_AHEAD -- the look point's start, from the lens
»local far = stageLook - to -- and its end
»local near = math.sqrt(ahead.X * ahead.X + ahead.Z * ahead.Z)
»local wide = math.sqrt(far.X * far.X + far.Z * far.Z)
»local size = math.min(math.abs(heading), math.pi)
»local w = MapCamera.craneWeight(t)
»local big = smooth(CRANE.BigTurn, CRANE.FullTurn, math.abs(heading))
»-- the chord's heading progress (the look-at crane's, its lead capped), then craneWeight's even turn for a big turn
»local lead = math.max(near, wide / CRANE.LeadMax)
»local along: number
»if size > 1e-6 then
»»along = math.min(1, math.atan2(t * wide * math.sin(size), (1 - t) * lead + t * wide * math.cos(size)) / size)
»else
»»along = t * wide / math.max((1 - t) * lead + t * wide, 1e-9)
»end
»along = lerp(along, w, big)
»-- the look point's flat distance from the lens (the chord's, or round the lens for a big turn) and its height (the
»-- lens climbs RISE ahead of its travel)
»local chord = math.sqrt(math.max(0, ((1 - t) * near) ^ 2 + (t * wide) ^ 2 + 2 * (1 - t) * t * near * wide * math.cos(size)))
»local flat = lerp(chord, (1 - t) * near + t * wide, big)
»local rise = lerp(ahead.Y, far.Y, t) - (to.Y - from.Y) * RISE * t * (1 - t)
»local pitch = if flat > 1e-6 or math.abs(rise) > 1e-6 then math.atan2(rise, flat) else lerp(fromPitch, toPitch, w)
»local up = smooth(CRANE.UpFrom, CRANE.UpTo, fromPitch)
»if up > 0 then
»»pitch = lerp(pitch, lerp(fromPitch, toPitch, w), up) -- a gameplay view looking up tips evenly
»end
»local climb = t + RISE * t * (1 - t)
»local position = Vector3.new(lerp(from.X, to.X, t), lerp(from.Y, to.Y, climb), lerp(from.Z, to.Z, t))
»local rotation = CFrame.fromEulerAnglesYXZ(pitch, fromYaw + heading * along, fromRoll + wrapAngle(toRoll - fromRoll) * w)
»return CFrame.new(position) * rotation, lerp(gameplayFov, lens, t), heading
end
'''


def arc_block(text):
    a = text.index(T(ARC_OLD_START))
    b = text.index(T(ARC_OLD_END), a) + len(T(ARC_OLD_END))
    return text[a:b]


BEFORE = open('/Users/liamsantos/Roblox Splatoon/reference/teleport_inkshot/build/motion_v2/polish2/before/MapCamera.lua', encoding='utf-8').read()

EDITS = [
    # 1. the header
    (T('''»    (motion v2 polish; motion_v2/CHANGES.md "Polish" + "Polish fix round 1") blend's crane (Crane.Path "Arc") keeps
»    the look-at crane's framing (the look point slides from Crane.Ahead studs in front of the gameplay view to the
»    stage's, so the stage stays in view as the lens climbs) but takes that look point ROUND the lens: its heading
»    turns from the gameplay camera's to the stage pose's, the short way round and, mid-crane, the way it started (the
»    turn blend returns, fed back by MapController), so facing the own base no longer flips the view in one frame; a
»    big turn leads less, down to craneWeight's smoothstep (Crane.BigTurn..FullTurn); the lens, the look's height and
»    distance, the roll and the field of view run on craneEase (smootherstep of the open factor: they start and stop
»    without a jolt) and the tray's roll arrives with the rest (no late twist). closeTurn / flightTurn seed the way
»    round for the Super Jump's launch, whose flight camera swings toward the landing while the crane closes (it spun
»    the long way). The mouse / stick target moves at most
»    Look.Slew per second (slewAim: a flick glides at about the clip's stick speed); the pad's stick cursor drives
»    lighter springs (Look.Pad, stepLook's filter); lookGoal / stepLook / slewAim / craneDt / blend read NaN and inf
»    as rest values.
'''), T('''»    (motion v2 polish; motion_v2/CHANGES.md "Polish", "Polish fix round 1", "Polish 2") blend's crane (Crane.Path
»    "Framed") keeps the look-at crane's framing: the lens climbs ahead of its travel and the look point slides from
»    LookAhead studs in front of the gameplay view to the stage's, so the stage comes into view as the lens rises. Its
»    heading is continuous instead of world-up lookAt's: it follows the look point's flat direction from the lens (the
»    lead capped at Crane.LeadMax), from the gameplay camera's heading to the stage pose's, the short way round or,
»    mid-crane, the way it started (the turn blend returns, fed back by MapController); from Crane.BigTurn to
»    Crane.FullTurn it blends to craneWeight's even turn with the look point taken round the lens, so facing the own
»    base no longer flips the view; a gameplay view looking up (Crane.UpFrom..UpTo) tips evenly. The roll goes from
»    the gameplay camera's to the stage pose's once, by craneWeight, and there are no joins (no twist at the end, no
»    speed step at e 0.85). closeTurn / flightTurn seed the way round for the Super Jump's launch, whose flight
»    camera swings toward the landing while the crane closes (it spun the long way). The mouse / stick target moves
»    at most Look.Slew per second (aimFor / slewAim: a flick glides at about the clip's stick speed; a touch drag and
»    the DevBridge cursor go straight through); the mouse and the pad drive stiffer springs than a touch drag
»    (lookFilter: Look.Mouse / Look.Pad, about 60 ms behind the cursor); lookGoal / stepLook / slewAim / craneDt /
»    blend read NaN and inf as rest values.
''')),
    # 2. Look.Mouse
    (T('''»Pad = if V1_TUNING then nil else table.freeze({ SpringK = 1024, SpringC = 64, Smooth = 0 }),
})
'''), T('''»Pad = if V1_TUNING then nil else table.freeze({ SpringK = 1024, SpringC = 64, Smooth = 0 }),
»-- (motion v2 polish 2) the mouse's springs (and the DevBridge cursor's): Look.Slew already glides a flick, so the
»-- tray follows the cursor about 60 ms behind (2 / omega) instead of 165 ms, and a +-3 px jitter stays far under
»-- 0.01 degrees. A touch drag keeps Look's own springs (lookFilter). V1: nil (Look's own)
»Mouse = if V1_TUNING then nil else table.freeze({ SpringK = 1024, SpringC = 64, Smooth = 0 }),
})
''')),
    # 3. the crane's path and its knobs
    (T('''»-- (motion v2 polish, fix round 1) blend's path: "Arc" = the look point sliding from Ahead studs in front of the
»-- gameplay view to the stage's (the stage stays framed as the lens climbs), taken round the lens (no flip), on
»-- craneEase; "LookAt" (V1 / Lean) = the look point sliding from LookAhead in front of the gameplay view, as before.
»-- (The polish build's "Turn", a plain heading / pitch / roll blend, lost the stage mid-crane.)
»Path = if LEAN_STYLE or V1_TUNING then "LookAt" else "Arc",
»-- (fix round 1, "Arc" only) studs ahead of the gameplay view the look point's height and distance start from
»-- (LookAhead's 48 tips the view down hard as the lens starts climbing), farther when the view would otherwise tip
»-- down more than TipMax radians per unit of crane at its start (a gameplay view looking up, a big stage); its
»-- heading leads the crane as the look-at crane's would from LeadFrom studs (the stage look's flat length over
»-- that), at most LeadMax; a turn from BigTurn radians leads less, down to craneWeight's plain smoothstep at FullTurn
»-- (a half-turn swings round evenly)
»Ahead = 150,
»TipMax = 4,
»LeadFrom = 96,
»LeadMax = 4,
»BigTurn = math.rad(60),
»FullTurn = math.pi,
})
'''), T('''»-- (motion v2 polish 2) blend's path: "Framed" = the look-at crane's framing (the look point sliding from LookAhead
»-- in front of the gameplay view to the stage's) with a continuous heading and the roll applied once; "LookAt" (V1 /
»-- Lean) = the look-at crane, as before. (The polish build's "Turn" lost the stage mid-crane; fix round 1's "Arc"
»-- framed less of it.)
»Path = if LEAN_STYLE or V1_TUNING then "LookAt" else "Framed",
»-- ("Framed" only) the heading's lead, the stage look's flat length over the look-ahead's (the look-at crane's own is
»-- about 9 on Tidewater), at most LeadMax: a sideways start turns at most about 1100 degrees per second
»LeadMax = 4,
»-- a turn from BigTurn to FullTurn radians blends the heading to craneWeight's even turn and takes the look point
»-- round the lens (facing the own base it passed over the lens: the flip)
»BigTurn = math.rad(90),
»FullTurn = math.rad(135),
»-- a gameplay view pitched from UpFrom to UpTo radians (looking up) blends the pitch to craneWeight's even tip (the
»-- lens passing the look point's height swung it over 100 degrees in a few frames)
»UpFrom = math.rad(-15),
»UpTo = math.rad(30),
})
''')),
    # 4. craneWeight's comment; craneEase goes (the "Arc" crane's only)
    (T('''»factor). (fix round 1) The "Arc" crane's heading for a big turn (a half-turn swings round evenly). 0 at 0, 1 at 1;
»NaN reads as 0.
]]
function MapCamera.craneWeight(e: number): number
»local t = math.clamp(finite(e, 0), 0, 1)
»local k = if t < 0.5 then (t / 4) ^ (1 / 3) else 1 - (2 * (1 - t)) ^ (1 / 3) / 2
»return k * k * (3 - 2 * k)
end

--[[
»(polish fix round 1) The "Arc" crane's progress at eased open factor `e` (0..1): smootherstep of the open factor
»behind MapCursor.ease's cubic, so the lens, the look's height and distance, the roll and the field of view start and
»stop with no jolt (zero acceleration at both ends; peak 1.875 per unit of open factor). 0 at 0, 1 at 1; NaN reads
»as 0.
]]
function MapCamera.craneEase(e: number): number
»local t = math.clamp(finite(e, 0), 0, 1)
»local k = if t < 0.5 then (t / 4) ^ (1 / 3) else 1 - (2 * (1 - t)) ^ (1 / 3) / 2
»return k * k * k * (k * (6 * k - 15) + 10)
end
'''), T('''»factor). (polish 2) The "Framed" crane's roll, and its heading / pitch for a big turn or a gameplay view looking up
»(a half-turn swings round evenly). 0 at 0, 1 at 1; NaN reads as 0.
]]
function MapCamera.craneWeight(e: number): number
»local t = math.clamp(finite(e, 0), 0, 1)
»local k = if t < 0.5 then (t / 4) ^ (1 / 3) else 1 - (2 * (1 - t)) ^ (1 / 3) / 2
»return k * k * (3 - 2 * k)
end
''')),
    # 5. arcBlend -> framedBlend
    (arc_block(BEFORE), T(FRAMED)),
    # 6. blend's comment and dispatch
    (T('''»(motion v2 polish, fix round 1) Crane.Path "Arc" (V2) takes the look point round the lens instead (arcBlend; `turn`
»= the heading turn the last frame returned, nil to start the short way; the third return is this frame's); "LookAt"
»(V1 / Lean) is the look-point crane above, unchanged (no third return).
'''), T('''»(motion v2 polish 2) Crane.Path "Framed" (V2) builds that framing with a continuous heading and the roll once
»(framedBlend; `turn` = the heading turn the last frame returned, nil to start the short way; the third return is
»this frame's); "LookAt" (V1 / Lean) is the look-point crane above, unchanged (no third return).
''')),
    (T('''»if CRANE.Path == "Arc" then
»»return arcBlend(gameplay, gameplayFov, stagePose, stageLook, finite(t, 0), lens, turn)
'''), T('''»if CRANE.Path == "Framed" then
»»return framedBlend(gameplay, gameplayFov, stagePose, stageLook, finite(t, 0), lens, turn)
''')),
    (T('''»-- (polish: V2 takes the "Arc" path; V1 / Lean have no bank, so no roll to carry here)
'''), T('''»-- (polish: V2 takes the "Framed" path; V1 / Lean have no bank, so no roll to carry here)
''')),
    # 7. the look source's aim and filter (MapController)
    (T('''»return from + move * (reach / distance)
end
'''), T('''»return from + move * (reach / distance)
end

--[[
»(motion v2 polish 2) This frame's look target for a look `source` (MapController's lookTargetNow: "Mouse", "Pad",
»"Touch", "Dev"): the mouse and the stick slew (slewAim); a touch drag and the DevBridge cursor (Studio captures) go
»straight through.
]]
function MapCamera.aimFor(source: string, aim: Vector2, target: Vector2, dt: number): Vector2
»if source == "Touch" or source == "Dev" then
»»return target
»end
»return MapCamera.slewAim(aim, target, dt)
end

--[[
»(motion v2 polish 2) stepLook's filter for a look `source`: the stick cursor's Look.Pad, the mouse's and the
»DevBridge cursor's Look.Mouse; nil (Look's own springs) for a touch drag, and for every source in V1.
]]
function MapCamera.lookFilter(source: string): LookFilter?
»if source == "Pad" then
»»return LOOK.Pad
»elseif source == "Mouse" or source == "Dev" then
»»return LOOK.Mouse
»end
»return nil
end
''')),
]
