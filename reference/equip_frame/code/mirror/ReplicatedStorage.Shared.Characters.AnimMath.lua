--!strict
--[[
	AnimMath — animation-specific pure maths for the visual puppets (Chat 18).

	Generic helpers come from Shared/Utilities (Chat 01): MathUtil.lerp / damp / smoothstep / clamp /
	wrapAngle and Spring.step (exact critically damped) / Spring.stepDamped (INKWAVE under-damped).
	This module only adds what animation needs on top: easing curves, the INKWAVE landing amplitude,
	a damped wobble and the closed-form leg solvers. No Instances, no allocation beyond return values.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)

local AnimMath = {}

local TAU = 2 * math.pi

function AnimMath.clamp01(x: number): number
	if x < 0 then
		return 0
	elseif x > 1 then
		return 1
	end
	return x
end

-- Fractional part in [0, 1).
function AnimMath.frac(x: number): number
	return x - math.floor(x)
end

-- Ease-out cubic on [0, 1].
function AnimMath.easeOut(t: number): number
	local u = 1 - AnimMath.clamp01(t)
	return 1 - u * u * u
end

-- Ease-in-out cubic on [0, 1].
function AnimMath.easeInOut(t: number): number
	local x = AnimMath.clamp01(t)
	if x < 0.5 then
		return 4 * x * x * x
	end
	local u = -2 * x + 2
	return 1 - u * u * u / 2
end

-- Ease-out with overshoot ("back"); reaches 1 at t = 1 after peaking above it.
function AnimMath.easeOutBack(t: number, overshoot: number): number
	local x = AnimMath.clamp01(t) - 1
	return 1 + (overshoot + 1) * x * x * x + overshoot * x * x
end

--[[
	Landing squash amplitude from the landing speed in studs/s.
	INKWAVE: clamp((speed_mps - 2.5) / 13, 0.12, 1); in studs (1 m = 4 studs): (speed - 10) / 52.
]]
function AnimMath.landingAmplitude(speed: number, threshold: number?, range: number?, minimum: number?): number
	local t = threshold or 10
	local r = range or 52
	local m = minimum or 0.12
	return MathUtil.clamp((speed - t) / r, m, 1)
end

--[[
	Planted-foot crouch for a two-segment leg hanging straight down from the hip: lowering the hip
	by `drop` studs while the ankle stays directly below it. Law of cosines on the triangle
	hip-knee-ankle. Returns (hipPitch, kneePitch, anklePitch): the thigh swings forward (+), the shin
	bends back (-) and the ankle keeps the foot level (the three sum to zero).
]]
function AnimMath.crouchLeg(thigh: number, shin: number, drop: number): (number, number, number)
	local length = thigh + shin
	local span = MathUtil.clamp(length - math.max(drop, 0), 0.05 * length, length)
	local cosHip = MathUtil.clamp((thigh * thigh + span * span - shin * shin) / (2 * thigh * span), -1, 1)
	local cosKnee = MathUtil.clamp((thigh * thigh + shin * shin - span * span) / (2 * thigh * shin), -1, 1)
	local hip = math.acos(cosHip)
	local knee = math.pi - math.acos(cosKnee) -- 0 when straight
	return hip, -knee, knee - hip
end

--[[
	Two-bone planar IK in the (forward, down) plane of a limb that hangs along -Y and pitches about
	X. `forward` and `down` locate the target relative to the root joint (down positive = below).
	Returns (rootPitch, jointPitch) with the joint bending backward (knee style, jointPitch <= 0).
	Unreachable targets are clamped to the nearest reachable point along the same direction.
]]
function AnimMath.solveTwoBone(l1: number, l2: number, forward: number, down: number): (number, number)
	local distance = math.sqrt(forward * forward + down * down)
	local d = MathUtil.clamp(distance, math.abs(l1 - l2) + 1e-6, l1 + l2 - 1e-6)
	local aimAngle = math.atan2(forward, down) -- 0 = straight down, positive = forward
	local inner = math.acos(MathUtil.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1))
	local joint = math.pi - math.acos(MathUtil.clamp((l1 * l1 + l2 * l2 - d * d) / (2 * l1 * l2), -1, 1))
	return aimAngle + inner, -joint
end

-- Forward kinematics matching solveTwoBone: end point (forward, down) of the chain.
function AnimMath.twoBoneEnd(l1: number, l2: number, rootPitch: number, jointPitch: number): (number, number)
	local a1 = rootPitch
	local a2 = rootPitch + jointPitch
	return l1 * math.sin(a1) + l2 * math.sin(a2), l1 * math.cos(a1) + l2 * math.cos(a2)
end

-- Damped cosine wobble used by squash/stretch settles: 1 at t = 0 falling to 0 at t = duration.
function AnimMath.wobble(t: number, duration: number, cycles: number): number
	if t <= 0 then
		return 1
	elseif t >= duration then
		return 0
	end
	local envelope = 1 - MathUtil.smoothstep(0, duration, t)
	return math.cos(TAU * cycles * t / duration) * envelope
end

return table.freeze(AnimMath)
