--!strict
--[[
	MovementCore — the deterministic locomotion step shared by client prediction
	(MovementController), bots (Chat 17) and server tooling. INKWAVE handling model
	(Reference/INKWAVE_Movement.md §3, §13.1), ported behaviour-for-behaviour:

	  per sub-step: jump buffer + timers -> impulses -> form (kid <-> squid, instant) -> wall swim
	  probe (attach, ledge pop, hop off, ink ran out) -> horizontal (state handler: ground S-curve,
	  heading slew, plant-and-reverse, air steering, wall climb; or a dodge roll) -> coyote + jump ->
	  gravity (x1.2 falling, x0.82 in the apex band, terminal velocity) or ground-plane following ->
	  integrate -> ground stick (step up/down, walkable slopes, 9-ray footprint) or landing probe
	  (ledge assist, hard landing) -> sample the ink at the new ground hit and classify the state
	  AFTER the move (Q7: landing in own ink swims in that very step, a swim jump has left the ink in
	  that step) -> visual step smoothing.

	Frame-rate independence: dt is stepped in equal pieces of at most WorldConfig.MaxStepDt, each split into
	two sub-steps above WorldConfig.SubstepThreshold (INKWAVE: 1/24 s clamp, 2 sub-steps below 45 fps);
	(2026-10-12, live fix: slow devices) only WorldConfig.MaxFrameDt of a longer frame is simulated (a hitch;
	the whole dt used to be clamped to 1/24 s: 62 % speed at 15 fps). Positions are
	integrated with the trapezoid rule, so jump apex, stop distance and 0 -> top-speed time match the
	continuous (derived) INKWAVE numbers at any frame rate. No collision here: in the game the Roblox
	solver resolves the body collider (CharacterDriver feeds contacts back); probes come from the
	injected environment (workspace raycasts, or fakes in tests).

	States: KidMovement (kid) and SquidMovement (squid, Chat 06) handlers, one classifier per form.
	StepInput.Squid is the wanted form (MovementController applies INKWAVE's "most recent press wins"
	and the weapon-busy block); rolls force kid form.
	Grates and rails (Chat 06B): env.SetForm is told the form right after the switch, so squid probes
	skip grates in that very sub-step; kid feet also stand on rail tops under the footprint circle
	(env.RailProbe, INKWAVE _railFeet) and are eased back onto the rail's centre line.
	(admin dashboard 2026-10-14) Admin powers ride on StepInput: SpeedScale in the state handlers (KidMovement,
	SquidMovement, WallSwim), JumpScale here: a jump's take-off speed x sqrt(JumpScale) (> 1 only: the jump HEIGHT x
	JumpScale, PLAN D8) and that landing never hard-lands. nil = unchanged.
	Owner: Chat 03 (squid form, wall swimming, ink events: Chat 06; grates, rails: Chat 06B).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)
local GroundProbe = require(script.Parent.GroundProbe)
local KidMovement = require(script.Parent.KidMovement)
local SquidMovement = require(script.Parent.SquidMovement)
local Types = require(script.Parent.MovementTypes)
local WallSwim = require(script.Parent.WallSwim)

export type Motor = Types.Motor
export type StepInput = Types.StepInput
export type StepEvents = Types.StepEvents
export type Environment = Types.Environment
export type StateHandler = Types.StateHandler
export type Classifier = Types.Classifier
type StateId = Types.StateId
type Form = Types.Form

local Id = CharacterState.Id
local INFO = CharacterState.Info
local MOVEMENT = PlayerConfig.Movement
local BODY = PlayerConfig.Body
local HARD = MOVEMENT.HardLanding
local VISUAL = MOVEMENT.Visual

local MAX_STEP_DT = WorldConfig.MaxStepDt
local MAX_FRAME_DT = WorldConfig.MaxFrameDt -- (2026-10-12) a hitch is cut to this
local SUBSTEP_THRESHOLD = WorldConfig.SubstepThreshold

local MovementCore = {}

