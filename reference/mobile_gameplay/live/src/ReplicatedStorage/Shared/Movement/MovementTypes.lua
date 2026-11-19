--!strict
--[[
	MovementTypes — types shared by the Shared/Movement modules (types only, no runtime values).

	Owner: Chat 03 (squid additions: Chat 06). Units: studs, seconds, radians.
	The motor stores the character's FEET position (INKWAVE convention: the root is at the feet);
	CharacterDriver converts to and from the Roblox root part centre.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Paint = require(ReplicatedStorage.Shared.Types.Paint)

export type StateId = CharacterState.StateId
export type Form = CharacterState.Form
export type InkRelation = Paint.InkRelation

--[[
	World queries injected into MovementCore: workspace raycasts in the game (MovementEnvironment),
	fakes in tests. Raycast returns (position, normal, instance) of the first hit, or nil on a miss.
	GroundRelation (optional) reports the ink at the ground-probe hit (the paint replica on clients,
	TurfGrid on the server; MovementEnvironment.BindInk). WallRelation (optional, Chat 06) reports the
	ink at a wall-probe hit and must answer "Friendly" only for own ink on a wall-swimmable face;
	without it squids never wall swim.
	SetForm (optional, Chat 06B) is called with the motor's form before its probes (every sub-step,
	right after the form switch): squid probes skip grates and rails (INKWAVE skipGrates), kid probes
	stand on them. RailProbe (optional, Chat 06B) finds a rail top under a kid's footprint circle (see
	RailHit); without it rails are only found by the 9 footprint rays.
]]
export type Environment = {
	Raycast: (origin: Vector3, direction: Vector3) -> (Vector3?, Vector3?, Instance?),
	GroundRelation: ((instance: Instance?, position: Vector3, normal: Vector3) -> InkRelation)?,
	WallRelation: ((instance: Instance?, position: Vector3, normal: Vector3) -> InkRelation)?,
	SetForm: ((form: Form) -> ())?,
	RailProbe: ((feet: Vector3, up: number, down: number, radius: number, out: RailHit) -> boolean)?,
}

--[[
	A rail top under the footprint (Chat 06B, INKWAVE _railFeet). Position: the top surface point
	under the feet (the footprint circle overlaps the rail's top, so the point may be off the rail's
	top rectangle by up to the circle radius); Normal: the top's up vector; Offset: the horizontal
	vector from the rail's centre line to the feet (the ease moves the feet back along -Offset).
]]
export type RailHit = {
	Position: Vector3,
	Normal: Vector3,
	Instance: Instance?,
	Offset: Vector3,
}

-- Why a wall swim ended (StepEvents.WallDetachReason).
export type WallDetachReason = "LedgePop" | "HopOff" | "InkRanOut" | "Form" | "Impulse"

-- Result of a ground probe (reused table; see GroundProbe.newHit).
export type ProbeHit = {
	Hit: boolean,
	Position: Vector3,
	Normal: Vector3,
	Instance: Instance?,
}

-- What drives one step. Move is world-space and horizontal (Y ignored), magnitude <= 1.
export type StepInput = {
	Move: Vector3,
	JumpPressed: boolean, -- a new press since the previous Step (edge, buffered by the core)
	MoveSpeed: number?, -- kid top speed while firing/charging (weapon); nil = PlayerConfig Run.TopSpeed
	Locked: boolean?, -- control locked: no steering, no jumps (physics continues)
	Squid: boolean?, -- Chat 06: the wanted form (true = squid, nil/false = kid). The switch is instant.
	-- (admin dashboard 2026-10-14) admin powers (MovementController from AdminSpeed / AdminJump, Shared/Movement/AdminScale);
	-- nil = off (the maths are unchanged):
	SpeedScale: number?, -- x every top speed (run, weapon, air steer, dry squid, swim, enemy-ink caps, wall climb / side)
	JumpScale: number?, -- x the jump HEIGHT (> 1 only): take-off speed x sqrt(JumpScale), that landing never hard-lands
}

-- Per-step outputs (one table per motor, reset at the start of every Step: no allocation).
export type StepEvents = {
	Jumped: boolean,
	JumpVelocity: number,
	SwimJump: boolean, -- the jump left from own ink (swim-jump velocity)
	Landed: boolean,
	LandSpeed: number, -- downward speed at touchdown, studs/s (>= 0)
	HardLanded: boolean,
	LeftGround: boolean, -- walked off or was launched (not a jump)
	StateChanged: boolean,
	PreviousState: StateId,
	RollEnded: boolean,
	-- Squid (Chat 06)
	FormChanged: boolean,
	Dived: boolean, -- entered a submerged state (own ink on the ground or a wall)
	Emerged: boolean, -- left a submerged state
	WallAttached: boolean,
	WallDetached: boolean,
	WallDetachReason: WallDetachReason?,
	LedgePopped: boolean,
}

export type RollState = {
	Direction: Vector3, -- unit, horizontal
	Distance: number,
	Duration: number,
	Time: number,
}

-- The complete simulation state of one character. Deterministic: same inputs, same outputs.
export type Motor = {
	Position: Vector3, -- feet
	Velocity: Vector3,
	Heading: Vector3, -- last horizontal travel direction (unit)
	Grounded: boolean,
	GroundPosition: Vector3,
	GroundNormal: Vector3,
	GroundInstance: Instance?,
	GroundRelation: InkRelation,
	State: StateId, -- locomotion state classified after the last step
	Form: Form,
	JumpBuffer: number,
	Coyote: number,
	HardLand: number, -- hard-landing weight 0..1, decays over time
	SuppressHardLanding: boolean, -- the next landing never hard-lands (respawn drop, super jump)
	SmoothY: number, -- visual step smoothing offset (studs); never applied to the collider
	SmoothYVelocity: number,
	Roll: RollState?,
	PendingImpulse: Vector3,
	Time: number,
	Events: StepEvents,
	Probe: ProbeHit,
	-- Squid form and wall swimming (Chat 06; INKWAVE climbing, climbV, climbExit)
	FormTime: number, -- Motor.Time of the last form change
	Climbing: boolean, -- attached to an own-inked wall (state SquidWallSwimming)
	WallNormal: Vector3, -- normal of the wall being climbed (from the last wall probe)
	WallPosition: Vector3, -- last wall probe hit
	WallInstance: Instance?,
	ClimbSpeed: number, -- vertical climb speed, studs/s (never negative: no swimming down)
	ClimbCapped: boolean, -- the wall above is not own ink: cling at the ink line
	ClimbNearTop: boolean, -- the upper probe sees no wall: the climb speed is capped for a smooth ledge pop
	ClimbLockout: number, -- seconds before any wall may be attached again
}

--[[
	Behaviour of one locomotion state. MovementCore dispatches on Motor.State; squid states
	(SquidMovement, Chat 06) sit next to the kid ones (KidMovement).
	  Horizontal    updates Motor.Velocity X/Z for one sub-step (move is already zero when locked);
	                wall swimming also sets the vertical climb velocity
	  JumpVelocity  take-off speed from this state, or nil when jumping is impossible
	  Gravity       false for states that own vertical motion (wall swimming)
]]
export type StateHandler = {
	Horizontal: (motor: Motor, move: Vector3, input: StepInput, dt: number) -> (),
	JumpVelocity: (motor: Motor) -> number?,
	Gravity: boolean,
}

-- Picks the locomotion state for a form after the move (grounded, ink relation, ...).
export type Classifier = (motor: Motor) -> StateId

return {}
