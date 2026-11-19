--!strict
--[[
	SpecialTypes — the seam between SpecialService (validation, gauge, lifecycle, replication) and the
	per-special server behaviours (TidalSlam, InkTempest). Behaviours touch other services only through
	the Context the service builds, so they stay small and testable.
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local NetTypes = require(ReplicatedStorage.Shared.Types.Net)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)

export type Target = {
	Id: number,
	Feet: Vector3,
}

export type Context = {
	Now: () -> number,
	Random: Random,
	GetRoot: (id: number) -> BasePart?,
	GetPlayer: (id: number) -> Player?,
	GetPaintOwnerId: (id: number) -> number,
	GetState: (id: number) -> number,
	SetState: (id: number, state: number, reason: string) -> boolean,
	AddModifier: (id: number, name: string, duration: number, value: number?) -> (),
	RemoveModifier: (id: number, name: string) -> (),
	IsAlive: (id: number) -> boolean,
	ApplyDamage: (request: Combat.DamageRequest) -> Combat.DamageResult?,
	-- Paints and returns the cells claimed (0 when nothing was painted or painting failed).
	Paint: (source: PaintTypes.PaintSource, spec: PaintTypes.SplatSpec) -> number,
	-- Alive combatants the attacker may damage (TeamService:CanDamage), with their feet.
	HostileTargets: (attackerId: number) -> { Target },
	World: BombSim.World, -- shot rules (WorldQuery): solid geometry, characters excluded
	IsBlocked: (from: Vector3, to: Vector3) -> boolean,
	FireEvent: (id: number, specialId: string, phase: string, position: Vector3?, data: { [string]: any }?) -> (),
	GrantGrace: (id: number, seconds: number) -> (),
	-- Chat 24B (security B1; optional for test contexts): the horizontal speed the movement checks allow
	-- the combatant (MovementValidationService:GetSpeedEnvelope): caps velocity inherited from the client.
	SpeedEnvelope: ((id: number) -> number)?,
}

-- One running special of one combatant (from activation until the combatant is free again).
export type Active = {
	CombatantId: number,
	SpecialId: string,
	Definition: any,
	StartedAt: number,
	Data: any, -- behaviour state
}

export type Behaviour = {
	Kind: string,
	-- Starts the special after the service consumed the gauge; false refunds it.
	Start: (ctx: Context, active: Active, request: NetTypes.SpecialUseRequest) -> (boolean, string?),
	-- One fixed step; false when the combatant is free again (the service then clears Active).
	Step: (ctx: Context, active: Active, dt: number) -> boolean,
	-- In-special input (RequestSpecialAction); nil = the special takes none.
	Action: ((ctx: Context, active: Active, request: NetTypes.SpecialActionRequest) -> (boolean, string?))?,
	-- Cuts the special short (death, removal, locked match phase). Must be idempotent-safe.
	Cancel: (ctx: Context, active: Active, reason: string) -> (),
	-- World objects that outlive the activation (Ink Tempest canisters/clouds).
	StepWorld: ((ctx: Context, dt: number) -> ())?,
	ClearWorld: ((ctx: Context, ownerId: number?, reason: string) -> ())?,
	GetWorld: (() -> { any })?,
}

return {}