-- State handlers by locomotion state: kid (KidMovement) and squid (SquidMovement).
local handlers: { [StateId]: StateHandler } = {}
for stateId, handler in KidMovement.Handlers do
	handlers[stateId] = handler
end
for stateId, handler in SquidMovement.Handlers do
	handlers[stateId] = handler
end
MovementCore.Handlers = handlers

-- Locomotion classifier per form.
local classifiers: { [string]: Classifier } = {
	Kid = KidMovement.Classify,
	Squid = SquidMovement.Classify,
}
MovementCore.Classifiers = classifiers

-- Per-form probe dimensions.
local function stepUpFor(form: Form): number
	return if form == "Squid" then BODY.SquidStepUp else BODY.KidStepUp
end

local function ledgeAssistFor(form: Form): number
	return if form == "Squid" then BODY.SquidLedgeAssist else BODY.KidLedgeAssist
end

local function newEvents(state: StateId): StepEvents
	return {
		Jumped = false,
		JumpVelocity = 0,
		SwimJump = false,
		Landed = false,
		LandSpeed = 0,
		HardLanded = false,
		LeftGround = false,
		StateChanged = false,
		PreviousState = state,
		RollEnded = false,
		FormChanged = false,
		Dived = false,
		Emerged = false,
		WallAttached = false,
		WallDetached = false,
		WallDetachReason = nil,
		LedgePopped = false,
	}
end

local function resetEvents(events: StepEvents, state: StateId)
	events.Jumped = false
	events.JumpVelocity = 0
	events.SwimJump = false
	events.Landed = false
	events.LandSpeed = 0
	events.HardLanded = false
	events.LeftGround = false
	events.StateChanged = false
	events.PreviousState = state
	events.RollEnded = false
	events.FormChanged = false
	events.Dived = false
	events.Emerged = false
	events.WallAttached = false
	events.WallDetached = false
	events.WallDetachReason = nil
	events.LedgePopped = false
end

--[[
	A fresh motor at `feet` (airborne: the first step lands it on whatever is under the feet).
]]
function MovementCore.newMotor(feet: Vector3?, form: Form?): Motor
	local position = feet or Vector3.zero
	return {
		Position = position,
		Velocity = Vector3.zero,
		Heading = Vector3.new(0, 0, -1),
		Grounded = false,
		GroundPosition = position,
		GroundNormal = Vector3.yAxis,
		GroundInstance = nil,
		GroundRelation = "Neutral",
		State = Id.KidAir,
		Form = form or "Kid",
		JumpBuffer = 0,
		Coyote = 0,
		HardLand = 0,
		SuppressHardLanding = false,
		SmoothY = 0,
		SmoothYVelocity = 0,
		Roll = nil,
		PendingImpulse = Vector3.zero,
		Time = 0,
		Events = newEvents(Id.KidAir),
		Probe = GroundProbe.newHit(),
		FormTime = 0,
		Climbing = false,
		WallNormal = Vector3.zAxis,
		WallPosition = position,
		WallInstance = nil,
		ClimbSpeed = 0,
		ClimbCapped = false,
		ClimbNearTop = false,
		ClimbLockout = 0,
	}
end

local function classify(motor: Motor): StateId
	local classifier = classifiers[motor.Form] or KidMovement.Classify
	return classifier(motor)
end

-- Re-derives the state; entering / leaving a submerged state raises Dived / Emerged.
local function reclassify(motor: Motor)
	local previous = motor.State
	local state = classify(motor)
	if state == previous then
		return
	end
	motor.State = state
	local wasSubmerged = INFO[previous].Submerged
	local isSubmerged = INFO[state].Submerged
	if isSubmerged and not wasSubmerged then
		motor.Events.Dived = true
	elseif wasSubmerged and not isSubmerged then
		motor.Events.Emerged = true
	end
end

