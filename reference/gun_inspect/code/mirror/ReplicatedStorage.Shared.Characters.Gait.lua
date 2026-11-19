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

-- Knee bend of one leg at its own phase: strong while the foot swings forward, light in stance.
local function knee(legPhase: number, swing: number, stance: number): number
	local forwardSwing = math.cos(TAU * legPhase) -- > 0 while the thigh moves forward
	local lift = if forwardSwing > 0 then forwardSwing ^ 1.5 else 0
	return -(stance + swing * lift)
end

--[[
	Leg/arm angles and pelvis bob for a phase and speed. `weight` (0..1) scales the whole cycle so
	it can fade into idle without popping.
]]
function Gait.pose(phase: number, speed: number, weight: number, config: KidGaitConfig): LegPose
	local s01 = Gait.speed01(speed, config.RunSpeed)
	local thighAmp = MathUtil.lerp(config.ThighSwingMin, config.ThighSwingMax, s01) * weight
	local kneeAmp = MathUtil.lerp(config.KneeSwingMin, config.KneeSwingMax, s01) * weight
	local armAmp = MathUtil.lerp(config.ArmSwingMin, config.ArmSwingMax, s01) * weight
	local bobAmp = MathUtil.lerp(config.BobMin, config.BobMax, s01) * weight
	local stance = config.KneeStance * weight

	local phaseR = AnimMath.frac(phase + 0.5)
	local swing = math.sin(TAU * phase)
	local thighL = thighAmp * swing
	local thighR = -thighAmp * swing
	local kneeL = knee(phase, kneeAmp, stance)
	local kneeR = knee(phaseR, kneeAmp, stance)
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
		ArmL = -armAmp * swing,
		ArmR = armAmp * swing,
		Bob = bob,
		Twist = 0.12 * s01 * weight * swing,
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
