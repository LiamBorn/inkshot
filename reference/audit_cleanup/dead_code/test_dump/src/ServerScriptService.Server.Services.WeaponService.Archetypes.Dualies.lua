--!strict
--[[
	Dualies behaviour (server) — Twinfin Dualies. No weapon uses it since 2026-10-03 (see the client
	archetype). INKWAVE_Weapons.md §B.5.

	Shots: the same bloom function the client predicts with (Spread, from accepted shot times), the
	turret lock (a shot whose ClientTime lies in [rollEnd, lockUntil) gets LockSpread and owes only
	LockInterval before the next one — FireInterval returns the spacing the previous shot owes), one
	Shooter-family round per shot (30 flat damage, impact + trail paint) from the claimed hand's muzzle
	(validated by WeaponService like any muzzle). Variant "L"/"R" is echoed in ShotFired.
	Validate: no shot whose ClientTime falls inside a roll ("Rolling"); a malformed Variant is reported.
	Dodge roll (SubmitDodgeRoll): kid locomotion state (CharacterState transition to DodgeRoll), not
	already rolling, match controls free, rolls left (refilled once the trigger is released and the
	lock is over), firing (trigger held per the action stream, or an accepted shot within
	FiringLinger), a horizontal direction >= RollMinMoveInput, RollInkCost ink -> the server-owned
	DodgeRoll state. The roll window is [ClientTime, ClientTime + RollDuration]; the state is cleared up
	to RollStateLead early (the one-way latency) so the client may fire its lock shots on time. While the
	roll lasts on the server the ground under the character is painted every RollPaintEvery.
	Busy (kid refill blocked) while rolling or locked.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local DualiesRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.DualiesRules)
local WeaponTypes = require(script.Parent.Parent.WeaponTypes)
local ServerKit = require(script.Parent.Common.ServerKit)

type ServerContext = WeaponTypes.ServerContext
type Runtime = WeaponTypes.Runtime
type WeaponDefinition = WeaponTypes.WeaponDefinition

type DualiesState = {
	BloomAfter: number,
	LastShotTime: number?,
	NextInterval: number,
	Hand: DualiesRules.Hand?,
	TriggerHeld: boolean,
	RollStart: number,
	RollEnd: number,
	LockUntil: number,
	RollClearAt: number,
	RollPaintUntil: number,
	NextPaint: number,
	RollsLeft: number,
	InRollState: boolean,
	Busy: boolean,
}

local Id = CharacterState.Id
local FIRING_LINGER = WeaponData.Framework.FiringLinger

local function stateOf(runtime: Runtime): DualiesState
	return runtime.ArchetypeState :: any
end

-- Ends the server DodgeRoll state once its clear time has passed.
local function finishRoll(context: ServerContext, runtime: Runtime, time: number)
	local state = stateOf(runtime)
	if not state.InRollState or time < state.RollClearAt then
		return
	end
	state.InRollState = false
	if context.GetState(runtime.CombatantId) == Id.DodgeRoll then
		context.SetState(runtime.CombatantId, Id.KidGround, "DodgeRollEnd")
	end
end

local function controlsLocked(): boolean
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	return MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil)
end

