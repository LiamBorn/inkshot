--!strict
--[[
	GroundModel — INKWAVE's horizontal handling (Reference/INKWAVE_Movement.md §3.1, §3.2).

	Ground: a speed magnitude with an S-curve acceleration (ease-in knee, ease-out knee, floor
	MinAccelFactor), eased braking (BrakeMin + smoothstep knee), a velocity heading that slews toward
	the input (boosted at low speed so turns carve instead of dipping) and a separate vector
	"plant-and-reverse" for sharp reversals. Enemy ink caps speed/accel and replaces the brake.
	Air: vector steering toward input * target at the air accel, decel without input.

	Profile-generic (Run, DrySquid, Swim), so Chat 06's squid states reuse it. Operates on a motor's
	horizontal velocity only (the vertical component is left untouched). The smoothstep, approach and
	rotateTowards primitives are Shared/Utilities/MathUtil (INKWAVE ctx.js formulas).
	(admin dashboard 2026-10-14) Admin speed: StepGround's optional `scale` (SpeedScale(input)) multiplies the top
	speed and the enemy-ink cap; above 1 the accel and brakes too, so reaching / shedding the top speed takes the same
	time. nil or 1 = unchanged.
	Owner: Chat 03.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Types = require(script.Parent.MovementTypes)

type Motor = Types.Motor

export type GroundProfile = {
	TopSpeed: number,
	Accel: number,
	AccelIn: number,
	InKnee: number,
	OutKnee: number, -- fraction of the top speed
	Brake: number,
	BrakeMin: number,
	BrakeKnee: number,
	TurnRate: number, -- degrees/s (config units)
}

local MOVEMENT = PlayerConfig.Movement
local ENEMY = PlayerConfig.EnemyInk

local NO_INPUT = MOVEMENT.NoInputThreshold
local MIN_ACCEL_FACTOR = MOVEMENT.MinAccelFactor
local SLOW_TURN_BOOST = MOVEMENT.SlowTurnBoost
local REVERSE_BRAKE = MOVEMENT.ReverseBrake
local REVERSE_COS = math.cos(math.rad(MOVEMENT.ReverseAngle))
local REVERSE_MIN_SPEED = MOVEMENT.ReverseMinSpeed
local HEADING_EPSILON = 1e-4 -- below this speed the velocity has no usable direction

local smoothstep = MathUtil.smoothstep

local GroundModel = {}

-- (admin dashboard 2026-10-14) The admin speed scale of a step input (StepInput.SpeedScale): 1 when nil or invalid.
function GroundModel.SpeedScale(input: Types.StepInput): number
	local scale = input.SpeedScale
	if scale == nil or not (scale > 0 and scale < math.huge) then
		return 1
	end
	return scale
end

local function brakeRate(profile: GroundProfile, brake: number, excess: number): number
	return brake * (profile.BrakeMin + (1 - profile.BrakeMin) * smoothstep(0, profile.BrakeKnee, excess))
end

-- Writes a new horizontal velocity (keeping the vertical) and the heading when it has a direction.
local function commit(motor: Motor, horizontal: Vector3)
	motor.Velocity = Vector3.new(horizontal.X, motor.Velocity.Y, horizontal.Z)
	local speed = horizontal.Magnitude
	if speed > HEADING_EPSILON then
		motor.Heading = horizontal / speed
	end
end

--[[
	One grounded sub-step (INKWAVE `_horizontal`, grounded branch).
	`topSpeed` is the profile top speed after weapon and hard-landing scaling. A top speed of 0 (or
	below, or NaN) "plants" the kid (INKWAVE's Dualies turret lock): the input still turns the
	heading, the speed only brakes toward 0, and nothing divides by the top speed.
]]
function GroundModel.StepGround(
	motor: Motor,
	move: Vector3,
	profile: GroundProfile,
	topSpeed: number,
	enemyInk: boolean,
	dt: number,
	scale: number?
)
	local velocity = Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z)
	local speed = velocity.Magnitude

	-- (admin dashboard 2026-10-14) the admin speed scale (nil / invalid = 1: unchanged)
	local s = if scale ~= nil and scale > 0 and scale < math.huge then scale else 1
	local vt = if topSpeed > 0 then topSpeed * s else 0 -- NaN compares false: planted
	local accel = profile.Accel
	local brake = profile.Brake
	if enemyInk then
		vt = math.min(vt, ENEMY.SpeedCap * s)
		accel = math.min(accel, ENEMY.Accel)
		brake = ENEMY.Brake
	end
	local boost = math.max(1, s)
	accel *= boost
	brake *= boost

	local flatMove = Vector3.new(move.X, 0, move.Z)
	local moveLength = flatMove.Magnitude
	if moveLength < NO_INPUT then
		-- Brake, keeping the direction; never below zero.
		if speed > 0 then
			velocity *= math.max(0, speed - brakeRate(profile, brake, speed) * dt) / speed
		end
		commit(motor, velocity)
		return
	end

	local input = flatMove / moveLength
	local targetSpeed = vt * math.min(1, moveLength)

	-- Plant-and-reverse: a sharp reversal brakes the velocity VECTOR through zero toward the input.
	if speed > REVERSE_MIN_SPEED and velocity:Dot(input) / speed < REVERSE_COS then
		local rate = math.max(REVERSE_BRAKE * boost, brake) * (if enemyInk then ENEMY.ReverseBrakeMultiplier else 1)
		commit(motor, MathUtil.approach(velocity, input * targetSpeed, rate * dt))
		return
	end

	-- Heading slew, boosted at low speed (2.5x at a standstill; no boost for a planted kid).
	local heading = if speed > HEADING_EPSILON then velocity / speed else input
	local slowness = if vt > 0 then 1 - smoothstep(0, vt, speed) else 0
	local maxTurn = math.rad(profile.TurnRate) * (1 + SLOW_TURN_BOOST * slowness) * dt
	heading = MathUtil.rotateTowards(heading, input, maxTurn)

	-- Speed: S-curve up to the target, or shed the excess with the brake curve. Accelerating needs
	-- targetSpeed > speed >= 0, so vt > 0 there; the knee floor only guards a zero OutKnee.
	if speed < targetSpeed then
		local easeIn = profile.AccelIn + (1 - profile.AccelIn) * smoothstep(0, profile.InKnee, speed)
		local knee = math.max(profile.OutKnee * vt, HEADING_EPSILON)
		local easeOut = math.clamp((targetSpeed - speed) / knee, MIN_ACCEL_FACTOR, 1)
		speed = math.min(targetSpeed, speed + accel * easeIn * easeOut * dt)
	else
		speed = math.max(targetSpeed, speed - brakeRate(profile, brake, speed - targetSpeed) * dt)
	end
	commit(motor, heading * speed)
end

--[[
	One airborne sub-step (INKWAVE `_horizontal`, airborne branch): steer the velocity vector toward
	input * target * |move| at `accel`; without input shed speed at `decel`. Momentum is mostly kept.
]]
function GroundModel.StepAir(motor: Motor, move: Vector3, accel: number, decel: number, target: number, dt: number)
	local velocity = Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z)
	local flatMove = Vector3.new(move.X, 0, move.Z)
	local moveLength = flatMove.Magnitude
	if moveLength >= NO_INPUT then
		velocity = MathUtil.approach(velocity, flatMove * (target * math.min(1, moveLength) / moveLength), accel * dt)
	else
		local speed = velocity.Magnitude
		if speed > 0 then
			velocity *= math.max(0, speed - decel * dt) / speed
		end
	end
	commit(motor, velocity)
end

return GroundModel
