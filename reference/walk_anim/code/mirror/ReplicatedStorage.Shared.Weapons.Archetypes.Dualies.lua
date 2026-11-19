--!strict
--[[
	Dualies archetype (client) — Twinfin Dualies: alternating pistols, dodge roll, turret lock.
	No weapon uses it since 2026-10-03 (the Twinfin Dualies became the Ink Burst Rifle, a Shooter);
	kept for future dualies. Specs drive it with Tests/Weapons/Archetypes/Support/ArchetypeFixtures.
	INKWAVE_Weapons.md §B.5 (weapons.js:254-315, actor.js:278).

	Firing: Common/AutoFire at FireInterval (0.083 s); the hands alternate (left first, Variant "L"/"R"),
	each from its own muzzle (the left one mirrors the gameplay muzzle); bloom +0.25 per shot, cone
	ground 6.5 / air 12 degrees x lerp(0.5, 1, bloom) (Shared/Weapons/Spread, same as the server).
	Dodge roll: a jump press while grounded, firing (trigger held or a shot within FiringLinger), with a
	move input >= RollMinMoveInput, rolls left and RollInkCost ink -> MovementController:StartDodgeRoll
	(RollDistance in RollDuration, INKWAVE's 1 - u^2 profile) instead of the jump + RequestDodgeRoll.
	No shots during the roll (the control lock also swallows the jump); then a planted turret lock for
	LockTime: move speed 0, LockInterval (0.07 s) and LockSpread (2.2 degrees). Two rolls per chain; the
	chain refills once the trigger is released and the lock is over. Busy (squid blocked) while rolling
	or locked. Actions stream (Begin/EndPrimary) so the server knows the trigger for the roll rules.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local AutoFire = require(script.Parent.Common.AutoFire)
local DualiesRules = require(script.Parent.Common.DualiesRules)
local Rounds = require(script.Parent.Common.Rounds)

type ShotSpec = Combat.ShotSpec
type Weapon = WeaponClient.Weapon
type WeaponDefinition = WeaponData.WeaponDefinition

type DualiesState = {
	Fire: AutoFire.State,
	BloomAfter: number,
	Hand: DualiesRules.Hand?,
	RollStart: number,
	RollEnd: number,
	LockUntil: number,
	RollsLeft: number,
}

local ROUND_KIND = "Dualies"

local Dualies = {
	Archetype = "Dualies" :: Combat.ArchetypeId,
}

local function stateOf(weapon: Weapon): DualiesState
	return weapon.State :: any
end

local function spreadOf(definition: WeaponDefinition): Spread.Params
	return assert(definition.Spread, "Dualies: Spread block required")
end

local function reset(weapon: Weapon)
	local definition = weapon.Definition
	local state = weapon.State :: any
	state.Fire = AutoFire.newState(definition.FireInterval)
	state.BloomAfter = 0
	state.Hand = nil
	state.RollStart = -math.huge
	state.RollEnd = -math.huge
	state.LockUntil = -math.huge
	state.RollsLeft = DualiesRules.Params(definition).MaxRolls
end

local function bloomAt(weapon: Weapon, time: number): number
	local state = stateOf(weapon)
	local last = state.Fire.LastShotTime
	if last == nil then
		return 0
	end
	return Spread.BloomBeforeShot(state.BloomAfter, time - last, state.Fire.NextInterval, spreadOf(weapon.Definition).BloomRecoveryTime)
end

local function isRolling(weapon: Weapon): boolean
	return weapon.Context.Now() < stateOf(weapon).RollEnd
end

local function isLocked(weapon: Weapon): boolean
	local now = weapon.Context.Now()
	local state = stateOf(weapon)
	return now >= state.RollEnd and now < state.LockUntil
end

local function step(weapon: Weapon, dt: number, out: { ShotSpec })
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local params = DualiesRules.Params(definition)
	local now = weapon.Context.Now()
	if now < state.RollEnd then
		-- No shots mid-roll; "firing" stays on so a second roll can chain.
		AutoFire.Step(weapon, state.Fire, dt, false, function()
			return "Stop"
		end)
		weapon:MarkFiring()
		return
	end
	if not weapon:IsPrimaryDown() and now >= state.LockUntil then
		state.RollsLeft = params.MaxRolls
	end
	local active = weapon:IsTriggerActive() and weapon:CanUseWeapon()
	AutoFire.Step(weapon, state.Fire, dt, active, function(shotTime: number)
		local raw = weapon.Context.GetAimSolution()
		if raw == nil then
			return "Stop"
		end
		if not weapon:TrySpendInk(definition.InkCost) then
			return "Empty", definition.FireInterval
		end
		local locked = shotTime >= state.RollEnd and shotTime < state.LockUntil
		local bloom = bloomAt(weapon, shotTime)
		local cone = DualiesRules.Cone(definition, weapon:IsGrounded(), bloom, locked)
		state.BloomAfter = Spread.BloomAfterShot(bloom, spreadOf(definition).BloomPerShot)
		local hand = DualiesRules.NextHand(state.Hand)
		state.Hand = hand
		local solution = DualiesRules.HandSolution(raw, hand, definition)
		table.insert(out, weapon:FireShot(solution, shotTime, cone, nil, hand))
		return "Shot", DualiesRules.Spacing(definition, locked)
	end, state.RollEnd) -- the first shot after a roll is a lock shot, never backdated into the roll
end

-- A jump press: dodge-roll instead of jumping when every INKWAVE condition holds (weapons.js:288-305).
local function onJumpPressed(weapon: Weapon): boolean
	local state = stateOf(weapon)
	local definition = weapon.Definition
	local params = DualiesRules.Params(definition)
	local context = weapon.Context
	local now = context.Now()
	local getMove = context.GetMoveInput
	local startRoll = context.StartDodgeRoll
	if getMove == nil or startRoll == nil or now < state.RollEnd then
		return false
	end
	if not weapon:CanUseWeapon() or not weapon:IsGrounded() then
		return false
	end
	if not (weapon:IsPrimaryDown() or weapon:IsFiringRecently()) then
		return false
	end
	local move = getMove()
	local direction = DualiesRules.RollDirection(move, definition)
	if direction == nil then
		return false
	end
	if not weapon:IsPrimaryDown() and now >= state.LockUntil then
		state.RollsLeft = params.MaxRolls
	end
	if state.RollsLeft <= 0 then
		return false
	end
	if context.GetInk() < params.RollInkCost then
		weapon:EmptyClick()
		return false
	end
	if not startRoll(direction, params.RollDistance, params.RollDuration) then
		return false
	end
	weapon:TrySpendInk(params.RollInkCost)
	state.RollsLeft -= 1
	state.RollStart = now
	state.RollEnd, state.LockUntil = DualiesRules.RollTimes(now, definition)
	weapon:MarkFiring()
	weapon:QueueDodgeRoll(Vector3.new(move.X, 0, move.Z))
	weapon:PlayCue("DodgeRoll")
	return true
end

local function getSpread(weapon: Weapon): number
	return DualiesRules.Cone(weapon.Definition, weapon:IsGrounded(), bloomAt(weapon, weapon.Context.Now()), isLocked(weapon))
end

local function getMoveSpeed(weapon: Weapon): number?
	if isRolling(weapon) then
		return weapon.Definition.MoveSpeedFiring -- the roll owns the velocity anyway
	end
	if isLocked(weapon) then
		return DualiesRules.Params(weapon.Definition).LockMoveSpeed -- planted turret
	end
	if weapon:IsFiringRecently() then
		return weapon.Definition.MoveSpeedFiring
	end
	return nil
end

local function isBusy(weapon: Weapon): boolean
	return weapon.Context.Now() < stateOf(weapon).LockUntil
end

local HOOKS: WeaponClient.Hooks = {
	Step = step,
	Reset = reset,
	GetSpread = getSpread,
	GetMoveSpeed = getMoveSpeed,
	IsBusy = isBusy,
	IsAimHeld = isBusy,
	IsMovementLocked = isRolling,
	OnJumpPressed = onJumpPressed,
	RenderShot = function(weapon: Weapon, shot: ShotSpec)
		Rounds.RenderPredicted(weapon, shot, ROUND_KIND)
	end,
	SendsActions = true,
}

function Dualies.new(definition: WeaponDefinition, context: WeaponClient.Context): Weapon
	if definition.Projectile == nil or definition.Spread == nil or definition.Dualies == nil then
		error(string.format("Dualies.new: weapon %s needs Projectile, Spread and Dualies blocks", definition.Id), 2)
	end
	return WeaponClient.new(definition, context, HOOKS)
end

-- Test/diagnostic view of the archetype state.
function Dualies.Inspect(weapon: Weapon): { [string]: any }
	local state = stateOf(weapon)
	return {
		Hand = state.Hand,
		RollsLeft = state.RollsLeft,
		Rolling = isRolling(weapon),
		Locked = isLocked(weapon),
		RollEnd = state.RollEnd,
		LockUntil = state.LockUntil,
		Bloom = bloomAt(weapon, weapon.Context.Now()),
	}
end

function Dualies.RenderRemoteShot(
	renderer: WeaponClient.Renderer,
	definition: WeaponDefinition,
	shot: Net.ShotFired,
	color: Color3,
	age: number
)
	Rounds.RenderRemote(renderer, definition, shot, color, age, ROUND_KIND)
end

return table.freeze(Dualies)
