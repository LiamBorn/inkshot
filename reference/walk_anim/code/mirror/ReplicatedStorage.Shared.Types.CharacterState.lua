--!strict
--[[
	CharacterState — the single character state machine used by every system.

	Owner: Chat 00 (frozen contract). Readers: MovementController (client prediction),
	CharacterService (server authority), bots, animation, HUD, security.

	Rules
	  * Exactly ONE state is active per combatant. Never add parallel booleans such as
	    isSwimming / isRolling / isDead: add or reuse a state instead (via the integrator).
	  * Orthogonal, timed effects (spawn protection, armour, ink lock) are Modifiers, not states.
	  * Structural legality lives here (CanTransition). Physical plausibility (is there friendly ink
	    under the squid? is that wall painted?) is validated by the owning services.

	Mapping to the design brief's state list: "EnemyInk" is split by form into KidEnemyInk and
	SquidEnemyInk, and SquidAir covers squid jumps/falls, so a state always states both the form and
	the locomotion. The brief's "SpawnProtected" is the `SpawnProtected` Modifier because it overlaps
	normal movement.

	AdminLocked (admin panel 2026-10-08, added by the integrator; reference/admin_panel/CONTRACT.md §6): the
	admin freeze. A server-owned kid hold (Locked profile: the client driver goes passive and movement
	validation exempts it) with no actions at all, entered from free locomotion or a roll and left only by
	the server (to KidGround / KidAir) or by death / despawn. Unlike SpecialLocked it has no special pose and
	keeps the normal kid ink refill. Ids 0-14 are unchanged.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type StateId = number

export type StateName =
	"None"
	| "KidGround"
	| "KidAir"
	| "KidEnemyInk"
	| "SquidDry"
	| "SquidSwimming"
	| "SquidWallSwimming"
	| "SquidAir"
	| "SquidEnemyInk"
	| "DodgeRoll"
	| "SuperJumpCharge"
	| "SuperJumpTravel"
	| "SpecialLocked"
	| "Dead"
	| "Respawning"
	| "AdminLocked"

export type Form = "None" | "Kid" | "Squid"

-- Which movement tuning block (Config/PlayerConfig.Movement) applies in a state.
export type SpeedProfile = "None" | "Run" | "Air" | "EnemyInk" | "DrySquid" | "Swim" | "WallSwim" | "Roll" | "Locked"

export type StateInfo = {
	Id: StateId,
	Name: StateName,
	Form: Form,
	Alive: boolean,
	Grounded: boolean, -- standing on a floor-like surface (not wall, not air)
	Submerged: boolean, -- hidden inside friendly ink
	CanFire: boolean,
	CanThrowBomb: boolean,
	CanUseSpecial: boolean,
	CanSuperJump: boolean, -- may START a Super Jump from this state
	RefillsInkFast: boolean, -- swim-rate ink refill
	ClientRequestable: boolean, -- a client may predict/request entering this state
	Speed: SpeedProfile,
}

export type ModifierName = "SpawnProtected" | "Invulnerable" | "Armored" | "InkRefillLocked"

local Id = {
	None = 0,
	KidGround = 1,
	KidAir = 2,
	KidEnemyInk = 3,
	SquidDry = 4,
	SquidSwimming = 5,
	SquidWallSwimming = 6,
	SquidAir = 7,
	SquidEnemyInk = 8,
	DodgeRoll = 9,
	SuperJumpCharge = 10,
	SuperJumpTravel = 11,
	SpecialLocked = 12,
	Dead = 13,
	Respawning = 14,
	AdminLocked = 15, -- (admin panel 2026-10-08) the admin freeze
}

local MAX_ID = 15

local function info(
	name: StateName,
	form: Form,
	speed: SpeedProfile,
	flags: {
		Alive: boolean?,
		Grounded: boolean?,
		Submerged: boolean?,
		CanFire: boolean?,
		CanThrowBomb: boolean?,
		CanUseSpecial: boolean?,
		CanSuperJump: boolean?,
		RefillsInkFast: boolean?,
		ClientRequestable: boolean?,
	}
): StateInfo
	return {
		Id = (Id :: any)[name],
		Name = name,
		Form = form,
		Alive = flags.Alive == true,
		Grounded = flags.Grounded == true,
		Submerged = flags.Submerged == true,
		CanFire = flags.CanFire == true,
		CanThrowBomb = flags.CanThrowBomb == true,
		CanUseSpecial = flags.CanUseSpecial == true,
		CanSuperJump = flags.CanSuperJump == true,
		RefillsInkFast = flags.RefillsInkFast == true,
		ClientRequestable = flags.ClientRequestable == true,
		Speed = speed,
	}
end

-- stylua: ignore
local INFO: { [StateId]: StateInfo } = {
	[Id.None] = info("None", "None", "None", {}),
	[Id.KidGround] = info("KidGround", "Kid", "Run", {
		Alive = true, Grounded = true, CanFire = true, CanThrowBomb = true, CanUseSpecial = true,
		CanSuperJump = true, ClientRequestable = true }),
	[Id.KidAir] = info("KidAir", "Kid", "Air", {
		Alive = true, CanFire = true, CanThrowBomb = true, CanUseSpecial = true, ClientRequestable = true }),
	[Id.KidEnemyInk] = info("KidEnemyInk", "Kid", "EnemyInk", {
		Alive = true, Grounded = true, CanFire = true, CanThrowBomb = true, CanUseSpecial = true,
		CanSuperJump = true, ClientRequestable = true }),
	[Id.SquidDry] = info("SquidDry", "Squid", "DrySquid", {
		Alive = true, Grounded = true, CanUseSpecial = true, CanSuperJump = true, ClientRequestable = true }),
	[Id.SquidSwimming] = info("SquidSwimming", "Squid", "Swim", {
		Alive = true, Grounded = true, Submerged = true, CanUseSpecial = true, CanSuperJump = true,
		RefillsInkFast = true, ClientRequestable = true }),
	[Id.SquidWallSwimming] = info("SquidWallSwimming", "Squid", "WallSwim", {
		Alive = true, Submerged = true, CanUseSpecial = true, CanSuperJump = true, RefillsInkFast = true,
		ClientRequestable = true }),
	[Id.SquidAir] = info("SquidAir", "Squid", "Air", {
		Alive = true, CanUseSpecial = true, ClientRequestable = true }),
	[Id.SquidEnemyInk] = info("SquidEnemyInk", "Squid", "EnemyInk", {
		Alive = true, Grounded = true, CanUseSpecial = true, CanSuperJump = true, ClientRequestable = true }),
	[Id.DodgeRoll] = info("DodgeRoll", "Kid", "Roll", { Alive = true }),
	[Id.SuperJumpCharge] = info("SuperJumpCharge", "Squid", "Locked", { Alive = true }),
	[Id.SuperJumpTravel] = info("SuperJumpTravel", "Squid", "Locked", { Alive = true }),
	[Id.SpecialLocked] = info("SpecialLocked", "Kid", "Locked", { Alive = true }),
	[Id.Dead] = info("Dead", "None", "None", {}),
	[Id.Respawning] = info("Respawning", "None", "None", {}),
	[Id.AdminLocked] = info("AdminLocked", "Kid", "Locked", { Alive = true }),
}

-- States a living, freely controlled combatant moves between. Any pair is structurally legal;
-- the owning services decide whether the world allows it (ink, walls, ground).
local FREE_LOCOMOTION = {
	Id.KidGround,
	Id.KidAir,
	Id.KidEnemyInk,
	Id.SquidDry,
	Id.SquidSwimming,
	Id.SquidWallSwimming,
	Id.SquidAir,
	Id.SquidEnemyInk,
}
local KID_LOCOMOTION = { Id.KidGround, Id.KidAir, Id.KidEnemyInk }
local ALIVE_STATES = {
	Id.KidGround,
	Id.KidAir,
	Id.KidEnemyInk,
	Id.SquidDry,
	Id.SquidSwimming,
	Id.SquidWallSwimming,
	Id.SquidAir,
	Id.SquidEnemyInk,
	Id.DodgeRoll,
	Id.SuperJumpCharge,
	Id.SuperJumpTravel,
	Id.SpecialLocked,
	Id.AdminLocked,
}

local transitions: { [StateId]: { [StateId]: boolean } } = {}
for stateId = 0, MAX_ID do
	transitions[stateId] = {}
end

local function allow(fromList: { StateId }, toList: { StateId })
	for _, from in fromList do
		for _, to in toList do
			if from ~= to then
				transitions[from][to] = true
			end
		end
	end
end

allow(FREE_LOCOMOTION, FREE_LOCOMOTION)
allow(KID_LOCOMOTION, { Id.DodgeRoll }) -- dualies roll from kid form only
allow({ Id.DodgeRoll }, KID_LOCOMOTION)
allow(FREE_LOCOMOTION, { Id.SuperJumpCharge })
allow({ Id.SuperJumpCharge }, FREE_LOCOMOTION) -- cancelled before launch
allow({ Id.SuperJumpCharge }, { Id.SuperJumpTravel })
allow({ Id.SuperJumpTravel }, FREE_LOCOMOTION) -- landing
allow(FREE_LOCOMOTION, { Id.SpecialLocked })
allow({ Id.DodgeRoll }, { Id.SpecialLocked })
allow({ Id.SpecialLocked }, FREE_LOCOMOTION)
allow(FREE_LOCOMOTION, { Id.AdminLocked }) -- admin freeze (Super Jumps and specials are cancelled first)
allow({ Id.DodgeRoll }, { Id.AdminLocked })
allow({ Id.AdminLocked }, { Id.KidGround, Id.KidAir }) -- admin unfreeze
allow(ALIVE_STATES, { Id.Dead, Id.None })
allow({ Id.Dead }, { Id.Respawning, Id.None })
allow({ Id.Respawning }, { Id.KidGround, Id.KidAir, Id.None })
allow({ Id.None }, { Id.Respawning, Id.KidGround, Id.KidAir })

local byName: { [string]: StateId } = {}
for stateId, stateInfo in INFO do
	byName[stateInfo.Name] = stateId
end

local CharacterState = {
	Id = Id,
	MaxId = MAX_ID,
	Info = INFO,
	Modifier = {
		SpawnProtected = "SpawnProtected" :: ModifierName, -- invulnerable after (re)spawn
		Invulnerable = "Invulnerable" :: ModifierName, -- generic timed invulnerability (super jump landing, etc.)
		Armored = "Armored" :: ModifierName, -- incoming damage multiplied by the modifier's value
		InkRefillLocked = "InkRefillLocked" :: ModifierName, -- ink does not refill (after subs/specials)
	},
}

-- True when `value` is an integer state id (use on every network input before anything else).
function CharacterState.IsValidId(value: any): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= 0 and value <= MAX_ID
end

function CharacterState.GetInfo(stateId: StateId): StateInfo
	local stateInfo = INFO[stateId]
	if stateInfo == nil then
		error(string.format("CharacterState.GetInfo: invalid state id %s", tostring(stateId)), 2)
	end
	return stateInfo
end

function CharacterState.GetName(stateId: StateId): StateName
	return CharacterState.GetInfo(stateId).Name
end

function CharacterState.FromName(name: string): StateId?
	return byName[name]
end

-- Structural legality of a transition (plausibility is checked by the owning services).
function CharacterState.CanTransition(from: StateId, to: StateId): boolean
	local row = transitions[from]
	return row ~= nil and row[to] == true
end

-- All states reachable from `from`, sorted by id (debugging, tests, docs).
function CharacterState.GetTransitions(from: StateId): { StateId }
	local list: { StateId } = {}
	local row: { [StateId]: boolean } = transitions[from] or {}
	for to in row do
		table.insert(list, to)
	end
	table.sort(list)
	return list
end

function CharacterState.IsModifier(value: any): boolean
	return value == "SpawnProtected" or value == "Invulnerable" or value == "Armored" or value == "InkRefillLocked"
end

Immutable.deepFreeze(transitions)
return Immutable.deepFreeze(CharacterState)
