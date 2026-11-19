--!strict
--[[
	BotBody — a bot's physical character, driven on the server exactly like a player's client drives
	its own (ARCHITECTURE §9, handoffs/06 NEXT CHAT NOTES for Chat 17):

	  * CharacterDriver.new(model, root) (the shared MovementCore + Roblox physics; bots' roots are
	    server-owned) with MovementEnvironment.BindInk on the LIVE TurfGrid relative to the bot's current
	    PaintOwnerId, so squid swimming, wall swimming, enemy-ink slowdown and refill follow the real ink;
	  * every tick: server-owned states (Dead, Respawning, SuperJump*, SpecialLocked, DodgeRoll) are
	    adopted and scripted/dead ones make the driver passive (MovementController rules); match phases
	    that lock controls lock the input; the wanted form is squid only when not firing, not locked and
	    the weapon is not busy;
	  * the motor's predicted state is REQUESTED like a client request: MovementValidationService:
	    ValidateStateRequest, then CharacterService:SetState; rejected states back off for
	    Movement.Prediction.CorrectionBackoff and are re-sent at most every ResyncInterval;
	  * the emerge delay (SquidForm) gates the first shot after squid -> kid, like players.
	Services are injected (Ports) so the rules read like the client's.
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local CharacterDriver = require(ReplicatedStorage.Shared.Movement.CharacterDriver)
local Grates = require(ReplicatedStorage.Shared.Movement.Grates)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementEnvironment = require(ReplicatedStorage.Shared.Movement.MovementEnvironment)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local SquidForm = require(ReplicatedStorage.Shared.Movement.SquidForm)

local Id = CharacterState.Id
local PREDICTION = PlayerConfig.Movement.Prediction
local HARD = PlayerConfig.Movement.HardLanding
local FRAMEWORK = WeaponConfig.Framework

export type Ports = {
	GetState: (id: number) -> number,
	SetState: (id: number, state: number, reason: string) -> boolean,
	ValidateState: (id: number, state: number) -> (boolean, string?),
	GetPaintOwnerId: (id: number) -> number,
	SampleInk: MovementEnvironment.InkSampler,
	IsWeaponBusy: (id: number) -> boolean,
}

export type Input = {
	Move: Vector3,
	Jump: boolean,
	Squid: boolean,
	Fire: boolean, -- the trigger is pulled or held this tick (it wins over squid)
	FaceYaw: number?, -- face this yaw (kid form: while firing / fighting)
	MoveSpeed: number?, -- kid top speed while firing
}

export type Stats = {
	Requests: number,
	Accepted: number,
	Rejected: number,
	Reasons: { [string]: number },
	Visited: { [string]: boolean },
}

export type Body = {
	Id: number,
	Driver: CharacterDriver.Driver?,
	Model: Model?,
	Stats: Stats,
	_ports: Ports,
	_tracker: SquidForm.Tracker,
	_backoff: { [number]: number },
	_lastRequestState: number,
	_lastRequestAt: number,
	_input: CharacterDriver.DriverInput,
	_locked: boolean,
}

local BotBody = {}

-- (Chat 37) Diagnostics: milliseconds spent in the shared CharacterDriver steps and in the state requests
-- (BotService:GetStats reports them per tick; ResetStats clears them).
BotBody.Timing = { DriverMs = 0, MirrorMs = 0 }

function BotBody.new(id: number, ports: Ports): Body
	return {
		Id = id,
		Driver = nil,
		Model = nil,
		Stats = { Requests = 0, Accepted = 0, Rejected = 0, Reasons = {}, Visited = {} },
		_ports = ports,
		_tracker = SquidForm.newTracker(),
		_backoff = {},
		_lastRequestState = -1,
		_lastRequestAt = -math.huge,
		_input = { Move = Vector3.zero, JumpPressed = false, MoveSpeed = nil, Locked = false, AimYaw = nil, Squid = false },
		_locked = false,
	}
end

-- Takes control of a freshly spawned character (every life starts in kid form).
function BotBody.Attach(body: Body, model: Model, root: BasePart)
	BotBody.Detach(body)
	local driver = CharacterDriver.new(model, root)
	driver.Motor.SuppressHardLanding = HARD.IgnoreRespawnDrop -- design fix Q3: the spawn drop never hard-lands
	local ports = body._ports
	local id = body.Id
	MovementEnvironment.BindInk(driver.Environment, ports.SampleInk, function(ownerId: number): MovementTypes.InkRelation
		return MovementEnvironment.RelationOf(ownerId, ports.GetPaintOwnerId(id))
	end)
	body.Driver = driver
	body.Model = model
	body._tracker = SquidForm.newTracker()
	table.clear(body._backoff)
	body._lastRequestState = -1
end

function BotBody.Detach(body: Body)
	local driver = body.Driver
	body.Driver = nil
	body.Model = nil
	if driver ~= nil then
		driver:Destroy()
	end
end

function BotBody.IsAttached(body: Body): boolean
	local driver = body.Driver
	return driver ~= nil and not driver:IsDestroyed() and driver.Root.Parent ~= nil
end

-- Requests the motor's predicted state (client rules: backoff after a rejection, periodic resync).
local function mirrorState(body: Body, motorState: number, serverState: number, now: number)
	if motorState == serverState or not CharacterState.GetInfo(motorState).ClientRequestable then
		return
	end
	if now < (body._backoff[motorState] or -math.huge) then
		return
	end
	if body._lastRequestState == motorState and now - body._lastRequestAt < PREDICTION.ResyncInterval then
		return
	end
	body._lastRequestState = motorState
	body._lastRequestAt = now
	local stats = body.Stats
	stats.Requests += 1
	local ports = body._ports
	local ok, reason = ports.ValidateState(body.Id, motorState)
	if ok and ports.SetState(body.Id, motorState, "Bot") then
		stats.Accepted += 1
		stats.Visited[CharacterState.GetName(motorState)] = true
		return
	end
	stats.Rejected += 1
	local key = reason or "Illegal"
	stats.Reasons[key] = (stats.Reasons[key] or 0) + 1
	body._backoff[motorState] = now + PREDICTION.CorrectionBackoff
end

--[[
	One tick. `controlsLocked` = the match phase freezes input. Returns the MovementCore events, or
	nil when nothing was simulated.
]]
function BotBody.Step(body: Body, dt: number, input: Input, now: number, controlsLocked: boolean): MovementTypes.StepEvents?
	local driver = body.Driver
	if driver == nil or driver:IsDestroyed() then
		return nil
	end
	local ports = body._ports
	local serverState = ports.GetState(body.Id)
	local info = CharacterState.GetInfo(serverState)
	local serverOwned = not info.ClientRequestable
	local scripted = serverOwned and info.Speed == "Locked"
	driver:SetPassive(scripted or (serverOwned and not info.Alive))
	local locked = controlsLocked or scripted or not info.Alive
	body._locked = locked

	local busy = ports.IsWeaponBusy(body.Id)
	local wantSquid = input.Squid and not input.Fire and not busy and not locked and not serverOwned
	local driverInput = body._input
	driverInput.Move = if locked then Vector3.zero else input.Move
	driverInput.JumpPressed = input.Jump and not locked
	driverInput.MoveSpeed = input.MoveSpeed
	driverInput.Locked = locked
	driverInput.AimYaw = input.FaceYaw
	driverInput.Squid = wantSquid

	local driverStart = os.clock()
	local events = driver:Step(dt, driverInput)
	local mirrorStart = os.clock()
	local motor = driver.Motor
	SquidForm.Note(body._tracker, if motor.Form == "Squid" then "Squid" else "Kid", now)
	if not serverOwned and not driver.Passive then
		mirrorState(body, motor.State, serverState, now)
	end
	local timing = BotBody.Timing
	timing.DriverMs += (mirrorStart - driverStart) * 1000
	timing.MirrorMs += (os.clock() - mirrorStart) * 1000
	return events
end

--[[
	A dualies dodge roll the server accepted (WeaponService:SubmitDodgeRoll sets DodgeRoll): the bot's
	own driver performs it like MovementController:StartDodgeRoll (kid, grounded, no roll running).
]]
function BotBody.StartRoll(body: Body, direction: Vector3, distance: number, duration: number): boolean
	local driver = body.Driver
	if driver == nil or driver:IsDestroyed() or driver.Passive then
		return false
	end
	local motor = driver.Motor
	if motor.Form ~= "Kid" or not motor.Grounded or motor.Roll ~= nil then
		return false
	end
	return MovementCore.StartRoll(motor, direction, distance, duration)
end

-- May shoot now: kid form confirmed by the server (state CanFire), emerge delay over, not locked.
function BotBody.CanFire(body: Body, now: number): boolean
	local driver = body.Driver
	if driver == nil or body._locked then
		return false
	end
	if driver.Motor.Form ~= "Kid" then
		return false
	end
	if not CharacterState.GetInfo(body._ports.GetState(body.Id)).CanFire then
		return false
	end
	return SquidForm.EmergeRemaining(body._tracker, now) <= 0
end

function BotBody.GetFeet(body: Body): Vector3?
	local driver = body.Driver
	return if driver ~= nil then driver.Motor.Position else nil
end

function BotBody.GetVelocity(body: Body): Vector3
	local driver = body.Driver
	return if driver ~= nil then driver.Motor.Velocity else Vector3.zero
end

function BotBody.IsGrounded(body: Body): boolean
	local driver = body.Driver
	return driver ~= nil and driver.Motor.Grounded
end

-- Ink under the feet relative to the bot ("Friendly" / "Hostile" / "Neutral"), from the motor's probe.
function BotBody.GroundRelation(body: Body): MovementTypes.InkRelation
	local driver = body.Driver
	return if driver ~= nil and driver.Motor.Grounded then driver.Motor.GroundRelation else "Neutral"
end

-- Standing on a grate or rail (Chat 06B): a squid would fall through.
function BotBody.IsOnGrate(body: Body): boolean
	local driver = body.Driver
	if driver == nil or not driver.Motor.Grounded then
		return false
	end
	local ground = driver.Motor.GroundInstance
	return ground ~= nil and Grates.IsGrate(ground)
end

-- Wall swimming, held below wall that is not own ink (WallSwim's ink line caps the climb).
function BotBody.IsClimbCapped(body: Body): boolean
	local driver = body.Driver
	return driver ~= nil and driver.Motor.State == Id.SquidWallSwimming and driver.Motor.ClimbCapped == true
end

function BotBody.GetForm(body: Body): string
	local driver = body.Driver
	return if driver ~= nil then driver.Motor.Form else "Kid"
end

function BotBody.GetMotorState(body: Body): number
	local driver = body.Driver
	return if driver ~= nil then driver.Motor.State else Id.None
end

function BotBody.GetFacingYaw(body: Body): number
	local driver = body.Driver
	return if driver ~= nil then driver:GetFacingYaw() else 0
end

-- The firing move speed lingers FiringLinger after the last shot (INKWAVE firingT).
function BotBody.FiringLinger(): number
	return FRAMEWORK.FiringLinger
end

return table.freeze(BotBody)
