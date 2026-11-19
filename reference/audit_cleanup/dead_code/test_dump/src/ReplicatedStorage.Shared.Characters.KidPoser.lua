--!strict
--!native
--[[
	KidPoser — procedural animation layers of the kid form (pure: params in, bone channels out).

	Owner: Chat 18 (layers), Chat 18B (avatar retarget). The pose is written on the KidRig animation
	skeleton and retargeted onto each player's R15 avatar by AvatarRig. Layers, in order (later layers
	override or add to earlier ones):
	  1. idle (breathing, relaxed stance)       6. weapon hold: carry <-> aim (+ aim pitch/yaw, recoil)
	  2. run cycle (Gait) with twist and bob     7. throw (left arm), special pose, dodge-roll tuck
	  3. enemy-ink struggle                      8. hit flinch
	  4. air (tuck while rising, reach falling)  9. emotes (victory / defeat) for results
	  5. landing crouch + squash (planted-feet IK) and stretch (straight legs, pointed toes, lift)
	 10. head look
	(2026-10-18, lobby camera; reference/lobby_camera, user: "Make it so that a user doesnt have a gun equipped in the
	lobby") Unarmed = true replaces layer 6: no weapon hold, both arms hang and keep the run cycle's swing (unarmedArms;
	the lobby plate's display puppets, CharacterVisualController DisplayOptions.Unarmed); carryWeight / supportWeight
	are 0. Off (nil, the default) = unchanged.
	Avatars are never mesh-scaled: the whole-body squash/stretch of jumps, landings, the transform
	gesture and the spawn pop arrives as `Stretch` and is expressed as a pose (layer 5). Whole-body
	lean, dodge-roll tumble and the world placement are applied by the puppet around the form origin.
	Sign conventions (AvatarRig / KidRig): +pitch swings a hanging limb forward and tilts the
	chest/head back; +roll swings a hanging limb toward +X (right); +yaw turns left.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local AnimMath = require(script.Parent.AnimMath)
local Gait = require(script.Parent.Gait)
local KidRig = require(script.Parent.KidRig)
local RigSolver = require(script.Parent.RigSolver)
local EmotePoser = require(script.Parent.EmotePoser) -- (2026-10-14, GameplayNew emote session) the match emotes

type Pose = RigSolver.Pose

-- (2026-10-14, GameplayNew emote session) + the match emotes of the emote wheel (Shared/Config/EmoteConfig), posed by
-- Shared/Characters/EmotePoser
export type EmoteKind = "None" | "Victory" | "Defeat" | "Wave" | "Cheer" | "Dance" | "Point" | "Laugh" | "Salute"

export type Params = {
	Time: number,
	-- locomotion
	GaitPhase: number,
	Speed: number, -- horizontal speed (studs/s)
	Grounded: number, -- 0 (air) .. 1 (ground)
	AirRise: number, -- -1 (falling fast) .. 1 (rising fast)
	Crouch: number, -- 0..1 landing crouch
	LeanForward: number, -- whole-body lean applied by the puppet (used to keep the aim level)
	EnemyInk: number, -- 0..1
	-- upper body
	AimBlend: number, -- 0 carry .. 1 aim
	AimPitch: number, -- radians above the horizon
	AimYaw: number, -- aim yaw relative to the body facing (radians, + = left)
	Recoil: number,
	ThrowTime: number, -- seconds since a throw started, < 0 = none
	ThrowHold: number, -- 0..1 bomb windup held
	-- whole-body overrides
	Special: number, -- 0..1
	SpecialDive: number, -- 0..1 (slam)
	Roll: number, -- dodge-roll progress 0..1, < 0 = none
	Emote: EmoteKind,
	EmoteTime: number,
	Flinch: number, -- radians, + = knocked backward
	FlinchSide: number, -- radians, + = knocked toward +X
	-- whole-body shape: < 0 squash (landing, gesture flatten), > 0 stretch (jump, gesture pop)
	Stretch: number,
	-- gear (read by the puppet, not bone channels)
	TankBounce: number, -- studs
	InkFill: number, -- 0..1
	-- (2026-10-10, gun inspect) the held gun's turn in the hand (PuppetAnimator "Inspect", Shared/Characters/
	-- InspectMotion); identity = the gun as the hand holds it. Read by CharacterVisualController, not a bone channel.
	InspectGun: CFrame,
	-- (2026-10-10, gun inspect: first person) the first-person view gun's inspect offset in its Grip frame
	-- (InspectMotion Pose.View); identity = the hold. Read by CharacterVisualController for ViewGun.
	InspectView: CFrame,
	-- (2026-10-11, walk anim polish) 0..1 how much the gun inspect holds the gun (its Weight): the free hand lets go
	-- of the gun the inspect turns (supportWeight)
	InspectWeight: number,
	-- (2026-11-10, weapon inspect build: the Showcase inspect, Shared/Characters/InspectShow) how much the gun is held up
	-- in front of the chest (0..1; 0 = none, or the Classic inspect), how much the left hand is on it (0..1) and how far
	-- the head tips down to look at it (radians): the puppet reaches both arms onto the gun (Puppet placeKid)
	InspectShow: number,
	InspectLeft: number,
	InspectLook: number,
	-- ... and, for the first-person arms rig (CharacterVisualController.FpsViewModel): the motion's clock (seconds), how
	-- much of it is on screen (1 while it plays, down to 0 over a blended cancel; 0 = none), its preset ("" = none) and
	-- the hold's sway (0..1) and time (seconds)
	InspectElapsed: number,
	InspectFade: number,
	InspectPreset: string,
	InspectSway: number,
	InspectSwayT: number,
	-- (2026-10-18, lobby camera) true: no weapon hold at all (layer 6 off, free arms swing); nil / false = armed
	Unarmed: boolean?,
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
	-- (2026-11-12, third-person polish: the on-screen check) true on a body whose torso is one piece (R6; set by Puppet):
	-- there the legs hang from the chest, so whatever leans the chest tips the whole body unless the legs turn back
	Rigid: boolean?,
}

local KidPoser = {}

local CONFIG = CharacterVisualConfig.Kid
local GAIT = CharacterVisualConfig.Gait
local EMOTE = CharacterVisualConfig.Emote
-- (2026-11-11, third-person polish) CharacterVisualConfig.Polish: each part is nil while its switch is off (or the
-- section is missing: an older config restored), and then nothing below changes a pose
local POLISH = (CharacterVisualConfig :: any).Polish
local RUN = if POLISH ~= nil and POLISH.Run ~= nil and POLISH.Run.Enabled == true then POLISH.Run else nil
local SHOOT = if POLISH ~= nil and POLISH.Shoot ~= nil and POLISH.Shoot.Enabled == true then POLISH.Shoot else nil
local RECOIL = if POLISH ~= nil and POLISH.Recoil ~= nil and POLISH.Recoil.Enabled == true then POLISH.Recoil else nil
local TAU = 2 * math.pi
local HALF_PI = math.pi / 2

local B = KidRig.BoneIndex
local PELVIS, CHEST, HEAD = B.Pelvis, B.Chest, B.Head
local SHL, SHR, ELL, ELR = B.ShoulderL, B.ShoulderR, B.ElbowL, B.ElbowR
local HIPL, HIPR, KNL, KNR, ANL, ANR = B.HipL, B.HipR, B.KneeL, B.KneeR, B.AnkleL, B.AnkleR

local lerp = MathUtil.lerp
local clamp = MathUtil.clamp
local clamp01 = AnimMath.clamp01
local smoothstep = MathUtil.smoothstep

function KidPoser.newParams(): Params
	return {
		Time = 0,
		GaitPhase = 0,
		Speed = 0,
		Grounded = 1,
		AirRise = 0,
		Crouch = 0,
		LeanForward = 0,
		EnemyInk = 0,
		AimBlend = 0,
		AimPitch = 0,
		AimYaw = 0,
		Recoil = 0,
		ThrowTime = -1,
		ThrowHold = 0,
		Special = 0,
		SpecialDive = 0,
		Roll = -1,
		Emote = "None",
		EmoteTime = 0,
		Flinch = 0,
		FlinchSide = 0,
		Stretch = 0,
		TankBounce = 0,
		InkFill = 1,
		InspectGun = CFrame.identity, -- (2026-10-10, gun inspect)
		InspectView = CFrame.identity, -- (2026-10-10, gun inspect: first person)
		InspectWeight = 0, -- (2026-10-11, walk anim polish)
		InspectShow = 0, -- (2026-11-10, weapon inspect build)
		InspectLeft = 0,
		InspectLook = 0,
		InspectElapsed = 0,
		InspectFade = 0,
		InspectPreset = "",
		InspectSway = 0,
		InspectSwayT = 0,
	}
end

-- Adds a planted-feet crouch of `drop` studs (both legs) and lowers the pelvis.
local function crouch(pose: Pose, drop: number)
	if drop <= 1e-4 then
		return
	end
	local hip, knee, ankle = AnimMath.crouchLeg(KidRig.ThighLength, KidRig.ShinLength, drop)
	local P = pose.P
	P[HIPL] += hip
	P[HIPR] += hip
	P[KNL] += knee
	P[KNR] += knee
	P[ANL] += ankle
	P[ANR] += ankle
	pose.TY[PELVIS] -= drop
end

-- Blends channel `channel[index]` toward `value` by weight w.
local function toward(channel: { number }, index: number, value: number, w: number)
	channel[index] += (value - channel[index]) * w
end

local function legsAndBody(k: Params, pose: Pose)
	local P, Y, R, TY = pose.P, pose.Y, pose.R, pose.TY
	local t = k.Time
	local grounded = clamp01(k.Grounded)
	local air = 1 - grounded
	local s01 = Gait.speed01(k.Speed, GAIT.RunSpeed)
	local moveW = smoothstep(0.02, CONFIG.MoveWeightSpeed, s01) * grounded
	local idleW = grounded - moveW

	-- 1. idle
	local breath = math.sin(TAU * CONFIG.BreathHz * t)
	TY[PELVIS] += (-0.02 + 0.012 * breath) * idleW
	P[CHEST] += 0.025 * breath * idleW
	P[HEAD] -= 0.02 * breath * idleW
	R[SHL] -= 0.12
	R[SHR] += 0.12
	P[ELL] += 0.25 * idleW
	R[HIPL] -= 0.045 * idleW
	R[HIPR] += 0.045 * idleW
	P[HIPL] += 0.05 * idleW
	P[HIPR] += 0.05 * idleW
	P[KNL] -= 0.1 * idleW
	P[KNR] -= 0.1 * idleW
	P[ANL] += 0.05 * idleW
	P[ANR] += 0.05 * idleW

	-- 2. run cycle
	if moveW > 0 then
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
	end

	-- 3. enemy ink: sunk, knees bent, a nervous wobble
	local sticky = clamp01(k.EnemyInk) * grounded
	if sticky > 0 then
		TY[PELVIS] -= 0.08 * sticky
		R[CHEST] += 0.06 * math.sin(17 * t) * sticky
		P[KNL] -= 0.18 * sticky
		P[KNR] -= 0.18 * sticky
		P[HIPL] += 0.09 * sticky
		P[HIPR] += 0.09 * sticky
	end

	-- 4. air
	if air > 0 then
		local rise = clamp(k.AirRise, -1, 1)
		local tuck = math.max(rise, 0)
		local fall = math.max(-rise, 0)
		P[HIPL] += (0.75 * tuck + 0.3 * fall + 0.15) * air
		P[KNL] -= (1.25 * tuck + 0.35 * fall + 0.25) * air
		P[HIPR] += (0.25 * tuck - 0.2 * fall - 0.05) * air
		P[KNR] -= (0.7 * tuck + 0.2 * fall + 0.35) * air
		P[ANL] += 0.3 * air
		P[ANR] += 0.2 * air
		R[SHL] -= (0.35 + 0.55 * fall) * air
		R[SHR] += (0.35 + 0.55 * fall) * air
		P[SHL] += (0.35 * tuck - 0.1 * fall) * air
		P[ELL] += 0.5 * air
		P[CHEST] += (0.06 * fall - 0.08 * tuck) * air
		P[HEAD] += (0.05 * tuck - 0.12 * fall) * air
	end

	-- 5. landing crouch and whole-body squash (feet stay planted) or stretch
	local c = clamp01(k.Crouch)
	local stretch = k.Stretch
	local squash = if stretch < 0 then math.min(-stretch * CONFIG.SquashDrop, CONFIG.MaxSquashDrop) else 0
	local drop = c * CONFIG.CrouchDrop * grounded + squash
	if drop > 0 then
		crouch(pose, drop)
		local bend = math.min(drop / CONFIG.CrouchDrop, 1.4)
		P[CHEST] -= 0.3 * bend
		P[HEAD] += 0.18 * bend
		R[SHL] -= 0.25 * bend
		R[SHR] += 0.25 * bend
	end
	if stretch > 0 then
		-- straight legs, pointed toes, arms flung out, a small lift
		local w = clamp01(stretch / CONFIG.StretchFull)
		TY[PELVIS] += stretch * CONFIG.StretchLift
		P[HIPL] *= 1 - 0.7 * w
		P[HIPR] *= 1 - 0.7 * w
		P[KNL] *= 1 - w
		P[KNR] *= 1 - w
		P[ANL] -= 0.55 * w
		P[ANR] -= 0.55 * w
		R[SHL] -= 0.3 * w
		R[SHR] += 0.3 * w
		P[CHEST] += 0.06 * w
		P[HEAD] += 0.08 * w
	end
	-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Shoot) the firing stance: the hips sink a little, the
	-- chest goes into the gun and the feet stand apart; sustained fire leans in further (INKWAVE fireHold). The weapon arm
	-- reads the body's pitch after this, so the gun stays on the aim.
	local brace = if SHOOT ~= nil then clamp01(k.Brace or 0) * grounded else 0
	if brace > 0 and SHOOT ~= nil then
		local still = 1 - moveW
		crouch(pose, SHOOT.Brace * brace * (0.4 + 0.6 * still))
		local lean = (SHOOT.BraceChest + SHOOT.FireLean * clamp01(k.FireHold or 0)) * brace
		P[CHEST] -= lean
		P[HEAD] += SHOOT.BraceChest * 0.6 * brace
		R[HIPL] -= SHOOT.BraceStance * brace * still
		R[HIPR] += SHOOT.BraceStance * brace * still
		-- (2026-11-12, the on-screen check) on a one-piece torso the lean tipped the legs along: the body stood like a
		-- leaning plank. The legs turn back by the lean there (by LegCounter of it on a jointed body). Standing still,
		-- the left foot goes forward and the right one back (Stagger): a shooter's stance; the ankles keep the feet flat
		local counter = lean * (if k.Rigid == true then 1 else (SHOOT.LegCounter or 0))
		local stagger = (SHOOT.Stagger or 0) * brace * still
		local behind = stagger * (SHOOT.StaggerBack or 1)
		P[HIPL] += counter + stagger
		P[ANL] -= counter + stagger
		P[HIPR] += counter - behind
		P[ANR] -= counter - behind
	end
