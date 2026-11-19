--!strict
--[[
	BlastMath — the Ink Grenade's explosion rules (INKWAVE weapons.js:1033-1058), pure:

		BlastMath.BombParams(def): BombSim.Params                -- simulation params of a sub entry
		BlastMath.VictimPoint(feet, blast): Vector3              -- feet + VictimHeight (0.7 m)
		BlastMath.LosOrigin(center, blast): Vector3              -- centre + LosHeight (0.3 m)
		BlastMath.Damage(distance, blast): number?               -- nil beyond Radius
			k = 1 - clamp((d - FullDamageRadius) / (Radius - FullDamageRadius), 0, 1)
			damage = lerp(DamageMin, DamageMax, k^2)   (180 <= 3.2 studs, 100 at 6.24, 35 at 12.4)
		BlastMath.PaintPattern(center, paint, rng): { Splat }    -- centre splat + satellites
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local BombSim = require(script.Parent.BombSim)

export type Blast = {
	Radius: number,
	FullDamageRadius: number,
	DamageMax: number,
	DamageMin: number,
	VictimHeight: number,
	LosHeight: number,
}

export type Paint = {
	Radius: number,
	Lift: number,
	Satellites: number,
	SatelliteDistanceMin: number,
	SatelliteDistanceMax: number,
	SatelliteRadiusMin: number,
	SatelliteRadiusMax: number,
	SatelliteLift: number,
}

export type Splat = { Position: Vector3, Radius: number }

local FRAMEWORK = SubWeaponConfig.Framework

local BlastMath = {}

function BlastMath.BombParams(def: any): BombSim.Params
	return {
		Gravity = def.Gravity,
		Bounce = def.Bounce,
		Fuse = def.Fuse,
		KillPlaneY = FRAMEWORK.KillPlaneY,
		MaxLifetime = FRAMEWORK.MaxLifetime,
	}
end

function BlastMath.VictimPoint(feet: Vector3, blast: Blast): Vector3
	return feet + Vector3.new(0, blast.VictimHeight, 0)
end

function BlastMath.LosOrigin(center: Vector3, blast: Blast): Vector3
	return center + Vector3.new(0, blast.LosHeight, 0)
end

function BlastMath.Damage(distance: number, blast: Blast): number?
	if distance ~= distance or distance > blast.Radius then
		return nil
	end
	local span = blast.Radius - blast.FullDamageRadius
	local k = 1 - math.clamp((distance - blast.FullDamageRadius) / span, 0, 1)
	return blast.DamageMin + (blast.DamageMax - blast.DamageMin) * k * k
end

function BlastMath.PaintPattern(center: Vector3, paint: Paint, rng: Random): { Splat }
	local splats: { Splat } = {
		{ Position = center + Vector3.new(0, paint.Lift, 0), Radius = paint.Radius },
	}
	for _ = 1, paint.Satellites do
		local angle = rng:NextNumber() * math.pi * 2
		local distance = paint.Radius
			* (paint.SatelliteDistanceMin + rng:NextNumber() * (paint.SatelliteDistanceMax - paint.SatelliteDistanceMin))
		local radius = paint.SatelliteRadiusMin + rng:NextNumber() * (paint.SatelliteRadiusMax - paint.SatelliteRadiusMin)
		table.insert(splats, {
			Position = center + Vector3.new(math.cos(angle) * distance, paint.SatelliteLift, math.sin(angle) * distance),
			Radius = radius,
		})
	end
	return splats
end

return table.freeze(BlastMath)