local Dualies: WeaponTypes.Behaviour = {
	Archetype = "Dualies",

	NewState = function(definition: WeaponDefinition): { [string]: any }
		return {
			BloomAfter = 0,
			LastShotTime = nil,
			NextInterval = definition.FireInterval,
			Hand = nil,
			TriggerHeld = false,
			RollStart = -math.huge,
			RollEnd = -math.huge,
			LockUntil = -math.huge,
			RollClearAt = -math.huge,
			RollPaintUntil = -math.huge,
			NextPaint = 0,
			RollsLeft = DualiesRules.Params(definition).MaxRolls,
			InRollState = false,
			Busy = false,
		}
	end,

	OnAction = function(_context: ServerContext, runtime: Runtime, request): (boolean, string?)
		local state = stateOf(runtime)
		if request.Action == "BeginPrimary" then
			state.TriggerHeld = true
		elseif request.Action == "EndPrimary" then
			state.TriggerHeld = false
		end
		return true, nil
	end,

	FireInterval = function(_definition: WeaponDefinition, _request, runtime: Runtime): number
		return stateOf(runtime).NextInterval
	end,

	Validate = function(context: ServerContext, runtime: Runtime, request, time: number): (boolean, string?, string?)
		finishRoll(context, runtime, time)
		if request.Variant ~= nil and DualiesRules.HandOf(request.Variant) == nil then
			return false, "Variant", "Weapon.Malformed"
		end
		local state = stateOf(runtime)
		local tolerance = DualiesRules.Params(runtime.Definition :: WeaponDefinition).RollTimeTolerance
		if request.ClientTime > state.RollStart + tolerance and request.ClientTime < state.RollEnd - tolerance then
			return false, "Rolling", nil
		end
		return true, nil, nil
	end,

	Resolve = function(context: ServerContext, shot: WeaponTypes.ValidatedShot): WeaponTypes.ResolvedShot?
		local definition = shot.Definition
		local spreadParams = definition.Spread
		if definition.Projectile == nil or spreadParams == nil then
			return nil
		end
		local state = stateOf(shot.Runtime)
		local last = state.LastShotTime
		local bloom = if last ~= nil
			then Spread.BloomBeforeShot(state.BloomAfter, shot.ClientTime - last, state.NextInterval, spreadParams.BloomRecoveryTime)
			else 0
		local locked = shot.ClientTime >= state.RollEnd and shot.ClientTime < state.LockUntil
		local cone = DualiesRules.Cone(definition, shot.Grounded, bloom, locked)
		state.BloomAfter = Spread.BloomAfterShot(bloom, spreadParams.BloomPerShot)
		state.LastShotTime = shot.ClientTime
		state.NextInterval = DualiesRules.Spacing(definition, locked)
		local hand = DualiesRules.HandOf(shot.Request.Variant) or DualiesRules.NextHand(state.Hand)
		state.Hand = hand

		local direction = Spread.Deviate(shot.Direction, cone, Random.new(shot.Seed))
		context.Projectiles:Spawn(ServerKit.RoundSpec(shot, direction))
		return { Direction = direction, Seed = shot.Seed, Variant = hand }
	end,

	OnDodgeRoll = function(context: ServerContext, runtime: Runtime, request): (boolean, string?)
		local definition = runtime.Definition :: WeaponDefinition
		local params = DualiesRules.Params(definition)
		local state = stateOf(runtime)
		local id = runtime.CombatantId
		local now = context.Now()
		finishRoll(context, runtime, now)
		if controlsLocked() then
			return false, "ControlsLocked"
		end
		local clientTime = request.ClientTime
		if clientTime < state.RollEnd - params.RollTimeTolerance then
			return false, "Rolling"
		end
		local stateId = context.GetState(id)
		if not CharacterState.CanTransition(stateId, Id.DodgeRoll) or context.GetRootPart(id) == nil then
			return false, "CannotRoll"
		end
		if not state.TriggerHeld and clientTime >= state.LockUntil then
			state.RollsLeft = params.MaxRolls
		end
		if state.RollsLeft <= 0 then
			return false, "NoRolls"
		end
		local last = state.LastShotTime
		local firing = state.TriggerHeld or (last ~= nil and clientTime - last <= FIRING_LINGER + params.RollTimeTolerance)
		if not firing then
			return false, "NotFiring"
		end
		local direction = DualiesRules.RollDirection(request.Direction, definition)
		if direction == nil then
			return false, "Direction"
		end
		-- Chat 24B (W8): the ink is spent only once the roll state is taken (a refused SetState spent it).
		if context.GetInk(id) < params.RollInkCost then
			return false, "NoInk"
		end
		if not context.SetState(id, Id.DodgeRoll, "DodgeRoll") then
			return false, "CannotRoll"
		end
		context.ConsumeInk(id, params.RollInkCost)
		local oneWay = math.clamp(now - clientTime, 0, params.RollStateLead)
		state.RollsLeft -= 1
		state.RollStart = clientTime
		state.RollEnd, state.LockUntil = DualiesRules.RollTimes(clientTime, definition)
		state.RollClearAt = math.max(now, state.RollEnd - oneWay)
		-- The replicated roll reaches the server about one latency after it started on the client.
		state.RollPaintUntil = now + params.RollDuration
		state.NextPaint = now
		state.InRollState = true
		state.Busy = true
		return true, nil
	end,

	Step = function(context: ServerContext, runtime: Runtime, _dt: number)
		local state = stateOf(runtime)
		local definition = runtime.Definition
		if definition == nil then
			return
		end
		local params = DualiesRules.Params(definition)
		local id = runtime.CombatantId
		local now = context.Now()
		if not ServerKit.IsAlive(context, id) then
			-- Death loses the roll, the lock and the chain (INKWAVE resets the runner).
			state.InRollState = false
			state.RollEnd = -math.huge
			state.LockUntil = -math.huge
			state.RollPaintUntil = -math.huge
			state.RollsLeft = params.MaxRolls
			state.TriggerHeld = false
			state.Busy = false
			return
		end
		finishRoll(context, runtime, now)
		state.Busy = now < math.max(state.LockUntil, state.RollPaintUntil)
		if now >= state.RollPaintUntil or now < state.NextPaint then
			return
		end
		state.NextPaint = now + params.RollPaintEvery
		local root = context.GetRootPart(id)
		local owner = context.GetPaintOwnerId(id)
		if root == nil or owner <= 0 then
			return
		end
		local feet = ShotMath.GetFeet(root.Position)
		if context.Cast(feet + Vector3.new(0, 0.5, 0), Vector3.new(0, -(params.RollGroundProbe + 0.5), 0)) == nil then
			return -- airborne: the roll only smears ink on the ground
		end
		context.Paint(
			{ OwnerId = owner, CombatantId = id, Kind = "Trail" },
			{ Position = feet + Vector3.new(0, params.RollPaintHeight, 0), Radius = params.RollPaintRadius }
		)
	end,

	IsBusy = function(runtime: Runtime): boolean
		return stateOf(runtime).Busy
	end,
}

return table.freeze(Dualies)