end

-- (2026-10-18, lobby camera) Unarmed, in place of the weapon hold: the right arm gets the free left arm's elbow (the
-- idle bend, the run bend, the air bend of layers 1, 2 and 4), so both arms hang and swing alike (the gait already
-- swings both shoulders).
local function unarmedArms(k: Params, pose: Pose)
	local grounded = clamp01(k.Grounded)
	local s01 = Gait.speed01(k.Speed, GAIT.RunSpeed)
	local moveW = smoothstep(0.02, CONFIG.MoveWeightSpeed, s01) * grounded
	local idleW = grounded - moveW
	pose.P[ELR] += 0.25 * idleW + lerp(0.25, 1.1, s01) * moveW + 0.5 * (1 - grounded)
end

local function weaponArms(k: Params, pose: Pose)
	local P, Y, R = pose.P, pose.Y, pose.R
	local a = clamp01(k.AimBlend)
	local pitch = clamp(k.AimPitch, -1.2, 1.3)
	local yaw = MathUtil.wrapAngle(k.AimYaw)
	-- Chest twist takes part of the aim yaw; the shoulder takes the rest.
	local twist = clamp(yaw * 0.55, -0.6, 0.6) * a
	Y[CHEST] += twist
	-- Everything above the shoulder that already pitches the arm (keeps the weapon on the aim).
	local bodyPitch = P[PELVIS] + P[CHEST] - k.LeanForward

	-- Carry: weapon at the hip pointing forward. (2026-10-11, walk anim polish; reference/walk_anim) It used to ride
	-- the run's arm swing (0.5 + 0.3 x the swing: the muzzle flapped about 14 degrees up and down every stride, and the
	-- free arm swung out to shoulder height); now it rides the chest with a small dip per step, just after each foot
	-- lands (CarryBob), and the free hand holds it on the move (CarrySupport, below).
	local s01 = Gait.speed01(k.Speed, GAIT.RunSpeed)
	local moveW = smoothstep(0.02, CONFIG.MoveWeightSpeed, s01) * clamp01(k.Grounded)
	local stepDip = math.cos(2 * TAU * (k.GaitPhase - CONFIG.CarryBobLag)) -- 1 just after each foot plants
	local carryShoulder = CONFIG.CarryShoulder - CONFIG.CarryBob * s01 * moveW * stepDip
	local carryElbow = CONFIG.CarryElbow + CONFIG.CarryBob * 0.5 * s01 * moveW * stepDip
	-- Aim: forearm and weapon along the aim direction.
	local aimElbow = 0.35
	local aimShoulder = HALF_PI + pitch - aimElbow - bodyPitch
	P[SHR] = lerp(carryShoulder, aimShoulder, a)
	P[ELR] = lerp(carryElbow, aimElbow, a)
	R[SHR] = lerp(0.22, 0.1, a)
	Y[SHR] = clamp(yaw - twist, -0.9, 0.9) * a

	-- (2026-10-11) The free hand on the carried weapon while moving: across the body to the handguard at the hip.
	local support = clamp01(CONFIG.CarrySupport * moveW * (1 - a))
	if support > 0 then
		local hold = CONFIG.CarrySupportPose
		toward(P, SHL, hold.Shoulder - bodyPitch * 0.5, support)
		toward(Y, SHL, hold.Yaw, support)
		toward(R, SHL, hold.Roll, support)
		toward(P, ELL, hold.Elbow, support)
	end

	-- Support hand under the weapon while aiming.
	toward(P, SHL, HALF_PI + pitch * 0.9 - 0.62 - bodyPitch, a)
	toward(Y, SHL, -0.55 + clamp(yaw - twist, -0.9, 0.9) * 0.8, a)
	toward(R, SHL, 0.12, a)
	toward(P, ELL, 0.75, a)

	-- Recoil: weapon tips up, shoulder kicks back.
	local recoil = k.Recoil
	if recoil ~= 0 then
		P[ELR] += 0.28 * recoil
		P[SHR] -= 0.12 * recoil
		P[CHEST] += 0.05 * recoil
	end
	-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Recoil) the gun's own kick (PuppetAnimator kickShot):
	-- the muzzle rises (the forearm takes ElbowShare of it here, the gun turns the rest in the hand: Puppet gunKick), the
	-- shoulder gives way and the whole arm is punched back, the chest and head rock back and the hips take the push
	local rise = k.RecoilRise
	if rise ~= nil and RECOIL ~= nil then
		local back = k.RecoilBack or 0
		P[ELR] += RECOIL.ElbowShare * rise
		P[SHR] -= RECOIL.ShoulderShare * rise
		Y[SHR] += k.RecoilSide or 0
		local rock = (k.RecoilTorso or 0) * rise
		P[CHEST] += rock
		P[HEAD] += (k.RecoilHead or 0) * rise
		if k.Rigid == true then
			-- (2026-11-12, the on-screen check) a one-piece torso: the legs stay planted while it rocks back (they swung
			-- forward with it, the feet skating a fifth of a stud on a heavy shot)
			P[HIPL] -= rock
			P[HIPR] -= rock
		end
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
end