--[[
	The form switch (INKWAVE step 5): instant, in the same sub-step (profile, probes and climbing
	eligibility change at once; only the visual gesture is animated). Rolls are kid-only. Leaving
	squid form ends a wall swim: the kid falls from the wall under normal gravity.
]]
local function applyForm(motor: Motor, input: StepInput)
	local form: Form = if input.Squid == true and motor.Roll == nil then "Squid" else "Kid"
	if form == motor.Form then
		return
	end
	motor.Form = form
	motor.FormTime = motor.Time
	motor.Events.FormChanged = true
	if form ~= "Squid" then
		WallSwim.Release(motor, "Form")
	end
	reclassify(motor)
end

local function sampleRelation(motor: Motor, env: Environment)
	local relation = env.GroundRelation
	if motor.Grounded and relation ~= nil then
		motor.GroundRelation = relation(motor.GroundInstance, motor.GroundPosition, motor.GroundNormal)
	else
		motor.GroundRelation = "Neutral"
	end
end

local function addSmoothY(motor: Motor, delta: number)
	motor.SmoothY = math.clamp(motor.SmoothY - delta, -VISUAL.SmoothClamp, VISUAL.SmoothClamp)
end

-- Exact critically damped spring toward 0 (INKWAVE Spring.step), clamped like INKWAVE's smoothY.
local function stepSmoothY(motor: Motor, dt: number)
	local position, velocity = Spring.step(motor.SmoothY, motor.SmoothYVelocity, 0, VISUAL.SmoothOmega, dt)
	motor.SmoothY = math.clamp(position, -VISUAL.SmoothClamp, VISUAL.SmoothClamp)
	motor.SmoothYVelocity = velocity
end

local function setGround(motor: Motor, probe: Types.ProbeHit)
	motor.Grounded = true
	motor.GroundPosition = probe.Position
	motor.GroundNormal = probe.Normal
	motor.GroundInstance = probe.Instance
end

local function onLand(motor: Motor, speed: number)
	local events = motor.Events
	events.Landed = true
	events.LandSpeed = speed
	if motor.SuppressHardLanding then
		motor.SuppressHardLanding = false
	elseif speed > HARD.SpeedThreshold then
		motor.HardLand = math.clamp((speed - HARD.SpeedThreshold) / HARD.WeightRange + HARD.WeightBase, 0, 1)
		events.HardLanded = true
	end
end

local function stepRoll(motor: Motor, dt: number)
	local roll = motor.Roll
	if roll == nil then
		return
	end
	roll.Time += dt
	local u = math.min(roll.Time / roll.Duration, 1)
	local speed = MOVEMENT.RollPeakFactor * roll.Distance / roll.Duration * (1 - u * u)
	motor.Velocity = Vector3.new(roll.Direction.X * speed, motor.Velocity.Y, roll.Direction.Z * speed)
	if roll.Time >= roll.Duration then
		motor.Roll = nil
		motor.Events.RollEnded = true
	end
end

-- Scratch result for rail probes (MovementCore steps one motor at a time).
local railHit: Types.RailHit = { Position = Vector3.zero, Normal = Vector3.yAxis, Instance = nil, Offset = Vector3.zero }
local RAIL_EPSILON = 1e-3

--[[
	Chat 06B, INKWAVE _railFeet (actor.js:498-516): kid feet also snap to a rail top that the footprint
	circle overlaps (thin rails slip between the 9 footprint rays). Called after the footprint probe
	(`hasGround` = it found walkable ground, written in motor.Probe); a rail that is higher than that
	ground, or the ground itself, becomes the support. Returns true when the support is a rail
	(railHit then holds its centre-line offset for the ease). Squids never stand on rails.
]]
local function railSupport(motor: Motor, env: Environment, feet: Vector3, up: number, down: number, hasGround: boolean): boolean
	local probeRail = env.RailProbe
	if probeRail == nil or motor.Form ~= "Kid" then
		return false
	end
	if not probeRail(feet, up, down, BODY.FootProbeRadius, railHit) then
		return false
	end
	local probe = motor.Probe
	if hasGround then
		if probe.Instance == railHit.Instance then
			return true -- a footprint ray already stands on this rail
		end
		if railHit.Position.Y <= probe.Position.Y + RAIL_EPSILON then
			return false -- the regular ground is at least as high
		end
	end
	probe.Hit = true
	probe.Position = railHit.Position
	probe.Normal = railHit.Normal
	probe.Instance = railHit.Instance
	return true
