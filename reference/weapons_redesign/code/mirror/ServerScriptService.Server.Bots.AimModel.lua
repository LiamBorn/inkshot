--!strict
--[[
	AimModel — how a bot points its weapon (INKWAVE @ 53b9aa3 src/game/bots.js:117-136, 247-266):

	  * ideal angles: from the bot's eye (feet + Aim.EyeHeight) to the target's aim point, which is its
	    feet + TargetHeightKid/Squid plus a HORIZONTAL lead (velocity estimate * lead time; chargers
	    none, sloshers windup + d / (0.88 * speed), others d / speed);
	  * human error: want = ideal + AimError * (0.75 * wander(1.7 t + phase) + 2.4 * acq * signYaw)
	    (pitch: 0.6 * AimError * (0.75 * wander(2.1 t + phase) + 1.6 * acq * signPitch)), where
	    acq = exp(-(now - acquiredAt) / max(0.12, 0.9 * reaction)) is the first-look over/undershoot
	    that settles, and wander(x) = 0.6 sin x + 0.4 sin(2.27 x + 1.3);
	  * a critically damped aim spring with a turn-rate cap (difficulty AimOmega / AimTurnRate in
	    fights, Aim.IdleOmega / IdleTurnRate otherwise; pitch cap x 0.7), sub-stepped at 1/60 s;
	  * fire only when the ACTUAL aim is within max(0.05, atan2(2.2 studs, dist)) x (2.4 while already
	    firing, else 1.5) of the ideal aim; shots follow the actual aim ray, never the target.
	  * reaction: a new target may be shot at Reaction * U(0.7, 1.3) - 0.2 s after it was acquired.
	  * tracking lag (ours): the velocity used for the lead follows the target's real velocity with the
	    difficulty's TrackingLag time constant.
	Angles use the Roblox yaw convention (BotMath). Pure: no Instances, deterministic for a seeded Random.
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local BotMath = require(script.Parent.BotMath)

local AIM = BotConfig.Aim
local PERCEPTION = BotConfig.Perception

export type Profile = BotConfig.DifficultyProfile

export type SpringState = {
	Yaw: number,
	Pitch: number,
	YawVelocity: number,
	PitchVelocity: number,
}

export type ErrorState = {
	PhaseYaw: number,
	PhasePitch: number,
	AcquiredAt: number, -- -math.huge until the first target
	SignYaw: number, -- signed first-look overshoot magnitude (0.5..1)
	SignPitch: number, -- -0.6..0.6
}

local AimModel = {}

function AimModel.newSpring(yaw: number?, pitch: number?): SpringState
	return { Yaw = yaw or 0, Pitch = pitch or 0, YawVelocity = 0, PitchVelocity = 0 }
end

-- Resets the spring to rest at the given angles (respawn: face the way the body faces).
function AimModel.ResetSpring(state: SpringState, yaw: number, pitch: number)
	state.Yaw = yaw
	state.Pitch = pitch
	state.YawVelocity = 0
	state.PitchVelocity = 0
end

--[[
	Advances the aim spring toward (wantYaw, wantPitch) by dt seconds: critically damped with
	stiffness `omega`, angular speed capped at `turnRate` (pitch at turnRate * PitchRateScale).
]]
function AimModel.StepSpring(state: SpringState, wantYaw: number, wantPitch: number, omega: number, turnRate: number, dt: number)
	if not (dt > 0) then
		return
	end
	local targetPitch = BotMath.Clamp(wantPitch, AIM.PitchMin, AIM.PitchMax)
	local steps = math.max(1, math.ceil(dt / AIM.SpringStep - 1e-9))
	local h = dt / steps
	local omega2 = omega * omega
	local pitchCap = turnRate * AIM.PitchRateScale
	for _ = 1, steps do
		local yawVelocity = state.YawVelocity + (omega2 * BotMath.AngleDiff(state.Yaw, wantYaw) - 2 * omega * state.YawVelocity) * h
		yawVelocity = BotMath.Clamp(yawVelocity, -turnRate, turnRate)
		state.YawVelocity = yawVelocity
		state.Yaw = BotMath.WrapAngle(state.Yaw + yawVelocity * h)
		local pitchVelocity = state.PitchVelocity + (omega2 * (targetPitch - state.Pitch) - 2 * omega * state.PitchVelocity) * h
		pitchVelocity = BotMath.Clamp(pitchVelocity, -pitchCap, pitchCap)
		state.PitchVelocity = pitchVelocity
		state.Pitch = BotMath.Clamp(state.Pitch + pitchVelocity * h, AIM.PitchMin, AIM.PitchMax)
	end
end

-- Spring parameters for the situation: the difficulty's stiff fight spring, or the idle one.
function AimModel.SpringFor(profile: Profile, fighting: boolean): (number, number)
	if fighting then
		return profile.AimOmega, profile.AimTurnRate
	end
	return AIM.IdleOmega, AIM.IdleTurnRate
end

function AimModel.newError(rng: Random): ErrorState
	return {
		PhaseYaw = rng:NextNumber() * 20,
		PhasePitch = rng:NextNumber() * 20,
		AcquiredAt = -math.huge,
		SignYaw = 0,
		SignPitch = 0,
	}
end

-- A new target: the first look lands off (random over/undershoot) and settles.
function AimModel.Acquire(state: ErrorState, rng: Random, now: number)
	state.AcquiredAt = now
	state.SignYaw = BotMath.RandomSign(rng) * BotMath.Uniform(rng, AIM.AcquireYawMagnitude)
	state.SignPitch = (rng:NextNumber() - 0.5) * AIM.AcquirePitchSpread
end

-- Weight of the acquisition error (1 at acquisition, decaying with max(0.12, 0.9 * reaction)).
function AimModel.AcquisitionWeight(state: ErrorState, profile: Profile, now: number): number
	if state.AcquiredAt == -math.huge then
		return 0
	end
	local tau = math.max(AIM.AcquireTauMin, AIM.AcquireTauScale * profile.Reaction)
	return math.exp(-math.max(0, now - state.AcquiredAt) / tau)
end

-- The human aim error (yaw, pitch offsets in radians) at time `now`.
function AimModel.ErrorOffsets(state: ErrorState, profile: Profile, now: number): (number, number)
	local e = profile.AimError
	local acq = AimModel.AcquisitionWeight(state, profile, now)
	local yaw = e * (AIM.WanderWeight * BotMath.Wander(now * AIM.WanderYawRate + state.PhaseYaw) + AIM.AcquireYawWeight * acq * state.SignYaw)
	local pitch = e
		* AIM.PitchErrorScale
		* (AIM.WanderWeight * BotMath.Wander(now * AIM.WanderPitchRate + state.PhasePitch) + AIM.AcquirePitchWeight * acq * state.SignPitch)
	return yaw, pitch
end

-- Largest possible |yaw error| for a profile right at acquisition (for specs and tuning).
function AimModel.MaxYawError(profile: Profile): number
	return profile.AimError * (AIM.WanderWeight + AIM.AcquireYawWeight * AIM.AcquireYawMagnitude[2])
end

-- Seconds of reaction for a newly acquired target: Reaction * U(ReactionJitter).
function AimModel.SampleReaction(profile: Profile, rng: Random): number
	return profile.Reaction * BotMath.Uniform(rng, PERCEPTION.ReactionJitter)
end

-- Delay from acquisition to the first allowed shot for a sampled reaction.
function AimModel.ReactionDelay(reaction: number): number
	return math.max(0, reaction - PERCEPTION.ReactionCredit)
end

-- Seconds of projectile flight used to lead a target at horizontal `distance` (INKWAVE bots.js:124).
function AimModel.LeadTime(archetype: string, distance: number, projectileSpeed: number?, windup: number?): number
	if archetype == "Charger" then
		return 0
	end
	local speed = if projectileSpeed ~= nil and projectileSpeed > 0 then projectileSpeed else 120
	if archetype == "Slosher" then
		return (windup or 0.13) + distance / (speed * 0.88)
	end
	return distance / speed
end

-- The point to aim at on a target: feet + body height + horizontal lead.
function AimModel.AimPoint(targetFeet: Vector3, velocity: Vector3, squid: boolean, leadTime: number): Vector3
	local height = if squid then AIM.TargetHeightSquid else AIM.TargetHeightKid
	return Vector3.new(targetFeet.X + velocity.X * leadTime, targetFeet.Y + height, targetFeet.Z + velocity.Z * leadTime)
end

function AimModel.EyeOf(feet: Vector3): Vector3
	return Vector3.new(feet.X, feet.Y + AIM.EyeHeight, feet.Z)
end

-- Tolerance (radians) between the actual and the ideal aim for a shot at `distance` studs.
function AimModel.FireTolerance(distance: number, alreadyFiring: boolean): number
	local base = math.max(AIM.FireToleranceMin, math.atan2(AIM.FireToleranceRadius, math.max(distance, 1e-3)))
	return base * (if alreadyFiring then AIM.FireToleranceFiring else AIM.FireToleranceIdle)
end

-- Angular distance between the actual aim and the ideal aim.
function AimModel.AimOffset(actualYaw: number, actualPitch: number, idealYaw: number, idealPitch: number): number
	local dy = BotMath.AngleDiff(actualYaw, idealYaw)
	local dp = actualPitch - idealPitch
	return math.sqrt(dy * dy + dp * dp)
end

-- The bot's estimate of a target velocity, lagging the real one by `lag` seconds (horizontal only).
function AimModel.TrackVelocity(estimate: Vector3, actual: Vector3, lag: number, dt: number): Vector3
	if lag <= 0 or not (dt > 0) then
		return Vector3.new(actual.X, 0, actual.Z)
	end
	local k = 1 - math.exp(-dt / lag)
	return Vector3.new(estimate.X + (actual.X - estimate.X) * k, 0, estimate.Z + (actual.Z - estimate.Z) * k)
end

--[[
	The point the bot's actual aim ray designates: `distance` studs along (yaw, pitch) from the eye.
	`floorY` (optional) keeps the point from going below the bot's feet (paint aim, INKWAVE).
]]
function AimModel.RayPoint(eye: Vector3, yaw: number, pitch: number, distance: number, floorY: number?): Vector3
	local point = eye + BotMath.DirectionOf(yaw, pitch) * distance
	if floorY ~= nil and point.Y < floorY then
		point = Vector3.new(point.X, floorY, point.Z)
	end
	return point
end

return table.freeze(AimModel)