-- Overhand throw with the free (left) hand: windup behind the head -> release forward -> recover.
local THROW_WINDUP = { Shoulder = 3.4, Elbow = 1.3, Roll = -0.35, ChestYaw = 0.45, ChestPitch = 0.1 }
local THROW_RELEASE = { Shoulder = 1.15, Elbow = 0.2, Roll = -0.1, ChestYaw = -0.35, ChestPitch = -0.15 }

-- The throw layer's weight and its windup (0) -> release (1) progress. (2026-10-11) Shared with supportWeight.
local function throwWeight(k: Params): (number, number)
	local w, u = 0, 0
	local t = k.ThrowTime
	if t >= 0 then
		local releaseAt, followAt, duration = CONFIG.ThrowRelease, CONFIG.ThrowFollow, CONFIG.ThrowDuration
		if t < releaseAt then
			w = smoothstep(0, releaseAt, t)
		elseif t < followAt then
			w, u = 1, smoothstep(releaseAt, followAt, t)
		else
			w, u = 1 - smoothstep(followAt, duration, t), 1
		end
	end
	local hold = clamp01(k.ThrowHold)
	if hold > w then
		w, u = hold, 0
	end
	return w, u
end

local function throwLayer(k: Params, pose: Pose)
	local P, Y, R = pose.P, pose.Y, pose.R
	local w, u = throwWeight(k) -- layer weight, windup (0) -> release (1)
	if w <= 0 then
		return
	end
	toward(P, SHL, lerp(THROW_WINDUP.Shoulder, THROW_RELEASE.Shoulder, u), w)
	toward(P, ELL, lerp(THROW_WINDUP.Elbow, THROW_RELEASE.Elbow, u), w)
	toward(R, SHL, lerp(THROW_WINDUP.Roll, THROW_RELEASE.Roll, u), w)
	toward(Y, SHL, 0, w)
	Y[CHEST] += lerp(THROW_WINDUP.ChestYaw, THROW_RELEASE.ChestYaw, u) * w
	P[CHEST] += lerp(THROW_WINDUP.ChestPitch, THROW_RELEASE.ChestPitch, u) * w
