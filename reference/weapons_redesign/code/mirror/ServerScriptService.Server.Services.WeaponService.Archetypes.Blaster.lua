--!strict
--[[
	Blaster behaviour (server) — the Ink RPG since 2026-10-03 (written for INKWAVE's Popper Blaster;
	the numbers below are the Popper's, the RPG's live in WeaponConfig). INKWAVE_Weapons.md §B.4 (weapons.js:874-891,
	1131-1246).

	One shell per accepted shot: 92 studs/s straight (no gravity/drag), lifetime 0.457 s, hit radius
	+1.04, cone 1.2 / 4 degrees from the shot seed (the client predicts the same direction).
	  * body: the direct 125 (ProjectileService applies spec.Damage, tag Direct), then the burst with the
	    direct victim excluded from the splash;
	  * wall/floor: the impact splat (r 6 x U(0.85, 1.15), stretch 0.7) and the burst;
	  * end of life mid-air (~43 studs): the burst.
	Burst: a splat r 6 on the ground found within 14 studs below it, and splash damage lerp(70, 30,
	d / 10.4) to hostile victims whose feet + 2.8 lie within 10.4 studs with line of sight (victims
	rewound like the shell's direct hits). Trail drips r 1.8 every 8.8 studs (first at 14.8).
	Wave H (Chat 32): an exploding shell's direct hit ignores hit zones; `Blaster.DirectSplash` (the Ink
	RPG: 150 direct + up to 90 blast) keeps the direct victim in the splash.
	Zoom (2026-10-07, Shared/Weapons/Zoom): the cone is x the zoom's SpreadScale at the shot's zoom
	(ValidatedShot.Zoom), as the client predicts.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local Zoom = require(ReplicatedStorage.Shared.Weapons.Zoom)
local WeaponTypes = require(script.Parent.Parent.WeaponTypes)
local ServerKit = require(script.Parent.Common.ServerKit)

type ServerContext = WeaponTypes.ServerContext
type WeaponDefinition = WeaponTypes.WeaponDefinition

type BlasterParams = {
	SplashRadius: number,
	SplashDamageNear: number,
	SplashDamageFar: number,
	SplashCentreOffset: number,
	BurstPaintRadius: number,
	BurstPaintProbe: number,
	BurstPaintLift: number,
	BurstLosLift: number,
	ExplosionFxRadius: number,
}

local SPLASH_TAGS = table.freeze({ "Splash" })
local UP = Vector3.yAxis

local function paramsOf(definition: WeaponDefinition): BlasterParams
	return assert(definition.Blaster, "Blaster: Blaster block required") :: any
end

-- The explosion: ground paint below it and the splash (the direct victim, if any, excluded).
local function burst(context: ServerContext, projectile: any, definition: WeaponDefinition, center: Vector3, losFrom: Vector3, directVictim: number?)
	local params = paramsOf(definition)
	local ownerId = projectile.Spec.OwnerId
	ServerKit.PaintBelow(
		context,
		{ OwnerId = projectile.PaintOwnerId, CombatantId = ownerId, Kind = "Weapon" },
		center + UP * params.BurstPaintLift,
		params.BurstPaintRadius,
		params.BurstPaintProbe + params.BurstPaintLift
	)
	local exclude: { [number]: boolean } = {}
	-- Wave H (Chat 32): `DirectSplash` (the Ink RPG) lets the direct victim take the blast too.
	if directVictim ~= nil and (definition.Blaster :: any).DirectSplash ~= true then
		exclude[directVictim] = true
	end
	ServerKit.Splash(context, {
		OwnerId = ownerId,
		WeaponId = definition.Id,
		Center = center,
		Radius = params.SplashRadius,
		Near = params.SplashDamageNear,
		Far = params.SplashDamageFar,
		CentreOffset = params.SplashCentreOffset,
		Time = projectile.Sim.SimTime - projectile.Sim.ViewDelay,
		LosFrom = losFrom,
		Exclude = exclude,
		Tags = SPLASH_TAGS,
	})
end

local Blaster: WeaponTypes.Behaviour = {
	Archetype = "Blaster",

	NewState = function(_definition: WeaponDefinition): { [string]: any }
		return {}
	end,

	Resolve = function(context: ServerContext, shot: WeaponTypes.ValidatedShot): WeaponTypes.ResolvedShot?
		local definition = shot.Definition
		local spreadParams = definition.Spread
		if definition.Projectile == nil or spreadParams == nil or definition.Blaster == nil then
			return nil
		end
		local cone = Spread.ConeDegrees(spreadParams, shot.Grounded, 0) * Zoom.SpreadScale(Zoom.Params(definition), shot.Zoom or 0)
		local direction = Spread.Deviate(shot.Direction, cone, Random.new(shot.Seed))
		context.Projectiles:Spawn(ServerKit.RoundSpec(shot, direction, {
			-- Wave H (Chat 32): a shell / rocket explodes: its direct hit ignores hit zones.
			Zoned = false,
			OnHitCombatant = function(projectile: any, victimId: number, position: Vector3): boolean?
				burst(context, projectile, definition, position, position, victimId)
				return nil
			end,
			OnHitWorld = function(projectile: any, impact: any): boolean?
				burst(context, projectile, definition, impact.Position, impact.Position + impact.Normal * paramsOf(definition).BurstLosLift, nil)
				return nil
			end,
			OnExpire = function(projectile: any, reason: string)
				if reason == "Lifetime" then
					local position = projectile.Sim.State.Position
					burst(context, projectile, definition, position, position, nil)
				end
			end,
		}))
		return { Direction = direction, Seed = shot.Seed }
	end,
}

return table.freeze(Blaster)
