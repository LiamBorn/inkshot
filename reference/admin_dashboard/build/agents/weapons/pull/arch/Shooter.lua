--!strict
--[[
	Shooter behaviour (server) — resolves an accepted InkAK-style shot:
	bloom from the accepted shot times (Shared/Weapons/Spread, the same function the client predicts
	with), the spread sample from the shot seed, then one ProjectileService projectile carrying the
	weapon's damage (flat, no falloff), impact splat and trail drips (INKWAVE radii from WeaponConfig).
	Owner: Chat 07.
	Ivory arsenal variants (Shared/Weapons/Archetypes/Common/ShooterRules): `Burst` weapons owe
	ShotInterval between the rounds of a burst and FireInterval after its last one (FireInterval hook,
	bursts grouped from the accepted ClientTimes exactly like the client); `Pellets` weapons spawn one
	projectile per pellet, all from the shot seed (ShotFired carries the centre direction + seed).
	Wave H (Chat 32): rounds are hit-zoned (ProjectileSpec Zoned + the weapon's Zones) and scaled by the
	weapon's Falloff (shotgun pellets). `SemiAuto` weapons are enforced HERE, per click: the client sends
	BeginPrimary / EndPrimary (RequestWeaponAction) around every trigger pull; a BeginPrimary after a
	release arms ONE shot, which must leave within Movement.FireBuffer + Framework.SemiAuto.PressSlack of
	the press (Validate, reason "SemiAuto", reported as Weapon.SemiAuto); Resolve uses the press up.
	Zoom (2026-10-07, Shared/Weapons/Zoom): the cone is x the zoom's SpreadScale at the shot's zoom
	(ValidatedShot.Zoom, WeaponService's BeginZoom / EndZoom clock) and pellets fly a PelletScale-tighter
	pattern; a pellet weapon's ShotFired carries the zoom as Charge so remote copies draw the same pattern.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local Zoom = require(ReplicatedStorage.Shared.Weapons.Zoom)
local ShooterRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ShooterRules)
local WeaponTypes = require(script.Parent.Parent.WeaponTypes)

type ValidatedShot = WeaponTypes.ValidatedShot
type ResolvedShot = WeaponTypes.ResolvedShot
type WeaponDefinition = WeaponTypes.WeaponDefinition

type ShooterState = {
	BloomAfter: number,
	LastShotTime: number?,
	BurstCount: number, -- the last accepted shot's place in its burst (0 = none)
	-- Semi-auto (wave H): the trigger as the server saw it.
	TriggerHeld: boolean,
	ArmedAt: number?, -- ClientTime of a press that has not fired yet
}

local DIRECT_TAGS = table.freeze({ "Direct" })
local PRESS_WINDOW = PlayerConfig.Movement.FireBuffer + WeaponConfig.Framework.SemiAuto.PressSlack
local PRESS_EARLY_SLACK = WeaponConfig.Framework.Magazine.TimingSlack

local function stateOf(runtime: WeaponTypes.Runtime): ShooterState
	return runtime.ArchetypeState :: any
end

local Shooter: WeaponTypes.Behaviour = {
	Archetype = "Shooter",

	NewState = function(_definition: WeaponDefinition): { [string]: any }
		return { BloomAfter = 0, LastShotTime = nil, BurstCount = 0, TriggerHeld = false, ArmedAt = nil }
	end,

	-- Spacing owed before this shot: ShotInterval inside a burst, FireInterval otherwise.
	FireInterval = function(definition: WeaponDefinition, _request: any, runtime: WeaponTypes.Runtime): number
		local state = runtime.ArchetypeState :: ShooterState
		return ShooterRules.SpacingAfter(definition, state.BurstCount or 0)
	end,

	-- Wave H: trigger presses of semi-auto weapons (other shooters stream nothing: accepted, no effect).
	OnAction = function(_context: WeaponTypes.ServerContext, runtime: WeaponTypes.Runtime, request): (boolean, string?)
		local definition = runtime.Definition
		if definition == nil or not ShooterRules.SemiAuto(definition) then
			return true, nil
		end
		local state = stateOf(runtime)
		if request.Action == "BeginPrimary" then
			if state.TriggerHeld then
				return true, nil -- still held: not a new click
			end
			state.TriggerHeld = true
			state.ArmedAt = request.ClientTime
		elseif request.Action == "EndPrimary" then
			state.TriggerHeld = false
		end
		return true, nil
	end,

	Validate = function(_context: WeaponTypes.ServerContext, runtime: WeaponTypes.Runtime, request, _time: number): (boolean, string?, string?)
		local definition = runtime.Definition
		if definition == nil or not ShooterRules.SemiAuto(definition) then
			return true, nil, nil
		end
		local armed = stateOf(runtime).ArmedAt
		if armed == nil or request.ClientTime < armed - PRESS_EARLY_SLACK or request.ClientTime > armed + PRESS_WINDOW then
			return false, "SemiAuto", "Weapon.SemiAuto"
		end
		return true, nil, nil
	end,

	Resolve = function(context: WeaponTypes.ServerContext, shot: ValidatedShot): ResolvedShot?
		local definition = shot.Definition
		local projectile = definition.Projectile
		local spreadParams = definition.Spread
		if projectile == nil or spreadParams == nil then
			return nil
		end
		local state = shot.Runtime.ArchetypeState :: ShooterState
		state.ArmedAt = nil -- a semi-auto press fires once
		local last = state.LastShotTime
		local bloom = if last ~= nil
			then Spread.BloomBeforeShot(state.BloomAfter, shot.ClientTime - last, definition.FireInterval, spreadParams.BloomRecoveryTime)
			else 0
		local zoomParams = Zoom.Params(definition)
		local zoom = shot.Zoom or 0
		local cone = Spread.ConeDegrees(spreadParams, shot.Grounded, bloom) * Zoom.SpreadScale(zoomParams, zoom)
		state.BloomAfter = Spread.BloomAfterShot(bloom, spreadParams.BloomPerShot)
		state.BurstCount = ShooterRules.BurstCount(definition, state.BurstCount or 0, last, shot.ClientTime)
		state.LastShotTime = shot.ClientTime

		local direction = Spread.Deviate(shot.Direction, cone, Random.new(shot.Seed))
		local paint = definition.Paint
		local pellets = ShooterRules.Pellets(definition)
		for _, pellet in ShooterRules.PelletDirections(definition, direction, shot.Seed, Zoom.PelletScale(zoomParams, zoom)) do
			context.Projectiles:Spawn({
				OwnerId = shot.CombatantId,
				Origin = shot.Origin,
				Velocity = pellet * projectile.Speed,
				Params = projectile,
				Radius = projectile.Radius,
				SpawnTime = shot.SpawnTime,
				ViewDelay = shot.ViewDelay,
				Seed = shot.Seed,
				PaintOwnerId = shot.PaintOwnerId,
				Damage = definition.Damage,
				DamageTags = DIRECT_TAGS,
				Zoned = true,
				ZoneMultipliers = definition.Zones,
				Falloff = definition.Falloff,
				SourceKind = "Weapon",
				WeaponId = definition.Id,
				ImpactPaint = if paint ~= nil
					then {
						Radius = paint.ImpactRadius,
						JitterMin = paint.ImpactJitterMin,
						JitterMax = paint.ImpactJitterMax,
						Stretch = paint.ImpactStretch,
						Kind = "Weapon",
					}
					else nil,
				TrailPaint = if paint ~= nil
					then {
						Radius = paint.TrailRadius,
						JitterMin = paint.TrailJitterMin,
						JitterMax = paint.TrailJitterMax,
						Every = paint.TrailEvery,
						First = paint.TrailFirst,
						Kind = "Trail",
					}
					else nil,
			})
		end
		-- a pellet shot's zoom rides in ShotFired.Charge (shooters have none): remote copies draw its pattern
		return { Direction = direction, Seed = shot.Seed, Charge = if pellets ~= nil and pellets.Count > 1 then zoom else nil }
	end,
}

return table.freeze(Shooter)