end

local function specialLayer(k: Params, pose: Pose)
	local P, R = pose.P, pose.R
	local w = clamp01(k.Special)
	if w > 0 then
		toward(P, SHL, 2.75, w)
		toward(P, SHR, 2.75, w)
		toward(R, SHL, -0.35, w)
		toward(R, SHR, 0.35, w)
		toward(P, ELL, 0.25, w)
		toward(P, ELR, 0.25, w)
		P[CHEST] += 0.12 * w
		P[HEAD] += 0.3 * w
	end
	local dive = clamp01(k.SpecialDive)
	if dive > 0 then
		P[CHEST] -= 0.7 * dive
		P[HEAD] += 0.2 * dive
		toward(P, SHL, 1.0, dive)
		toward(P, SHR, 1.0, dive)
		toward(P, HIPL, 1.2, dive)
		toward(P, HIPR, 1.2, dive)
		toward(P, KNL, -1.6, dive)
		toward(P, KNR, -1.6, dive)
	end
end

local function rollLayer(k: Params, pose: Pose)
	if k.Roll < 0 then
		return
	end
	local P = pose.P
	local w = math.sqrt(math.sin(math.pi * clamp01(k.Roll)))
	toward(P, HIPL, 1.6, w)
	toward(P, HIPR, 1.6, w)
	toward(P, KNL, -2.3, w)
	toward(P, KNR, -2.3, w)
	toward(P, CHEST, -0.7, w)
	toward(P, HEAD, -0.45, w)
	toward(P, SHL, 1.3, w)
	toward(P, ELL, 1.5, w)
