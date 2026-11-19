"""Shared.Characters.Gait: the travel direction (strafe / backpedal legs)."""
NAME = "ReplicatedStorage.Shared.Characters.Gait"


def edit(s):
    s.insert_after("Twist: number, -- pelvis yaw (radians), chest counter-rotates", '''
-- (2026-11-11, third-person polish; reference/tps_polish) set only when Gait.pose is given a travel direction
-- (`forward`), else 0 (Stride 1):
RollL: number, -- thigh roll (+ = toward the body's right): the sideways part of a strafing step
RollR: number,
HipYaw: number, -- both legs' yaw toward the line of travel (+ = turned left)
HipRoll: number, -- the hips roll over the planted leg (+ = the right hip up)
Stride: number, -- -1 (a full backpedal) .. 1 (straight ahead): the share and sign of the fore-aft swing
''')
    s.insert_before("local Gait = {}", '''
-- (2026-11-11, third-person polish) How the legs follow the travel direction (CharacterVisualConfig.Polish.Run).
export type TravelShape = {
    HipTwistMax: number, -- radians the legs may turn toward the line of travel
    SideSwing: number, -- share of the thigh swing a sideways step keeps
    BackStride: number, -- a backpedal's stride against a forward one
    BackStart: number, -- degrees from the facing where the legs start to go over to a backpedal ...
    BackFull: number, -- ... and where they have
    HipRoll: number, -- radians the hips roll over the planted leg at run speed
}

''')
    s.insert_before("-- Knee bend of one leg at its own phase: strong while the foot swings forward, light in stance.", '''
--[[
    (2026-11-11, third-person polish; reference/tps_polish/REVIEW.md) How the legs step for a travel direction given in
    the BODY's frame: `forward` (1 = the way it faces, -1 = backward) and `side` (1 = to its right); their length
    (0..1) is how settled the direction is. Returns (stride, sideSwing, hipYaw):
      stride     the fore-aft swing's share and sign in the legs' own frame (negative: the cycle runs backward),
      sideSwing  the sideways (roll) swing's share and sign (+ = the stepping leg goes toward the body's right),
      hipYaw     radians both legs turn toward the line of travel (+ = left), at most shape.HipTwistMax.
    The legs turn toward the travel line as far as HipTwistMax and step sideways for the rest, so the feet travel where
    the body does (INKWAVE: strafing twists the hips up to 0.8 rad). Past BackStart .. BackFull degrees from the facing
    the same is done for the opposite direction with the cycle reversed (a backpedal); the two are cross-faded, so no
    direction makes the legs jump.
]]
function Gait.travel(forward: number, side: number, shape: TravelShape): (number, number, number)
    local length = math.sqrt(forward * forward + side * side)
    if length < 1e-4 then
        return 0, 0, 0
    end
    local share = math.min(length, 1)
    local angle = math.atan2(side, forward) -- 0 = ahead, + = toward the right
    local maxTwist = shape.HipTwistMax
    -- ahead: the legs turn by the angle (clamped) and step sideways for the rest
    local turnAhead = math.clamp(angle, -maxTwist, maxTwist)
    local restAhead = angle - turnAhead
    -- backward: the same for the opposite direction, the cycle reversed
    local opposite = if angle > 0 then angle - math.pi else angle + math.pi
    local turnBack = math.clamp(opposite, -maxTwist, maxTwist)
    local restBack = opposite - turnBack
    local back = MathUtil.smoothstep(math.rad(shape.BackStart), math.rad(shape.BackFull), math.abs(angle))
    local ahead = 1 - back
    local reverse = back * shape.BackStride
    local stride = (ahead * math.cos(restAhead) - reverse * math.cos(restBack)) * share
    local sideSwing = (ahead * math.sin(restAhead) - reverse * math.sin(restBack)) * shape.SideSwing * share
    local hipYaw = -(ahead * turnAhead + back * turnBack) * share
    return stride, sideSwing, hipYaw
end

''')
    s.replace("Leg/arm angles and pelvis bob for a phase and speed. `weight` (0..1) scales the whole cycle so",
              "Twist = 0.12 * s01 * weight * swing,", '''
    Leg/arm angles and pelvis bob for a phase and speed. `weight` (0..1) scales the whole cycle so
    it can fade into idle without popping.
    (2026-11-11, third-person polish) `forward`, `side` (the travel direction in the body's frame) and `shape`: the legs
    step along it (Gait.travel). Without them: straight ahead, exactly as before.
]]
function Gait.pose(
    phase: number,
    speed: number,
    weight: number,
    config: KidGaitConfig,
    forward: number?,
    side: number?,
    shape: TravelShape?
): LegPose
    local s01 = Gait.speed01(speed, config.RunSpeed)
    local thighAmp = MathUtil.lerp(config.ThighSwingMin, config.ThighSwingMax, s01) * weight
    local kneeAmp = MathUtil.lerp(config.KneeSwingMin, config.KneeSwingMax, s01) * weight
    local armAmp = MathUtil.lerp(config.ArmSwingMin, config.ArmSwingMax, s01) * weight
    local bobAmp = MathUtil.lerp(config.BobMin, config.BobMax, s01) * weight
    local stance = config.KneeStance * weight

    local phaseR = AnimMath.frac(phase + 0.5)
    local swing = math.sin(TAU * phase)
    -- (2026-11-11) a travel direction: the legs step along it; none = straight ahead
    local stride, sideSwing, hipYaw, hipRoll, lift = 1, 0, 0, 0, 1
    if forward ~= nil and shape ~= nil then
        stride, sideSwing, hipYaw = Gait.travel(forward, side or 0, shape)
        -- the hip of the leg in the air rides up (the left leg swings forward around phase 0)
        hipRoll = -shape.HipRoll * s01 * weight * math.cos(TAU * phase)
        -- a step that goes sideways still lifts its foot: the knee keeps the larger of the two swings
        lift = math.max(math.abs(stride), math.min(1, math.abs(sideSwing) * 1.4))
    end
    local thighL = thighAmp * stride * swing
    local thighR = -thighAmp * stride * swing
    local kneeL = knee(phase, kneeAmp * lift, stance)
    local kneeR = knee(phaseR, kneeAmp * lift, stance)
    -- Lowest when a leg is under the body (phase 0 and 0.5), highest in the flight phase between.
    local bob = -bobAmp * 0.5 * (1 + math.cos(2 * TAU * phase))
    return {
        ThighL = thighL,
        KneeL = kneeL,
        -- Feet stay roughly level: undo most of the thigh+knee pitch at the ankle.
        AnkleL = -(thighL + kneeL) * 0.75,
        ThighR = thighR,
        KneeR = kneeR,
        AnkleR = -(thighR + kneeR) * 0.75,
        ArmL = -armAmp * stride * swing,
        ArmR = armAmp * stride * swing,
        Bob = bob,
        Twist = 0.12 * s01 * weight * stride * swing,
        RollL = thighAmp * sideSwing * swing,
        RollR = -thighAmp * sideSwing * swing,
        HipYaw = hipYaw * weight,
        HipRoll = hipRoll,
        Stride = stride,
''', base=0)