end

--[[
	INKWAVE actor.js:520-529: a kid standing off a rail's centre line is eased back onto it at up to
	Body.RailEaseSpeed unless the input pushes off (away from the line). Returns the new x, z.
]]
local function easeOntoRail(x: number, z: number, move: Vector3, dt: number): (number, number)
	local offset = railHit.Offset
	local distance = offset.Magnitude
	if distance <= RAIL_EPSILON then
		return x, z
	end
	local away = offset / distance
	if move:Dot(away) > 0 then
		return x, z -- pushing off the rail
	end
	local step = math.min(distance, BODY.RailEaseSpeed * dt)
	return x - away.X * step, z - away.Z * step
end

--[[
	Integration and probing for one sub-step. `startX/startZ/startY` are the velocity components at
	the start of their continuous phases (trapezoid rule). `move` is the step's steering input (rails).
]]
local function integrate(
	motor: Motor,
	env: Environment,
	dt: number,
	handler: StateHandler,
	startX: number,
	startZ: number,
	move: Vector3
)
	local position = motor.Position
	local velocity = motor.Velocity
	local x = position.X + (startX + velocity.X) * 0.5 * dt
	local z = position.Z + (startZ + velocity.Z) * 0.5 * dt
	local y: number
	local probe = motor.Probe

	if motor.Grounded then
		-- No gravity: follow the ground plane (INKWAVE actor.js:453-456).
		local normal = motor.GroundNormal
		local vy = -(velocity.X * normal.X + velocity.Z * normal.Z) / math.max(BODY.GroundFollowMinNormalY, normal.Y)
		motor.Velocity = Vector3.new(velocity.X, vy, velocity.Z)
		y = position.Y + vy * dt

		-- Stick: step up to StepUp, step down to StepDown, walkable surfaces only (kids: rails too).
		local feet = Vector3.new(x, y, z)
		local stepUp = stepUpFor(motor.Form)
		local grounded = GroundProbe.Probe(
			env,
			feet,
			stepUp,
			BODY.StepDown,
			BODY.FootProbeRadius,
			BODY.WalkableNormalY,
			BODY.ClearStepThreshold,
			probe
		)
		local onRail = railSupport(motor, env, feet, stepUp, BODY.StepDown, grounded)
		if grounded or onRail then
			local snap = probe.Position.Y - y
			if math.abs(snap) > VISUAL.GroundedSnapThreshold then
				addSmoothY(motor, snap)
			end
			y = probe.Position.Y
			setGround(motor, probe)
			if onRail then
				x, z = easeOntoRail(x, z, move, dt)
			end
		else
			motor.Grounded = false
			motor.GroundInstance = nil
			motor.Events.LeftGround = true
		end
	else
		local vyStart = velocity.Y
		local vy = vyStart
		if handler.Gravity then
			local gravity = MOVEMENT.Gravity
			if vy < 0 then
				gravity *= MOVEMENT.FallGravityMultiplier
			end
			if math.abs(vy) < MOVEMENT.ApexBand then
				gravity *= MOVEMENT.ApexGravityMultiplier
			end
			vy = math.max(vy - gravity * dt, -MOVEMENT.TerminalVelocity)
			motor.Velocity = Vector3.new(velocity.X, vy, velocity.Z)
		end
		y = position.Y + (vyStart + vy) * 0.5 * dt

		-- Landing: probe from the highest point passed plus the ledge assist down to just below the
		-- feet, so fast falls cannot tunnel and ledges within reach are caught. The reach includes the
		-- landing tolerance so a surface exactly at the collider's bottom (where the Roblox solver can
		-- rest the body: spawns, teleports) is always found. A wall swimmer never lands (it clings).
		if vy <= MOVEMENT.LandingMaxRiseSpeed and not motor.Climbing then
			local tolerance = MOVEMENT.LandingTolerance
			local top = math.max(position.Y, y) + ledgeAssistFor(motor.Form) + tolerance
			local feet = Vector3.new(x, y, z)
			local found = GroundProbe.Probe(
				env,
				feet,
				top - y,
				tolerance,
				BODY.FootProbeRadius,
				BODY.WalkableNormalY,
				BODY.ClearStepThreshold,
				probe
			)
			if railSupport(motor, env, feet, top - y, tolerance, found) then
				found = true
			end
			if found then
				local groundY = probe.Position.Y
				if groundY >= y - tolerance and (vy <= 0 or groundY - y < tolerance) then
					local pop = groundY - y
					if pop > VISUAL.LandingPopThreshold then
						addSmoothY(motor, pop)
					end
					y = groundY
					setGround(motor, probe)
					onLand(motor, math.max(0, -vy))
					motor.Velocity = Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z)
				end
			end
		end
	end

	motor.Position = Vector3.new(x, y, z)