end

local function flinchLayer(k: Params, pose: Pose)
	local f, side = k.Flinch, k.FlinchSide
	if f == 0 and side == 0 then
		return
	end
	local P, R = pose.P, pose.R
	P[CHEST] += 0.9 * f
	P[HEAD] += 0.6 * f
	pose.TZ[PELVIS] += 0.12 * f
	R[SHL] -= 0.5 * math.abs(f)
	R[SHR] += 0.5 * math.abs(f)
	R[CHEST] -= 0.7 * side
	R[HEAD] -= 0.4 * side
end

local function emoteLayer(k: Params, pose: Pose)
	local P, Y, R, TY = pose.P, pose.Y, pose.R, pose.TY
	local tau = k.EmoteTime
	if k.Emote == "Victory" then
		local hop = math.max(0, math.sin(TAU * EMOTE.VictoryHopHz * tau))
		local wave = math.sin(TAU * EMOTE.VictoryWaveHz * tau)
		TY[PELVIS] += EMOTE.VictoryHopHeight * hop
		P[HIPL] += 0.4 * hop
		P[HIPR] += 0.3 * hop
		P[KNL] -= 0.7 * hop
		P[KNR] -= 0.6 * hop
		P[SHR] = 2.9
		R[SHR] = 0.25
		P[ELR] = 0.3
		Y[SHR] = 0
		P[SHL] = 2.6
		R[SHL] = -0.5 - 0.35 * wave
		P[ELL] = 0.5 + 0.3 * wave
		Y[SHL] = 0
		P[CHEST] += 0.08
		P[HEAD] += 0.2 + 0.1 * hop
	elseif k.Emote == "Defeat" then
		local sway = math.sin(TAU * EMOTE.DefeatSwayHz * tau)
		P[CHEST] = -0.35
		P[HEAD] = -0.45
		Y[HEAD] = 0.15 * sway
		R[CHEST] = 0.05 * sway
		P[SHL] = -0.1
		P[SHR] = 0.1
		R[SHL] = -0.04
		R[SHR] = 0.04
		Y[SHL] = 0
		Y[SHR] = 0
		P[ELL] = 0.15
		P[ELR] = 0.3
		crouch(pose, 0.12)
	elseif EmotePoser.has(k.Emote) then
		-- (2026-10-14, GameplayNew emote session) Wave, Cheer, Dance, Point, Laugh, Salute: eased in and out
		EmotePoser.apply(k.Emote, tau, pose, crouch)
	end
