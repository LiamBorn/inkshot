"""Shared.Characters.KidPoser: travel-direction legs, the firing stance, the per-gun recoil pose."""
NAME = "ReplicatedStorage.Shared.Characters.KidPoser"


def edit(s):
    s.insert_after("Unarmed: boolean?,", '''
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish, reference/tps_polish) set by PuppetAnimator while
-- the part's switch is on; nil = that part exactly as on 2026-11-10:
MoveForward: number?, -- the travel direction in the body's frame: 1 = the way it faces, -1 = backward ...
MoveSide: number?, -- ... 1 = toward its right (the legs step along it: Gait.travel)
Brace: number?, -- 0..1 the firing stance (hips down, chest into the gun, feet apart)
FireHold: number?, -- 0..1 sustained fire: leaning in further, a slow muzzle wander
RecoilRise: number?, -- radians the muzzle is kicked up by the gun's own recoil ...
RecoilBack: number?, -- ... studs the gun is punched back toward the shoulder ...
RecoilSide: number?, -- ... radians it jumps sideways (+ = left)
RecoilTorso: number?, -- share of the rise the chest rocks back
RecoilHead: number?, -- share of the rise the head nods back
''')
    s.insert_after("local EMOTE = CharacterVisualConfig.Emote", '''
-- (2026-11-11, third-person polish) CharacterVisualConfig.Polish: each part is nil while its switch is off (or the
-- section is missing: an older config restored), and then nothing below changes a pose
local POLISH = (CharacterVisualConfig :: any).Polish
local RUN = if POLISH ~= nil and POLISH.Run ~= nil and POLISH.Run.Enabled == true then POLISH.Run else nil
local SHOOT = if POLISH ~= nil and POLISH.Shoot ~= nil and POLISH.Shoot.Enabled == true then POLISH.Shoot else nil
local RECOIL = if POLISH ~= nil and POLISH.Recoil ~= nil and POLISH.Recoil.Enabled == true then POLISH.Recoil else nil
''')
    s.replace("local g = Gait.pose(k.GaitPhase, k.Speed, moveW, GAIT)", "P[HEAD] += 0.08 * s01 * moveW", '''
-- (2026-11-11, third-person polish) with a travel direction the legs step along it (Gait.travel): the strafes and
-- backpedals of a body that faces its aim while firing, instead of running on the spot sideways
local travelForward = if RUN ~= nil then k.MoveForward else nil
local g = Gait.pose(k.GaitPhase, k.Speed, moveW, GAIT, travelForward, k.MoveSide, RUN)
P[HIPL] += g.ThighL
P[HIPR] += g.ThighR
P[KNL] += g.KneeL
P[KNR] += g.KneeR
P[ANL] += g.AnkleL
P[ANR] += g.AnkleR
P[SHL] += g.ArmL
P[SHR] += g.ArmR
TY[PELVIS] += g.Bob
Y[PELVIS] += g.Twist
Y[CHEST] -= g.Twist * 1.4
local drive = 1 -- the forward hunch follows the stride: upright on a strafe, a little back on a backpedal
if travelForward ~= nil and RUN ~= nil then
    R[HIPL] += g.RollL
    R[HIPR] += g.RollR
    R[ANL] -= g.RollL -- feet stay flat
    R[ANR] -= g.RollR
    Y[HIPL] += g.HipYaw
    Y[HIPR] += g.HipYaw
    R[PELVIS] += g.HipRoll
    R[CHEST] -= g.HipRoll * 0.5
    -- every footfall nods the head a touch
    P[HEAD] -= RUN.StepNod * s01 * moveW * math.cos(2 * TAU * k.GaitPhase)
    drive = math.max(g.Stride, RUN.BackLean)
end
P[ELL] += lerp(0.25, 1.1, s01) * moveW
P[CHEST] -= 0.1 * s01 * moveW * drive
P[HEAD] += 0.08 * s01 * moveW * drive
''')
    # the firing stance: at the end of legsAndBody (weaponArms reads the body pitch after it)
    s.replace("P[CHEST] += 0.06 * w", "P[HEAD] += 0.08 * w", '''
P[CHEST] += 0.06 * w
P[HEAD] += 0.08 * w
''')
    i = s.find("P[HEAD] += 0.08 * w")
    j = s.find_from("end", i + 1)  # closes `if stretch > 0 then`
    block = '''
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Shoot) the firing stance: the hips sink a little, the
-- chest goes into the gun and the feet stand apart; sustained fire leans in further (INKWAVE fireHold). The weapon arm
-- reads the body's pitch after this, so the gun stays on the aim.
local brace = if SHOOT ~= nil then clamp01(k.Brace or 0) * grounded else 0
if brace > 0 and SHOOT ~= nil then
    local still = 1 - moveW
    crouch(pose, SHOOT.Brace * brace * (0.4 + 0.6 * still))
    P[CHEST] -= (SHOOT.BraceChest + SHOOT.FireLean * clamp01(k.FireHold or 0)) * brace
    P[HEAD] += SHOOT.BraceChest * 0.6 * brace
    R[HIPL] -= SHOOT.BraceStance * brace * still
    R[HIPR] += SHOOT.BraceStance * brace * still
end
'''
    from editlib import tabs
    s.lines[j + 1:j + 1] = tabs(block, 1).rstrip("\n").split("\n")
    s.replace("-- Recoil: weapon tips up, shoulder kicks back.", "P[CHEST] += 0.05 * recoil", '''
-- Recoil: weapon tips up, shoulder kicks back.
local recoil = k.Recoil
if recoil ~= 0 then
    P[ELR] += 0.28 * recoil
    P[SHR] -= 0.12 * recoil
    P[CHEST] += 0.05 * recoil
''')
    i = s.find("P[CHEST] += 0.05 * recoil")
    j = s.find_from("end", i + 1)
    block = '''
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Recoil) the gun's own kick (PuppetAnimator kickShot):
-- the muzzle rises (the forearm takes ElbowShare of it here, the gun turns the rest in the hand: Puppet gunKick), the
-- shoulder gives way and the whole arm is punched back, the chest and head rock back and the hips take the push
local rise = k.RecoilRise
if rise ~= nil and RECOIL ~= nil then
    local back = k.RecoilBack or 0
    P[ELR] += RECOIL.ElbowShare * rise
    P[SHR] -= RECOIL.ShoulderShare * rise
    Y[SHR] += k.RecoilSide or 0
    P[CHEST] += (k.RecoilTorso or 0) * rise
    P[HEAD] += (k.RecoilHead or 0) * rise
    pose.TZ[SHR] += back
    pose.TZ[PELVIS] += RECOIL.PelvisBack * back
    pose.TY[PELVIS] -= RECOIL.Dip * math.abs(back)
end
-- sustained fire: a slow fight-the-muzzle wander (INKWAVE), only while the gun is up
local hold = if SHOOT ~= nil then clamp01(k.FireHold or 0) * a else 0
if hold > 0 and SHOOT ~= nil then
    local t = k.Time
    P[SHR] += SHOOT.Wander * (math.sin(4.1 * t + 1) + 0.5 * math.sin(9.7 * t)) * hold
    Y[SHR] += SHOOT.Wander * 0.8 * math.sin(3.3 * t) * hold
end
'''
    s.lines[j + 1:j + 1] = tabs(block, 1).rstrip("\n").split("\n")