end

local function substep(motor: Motor, input: StepInput, env: Environment, dt: number, first: boolean)
	local events = motor.Events
	local locked = input.Locked == true

	-- Buffers and timers (INKWAVE: edge-detect the press, then tick).
	if locked then
		motor.JumpBuffer = 0
	elseif first and input.JumpPressed then
		motor.JumpBuffer = MOVEMENT.JumpBuffer
	end
	motor.JumpBuffer = math.max(0, motor.JumpBuffer - dt)
	motor.HardLand = math.max(0, motor.HardLand - dt / HARD.RecoveryPerWeight)
	motor.Time += dt

	-- External impulses (knockback, launches): an upward push leaves the ground, any push leaves a wall.
	local impulse = motor.PendingImpulse
	if impulse ~= Vector3.zero then
		motor.PendingImpulse = Vector3.zero
		if motor.Climbing then
			WallSwim.Release(motor, "Impulse")
		end
		motor.Velocity += impulse
		if impulse.Y > 0 and motor.Grounded then
			motor.Grounded = false
			motor.GroundInstance = nil
			motor.Coyote = 0
			events.LeftGround = true
		end
		reclassify(motor)
	end

	-- Form, then wall swimming (INKWAVE steps 5 and 7), both before the horizontal step. The probes
	-- that follow use the new form's rules at once (Chat 06B: squid probes skip grates).
	applyForm(motor, input)
	local setForm = env.SetForm
	if setForm ~= nil then
		setForm(motor.Form)
	end
	if motor.Form == "Squid" then
		if WallSwim.Probe(motor, if locked then Vector3.zero else input.Move, env, dt) then
			reclassify(motor)
		end
	else
		motor.ClimbLockout = math.max(0, motor.ClimbLockout - dt)
	end

	local handler = handlers[motor.State] or handlers[classify(motor)] or KidMovement.Handlers[Id.KidAir]
	local startVelocity = motor.Velocity

	-- Horizontal: the roll owns horizontal velocity while it lasts, otherwise the state handler.
	if motor.Roll ~= nil then
		stepRoll(motor, dt)
	else
		handler.Horizontal(motor, if locked then Vector3.zero else input.Move, input, dt)
	end

	-- Coyote time and jump (buffered press, grounded or coyote left).
	if motor.Grounded then
		motor.Coyote = MOVEMENT.CoyoteTime
	else
		motor.Coyote = math.max(0, motor.Coyote - dt)
	end
	if motor.JumpBuffer > 0 and (motor.Grounded or motor.Coyote > 0) then
		local takeOff = handler.JumpVelocity(motor)
		if takeOff ~= nil then
			-- (admin dashboard 2026-10-14) Super Jump: the height x JumpScale = the speed x sqrt; no hard landing after it
			local jumpScale = input.JumpScale
			if jumpScale ~= nil and jumpScale > 1 and jumpScale < math.huge then
				takeOff *= math.sqrt(jumpScale)
				motor.SuppressHardLanding = true
			end
			motor.Velocity = Vector3.new(motor.Velocity.X, takeOff, motor.Velocity.Z)
			motor.Grounded = false
			motor.GroundInstance = nil
			motor.Coyote = 0
			motor.JumpBuffer = 0
			events.Jumped = true
			events.JumpVelocity = takeOff
			events.SwimJump = motor.State == Id.SquidSwimming
		end
	end

	integrate(motor, env, dt, handler, startVelocity.X, startVelocity.Z, if locked then Vector3.zero else input.Move)

	-- Classify after the move (fixes INKWAVE's one-frame-stale ink flags, GAMEPLAY Q7).
	sampleRelation(motor, env)
	reclassify(motor)

	stepSmoothY(motor, dt)
end

--[[
	Advances the motor by `dt` seconds. Returns motor.Events (reused table, valid until the next
	Step). Non-positive or non-finite dt only resets the events.
]]
function MovementCore.Step(motor: Motor, input: StepInput, env: Environment, dt: number): StepEvents
	local events = motor.Events
	local startState = motor.State
	resetEvents(events, startState)
	if not (dt > 0) then -- also rejects NaN
		return events
	end
	-- (2026-10-12, live fix: slow devices) a long frame is stepped in equal pieces of at most MaxStepDt, each with
	-- the two-sub-step rule, instead of being clamped to one piece; only a hitch past MaxFrameDt is cut short.
	dt = math.min(dt, MAX_FRAME_DT)
	local pieces = math.max(1, math.ceil(dt / MAX_STEP_DT - 1e-9))
	local piece = dt / pieces
	local steps = if piece > SUBSTEP_THRESHOLD then 2 else 1
	local h = piece / steps
	for index = 1, pieces * steps do
		substep(motor, input, env, h, index == 1)
	end
	events.StateChanged = motor.State ~= startState
	return events
end

--[[
	Starts a dodge roll: owns horizontal velocity for `duration` with INKWAVE's profile
	v = RollPeakFactor * distance / duration * (1 - u^2), which integrates to `distance`.
	Gravity still applies. Returns false for invalid parameters.
]]
function MovementCore.StartRoll(motor: Motor, direction: Vector3, distance: number, duration: number): boolean
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local magnitude = flat.Magnitude
	if not (magnitude >= 1e-3 and magnitude < math.huge) then
		return false
	end
	if not (distance > 0 and distance < math.huge and duration > 0 and duration < math.huge) then
		return false
	end
	local unit = flat.Unit
	motor.Roll = { Direction = unit, Distance = distance, Duration = duration, Time = 0 }
	local peak = MOVEMENT.RollPeakFactor * distance / duration
	motor.Velocity = Vector3.new(unit.X * peak, motor.Velocity.Y, unit.Z * peak)
	motor.Heading = unit
	return true
end

function MovementCore.CancelRoll(motor: Motor)
	motor.Roll = nil
end

-- Adds a velocity change applied at the start of the next sub-step.
function MovementCore.ApplyImpulse(motor: Motor, velocity: Vector3)
	motor.PendingImpulse += velocity
end

--[[
	Moves the motor to `feet` and clears its kinematic state (spawns, server teleports).
]]
function MovementCore.Teleport(motor: Motor, feet: Vector3, velocity: Vector3?)
	motor.Position = feet
	motor.Velocity = velocity or Vector3.zero
	motor.Grounded = false
	motor.GroundInstance = nil
	motor.GroundPosition = feet
	motor.GroundNormal = Vector3.yAxis
	motor.GroundRelation = "Neutral"
	motor.JumpBuffer = 0
	motor.Coyote = 0
	motor.Roll = nil
	motor.PendingImpulse = Vector3.zero
	motor.SmoothY = 0
	motor.SmoothYVelocity = 0
	motor.Climbing = false
	motor.ClimbSpeed = 0
	motor.ClimbCapped = false
	motor.ClimbNearTop = false
	motor.ClimbLockout = 0
	motor.WallInstance = nil
	motor.State = classify(motor)
end

-- The visual feet height offset (smoothY) for the puppet and camera.
function MovementCore.GetVisualOffset(motor: Motor): number
	return motor.SmoothY
end

return MovementCore