end

-- Head looks along the aim (fully while aiming).
local function headLook(k: Params, pose: Pose)
	if k.Emote ~= "None" or k.Roll >= 0 then
		return
	end
	local P, Y = pose.P, pose.Y
	local lookW = lerp(CONFIG.LookWeight, 1, clamp01(k.AimBlend))
	local yawLeft = MathUtil.wrapAngle(k.AimYaw) - Y[CHEST] - Y[PELVIS]
	Y[HEAD] += clamp(yawLeft, -0.8, 0.8) * lookW
	P[HEAD] += clamp(k.AimPitch * 0.45, -0.35, 0.4) * lookW
	P[HEAD] -= k.InspectLook -- (2026-11-10, weapon inspect build) looking down at the gun the Showcase inspect holds up
end

-- Writes the full kid pose for `k` into `pose` (resets it first).
function KidPoser.solve(k: Params, pose: Pose)
	RigSolver.resetPose(pose)
	legsAndBody(k, pose)
	if k.Unarmed then -- (2026-10-18) the lobby's unarmed walkers: both arms hang and swing with the gait
		unarmedArms(k, pose)
	else
		weaponArms(k, pose)
	end
	throwLayer(k, pose)
	specialLayer(k, pose)
	rollLayer(k, pose)
	flinchLayer(k, pose)
	emoteLayer(k, pose)
	headLook(k, pose)
