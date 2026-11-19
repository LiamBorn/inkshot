"""Shared.Characters.PuppetAnimator: travel direction, lean springs, firing stance, per-gun recoil, squid polish."""
from editlib import tabs

NAME = "ReplicatedStorage.Shared.Characters.PuppetAnimator"


def after_block(s, first_anchor, closing, block, base):
    """Inserts `block` after the first line matching `closing` that follows `first_anchor`."""
    i = s.find(first_anchor)
    j = s.find_from(closing, i + 1)
    s.lines[j + 1:j + 1] = tabs(block, base).rstrip("\n").split("\n")


def edit(s):
    # ---- state
    s.insert_after("_moving: number,", '''
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish, reference/tps_polish) the travel direction in
-- the body's frame (smoothed), the acceleration lean's spring, sustained fire, the gun's kick (the muzzle's rise,
-- the punch back and the sideways jump: springs timed per shot by the gun's strength), the held gun's strength
-- (SetRecoilStrength; kept over a Reset), the swimmer's bank, the ink-edge bounce and nod, and the squid's
-- visual mode (a swimmer stays under for ExitHold over a hairline gap)
_dirF: number,
_dirS: number,
_leanKick: number,
_leanKickV: number,
_fireHold: number,
_lastShotT: number,
_rise: number,
_riseV: number,
_back: number,
_backV: number,
_sideKick: number,
_sideKickV: number,
_kickOmega: number,
_kickZeta: number,
_kickTorso: number,
_kickHead: number,
_kickSign: number,
_recoilStrength: number?,
_swimRoll: number,
_edge: number,
_edgeV: number,
_nod: number,
_nodV: number,
_visMode: SquidPoser.Mode?,
_visSubmerged: boolean,
_swimHold: number,
_edgeMode: SquidPoser.Mode?,
''')
    s.insert_after("local SLIDE_POSE = SlideConfig.Pose -- (GameplayNew slide 2026-10-14)", '''
-- (2026-11-11, third-person polish; reference/tps_polish/REVIEW.md) CharacterVisualConfig.Polish: each part is nil
-- while its switch is off (or the section is missing: an older config restored); nothing below then changes anything
local POLISH = (CFG :: any).Polish
local RUN = if POLISH ~= nil and POLISH.Run ~= nil and POLISH.Run.Enabled == true then POLISH.Run else nil
local SHOOT = if POLISH ~= nil and POLISH.Shoot ~= nil and POLISH.Shoot.Enabled == true then POLISH.Shoot else nil
local RECOIL = if POLISH ~= nil and POLISH.Recoil ~= nil and POLISH.Recoil.Enabled == true then POLISH.Recoil else nil
local SQUID_POLISH = if POLISH ~= nil and POLISH.Squid ~= nil and POLISH.Squid.Enabled == true then POLISH.Squid else nil
''')
    s.insert_after("self._moving = 0", '''
-- (2026-11-11, third-person polish) the held gun's strength (_recoilStrength) is the puppet's to set: kept
self._dirF, self._dirS = 1, 0
self._leanKick, self._leanKickV = 0, 0
self._fireHold = 0
self._lastShotT = -math.huge
self._rise, self._riseV = 0, 0
self._back, self._backV = 0, 0
self._sideKick, self._sideKickV = 0, 0
self._kickOmega, self._kickZeta = 40, 0.78
self._kickTorso, self._kickHead = 0, 0
self._kickSign = 1
self._swimRoll = 0
self._edge, self._edgeV = 0, 0
self._nod, self._nodV = 0, 0
self._visMode = nil
self._visSubmerged = false
self._swimHold = 0
self._edgeMode = nil
''')
    s.insert_after("kid.Unarmed = nil -- (2026-10-18, lobby camera) a pooled puppet is armed again for its next owner", '''
kid.MoveForward, kid.MoveSide = nil, nil -- (2026-11-11, third-person polish)
kid.Brace, kid.FireHold = nil, nil
kid.RecoilRise, kid.RecoilBack, kid.RecoilSide, kid.RecoilTorso, kid.RecoilHead = nil, nil, nil, nil, nil
''')

    # ---- the gun's kick
    s.insert_before("-- Cosmetic actions reported by other systems (weapons, bombs, damage feedback).", '''
--[[
    (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Recoil; the user: "Adding recoil to all the weapons")
    One shot's kick on the body: springs for the muzzle's rise, the punch back toward the shoulder and a small sideways
    jump, sized and timed by the gun's strength, 0..1. The strength is the shot's own when the action carries it
    ("Fire" { Recoil = { Strength } }: WeaponController's local shots, from the shared recoil model), else the held
    gun's (SetRecoilStrength: remote players and bots). A light gun kicks small and fast, a heavy one big and slow
    (INKWAVE's per-weapon recoil springs: shooter 6.5 Hz, blaster 3.4 Hz). The sideways jump alternates shot by shot:
    no random numbers, so every viewer and every run sees the same. False: the part is off or the gun is unknown (the
    caller then plays the old kick, the same for every gun).
]]
local function kickShot(self: PuppetAnimator, data: { [string]: any }?): boolean
    local c = RECOIL
    if c == nil then
        return false
    end
    local strength = self._recoilStrength
    local shot = if data ~= nil then data.Recoil else nil
    if type(shot) == "table" and type(shot.Strength) == "number" and shot.Strength == shot.Strength then
        strength = shot.Strength
    elseif type(shot) == "number" and shot == shot then
        strength = shot
    end
    if strength == nil or strength <= 0 then
        return false
    end
    local heavy = clamp01((strength - c.LightAt) / (1 - c.LightAt)) ^ c.Curve
    local light = clamp01(strength / c.LightAt) -- under LightAt the smallest kick fades out with the strength
    local omega = TAU * MathUtil.lerp(c.Hz[1], c.Hz[2], heavy)
    local gain = c.ImpulseGain * omega * light
    self._kickOmega = omega
    self._kickZeta = MathUtil.lerp(c.Zeta[1], c.Zeta[2], heavy)
    self._kickTorso = MathUtil.lerp(c.Torso[1], c.Torso[2], heavy)
    self._kickHead = MathUtil.lerp(c.Head[1], c.Head[2], heavy)
    self._riseV += MathUtil.lerp(c.Kick[1], c.Kick[2], heavy) * gain
    self._backV += MathUtil.lerp(c.Back[1], c.Back[2], heavy) * gain
    self._kickSign = -self._kickSign
    self._sideKickV += self._kickSign * MathUtil.lerp(c.Jitter[1], c.Jitter[2], heavy) * gain
    return true
end

''')
    s.replace("self._aimTimer = KID.AimHold", "self._recoilV += KID.RecoilImpulse", '''
self._aimTimer = KID.AimHold
self._lastShotT = self.Time -- (2026-11-11, third-person polish) sustained fire leans into the gun
-- (2026-11-11) the gun's own kick (kickShot) in place of one impulse for every gun
if not kickShot(self, data) then
    self._recoilV += KID.RecoilImpulse
end
''')
    s.insert_before("function PuppetAnimator.SetInkFill(self: PuppetAnimator, fill: number)", '''
-- (2026-11-11, third-person polish) The held gun's kick strength (0..1; nil = unknown: the old kick), for "Fire"
-- actions that carry none (remote players, bots). The puppet sets it with the held weapon model (Puppet.SetWeaponModel).
function PuppetAnimator.SetRecoilStrength(self: PuppetAnimator, strength: number?)
    self._recoilStrength = if type(strength) == "number" and strength == strength then math.clamp(strength, 0, 1.5) else nil
end

''')
    s.insert_after("self._tank, self._tankV = settle(self._tank, self._tankV, KID.TankOmega, KID.TankZeta, dt)", '''
-- (2026-11-11, third-person polish) the gun's kick: under-damped springs back to rest (nothing to do at rest)
if self._rise ~= 0 or self._riseV ~= 0 or self._back ~= 0 or self._backV ~= 0 or self._sideKick ~= 0 or self._sideKickV ~= 0 then
    local omega, zeta = self._kickOmega, self._kickZeta
    self._rise, self._riseV = settle(self._rise, self._riseV, omega, zeta, dt)
    self._back, self._backV = settle(self._back, self._backV, omega, zeta, dt)
    self._sideKick, self._sideKickV = settle(self._sideKick, self._sideKickV, omega * 1.3, 0.5, dt)
end
''')

    # ---- kid params: the travel direction, the lean, the firing stance, the kick's channels
    s.insert_after("kid.Speed = horizontalSpeed", '''
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Run) the travel direction in the body's frame, for the
-- legs (Gait.travel): kept while the body barely moves, smoothed so a change of direction crosses over
local run = RUN
if run ~= nil then
    local velocity = self.Velocity
    local travel = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
    if travel > run.MinSpeed then
        local sinYaw, cosYaw = math.sin(self._yaw), math.cos(self._yaw)
        local alpha = 1 - math.exp(-run.DirectionRate * dt)
        self._dirF += ((-velocity.X * sinYaw - velocity.Z * cosYaw) / travel - self._dirF) * alpha
        self._dirS += ((velocity.X * cosYaw - velocity.Z * sinYaw) / travel - self._dirS) * alpha
    end
    kid.MoveForward, kid.MoveSide = self._dirF, self._dirS
else
    kid.MoveForward, kid.MoveSide = nil, nil
end
''')
    s.replace("local leanTarget, bankTarget = 0, 0",
              "bankTarget = clamp(self._yawRate * horizontalSpeed * KID.BankPerTurn, -KID.MaxBank, KID.MaxBank)", '''
local leanTarget, bankTarget = 0, 0
local kickTarget = 0 -- (2026-11-11, third-person polish) the acceleration's lean, on its own spring
if not self._inAir and stateId ~= ID.DodgeRoll then
    if run ~= nil then
        -- (2026-11-11) the lean follows the travel: less while aiming, backward on a backpedal (INKWAVE: 55 % less,
        -- x -0.3); a burst or a brake rocks the body on a spring; a strafe banks into its direction
        local back = MathUtil.smoothstep(-0.1, 0.7, -self._dirF)
        local drive = (1 - (1 - run.BackLean) * back) * (1 - (1 - run.AimLean) * clamp01(kid.AimBlend))
        leanTarget = speed01 * KID.LeanPerSpeed * drive
        kickTarget = clamp(self._accel:Dot(forward) * run.AccelLean, run.AccelLeanMin, run.AccelLeanMax)
        bankTarget = clamp(self._yawRate * horizontalSpeed * KID.BankPerTurn, -KID.MaxBank, KID.MaxBank)
            - run.StrafeBank * self._dirS * speed01
    else
        leanTarget = speed01 * KID.LeanPerSpeed + clamp(self._accel:Dot(forward) * KID.LeanPerAccel, -0.08, 0.15)
        bankTarget = clamp(self._yawRate * horizontalSpeed * KID.BankPerTurn, -KID.MaxBank, KID.MaxBank)
    end
''')
    s.replace_line("kid.LeanForward = self._lean", '''
if run ~= nil then
    self._leanKick, self._leanKickV =
        springDamped(self._leanKick, self._leanKickV, kickTarget, TAU * run.AccelHz, run.AccelZeta, dt)
    kid.LeanForward = clamp(self._lean + self._leanKick, -KID.MaxLean, KID.MaxLean)
else
    kid.LeanForward = self._lean
end
''')
    s.insert_after("kid.AimBlend = damp(kid.AimBlend, if aiming then 1 else 0, KID.AimLambda, dt)", '''
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Shoot) the firing stance comes up with the aim (a
-- shot, a zoom, a charge; not the inspect's arm hold below), and sustained fire leans into the gun
local shoot = SHOOT
if shoot ~= nil then
    local firing = aiming and self.Time - self._lastShotT < shoot.FireWindow
    self._fireHold = damp(self._fireHold, if firing then 1 else 0, if firing then shoot.FireHoldIn else shoot.FireHoldOut, dt)
    kid.Brace, kid.FireHold = kid.AimBlend, self._fireHold
else
    kid.Brace, kid.FireHold = nil, nil
end
''')
    s.insert_after("kid.Recoil = self._recoil", '''
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Recoil) the gun's own kick (kickShot), for KidPoser
-- and the puppet's gun-in-hand turn
local kick = RECOIL
if kick ~= nil then
    kid.RecoilRise = clamp(self._rise, -kick.MaxRise * 0.35, kick.MaxRise)
    kid.RecoilBack = clamp(self._back, -kick.MaxBack * 0.35, kick.MaxBack)
    kid.RecoilSide = self._sideKick
    kid.RecoilTorso, kid.RecoilHead = self._kickTorso, self._kickHead
else
    kid.RecoilRise, kid.RecoilBack, kid.RecoilSide, kid.RecoilTorso, kid.RecoilHead = nil, nil, nil, nil, nil
end
''')

    # ---- squid: the visual mode, the swim bank, the ink-edge bounce
    s.insert_before("local function updateSquidParams(self: PuppetAnimator, dt: number, horizontalSpeed: number)", '''
--[[
    (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Squid; the user: "Polishing Squid animation when
    moving around the different slats of ink") The squid's mode as it is drawn, and whether it is under the surface.
    A swimmer that comes onto bare ground stays under for ExitHold seconds first: a hairline gap between two patches of
    ink (one or two frames of "dry" at swim speed) no longer pops it out and back (the body snapped 33 degrees a frame
    and the swim mound flickered). Any other change (a jump, the kid form, a wall) is shown at once.
]]
local function visualSquid(self: PuppetAnimator, dt: number): (SquidPoser.Mode, boolean)
    local drawn: SquidPoser.Mode = squidMode(self._stateId)
    local under = self._info.Submerged == true
    local polish = SQUID_POLISH
    if polish ~= nil and polish.ExitHold > 0 then
        if drawn == "Swim" and under then
            self._swimHold = polish.ExitHold
        elseif self._swimHold > 0 then
            self._swimHold -= dt
            if self._stateId == ID.SquidDry and self._swimHold > 0 then
                drawn, under = "Swim", true
            else
                self._swimHold = 0
            end
        end
    end
    self._visMode, self._visSubmerged = drawn, under
    return drawn, under
end

''')
    s.replace_line("local mode: SquidPoser.Mode = squidMode(self._stateId)", '''
-- (2026-11-11, third-person polish) the mode as drawn (visualSquid, set by Step just before)
local mode: SquidPoser.Mode = self._visMode or squidMode(self._stateId)
''')
    s.insert_after("squid.Trail = self._trail", '''
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Squid) the swimmer rolls into its turns (INKWAVE
-- sqRoll); crossing the edge of the ink, the body bounces: a dive squashes it and dips the nose, coming up onto bare
-- ground stretches it (under-damped springs back to rest)
local polish = SQUID_POLISH
if polish ~= nil then
    local bank = if mode == "Swim" then clamp(-self._yawRate * polish.SwimBank, -polish.SwimBankMax, polish.SwimBankMax) else 0
    self._swimRoll = damp(self._swimRoll, bank, polish.SwimBankRate, dt)
    local last = self._edgeMode
    if last ~= mode then
        if last == "Ground" and mode == "Swim" then
            self._edgeV += polish.EdgeDive
            self._nodV += polish.EdgeNod
        elseif last == "Swim" and mode == "Ground" then
            self._edgeV += polish.EdgePop
            self._nodV -= polish.EdgeNod * 0.6
        end
        self._edgeMode = mode
    end
    self._edge, self._edgeV = settle(self._edge, self._edgeV, TAU * polish.EdgeHz, polish.EdgeZeta, dt)
    self._nod, self._nodV = settle(self._nod, self._nodV, TAU * polish.NodHz, polish.NodZeta, dt)
end
''')
    s.replace("local rot = orientUp(forward, forward)", "pivot = feet - Vector3.new(0, SQUID.SwimDepth, 0)", '''
local rot = orientUp(forward, forward)
local bob = 0
if rot then
    targetRot = rot * CFrame.Angles(-SQUID.SwimPitch, 0, 0)
    -- (2026-11-11, third-person polish) the swimmer rolls into its turns, rocks with its stroke and bobs a little
    local polish = SQUID_POLISH
    if polish ~= nil then
        local stroke = math.min(1, velocity.Magnitude / polish.SwimRockSpeed)
        targetRot *= CFrame.Angles(0, self._swimRoll + math.sin(self.Squid.Undulation) * polish.SwimRock * stroke, 0)
        bob = polish.SwimBob * math.sin(5 * self.Time)
    end
end
pivot = feet - Vector3.new(0, SQUID.SwimDepth - bob, 0)
''')
    s.insert_before("local alpha = 1 - math.exp(-SQUID.PoseLambda * dt)", '''
-- (2026-11-11, third-person polish) on bare ground each hop tips the nose forward at take-off and back for the landing
-- (INKWAVE: 0.3 cos(pi air) - 0.1); standing still it sways a little
if mode == "Ground" and SQUID_POLISH ~= nil then
    local polish = SQUID_POLISH
    local moving = self.Squid.Moving
    local air = clamp01((AnimMath.frac(self.Squid.HopPhase) - 0.18) / 0.68)
    local tilt = (polish.HopTilt * math.cos(math.pi * air) + polish.HopTiltBias) * moving
    targetRot *= CFrame.Angles(-tilt, 0, polish.IdleSway * math.sin(2.3 * self.Time) * (1 - moving))
end
''')
    s.replace_line("return CFrame.new(smoothedPivot :: Vector3) * self._squidRot * CFrame.new(0, -SquidRig.CenterHeight, 0)", '''
-- (2026-11-11, third-person polish) the ink-edge nod rides on top of the smoothed pose (its spring is its own ease)
local nod = if SQUID_POLISH ~= nil then self._nod else 0
if nod ~= 0 then
    return CFrame.new(smoothedPivot :: Vector3) * self._squidRot * CFrame.Angles(-nod, 0, 0) * CFrame.new(0, -SquidRig.CenterHeight, 0)
end
return CFrame.new(smoothedPivot :: Vector3) * self._squidRot * CFrame.new(0, -SquidRig.CenterHeight, 0)
''')

    # ---- Step
    s.replace("local submerged = self._info.Submerged", "local mode = squidMode(self._stateId)", '''
-- (2026-11-11, third-person polish) the squid's mode as drawn: a swimmer stays under over a hairline gap (visualSquid)
local mode, submerged = visualSquid(self, dt)
''')
    s.replace_line("* CFrame.Angles(-self._lean, 0, self._bank)", '''
* CFrame.Angles(-self.Kid.LeanForward, 0, self._bank) -- (2026-11-11) the lean with its acceleration spring
''')
    s.replace("hopSy = MathUtil.lerp(1, sy, self.Squid.Moving)",
              "hopSy = 1 + SQUID.AirStretch * clamp01((self.Velocity.Magnitude - SQUID.AirAlignSpeed) / SQUID.AirAlignRange)", '''
    hopSy = MathUtil.lerp(1, sy, self.Squid.Moving)
    if SQUID_POLISH ~= nil then
        -- (2026-11-11, third-person polish) standing still it breathes (INKWAVE idle bob)
        local breath = SQUID_POLISH.IdleBreath
        hopSy *= 1 + (breath * math.sin(3.1 * self.Time) + breath * 0.34 * math.sin(7.3 * self.Time)) * (1 - self.Squid.Moving)
    end
elseif mode == "Swim" and SQUID_POLISH ~= nil then
    -- (2026-11-11) a swimmer stretches along its travel with speed (INKWAVE 1 + 0.2 v / 11 m/s)
    hopSy = 1 + SQUID_POLISH.SwimStretch * clamp01(horizontalSpeed / SQUID.SwimSpeed)
elseif mode == "Air" then
    hopSy = 1 + SQUID.AirStretch * clamp01((self.Velocity.Magnitude - SQUID.AirAlignSpeed) / SQUID.AirAlignRange)
    if SQUID_POLISH ~= nil then
        -- (2026-11-11) a slow hop off a ledge stretches with its fall as well
        hopSy = math.max(hopSy, 1 + math.min(math.abs(self._vy) * SQUID_POLISH.AirStretchPerSpeed, SQUID_POLISH.AirStretchMax))
    end
''', base=1)
    s.insert_after("self._squidPivot = nil -- re-anchor on the next appearance", '''
self._edgeMode = nil -- (2026-11-11, third-person polish) the form change itself gets no ink-edge bounce
''')
    s.replace_line("local squidSy = frame.SquidScaleY * hopSy * squash", '''
local squidSy = frame.SquidScaleY * hopSy * squash
if SQUID_POLISH ~= nil and self._edge ~= 0 then
    -- (2026-11-11, third-person polish) the bounce of crossing the ink's edge
    squidSy *= 1 + clamp(self._edge, -SQUID_POLISH.EdgeMax, SQUID_POLISH.EdgeMax)
end
''')
