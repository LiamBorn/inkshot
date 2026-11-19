--!strict
--[[
	Types/Combat — weapons, damage and elimination contracts.

	Weapons are data-driven: balance lives in Config/WeaponConfig (Chat 07/12), each archetype
	module contains only archetype-specific behaviour, and the server WeaponService validates every
	shot. Humans (via remotes) and bots (directly) submit the SAME WeaponFireRequest.
	Owner: Chat 00 (frozen contract). Reference: Documentation/CONTRACTS.md §Weapons, §Damage.
]]

local Core = require(script.Parent.Core)
local Paint = require(script.Parent.Paint)

type CombatantId = Core.CombatantId
type ServerTime = Core.ServerTime

export type WeaponId = string -- key in WeaponConfig.Weapons, e.g. "InkAK"
export type SubWeaponId = string -- key in SubWeaponConfig, e.g. "InkGrenade"
export type SpecialId = string -- key in SpecialConfig, e.g. "TidalSlam", "InkTempest"

export type ArchetypeId = "Shooter" | "Roller" | "Charger" | "Blaster" | "Dualies" | "Slosher" | "Splatling"

export type Loadout = {
	WeaponId: WeaponId,
	SubWeaponId: SubWeaponId,
	SpecialId: SpecialId,
}

-- (wave H, Chat 30; Documentation/WAVE_H.md §4.4) Hit zone of a hit on the kid hurtbox (squid form = Body).
export type HitZone = "Head" | "Body" | "Limb"

------------------------------------------------------------------------------------------------
-- Firing
------------------------------------------------------------------------------------------------

-- Archetype-specific firing variant carried by a request ("Flick", "Roll", "Burst", ...).
export type FireVariant = string

--[[
	The single fire request shape. Clients REQUEST; the server decides every result.
	All vectors are validated (finite, bounded) before anything else looks at them.
]]
export type WeaponFireRequest = {
	Seq: number, -- per-combatant, strictly increasing
	WeaponId: WeaponId,
	Origin: Vector3, -- approximate muzzle position (server checks it against the character)
	Direction: Vector3, -- aim direction (normalised by the server)
	ClientTime: ServerTime, -- client's workspace:GetServerTimeNow() at the trigger moment
	Charge: number?, -- 0..1 for charge archetypes (Charger, Splatling)
	Variant: FireVariant?,
}

-- (2026-10-07, additive) BeginZoom / EndZoom: the gun in hand is aimed down the sights (Shared/Weapons/Zoom).
-- (2026-10-10, additive) BeginInspect / EndInspect: the cosmetic gun inspect (reference/gun_inspect; the server
-- publishes the record attribute InspectEndsAt so other clients play it too).
-- (2026-11-10, additive; weapon inspect build) HoldInspect / ResumeInspect: the player holds the Showcase inspect still
-- and lets it run again (the server publishes InspectHoldAt meanwhile).
export type WeaponActionKind =
	"BeginPrimary"
	| "EndPrimary"
	| "Secondary"
	| "BeginZoom"
	| "EndZoom"
	| "BeginInspect"
	| "EndInspect"
	| "HoldInspect"
	| "ResumeInspect"

export type WeaponActionRequest = {
	Seq: number,
	WeaponId: WeaponId,
	Action: WeaponActionKind,
	ClientTime: ServerTime,
}

-- A predicted shot produced by a client WeaponClient (and echoed into its WeaponFireRequest).
export type ShotSpec = {
	Seq: number,
	WeaponId: WeaponId,
	Origin: Vector3,
	Direction: Vector3,
	ClientTime: ServerTime,
	Charge: number?,
	Variant: FireVariant?,
	Seed: number, -- cosmetic spread/visual seed
}

export type ImpactInfo = {
	Position: Vector3,
	Normal: Vector3,
	HitCombatantId: CombatantId?,
	Predicted: boolean, -- true for local predictions, false for server-confirmed impacts
}

export type ReticleState = {
	Kind: string, -- archetype reticle style id
	Spread: number, -- degrees, current bloom
	Charge: number?, -- 0..1
	CanFire: boolean,
	LowInk: boolean,
	TargetHostile: boolean, -- reticle currently over a hostile combatant
	Zoom: number?, -- (2026-10-07, additive) 0..1: how far the zoom has come (Spread already includes it)
}

--[[
	Client weapon interface (the brief's WeaponBase). One instance per equipped weapon, created by
	WeaponController from the archetype module and the WeaponConfig entry.
]]
export type WeaponClient = {
	WeaponId: WeaponId,
	Archetype: ArchetypeId,
	Equip: (self: WeaponClient) -> (),
	Unequip: (self: WeaponClient) -> (),
	BeginPrimary: (self: WeaponClient) -> (),
	EndPrimary: (self: WeaponClient) -> (),
	UseSecondary: (self: WeaponClient) -> (),
	CanFire: (self: WeaponClient) -> boolean,
	-- Advances timing/charge by dt and returns the shots to fire this frame (usually 0 or 1).
	Predict: (self: WeaponClient, dt: number) -> { ShotSpec },
	BuildServerRequest: (self: WeaponClient, shot: ShotSpec) -> WeaponFireRequest,
	RenderShot: (self: WeaponClient, shot: ShotSpec) -> (),
	RenderImpact: (self: WeaponClient, impact: ImpactInfo) -> (),
	GetReticleState: (self: WeaponClient) -> ReticleState,
	Destroy: (self: WeaponClient) -> (),
}

------------------------------------------------------------------------------------------------
-- Damage
------------------------------------------------------------------------------------------------

export type DamageSourceKind = "Weapon" | "Bomb" | "Special" | "EnemyInk" | "Environment" | "System"

-- The ONLY way HP goes down: DamageService:ApplyDamage(request).
export type DamageRequest = {
	VictimId: CombatantId,
	AttackerId: CombatantId?,
	Amount: number, -- before modifiers (armour, invulnerability)
	SourceKind: DamageSourceKind,
	WeaponId: WeaponId?,
	SubWeaponId: SubWeaponId?,
	SpecialId: SpecialId?,
	SourcePosition: Vector3?, -- where the damage came from (damage-direction HUD)
	Tags: { string }?, -- e.g. { "Direct" }, { "Splash" }, { "FullCharge" }
}

export type DamageResult = {
	Applied: number, -- HP actually removed
	Blocked: boolean, -- fully prevented (invulnerable, spawn protection, friendly)
	Killed: boolean,
	VictimHealth: number, -- HP after the hit
}

export type EliminationEvent = {
	VictimId: CombatantId,
	KillerId: CombatantId?, -- nil for self eliminations and environment deaths nobody caused (sea/kill volumes credit the last attacker within 4 s)
	AssistIds: { CombatantId },
	SourceKind: DamageSourceKind,
	WeaponId: WeaponId?,
	SubWeaponId: SubWeaponId?,
	SpecialId: SpecialId?,
	Position: Vector3,
	ServerTime: ServerTime,
	Headshot: boolean?, -- (wave H, Chat 30; set by Chat 32) the finishing hit was a Head zone hit (no kill UI shows it since Chat 42)
	-- (Chat 42, additive) display names at the splat (DamageService), so the kill feed and the splatted card
	-- can name a killer whose record is already gone (a bot removed when a human deploys, a player who left)
	-- or that the client never saw; nil when unknown (the client falls back to its own cache).
	KillerName: string?,
	VictimName: string?,
}

-- Re-exported for convenience: projectiles paint through PaintService with this source shape.
export type PaintSource = Paint.PaintSource

return {}