end

--[[
	(2026-10-11, walk anim polish; reference/walk_anim) The two-handed hold, for the puppet's reach (AvatarRig.reachArm):
	* carryWeight: how much the gun sits in the low-ready carry on the move (CarrySupport, faded in with the run cycle,
	  out while aiming): the puppet places the gun across the body at the avatar's carry anchor and reaches the right
	  hand onto its grip;
	* supportWeight: how much the free (left) hand holds the gun's handguard: the carry or the aim pose.
	Both let go for every layer that takes the arms (a throw, the special, the dodge roll, an emote) and for the gun
	inspect (InspectWeight), and nothing holds in the air unless aiming.
]]
local function armsFree(k: Params): number
	if k.Emote ~= "None" or k.Roll >= 0 or k.Unarmed then -- (2026-10-18) unarmed: nothing to hold
		return 0
	end
	local throw = throwWeight(k)
	return (1 - throw) * (1 - clamp01(k.Special)) * (1 - clamp01(k.InspectWeight))
end

local function moveWeight(k: Params): number
	local s01 = Gait.speed01(k.Speed, GAIT.RunSpeed)
	return smoothstep(0.02, CONFIG.MoveWeightSpeed, s01) * clamp01(k.Grounded)
end

function KidPoser.carryWeight(k: Params): number
	return clamp01(CONFIG.CarrySupport * moveWeight(k)) * (1 - clamp01(k.AimBlend)) * armsFree(k)
end

function KidPoser.supportWeight(k: Params): number
	local hold = math.max(clamp01(k.AimBlend), clamp01(CONFIG.CarrySupport * moveWeight(k)))
	return hold * armsFree(k)
end

-- Exposed for tests and tools: the planted-feet crouch of `drop` kid studs.
KidPoser.crouch = crouch

return table.freeze(KidPoser)
