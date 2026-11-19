--!strict
--[[
	SuperJumpModel — the server-authoritative Super Jump rules: request validation, the vulnerable
	charge, the scripted flight, the landing, every cancellation rule and respawn plans. Every outside
	effect goes through the Environment (Adapter.live in the game, fakes in specs), so the whole flow
	is unit-tested without Roblox services.

	Flow (INKWAVE 53b9aa3 src/game/actor.js:690-761; GAMEPLAY §5 Q3/Q5/Q6):
	  Submit    jumper alive, in a state with CanSuperJump, not already jumping, controls not locked
	            (MatchPhases.ControlsLocked); target = the jumper's spawn pad, or a living teammate who
	            is not mid-jump -> SuperJumpCharge, the body is held in place by the server (frozen squid,
	            VULNERABLE), a "Charge" event (everyone sees the marker at the target).
	  charge end (ChargeTime): a teammate target that died or left cancels the jump (INKWAVE). The
	            landing spot is snapshotted (SuperJumpMath.ChooseTeammateLanding / the pad top) ->
	            SuperJumpTravel, Invulnerable for flight + InvulnerableAfterFlight (its own modifier,
	            never SpawnProtected), "Launch" event with From/To/StartTime/LandTime.
	  flight    the feet follow SuperJumpMath.PositionAt every step; no collision.
	  landing   the body is handed back at the spot with LandingVelocity downwards, state KidAir (the
	            clients never hard-land after SuperJumpTravel, Q3), movement-validation grace, landing
	            splat through PaintService, "Land" event, Landed signal.
	  cancel    any state change the model did not make (death: Q6) ends the jump; so do a removed
	            character or combatant, the match locking controls, the target lost at charge end, and
	            Cancel(). A cancelled charge returns to the state it started from; a cancelled flight
	            drops the jumper (KidAir) where it is. "Cancel" event.
	  plans     (mode RespawnRules.SuperJumpOnRespawn, INKWAVE HEAD) a splatted combatant may pick a
	            living teammate; the jump starts on its own once the combatant has respawned and stands
	            in a state that may super jump (within RespawnPlanWindow). A plan whose target dies or
	            leaves is dropped; the planner alone gets a "Cancel" event.
	  fields    (2026-10-11, base forcefields) Environment.IsFenced (optional): a teammate landing spot inside another
	            team's base zone falls back to the teammate's feet; when those are fenced too the jump is cancelled
	            (TargetFenced). The jumper's own spawn pad lies in its own base: never fenced.
	(audit 2026-11-13, round 5: server_match#30) cooldown: JUMP_COOLDOWN (0 = none, today) seconds after a landing before the same
	combatant may super jump again (CheckJumper: "Cooldown"); a cancelled jump starts none. Environment.JumpCooldown
	overrides it.
	Owner: Chat 13.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Core = require(ReplicatedStorage.Shared.Types.Core)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SuperJumpMath = require(script.Parent.SuperJumpMath)

type Combatant = Core.Combatant
type CombatantId = Core.CombatantId
type StateId = CharacterState.StateId
type Signal<T...> = Core.Signal<T...>
type SuperJumpEvent = NetTypes.SuperJumpEvent
type Flight = SuperJumpMath.Flight

local CONFIG = PlayerConfig.SuperJump
-- (audit 2026-11-13, round 5: server_match#30) seconds after a landing before the same combatant may super jump again;
-- 0 = no cooldown (today: flights are invulnerable and jumps may follow each other)
local JUMP_COOLDOWN = 0
local STATE = CharacterState.Id
local INVULNERABLE = CharacterState.Modifier.Invulnerable
local POSE_DT = 1 / 60 -- minimum finite-difference step for flight velocities

export type TargetKind = "Spawn" | "Combatant"

export type Target = {
	Kind: TargetKind,
	CombatantId: CombatantId?,
	Position: Vector3,
}

export type Environment = {
	Now: () -> number, -- server time (seconds)
	GetCombatant: (id: CombatantId) -> Combatant?,
	GetCombatants: () -> { Combatant }, -- ordered by Id
	GetState: (id: CombatantId) -> StateId,
	SetState: (id: CombatantId, state: StateId, reason: string) -> boolean,
	AddModifier: (id: CombatantId, name: string, duration: number) -> (),
	RemoveModifier: (id: CombatantId, name: string) -> (),
	GetFeet: (id: CombatantId) -> Vector3?, -- nil without a character
	GetYaw: (id: CombatantId) -> number?,
	AreTeammates: (a: CombatantId, b: CombatantId) -> boolean,
	GetSpawnPoint: (id: CombatantId) -> Vector3?, -- the top of the combatant's spawn pad
	ProbeGround: (origin: Vector3, length: number) -> SuperJumpMath.GroundHit?,
	IsSpotClear: (center: Vector3, radius: number) -> boolean,
	IsControlsLocked: () -> boolean,
	AllowsRespawnPlans: () -> boolean, -- the running mode's RespawnRules.SuperJumpOnRespawn
	BeginScripted: (id: CombatantId) -> boolean, -- the server takes the body (false: no body)
	Pose: (id: CombatantId, feet: Vector3, velocity: Vector3, yaw: number, collide: boolean) -> (),
	EndScripted: (id: CombatantId, feet: Vector3?, velocity: Vector3, yaw: number?) -> (), -- hands it back
	Paint: (id: CombatantId, center: Vector3, radius: number) -> (),
	ResetWeapon: (id: CombatantId) -> (), -- INKWAVE: the weapon runner is reset when the charge starts
	GrantGrace: (id: CombatantId, seconds: number) -> (),
	Emit: (event: SuperJumpEvent, onlyTo: CombatantId?) -> (), -- nil = every client
	-- (Chat 28, security J1) MovementValidationService:IsTrusted: a teammate whose position is not
	-- trusted (teleport pull-back / distrust window) is no landing target. nil = everyone trusted.
	IsTrusted: ((id: CombatantId) -> boolean)?,
	-- (audit 2026-11-13, Lows: server_match#29) S2: MovementValidationService:CheckNow, run before the charge (a scripted
	-- state the movement checks exempt), so a teleport made just before is judged, not laundered. nil = no checks.
	CheckNow: ((id: CombatantId) -> ())?,
	-- (2026-10-11, base forcefields) true = `feet` is inside another team's base zone for the jumper. nil = never.
	IsFenced: ((id: CombatantId, feet: Vector3) -> boolean)?,
	JumpCooldown: number?, -- (audit 2026-11-13, round 5: server_match#30) overrides JUMP_COOLDOWN (seconds; specs)
}

export type Signals = {
	Landed: Signal<CombatantId, Vector3>,
	JumpEvent: Signal<SuperJumpEvent>,
}

export type Phase = "Charge" | "Travel"

export type Session = {
	Id: CombatantId,
	Phase: Phase,
	TargetKind: TargetKind,
	TargetId: CombatantId?,
	ReturnState: StateId, -- restored when the charge is cancelled
	ChargeStart: number,
	Hold: Vector3, -- feet, frozen during the charge
	Yaw: number,
	Flight: Flight?,
	LaunchTime: number,
}

export type Plan = {
	Id: CombatantId,
	TargetId: CombatantId,
	PlannedAt: number,
	RespawnedAt: number?,
}

-- Read-only view of a session (tests, bots, debugging).
export type SessionInfo = {
	Phase: Phase,
	TargetKind: TargetKind,
	TargetId: CombatantId?,
	ChargeStart: number,
	LaunchTime: number?,
	From: Vector3?,
	To: Vector3?,
	Duration: number?,
	Apex: number?,
}

type Fields = {
	_env: Environment,
	_signals: Signals,
	_sessions: { [CombatantId]: Session },
	_plans: { [CombatantId]: Plan },
	_lastStep: number?,
	_lastLanded: { [CombatantId]: number }, -- (audit 2026-11-13, round 5: server_match#30) when each combatant last landed
}

local Reason = table.freeze({
	BadRequest = "BadRequest",
	UnknownCombatant = "UnknownCombatant",
	Dead = "Dead",
	ControlsLocked = "ControlsLocked",
	Busy = "Busy",
	State = "State",
	NoCharacter = "NoCharacter",
	Self = "Self",
	UnknownTarget = "UnknownTarget",
	NotTeammate = "NotTeammate",
	TargetDead = "TargetDead",
	TargetJumping = "TargetJumping",
	TargetUntrusted = "TargetUntrusted", -- (Chat 28) the teammate's position is not trusted right now
	TargetFenced = "TargetFenced", -- (2026-10-11, base forcefields) the landing would be inside another team's base
	NoSpawn = "NoSpawn",
	PlansDisabled = "PlansDisabled",
	PlanNeedsTeammate = "PlanNeedsTeammate",
	Planned = "Planned",
	-- cancellations
	TargetLost = "TargetLost",
	Died = "Died",
	StateChanged = "StateChanged",
	CharacterRemoved = "CharacterRemoved",
	Removed = "Removed",
	PlanExpired = "PlanExpired",
	PlanTargetLost = "PlanTargetLost",
	PlayerCancel = "PlayerCancel",
	NotCharging = "NotCharging",
	CancelNotAllowed = "CancelNotAllowed",
	Cooldown = "Cooldown", -- (audit 2026-11-13, round 5: server_match#30) landed less than the cooldown ago
})

-- Reasons that point at a forged or impossible request rather than an ordinary race.
local SUSPICIOUS: { [string]: boolean } = {
	[Reason.BadRequest] = true,
	[Reason.Self] = true,
	[Reason.UnknownTarget] = true,
	[Reason.NotTeammate] = true,
}

local FREE_LOCOMOTION: { [StateId]: boolean } = {
	[STATE.KidGround] = true,
	[STATE.KidAir] = true,
	[STATE.KidEnemyInk] = true,
	[STATE.SquidDry] = true,
	[STATE.SquidSwimming] = true,
	[STATE.SquidWallSwimming] = true,
	[STATE.SquidAir] = true,
	[STATE.SquidEnemyInk] = true,
}

local SuperJumpModel = {}
SuperJumpModel.__index = SuperJumpModel
SuperJumpModel.Reason = Reason

export type Model = typeof(setmetatable({} :: Fields, SuperJumpModel))

local function isJumpState(state: StateId): boolean
	return state == STATE.SuperJumpCharge or state == STATE.SuperJumpTravel
end

-- (Chat 28) MovementValidationService trust of a landing target (true without the hook).
local function isTrusted(env: Environment, id: CombatantId): boolean
	local hook = env.IsTrusted
	return hook == nil or hook(id) == true
end

-- (TargetKind, TargetCombatantId) of a well-formed request, nil otherwise.
local function parseRequest(request: any): (TargetKind?, CombatantId?)
	if type(request) ~= "table" then
		return nil, nil
	end
	local kind = request.TargetKind
	if kind == "Spawn" then
		return "Spawn", nil
	elseif kind == "Combatant" then
		local id = request.TargetCombatantId
		if type(id) == "number" and id == id and id % 1 == 0 and id > 0 and id < math.huge then
			return "Combatant", id
		end
	end
	return nil, nil
end

function SuperJumpModel.new(env: Environment, signals: Signals): Model
	return setmetatable({
		_env = env,
		_signals = signals,
		_sessions = {},
		_plans = {},
		_lastStep = nil,
		_lastLanded = {},
	} :: Fields, SuperJumpModel)
end

-- True for request rejections that should be reported to SecurityService.
function SuperJumpModel.IsSuspicious(reason: string?): boolean
	return reason ~= nil and SUSPICIOUS[reason] == true
end

--------------------------------------------------------------------------------------------------
-- Queries
--------------------------------------------------------------------------------------------------

function SuperJumpModel.IsJumping(self: Model, id: CombatantId): boolean
	return self._sessions[id] ~= nil
end

function SuperJumpModel.HasPlan(self: Model, id: CombatantId): boolean
	return self._plans[id] ~= nil
end

function SuperJumpModel.GetPlanTarget(self: Model, id: CombatantId): CombatantId?
	local plan = self._plans[id]
	return if plan then plan.TargetId else nil
end

function SuperJumpModel.GetSession(self: Model, id: CombatantId): SessionInfo?
	local session = self._sessions[id]
	if session == nil then
		return nil
	end
	local flight = session.Flight
	return {
		Phase = session.Phase,
		TargetKind = session.TargetKind,
		TargetId = session.TargetId,
		ChargeStart = session.ChargeStart,
		LaunchTime = if flight then session.LaunchTime else nil,
		From = if flight then flight.From else session.Hold,
		To = if flight then flight.To else nil,
		Duration = if flight then flight.Duration else nil,
		Apex = if flight then flight.Apex else nil,
	}
end

-- Why `id` cannot start a jump now (nil = it can).
function SuperJumpModel.CheckJumper(self: Model, id: CombatantId): string?
	local env = self._env
	if env.GetCombatant(id) == nil then
		return Reason.UnknownCombatant
	end
	if self._sessions[id] ~= nil then
		return Reason.Busy
	end
	if env.IsControlsLocked() then
		return Reason.ControlsLocked
	end
	local info = CharacterState.GetInfo(env.GetState(id))
	if not info.Alive then
		return Reason.Dead
	end
	if not info.CanSuperJump then
		return Reason.State
	end
	if env.GetFeet(id) == nil then
		return Reason.NoCharacter
	end
	-- (audit 2026-11-13, round 5: server_match#30) the cooldown after a landing (0 = none)
	local cooldown = env.JumpCooldown or JUMP_COOLDOWN
	local landed = self._lastLanded[id]
	if cooldown > 0 and landed ~= nil and env.Now() - landed < cooldown then
		return Reason.Cooldown
	end
	return nil
end

--[[
	Why `targetId` is not a valid teammate target for `jumperId` (nil = valid): it must be another
	combatant on the jumper's team, alive, with a character, and not mid super jump (INKWAVE), and
	(Chat 28, security J1) its position must be trusted by MovementValidationService (a teleporting
	cheater cannot pull teammates to a forged spot).
	`allowJumping` accepts a teammate that is mid-jump or momentarily untrusted (plans: checked again
	when the plan launches).
]]
function SuperJumpModel.CheckTeammate(self: Model, jumperId: CombatantId, targetId: CombatantId, allowJumping: boolean?): string?
	local env = self._env
	if targetId == jumperId then
		return Reason.Self
	end
	if env.GetCombatant(targetId) == nil then
		return Reason.UnknownTarget
	end
	if not env.AreTeammates(jumperId, targetId) then
		return Reason.NotTeammate
	end
	local state = env.GetState(targetId)
	if not CharacterState.GetInfo(state).Alive or env.GetFeet(targetId) == nil then
		return Reason.TargetDead
	end
	if not allowJumping and (self._sessions[targetId] ~= nil or isJumpState(state)) then
		return Reason.TargetJumping
	end
	if not allowJumping and not isTrusted(env, targetId) then
		return Reason.TargetUntrusted
	end
	return nil
end

-- Every target `id` could jump to right now (spawn pad first, then teammates by Id).
function SuperJumpModel.GetTargets(self: Model, id: CombatantId): { Target }
	local env = self._env
	local targets: { Target } = {}
	if env.GetCombatant(id) == nil then
		return targets
	end
	local spawn = env.GetSpawnPoint(id)
	if spawn ~= nil then
		table.insert(targets, { Kind = "Spawn", CombatantId = nil, Position = spawn })
	end
	for _, combatant in env.GetCombatants() do
		local otherId = combatant.Id
		if otherId ~= id and self:CheckTeammate(id, otherId) == nil then
			local feet = env.GetFeet(otherId)
			if feet ~= nil then
				table.insert(targets, { Kind = "Combatant", CombatantId = otherId, Position = feet })
			end
		end
	end
	return targets
end

--------------------------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------------------------

function SuperJumpModel._emit(self: Model, event: SuperJumpEvent, onlyTo: CombatantId?)
	self._env.Emit(event, onlyTo)
	self._signals.JumpEvent:Fire(event)
end

-- A private "Cancel" to one combatant (a refused request, a dropped plan); `reason` (Chat 28) lets
-- the map say why.
function SuperJumpModel.NotifyRefused(self: Model, id: CombatantId, reason: string?)
	self:_emit({
		CombatantId = id,
		Phase = "Cancel",
		From = nil,
		To = nil,
		StartTime = self._env.Now(),
		LandTime = nil,
		Reason = reason,
	}, id)
end

--------------------------------------------------------------------------------------------------
-- Requests
--------------------------------------------------------------------------------------------------

function SuperJumpModel._plan(self: Model, id: CombatantId, kind: TargetKind, targetId: CombatantId?): (boolean, string?)
	local env = self._env
	if not env.AllowsRespawnPlans() then
		return false, Reason.PlansDisabled
	end
	if kind ~= "Combatant" or targetId == nil then
		return false, Reason.PlanNeedsTeammate -- a respawn lands on the pad anyway
	end
	if env.IsControlsLocked() then
		return false, Reason.ControlsLocked
	end
	local reason = self:CheckTeammate(id, targetId, true)
	if reason ~= nil then
		return false, reason
	end
	self._plans[id] = { Id = id, TargetId = targetId, PlannedAt = env.Now(), RespawnedAt = nil }
	return true, Reason.Planned
end

function SuperJumpModel._targetPoint(self: Model, session: Session): Vector3?
	if session.TargetKind == "Spawn" then
		return self._env.GetSpawnPoint(session.Id)
	end
	local targetId = session.TargetId
	return if targetId ~= nil then self._env.GetFeet(targetId) else nil
end

function SuperJumpModel._startCharge(self: Model, id: CombatantId, kind: TargetKind, targetId: CombatantId?): (boolean, string?)
	local env = self._env
	-- (audit 2026-11-13, Lows: server_match#29) S2: the movement checks run now, before the charge: a teleport made just
	-- before is pulled back, and the charge holds the body where they left it
	local checkNow = env.CheckNow
	if checkNow ~= nil then
		checkNow(id)
	end
	local feet = env.GetFeet(id)
	if feet == nil then
		return false, Reason.NoCharacter
	end
	local now = env.Now()
	local session: Session = {
		Id = id,
		Phase = "Charge",
		TargetKind = kind,
		TargetId = targetId,
		ReturnState = env.GetState(id),
		ChargeStart = now,
		Hold = feet,
		Yaw = env.GetYaw(id) or 0,
		Flight = nil,
		LaunchTime = 0,
	}
	self._sessions[id] = session
	self._plans[id] = nil
	if not env.SetState(id, STATE.SuperJumpCharge, "SuperJumpCharge") then
		if self._sessions[id] == session then
			self._sessions[id] = nil
		end
		return false, Reason.State
	end
	if self._sessions[id] ~= session then
		return false, Reason.State -- ended by a StateChanged listener inside SetState
	end
	if not env.BeginScripted(id) then
		self:_cancel(session, Reason.NoCharacter, false)
		return false, Reason.NoCharacter
	end
	env.Pose(id, feet, Vector3.zero, session.Yaw, true)
	env.ResetWeapon(id)
	self:_emit({
		CombatantId = id,
		Phase = "Charge",
		From = feet,
		To = self:_targetPoint(session) or feet,
		StartTime = now,
		LandTime = nil,
		TargetCombatantId = targetId, -- (Chat 28) the charge marker follows a moving teammate
	})
	return true, nil
end

--[[
	Server entry point for remotes AND bots. Returns (true, nil) when a charge started, (true,
	"Planned") when a splatted combatant's respawn plan was stored, (false, reason) otherwise.
]]
function SuperJumpModel.Submit(self: Model, id: CombatantId, request: any): (boolean, string?)
	local parsedKind, targetId = parseRequest(request)
	if parsedKind == nil then
		return false, Reason.BadRequest
	end
	local kind: TargetKind = if parsedKind == "Combatant" then "Combatant" else "Spawn"
	local env = self._env
	if env.GetCombatant(id) == nil then
		return false, Reason.UnknownCombatant
	end
	if self._sessions[id] == nil and not CharacterState.GetInfo(env.GetState(id)).Alive then
		return self:_plan(id, kind, targetId)
	end
	local reason = self:CheckJumper(id)
	if reason == nil then
		if kind == "Combatant" then
			reason = self:CheckTeammate(id, targetId :: CombatantId)
		elseif env.GetSpawnPoint(id) == nil then
			reason = Reason.NoSpawn
		end
	end
	if reason ~= nil then
		return false, reason
	end
	return self:_startCharge(id, kind, targetId)
end

--[[
	RequestCancelSuperJump: INKWAVE has no input cancel (PlayerConfig.SuperJump.AllowPlayerCancel =
	false refuses it); when allowed, only a charging jump can be cancelled.
]]
function SuperJumpModel.PlayerCancel(self: Model, id: CombatantId): (boolean, string?)
	if not CONFIG.AllowPlayerCancel then
		return false, Reason.CancelNotAllowed
	end
	local session = self._sessions[id]
	if session == nil or session.Phase ~= "Charge" then
		return false, Reason.NotCharging
	end
	self:_cancel(session, Reason.PlayerCancel, false)
	return true, nil
end

--------------------------------------------------------------------------------------------------
-- Session steps
--------------------------------------------------------------------------------------------------

function SuperJumpModel._teammateLanding(self: Model, jumperFeet: Vector3, targetFeet: Vector3): Vector3
	local env = self._env
	local approach = SuperJumpMath.TeammateApproach(jumperFeet, targetFeet)
	local origin, length = SuperJumpMath.LandingProbe(approach)
	local hit = env.ProbeGround(origin, length)
	local clear = false
	if hit ~= nil then
		local center, radius = SuperJumpMath.ClearanceSphere(hit.Position)
		clear = env.IsSpotClear(center, radius)
	end
	return SuperJumpMath.ChooseTeammateLanding(targetFeet, hit, clear)
end

function SuperJumpModel._launch(self: Model, session: Session, now: number)
	local env = self._env
	local id = session.Id
	local to: Vector3? = nil
	if session.TargetKind == "Combatant" then
		local targetId = session.TargetId :: CombatantId
		local alive = env.GetCombatant(targetId) ~= nil and CharacterState.GetInfo(env.GetState(targetId)).Alive
		local targetFeet = if alive then env.GetFeet(targetId) else nil
		if targetFeet == nil then
			self:_cancel(session, Reason.TargetLost, false) -- INKWAVE: a teammate who died cancels the jump
			return
		end
		if not isTrusted(env, targetId) then
			-- (Chat 28, security J1) never fly to a position MovementValidationService does not trust
			self:_cancel(session, Reason.TargetUntrusted, false)
			return
		end
		to = self:_teammateLanding(session.Hold, targetFeet)
		-- (2026-10-11, base forcefields) never land inside another team's base zone
		local fenced = env.IsFenced
		if fenced ~= nil and fenced(id, to :: Vector3) then
			to = targetFeet
			if fenced(id, targetFeet) then
				self:_cancel(session, Reason.TargetFenced, false)
				return
			end
		end
	else
		to = env.GetSpawnPoint(id)
		if to == nil then
			self:_cancel(session, Reason.NoSpawn, false)
			return
		end
	end
	local flight = SuperJumpMath.PlanFlight(session.Hold, to :: Vector3)
	session.Phase = "Travel"
	session.Flight = flight
	session.LaunchTime = now
	session.Yaw = SuperJumpMath.FacingYaw(flight.From, flight.To, session.Yaw)
	if not env.SetState(id, STATE.SuperJumpTravel, "SuperJumpLaunch") then
		if self._sessions[id] == session then
			self:_cancel(session, Reason.State, false)
		end
		return
	end
	if self._sessions[id] ~= session then
		return
	end
	env.AddModifier(id, INVULNERABLE, SuperJumpMath.InvulnerableTime(flight.Duration))
	env.Pose(id, flight.From, Vector3.zero, session.Yaw, false)
	self:_emit({
		CombatantId = id,
		Phase = "Launch",
		From = flight.From,
		To = flight.To,
		StartTime = now,
		LandTime = now + flight.Duration,
		TargetCombatantId = session.TargetId,
	})
end

function SuperJumpModel._land(self: Model, session: Session, now: number)
	local env = self._env
	local id = session.Id
	local flight = session.Flight :: Flight
	self._sessions[id] = nil
	self._lastLanded[id] = now -- (audit 2026-11-13, round 5: server_match#30)
	env.EndScripted(id, flight.To, SuperJumpMath.LandingVelocity(), session.Yaw)
	env.SetState(id, STATE.KidAir, "SuperJumpLanded")
	env.GrantGrace(id, CONFIG.LandingGrace)
	env.Paint(id, SuperJumpMath.LandingSplatCenter(flight.To), CONFIG.LandingSplatRadius)
	self:_emit({
		CombatantId = id,
		Phase = "Land",
		From = flight.From,
		To = flight.To,
		StartTime = session.LaunchTime,
		LandTime = now,
	})
	self._signals.Landed:Fire(id, flight.To)
end

--[[
	Ends a session early. `external` = the state already changed under us (death, respawn): it is left
	alone; otherwise a charge returns to the state it started from and a flight drops as KidAir.
]]
function SuperJumpModel._cancel(self: Model, session: Session, reason: string, external: boolean)
	local id = session.Id
	if self._sessions[id] ~= session then
		return
	end
	self._sessions[id] = nil
	local env = self._env
	local now = env.Now()
	local feet = env.GetFeet(id)
	local velocity = Vector3.zero
	local flight = session.Flight
	if session.Phase == "Travel" and flight ~= nil then
		velocity = SuperJumpMath.VelocityAt(flight, SuperJumpMath.Progress(now - session.LaunchTime, flight.Duration), POSE_DT)
		env.RemoveModifier(id, INVULNERABLE)
	end
	env.EndScripted(id, nil, velocity, nil)
	if not external then
		local state = env.GetState(id)
		if state == STATE.SuperJumpCharge then
			local back = if FREE_LOCOMOTION[session.ReturnState] then session.ReturnState else STATE.KidAir
			if not env.SetState(id, back, "SuperJumpCancelled") then
				env.SetState(id, STATE.KidAir, "SuperJumpCancelled")
			end
			env.GrantGrace(id, CONFIG.LandingGrace)
		elseif state == STATE.SuperJumpTravel then
			env.SetState(id, STATE.KidAir, "SuperJumpCancelled")
			env.GrantGrace(id, CONFIG.LandingGrace)
		end
	end
	self:_emit({
		CombatantId = id,
		Phase = "Cancel",
		From = feet,
		To = nil,
		StartTime = now,
		LandTime = nil,
		Reason = reason, -- (Chat 28)
	})
end

function SuperJumpModel._dropPlan(self: Model, id: CombatantId, reason: string?)
	if self._plans[id] ~= nil then
		self._plans[id] = nil
		self:NotifyRefused(id, reason)
	end
end

function SuperJumpModel._stepPlans(self: Model, now: number)
	local ids: { CombatantId } = {}
	for id in self._plans do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local plan = self._plans[id]
		if plan == nil then
			continue
		end
		local respawnedAt = plan.RespawnedAt
		if respawnedAt == nil then
			-- Still splatted: the plan dies with its target (INKWAVE HEAD: cancelled with a note).
			local reason = self:CheckTeammate(id, plan.TargetId, true)
			if reason ~= nil then
				self:_dropPlan(id, Reason.PlanTargetLost)
			end
			continue
		end
		local targetReason = self:CheckTeammate(id, plan.TargetId)
		-- a target mid-jump or momentarily untrusted (Chat 28) is waited for, within the window
		local waiting = targetReason == Reason.TargetJumping or targetReason == Reason.TargetUntrusted
		if targetReason ~= nil and not waiting then
			self:_dropPlan(id, Reason.PlanTargetLost)
		elseif targetReason == nil and self:CheckJumper(id) == nil then
			self._plans[id] = nil
			local ok, refused = self:_startCharge(id, "Combatant", plan.TargetId)
			if not ok then
				self:NotifyRefused(id, refused)
			end
		elseif now - respawnedAt > CONFIG.RespawnPlanWindow then
			self:_dropPlan(id, Reason.PlanExpired)
		end
	end
end

--[[
	Advances every session (charge hold, launch, flight poses, landing) and every respawn plan.
	Called once per server frame.
]]
function SuperJumpModel.Step(self: Model)
	local env = self._env
	local now = env.Now()
	local last = self._lastStep
	local dt = if last ~= nil then math.max(now - last, 0) else POSE_DT
	self._lastStep = now

	local ids: { CombatantId } = {}
	for id in self._sessions do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local session = self._sessions[id]
		if session == nil then
			continue
		end
		if session.Phase == "Charge" then
			if now - session.ChargeStart >= CONFIG.ChargeTime then
				self:_launch(session, now)
			else
				env.Pose(id, session.Hold, Vector3.zero, session.Yaw, true)
			end
		else
			local flight = session.Flight :: Flight
			local k = SuperJumpMath.Progress(now - session.LaunchTime, flight.Duration)
			if k >= 1 then
				self:_land(session, now)
			else
				local feet = SuperJumpMath.PositionAt(flight, k)
				local velocity = SuperJumpMath.VelocityAt(flight, k, math.max(dt, POSE_DT))
				env.Pose(id, feet, velocity, session.Yaw, false)
			end
		end
	end
	self:_stepPlans(now)
end

--------------------------------------------------------------------------------------------------
-- Outside events
--------------------------------------------------------------------------------------------------

-- Cancels `id`'s jump and plan (server API: specials, match flow, tests).
function SuperJumpModel.Cancel(self: Model, id: CombatantId, reason: string)
	local session = self._sessions[id]
	if session ~= nil then
		self:_cancel(session, reason, false)
	end
	self:_dropPlan(id, reason)
end

-- Cancels every jump and plan (the match phase locked controls).
function SuperJumpModel.CancelAll(self: Model, reason: string)
	local ids: { CombatantId } = {}
	for id in self._sessions do
		table.insert(ids, id)
	end
	for id in self._plans do
		if self._sessions[id] == nil then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	for _, id in ids do
		self:Cancel(id, reason)
	end
end

-- CharacterService.StateChanged: any state the model did not set ends the jump (Q6: death cancels).
function SuperJumpModel.OnStateChanged(self: Model, id: CombatantId, newState: StateId)
	local session = self._sessions[id]
	if session == nil then
		return
	end
	local expected = if session.Phase == "Charge" then STATE.SuperJumpCharge else STATE.SuperJumpTravel
	if newState == expected then
		return
	end
	local reason = if CharacterState.GetInfo(newState).Alive then Reason.StateChanged else Reason.Died
	self:_cancel(session, reason, true)
	-- (audit 2026-11-13, Lows: server_match#29) a living jumper got its body back mid-jump from outside: the movement
	-- grace every other hand-back gives (landing, cancel); a death needs none
	if reason == Reason.StateChanged then
		self._env.GrantGrace(id, CONFIG.LandingGrace)
	end
end

-- CharacterService.CharacterRemoving: the body is going away.
function SuperJumpModel.OnCharacterRemoving(self: Model, id: CombatantId)
	local session = self._sessions[id]
	if session ~= nil then
		self:_cancel(session, Reason.CharacterRemoved, false)
	end
end

-- CharacterService.CombatantRemoving: its jump and plan end; plans that target it are dropped.
function SuperJumpModel.OnCombatantRemoving(self: Model, id: CombatantId)
	local session = self._sessions[id]
	if session ~= nil then
		self:_cancel(session, Reason.Removed, true)
	end
	self._plans[id] = nil
	self._lastLanded[id] = nil -- (audit 2026-11-13, round 5: server_match#30)
	local planners: { CombatantId } = {}
	for planner, plan in self._plans do
		if plan.TargetId == id then
			table.insert(planners, planner)
		end
	end
	table.sort(planners)
	for _, planner in planners do
		self:_dropPlan(planner, Reason.PlanTargetLost)
	end
end

-- RespawnService.Respawned: a stored plan may now launch.
function SuperJumpModel.OnRespawned(self: Model, id: CombatantId)
	local plan = self._plans[id]
	if plan ~= nil then
		plan.RespawnedAt = self._env.Now()
	end
end

return SuperJumpModel
