--!strict
--[[
	WallSwim — squid wall swimming for MovementCore (Reference/INKWAVE_Movement.md §7).

	Probe (every squid sub-step, before the state handler):
	  * not attached: a ray from ProbeHeight above the feet along the move input (|move| >= MinMoveInput),
	    ProbeLength long. A steep hit (|normal.Y| < WallMaxNormalY) whose ink is Friendly (the
	    environment's WallRelation: own ink on a wall-swimmable face) attaches when the input points
	    within 60 degrees of "into the wall" (AttachDot). Works from the ground and in mid-air; an
	    upward vertical speed is kept as the initial climb speed. ClimbLockout blocks re-attaching.
	  * attached: the same ray straight into the wall (-normal). A miss (or a non-wall hit) is the top of
	    the wall: LEDGE POP. A wall that is not own ink: INK RAN OUT (let go, vy <= 6, pushed out 4.8).
	    Input pointing away beyond DetachDot: HOP OFF (out 12.8, up 12.8). Otherwise the upper ink-line
	    probe (InkLineProbeHeight) decides CAPPED (the wall above is not own ink: cling at the ink line)
	    or NEAR TOP (it sees no wall: the climb speed is capped so the ledge pop is continuous).
	Climb (the SquidWallSwimming state handler): target climb speed = ClimbSpeed * clamp(into, 0, 1) *
	|move| (0 when capped; you cannot swim down, a neutral or backward stick clings), approached at
	ClimbAccel (x ClimbBrakeMultiplier when slowing); no gravity; sideways = the move projected onto
	the wall plane x SideSpeed. Roblox adaptation: instead of pressing into the wall at HugSpeed (and
	letting collision push back), the climber closes the gap at up to HugSpeed and stops WallGap from
	the wall, so the root collider never touches it (clean closed-loop driving, no solver contacts).
	Ledge pop: a probe down from ProbeForward ahead at ProbeStartHeight finds the top; rise =
	max(MinRise, top + Clearance - feet), vy = max(sqrt(2 * Gravity * rise), min(climb, MaxCarried)),
	forward carry ForwardCarry, lockout ReattachLockoutLedgePop.

	Pure: all world access goes through the injected environment. Owner: Chat 06.
	(admin dashboard 2026-10-14) StepInput.SpeedScale (admin speed) scales ClimbSpeed and SideSpeed (climb accel x
	max(1, scale)); the near-top cap, the hug and the ledge pop are unchanged. nil = unchanged.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local GroundModel = require(script.Parent.GroundModel)
local Types = require(script.Parent.MovementTypes)

type Motor = Types.Motor
type Environment = Types.Environment
type StepInput = Types.StepInput
type InkRelation = Types.InkRelation
type WallDetachReason = Types.WallDetachReason

local WALL = PlayerConfig.WallSwim
local POP = WALL.LedgePop
local BODY = PlayerConfig.Body
local MOVEMENT = PlayerConfig.Movement

local UP = Vector3.yAxis
local EPSILON = 1e-4

-- INKWAVE actor.js:652: near the top the climb is capped at the speed that exactly reaches the pop.
local NEAR_TOP_SPEED =
	math.sqrt(2 * MOVEMENT.Gravity * MOVEMENT.ApexGravityMultiplier * (POP.Clearance + WALL.ProbeHeight))

local WallSwim = {}

WallSwim.NearTopSpeed = NEAR_TOP_SPEED

-- Horizontal unit vector of `v`, or nil when it is (nearly) vertical.
local function flatUnit(v: Vector3): Vector3?
	local flat = Vector3.new(v.X, 0, v.Z)
	local length = flat.Magnitude
	if length < EPSILON then
		return nil
	end
	return flat / length
end

local function isWall(normal: Vector3): boolean
	return math.abs(normal.Y) < WALL.WallMaxNormalY
end

local function wallRelation(env: Environment, instance: Instance?, position: Vector3, normal: Vector3): InkRelation
	local relation = env.WallRelation
	if relation == nil then
		return "Neutral"
	end
	return relation(instance, position, normal)
end

-- "into" = cosine between the (horizontal) input and "into the wall" (INKWAVE: -(move . n) / |move|).
local function intoWall(move: Vector3, normal: Vector3): number
	local flat = Vector3.new(move.X, 0, move.Z)
	local length = flat.Magnitude
	if length < EPSILON then
		return 0
	end
	return -flat:Dot(normal) / length
end

local function detach(motor: Motor, lockout: number, reason: WallDetachReason)
	motor.Climbing = false
	motor.ClimbSpeed = 0
	motor.ClimbCapped = false
	motor.ClimbNearTop = false
	motor.ClimbLockout = math.max(motor.ClimbLockout, lockout)
	motor.WallInstance = nil
	local events = motor.Events
	events.WallDetached = true
	events.WallDetachReason = reason
end

local function attach(motor: Motor, position: Vector3, normal: Vector3, instance: Instance?)
	motor.Climbing = true
	motor.Grounded = false
	motor.GroundInstance = nil
	motor.GroundRelation = "Neutral"
	motor.WallNormal = normal
	motor.WallPosition = position
	motor.WallInstance = instance
	motor.ClimbSpeed = math.max(0, motor.Velocity.Y) -- an upward jump carries into the climb
	motor.ClimbCapped = false
	motor.ClimbNearTop = false
	motor.Events.WallAttached = true
end

--[[
	Ledge pop over the top of the wall (INKWAVE _ledgePop): hop up and forward onto the top.
]]
function WallSwim.LedgePop(motor: Motor, env: Environment)
	local inward = flatUnit(-motor.WallNormal) or motor.Heading
	local origin = motor.Position + inward * POP.ProbeForward + UP * POP.ProbeStartHeight
	local hitPosition, hitNormal = env.Raycast(origin, Vector3.new(0, -POP.ProbeLength, 0))
	local top = if hitPosition ~= nil and hitNormal ~= nil and hitNormal.Y >= BODY.WalkableNormalY
		then hitPosition.Y
		else motor.Position.Y + WALL.ProbeHeight
	local rise = math.max(POP.MinRise, top + POP.Clearance - motor.Position.Y)
	local vy = math.max(math.sqrt(2 * POP.Gravity * rise), math.min(motor.ClimbSpeed, POP.MaxCarriedClimbSpeed))
	motor.Velocity = inward * POP.ForwardCarry + UP * vy
	motor.Heading = inward
	detach(motor, WALL.ReattachLockoutLedgePop, "LedgePop")
	motor.Events.LedgePopped = true
end

--[[
	Ends a wall swim without any launch (the squid form was left, teleports). The current velocity is
	kept (a kid falls from the wall under normal gravity).
]]
function WallSwim.Release(motor: Motor, reason: WallDetachReason)
	if motor.Climbing then
		detach(motor, 0, reason)
	end
end

--[[
	Attach / detach decisions for one squid sub-step (call before the state handler; ticks the
	re-attach lockout). Returns true when the attachment changed (the caller reclassifies).
]]
function WallSwim.Probe(motor: Motor, move: Vector3, env: Environment, dt: number): boolean
	motor.ClimbLockout = math.max(0, motor.ClimbLockout - dt)

	if not motor.Climbing then
		if motor.ClimbLockout > 0 or motor.Roll ~= nil then
			return false
		end
		local flat = Vector3.new(move.X, 0, move.Z)
		local length = flat.Magnitude
		if length < WALL.MinMoveInput then
			return false
		end
		local direction = flat / length
		local position, normal, instance =
			env.Raycast(motor.Position + UP * WALL.ProbeHeight, direction * WALL.ProbeLength)
		if position == nil or normal == nil or not isWall(normal) then
			return false
		end
		if intoWall(move, normal) <= WALL.AttachDot then
			return false
		end
		if wallRelation(env, instance, position, normal) ~= "Friendly" then
			return false
		end
		attach(motor, position, normal, instance)
		return true
	end

	-- Attached: probe straight into the wall.
	local inward = flatUnit(-motor.WallNormal)
	if inward == nil then
		WallSwim.LedgePop(motor, env)
		return true
	end
	local position, normal, instance = env.Raycast(motor.Position + UP * WALL.ProbeHeight, inward * WALL.ProbeLength)
	if position == nil or normal == nil or not isWall(normal) then
		WallSwim.LedgePop(motor, env) -- the top of the wall
		return true
	end
	if wallRelation(env, instance, position, normal) ~= "Friendly" then
		-- The ink ran out under the squid: let go.
		local out = flatUnit(normal) or -inward
		motor.Velocity = Vector3.new(0, math.min(motor.Velocity.Y, WALL.InkRanOutMaxUpSpeed), 0)
			+ out * WALL.InkRanOutPushSpeed
		detach(motor, WALL.ReattachLockoutInkRanOut, "InkRanOut")
		return true
	end
	if intoWall(move, normal) < WALL.DetachDot then
		local out = flatUnit(normal) or -inward
		motor.Velocity = out * WALL.HopOffOutSpeed + UP * WALL.HopOffUpSpeed
		detach(motor, WALL.ReattachLockoutHopOff, "HopOff")
		return true
	end

	motor.WallNormal = normal
	motor.WallPosition = position
	motor.WallInstance = instance

	-- The ink line above: a wall that is not own ink caps the climb; no wall at all = near the top.
	local upperInward = flatUnit(-normal) or inward
	local upperPosition, upperNormal, upperInstance =
		env.Raycast(motor.Position + UP * WALL.InkLineProbeHeight, upperInward * WALL.InkLineProbeLength)
	if upperPosition == nil or upperNormal == nil then
		motor.ClimbCapped = false
		motor.ClimbNearTop = true
	elseif isWall(upperNormal) then
		motor.ClimbCapped = wallRelation(env, upperInstance, upperPosition, upperNormal) ~= "Friendly"
		motor.ClimbNearTop = false
	else
		motor.ClimbCapped = false -- an overhang or a lip above: not a wall, not the open top
		motor.ClimbNearTop = false
	end
	return false
end

--[[
	The SquidWallSwimming handler body: vertical climb speed and sideways/hug velocity for one
	sub-step (no gravity: the vertical velocity IS the climb speed).
]]
function WallSwim.StepClimb(motor: Motor, move: Vector3, input: StepInput, dt: number)
	local scale = GroundModel.SpeedScale(input) -- (admin dashboard 2026-10-14) admin speed (1 = unchanged)
	local normal = motor.WallNormal
	local out = flatUnit(normal) or -motor.Heading
	local flat = Vector3.new(move.X, 0, move.Z)
	local length = math.min(1, flat.Magnitude)

	-- A ceiling (or anything the solver stopped us against) lowered the vertical speed: keep that.
	motor.ClimbSpeed = math.min(motor.ClimbSpeed, math.max(0, motor.Velocity.Y))

	local want = 0
	if not motor.ClimbCapped and length >= MOVEMENT.NoInputThreshold then
		want = WALL.ClimbSpeed * scale * math.clamp(intoWall(move, normal), 0, 1) * length
	end
	if motor.ClimbNearTop then
		want = math.min(want, NEAR_TOP_SPEED)
	end
	local rate = WALL.ClimbAccel * math.max(1, scale) * (if want < motor.ClimbSpeed then WALL.ClimbBrakeMultiplier else 1)
	motor.ClimbSpeed = MathUtil.approach(motor.ClimbSpeed, want, rate * dt)

	-- Sideways: the input projected onto the wall plane (not normalised).
	local sideways = (flat - out * flat:Dot(out)) * (WALL.SideSpeed * scale)
	-- Hug: close the gap to the wall (measured at the probe hit) at up to HugSpeed, stop at the gap.
	local gap = (motor.Position - motor.WallPosition):Dot(out)
	local target = BODY.Radius + WALL.WallGap
	local closing = if dt > 0 then math.clamp((gap - target) / dt, -WALL.HugSpeed, WALL.HugSpeed) else 0
	local horizontal = sideways - out * closing

	motor.Velocity = Vector3.new(horizontal.X, motor.ClimbSpeed, horizontal.Z)
	local sideSpeed = sideways.Magnitude
	if sideSpeed > EPSILON then
		motor.Heading = sideways / sideSpeed
	end
end

return WallSwim
