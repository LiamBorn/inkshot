--!strict
--[[
	WeaponTypes — types shared by WeaponService and its server archetype behaviours
	(WeaponService/Archetypes/<ArchetypeId>.luau; Chat 12 adds Roller, Charger, Blaster, Dualies,
	Slosher and Splatling there — WeaponService finds them by name).

	A behaviour module returns a `Behaviour`:
		Archetype      the Types/Combat.ArchetypeId it serves
		NewState(def)  fresh per-combatant archetype state (bloom, charge, roll counters...)
		Resolve(ctx, shot): ResolvedShot?   an ACCEPTED fire request -> projectiles / hitscans / paint
		optional: FireInterval(def, request), InkCost(def, request), OnAction, OnDodgeRoll, IsBusy, Step,
		Validate (Chat 12)
	Everything Resolve receives is already validated (sequence, clock, state, rate, muzzle, ink).
	Validate (Chat 12) runs right after the equip + clock checks, BEFORE the controls/state/rate/ink
	checks: it rejects archetype-impossible requests (charge longer than the server saw, stream shots
	outside a burst, a flick without its wind-up, shots during a dodge roll) and may bring time-based
	archetype state up to date (end an expired roll); it must not commit per-shot state (Resolve does).
	It returns (ok, reason?, securityCategory?) — a category is reported to SecurityService.
	ServerContext fields after GetPosition are Chat 12 additions (the services behind them are
	WeaponService dependencies).
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local ProjectileService = require(script.Parent.Parent.ProjectileService)

export type CombatantId = number
export type WeaponDefinition = WeaponData.WeaponDefinition
export type ProjectileSpec = ProjectileService.ProjectileSpec
export type ProjectileApi = typeof(ProjectileService)

-- A hostile, alive hurtbox (lag-compensated sample) returned by ServerContext.GetTargets.
export type Target = { CombatantId: CombatantId, Feet: Vector3, Height: number }

-- Per-combatant weapon runtime owned by WeaponService.
export type Runtime = {
	CombatantId: CombatantId,
	Loadout: Combat.Loadout?,
	Definition: WeaponDefinition?,
	Behaviour: Behaviour?,
	ArchetypeState: { [string]: any },
}

-- A fire request that passed every check (origin possibly corrected to the muzzle fallback).
export type ValidatedShot = {
	CombatantId: CombatantId,
	Player: Player?,
	Request: Combat.WeaponFireRequest,
	Definition: WeaponDefinition,
	Runtime: Runtime,
	Origin: Vector3,
	Direction: Vector3, -- unit, before spread
	ClientTime: number,
	SpawnTime: number, -- when the round left (projectile catch-up)
	ViewDelay: number, -- victim rewind for this shooter
	Seed: number, -- spread seed (ShotMath.ShotSeed for contiguous Seqs)
	Grounded: boolean, -- server CharacterState flag
	PaintOwnerId: number,
	-- (2026-10-07, additive) 0..1: the shooter's zoom ramp at ClientTime (Shared/Weapons/Zoom; nil = 0). Shooter
	-- and Blaster cones shrink with it.
	Zoom: number?,
}

export type ResolvedShot = {
	Direction: Vector3, -- final direction (after spread) for ShotFired
	Seed: number,
	Charge: number?,
	Variant: string?,
}

export type ServerContext = {
	Now: () -> number,
	Projectiles: ProjectileApi,
	-- DamageService:ApplyDamage through ProjectileService (specs can observe it with a sink).
	ApplyDamage: (request: Combat.DamageRequest) -> Combat.DamageResult?,
	GetPosition: (combatantId: CombatantId) -> Vector3?,
	-- Chat 12 additions.
	GetRootPart: (combatantId: CombatantId) -> BasePart?,
	GetState: (combatantId: CombatantId) -> number, -- CharacterState.Id (server-confirmed)
	SetState: (combatantId: CombatantId, state: number, reason: string) -> boolean,
	GetPaintOwnerId: (combatantId: CombatantId) -> number, -- 0 when unknown
	GetInk: (combatantId: CombatantId) -> number,
	ConsumeInk: (combatantId: CombatantId, amount: number) -> boolean, -- all or nothing
	-- PaintService:Paint; returns the cells claimed.
	Paint: (source: PaintTypes.PaintSource, splat: PaintTypes.SplatSpec) -> number,
	Cast: (origin: Vector3, displacement: Vector3) -> WorldQuery.Hit?, -- shot rules (grates pass)
	IsLineBlocked: (from: Vector3, to: Vector3) -> boolean,
	-- Hostile (TeamService:CanDamage), alive hurtboxes sampled at `time` whose feet lie within `reach`
	-- studs (per horizontal axis) of `center`.
	GetTargets: (ownerId: CombatantId, center: Vector3, reach: number, time: number) -> { Target },
	GetAim: (combatantId: CombatantId) -> (number?, number?), -- latest relayed yaw, pitch
	-- A cosmetic ShotFired to the other nearby players (telegraphs such as the charger's laser).
	SendTelegraph: (combatantId: CombatantId, payload: Net.ShotFired) -> (),
	-- Chat 24B (security, W7; optional so test contexts may omit them): whether the combatant may fire
	-- right now (a CanFire state, controls unlocked), and how many seconds its timing anchors may
	-- predate their arrival (measured latency + slack; 0 for bots).
	CanFire: ((combatantId: CombatantId) -> boolean)?,
	TimingAllowance: ((combatantId: CombatantId) -> number)?,
}

export type Behaviour = {
	Archetype: Combat.ArchetypeId,
	NewState: (definition: WeaponDefinition) -> { [string]: any },
	Resolve: (context: ServerContext, shot: ValidatedShot) -> ResolvedShot?,
	Validate: ((
		context: ServerContext,
		runtime: Runtime,
		request: Combat.WeaponFireRequest,
		time: number
	) -> (boolean, string?, string?))?,
	FireInterval: ((definition: WeaponDefinition, request: Combat.WeaponFireRequest, runtime: Runtime) -> number)?,
	InkCost: ((definition: WeaponDefinition, request: Combat.WeaponFireRequest, runtime: Runtime) -> number)?,
	OnAction: ((context: ServerContext, runtime: Runtime, request: Combat.WeaponActionRequest) -> (boolean, string?))?,
	OnDodgeRoll: ((context: ServerContext, runtime: Runtime, request: Net.DodgeRollRequest) -> (boolean, string?))?,
	IsBusy: ((runtime: Runtime) -> boolean)?,
	Step: ((context: ServerContext, runtime: Runtime, dt: number) -> ())?,
}

return {}
