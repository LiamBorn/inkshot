--!strict
--[[
	Gait — gait phase and stride maths for the kid run cycle and the squid hop (pure).

	Owner: Chat 18. The phase is a number in [0, 1) that advances with DISTANCE travelled, so feet
	and hops stay in step with the replicated root at any speed and frame rate:
	  kid:   phase += speed / cycleLength(speed) * dt   (one cycle = two steps)
	  squid: phase += speed / hopLength * dt           (INKWAVE dry hop: rate speed / 0.72 m)
	Leg conventions (angles in radians, limbs hanging along -Y, pitch about X):
	  positive thigh pitch swings the leg forward, negative knee pitch bends the shin backward.
	The left leg uses `phase`, the right leg `phase + 0.5`.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local AnimMath = require(script.Parent.AnimMath)

export type KidGaitConfig = {
	RunSpeed: number, -- speed at which Speed01 = 1 (studs/s)
	MinCycleLength: number, -- studs per full cycle when barely moving
	MaxCycleLength: number, -- studs per full cycle at RunSpeed
	ThighSwingMin: number,
	ThighSwingMax: number,
	KneeSwingMin: number,
	KneeSwingMax: number,
	KneeStance: number,
	ArmSwingMin: number,
	ArmSwingMax: number,
	BobMin: number,
	BobMax: number,
}

export type LegPose = {
	ThighL: number,
	KneeL: number,
	AnkleL: number,
	ThighR: number,
	KneeR: number,
	AnkleR: number,
	ArmL: number, -- shoulder pitch (counter-swing)
	ArmR: number,
	Bob: number, -- pelvis vertical offset (<= 0)
	Twist: number, -- pelvis yaw (radians), chest counter-rotates
	-- (2026-11-11, third-person polish; reference/tps_polish) set only when Gait.pose is given a travel direction
	-- (`forward`), else 0 (Stride 1):
	RollL: number, -- thigh roll (+ = toward the body's right): the sideways part of a strafing step
	RollR: number,
	HipYaw: number, -- both legs' yaw toward the line of travel (+ = turned left)
	HipRoll: number, -- the hips roll over the planted leg (+ = the right hip up)
	Stride: number, -- -1 (a full backpedal) .. 1 (straight ahead): the share and sign of the fore-aft swing
}

-- (2026-11-11, third-person polish) How the legs follow the travel direction (CharacterVisualConfig.Polish.Run).
export type TravelShape = {
	HipTwistMax: number, -- radians the legs may turn toward the line of travel
	SideSwing: number, -- share of the thigh swing a sideways step keeps
	BackStride: number, -- a backpedal's stride against a forward one
	BackStart: number, -- degrees from the facing where the legs start to go over to a backpedal ...
	BackFull: number, -- ... and where they have
	HipRoll: number, -- radians the hips roll over the planted leg at run speed
}
local Gait = {}

local TAU = 2 * math.pi

-- Speed normalised by the run speed, clamped to [0, 1].
function Gait.speed01(speed: number, runSpeed: number): number
	if runSpeed <= 0 then
		return 0
	end
	return AnimMath.clamp01(speed / runSpeed)
end

function Gait.cycleLength(speed: number, config: KidGaitConfig): number
	local s = Gait.speed01(speed, config.RunSpeed)
	return MathUtil.lerp(config.MinCycleLength, config.MaxCycleLength, s)
end

-- Advances a kid gait phase by the distance covered in dt. Returns a value in [0, 1).
function Gait.advance(phase: number, speed: number, dt: number, config: KidGaitConfig): number
	if speed <= 0 or dt <= 0 then
		return AnimMath.frac(phase)
	end
	return AnimMath.frac(phase + speed / Gait.cycleLength(speed, config) * dt)
end

-- Advances a squid hop phase: one hop per `hopLength` studs travelled.
function Gait.advanceHop(phase: number, speed: number, dt: number, hopLength: number): number
	if speed <= 0 or dt <= 0 or hopLength <= 0 then
		return AnimMath.frac(phase)
	end
	return AnimMath.frac(phase + speed / hopLength * dt)
end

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
-- Knee bend of one leg at its own phase: strong while the foot swings forward, light in stance.
local function knee(legPhase: number, swing: number, stance: number): number
	local forwardSwing = math.cos(TAU * legPhase) -- > 0 while the thigh moves forward
	local lift = if forwardSwing > 0 then forwardSwing ^ 1.5 else 0
	return -(stance + swing * lift)
end

--[[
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
	}
end

--[[
	Squid hop arc at a hop phase: returns (height01, scaleY). Anticipation squash at take-off,
	stretched in the air, splat at landing. height01 in [0, 1] multiplies the hop height.
]]
function Gait.hop(phase: number, squashIn: number, stretch: number, squashOut: number): (number, number)
	local p = AnimMath.frac(phase)
	local takeoff, landing = 0.18, 0.86
	if p < takeoff then
		-- crouch on the ground before leaving it
		local k = math.sin(math.pi * p / takeoff)
		return 0, 1 - (1 - squashIn) * k
	elseif p < landing then
		local airT = (p - takeoff) / (landing - takeoff)
		local height = math.sin(math.pi * airT)
		return height, 1 + (stretch - 1) * math.sin(math.pi * airT)
	end
	local k = math.sin(math.pi * (p - landing) / (1 - landing))
	return 0, 1 - (1 - squashOut) * k
end

return table.freeze(Gait)
