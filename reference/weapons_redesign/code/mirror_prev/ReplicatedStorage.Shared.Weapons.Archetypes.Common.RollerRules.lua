--!strict
--[[
	RollerRules — the Swell Roller rules shared by the client archetype, the server behaviour, remote
	rendering, bots and specs (INKWAVE_Weapons.md §B.2; weapons.js:179-245, 894-913, 1149).

		RollerRules.Params(definition): Params
		RollerRules.IsFlickVariant(variant): boolean            -- "Flick" | "FlickVertical"
		RollerRules.LaunchOrigin(definition, feet, direction): Vector3   -- feet + 1.3 m up + 0.6 m ahead
		RollerRules.Drops(definition, origin, direction, variant, seed): { Drop }   -- deterministic (seed)
		RollerRules.DropParams(definition): Ballistics.Params
		RollerRules.DropDamage(definition, distanceFromLaunch): number   -- lerp(125, 30, d / 28)
		RollerRules.RollSpeed(definition, rollTime): number      -- 8.8 -> 17.6 (smoothstep over 0.45 s)
		RollerRules.InRollBox(definition, feet, forward, victimFeet): boolean
		RollerRules.BandCentres(definition, feet, forward): { Vector3 }   -- three Stripe splat centres
		RollerRules.Forward(direction): Vector3                   -- horizontal unit
	The drop randomness (INKWAVE Math.random) comes from ShotMath.MixSeed(seed, drop) streams, so the
	server, the shooter's prediction and remote players build the same drops from ShotFired.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type WeaponDefinition = WeaponData.WeaponDefinition

export type Params = {
	RollSpeed: number,
	RollRampTime: number,
	RollStartFlickCooldown: number,
	RollMinInk: number,
	RollRehitInterval: number,
	RollInkPerStud: number,
	RollInkStep: number,
	RollMinOwnSpeed: number,
	RollHitForwardMin: number,
	RollHitForwardMax: number,
	RollHitHalfWidth: number,
	RollHitMaxDy: number,
	RollWidth: number,
	RollPaintRadius: number,
	RollPaintLateral: number,
	RollPaintAhead: number,
	RollPaintHeight: number,
	FlickWindup: number,
	FlickDrops: number,
	FlickFanDegrees: number,
	FlickYawJitter: number,
	FlickDropSpeed: number,
	FlickLaunchUp: number,
	FlickLaunchAhead: number,
	FlickPitchMin: number,
	FlickPitchMax: number,
	FlickPitchOffset: number,
	FlickPitchJitter: number,
	VerticalYawFanDegrees: number,
	VerticalSpeedMin: number,
	VerticalSpeedMax: number,
	VerticalPitchOffset: number,
	DropGravity: number,
	DropDrag: number,
	DropLifetime: number,
	DropRadius: number,
	DropDamageNear: number,
	DropDamageFar: number,
	DropFalloffDistance: number,
	DropHitsPerVictim: number,
	DropImpactRadius: number,
	DropImpactStretch: number,
	DropTrailRadius: number,
	DropTrailEvery: number,
	MoveSpeedRolling: number,
	MoveSpeedWindupScale: number,
	FlickRecoveryTime: number,
	FlickRecoveryScale: number,
	FlickFiringLinger: number,
	PressWindowSlack: number,
	TimingTolerance: number,
}

export type Drop = {
	Index: number,
	Origin: Vector3,
	Velocity: Vector3,
	PaintRadius: number, -- impact splat radius before the usual U(0.85, 1.15) jitter
}

local UP = Vector3.yAxis
local DROP_SALT = 100

local RollerRules = {}

function RollerRules.Params(definition: WeaponDefinition): Params
	local block = definition.Roller
	if block == nil then
		error(string.format("RollerRules: weapon %s has no Roller block", definition.Id), 2)
	end
	return block :: any
end

function RollerRules.IsFlickVariant(variant: any): boolean
	return variant == "Flick" or variant == "FlickVertical"
end

-- Horizontal unit of an aim direction (+Z fallback when looking straight up/down).
function RollerRules.Forward(direction: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	return if flat.Magnitude < 1e-4 then Vector3.new(0, 0, -1) else flat.Unit
end

function RollerRules.LaunchOrigin(definition: WeaponDefinition, feet: Vector3, direction: Vector3): Vector3
	local params = RollerRules.Params(definition)
	return feet + UP * params.FlickLaunchUp + RollerRules.Forward(direction) * params.FlickLaunchAhead
end

function RollerRules.DropParams(definition: WeaponDefinition): Ballistics.Params
	local params = RollerRules.Params(definition)
	return { StraightTime = 0, Gravity = params.DropGravity, Drag = params.DropDrag, Lifetime = params.DropLifetime }
end

--[[
	The flick's drops (INKWAVE fireFlick): heading yaw from the aim, launch pitch clamp(aim pitch) +
	offset; "Flick" = horizontal fan across FlickFanDegrees with speed x (0.82 + 0.28 (1 - |t|) +
	U(0, 0.08)); "FlickVertical" = a narrow fan whose speed grows from VerticalSpeedMin to
	VerticalSpeedMax across the drops (a column of ink reaching further). Per drop: yaw jitter,
	horizontal pitch jitter (INKWAVE jitters only the horizontal component), paint radius.
]]
function RollerRules.Drops(definition: WeaponDefinition, origin: Vector3, direction: Vector3, variant: string?, seed: number): { Drop }
	local params = RollerRules.Params(definition)
	local unit = if direction.Magnitude > 1e-6 then direction.Unit else Vector3.new(0, 0, -1)
	local forward = RollerRules.Forward(unit)
	local yaw = math.atan2(forward.X, forward.Z) -- INKWAVE yaw: forward = (sin, 0, cos)
	local aimPitch = math.asin(math.clamp(unit.Y, -1, 1))
	local vertical = variant == "FlickVertical"
	local offset = if vertical then params.VerticalPitchOffset else params.FlickPitchOffset
	local up = math.clamp(aimPitch, params.FlickPitchMin, params.FlickPitchMax) + offset
	local fan = math.rad(if vertical then params.VerticalYawFanDegrees else params.FlickFanDegrees)
	local count = math.max(1, math.floor(params.FlickDrops))
	local drops: { Drop } = {}
	for index = 1, count do
		local t = if count > 1 then ((index - 1) / (count - 1)) * 2 - 1 else 0
		local rng = Random.new(ShotMath.MixSeed(seed, DROP_SALT + index))
		local angle = yaw + t * fan * 0.5 + (rng:NextNumber() - 0.5) * 2 * params.FlickYawJitter
		local speedScale: number
		if vertical then
			speedScale = params.VerticalSpeedMin + (params.VerticalSpeedMax - params.VerticalSpeedMin) * (t + 1) / 2 + rng:NextNumber() * 0.08
		else
			speedScale = 0.82 + 0.28 * (1 - math.abs(t)) + rng:NextNumber() * 0.08
		end
		local speed = params.FlickDropSpeed * speedScale
		local horizontal = math.cos(up + (rng:NextNumber() - 0.5) * 2 * params.FlickPitchJitter)
		local velocity = Vector3.new(math.sin(angle) * horizontal * speed, math.sin(up) * speed, math.cos(angle) * horizontal * speed)
		table.insert(drops, {
			Index = index,
			Origin = origin,
			Velocity = velocity,
			PaintRadius = params.DropImpactRadius * (0.85 + rng:NextNumber() * 0.3),
		})
	end
	return drops
end

function RollerRules.DropDamage(definition: WeaponDefinition, distance: number): number
	local params = RollerRules.Params(definition)
	local t = math.clamp(distance / params.DropFalloffDistance, 0, 1)
	return params.DropDamageNear + (params.DropDamageFar - params.DropDamageNear) * t
end

function RollerRules.RollSpeed(definition: WeaponDefinition, rollTime: number): number
	local params = RollerRules.Params(definition)
	local x = math.clamp(rollTime / params.RollRampTime, 0, 1)
	local smooth = x * x * (3 - 2 * x)
	return params.RollSpeed * (0.5 + 0.5 * smooth)
end

-- INKWAVE's drum hitbox in front of a rolling roller (weapons.js:216-225), feet to feet.
function RollerRules.InRollBox(definition: WeaponDefinition, feet: Vector3, forward: Vector3, victimFeet: Vector3): boolean
	local params = RollerRules.Params(definition)
	local dx, dy, dz = victimFeet.X - feet.X, victimFeet.Y - feet.Y, victimFeet.Z - feet.Z
	local along = dx * forward.X + dz * forward.Z
	local lateral = math.abs(dx * forward.Z - dz * forward.X)
	return along > params.RollHitForwardMin
		and along < params.RollHitForwardMax
		and lateral < params.RollHitHalfWidth
		and math.abs(dy) < params.RollHitMaxDy
end

-- The three band splat centres across the drum (weapons.js:237-245).
function RollerRules.BandCentres(definition: WeaponDefinition, feet: Vector3, forward: Vector3): { Vector3 }
	local params = RollerRules.Params(definition)
	local right = Vector3.new(forward.Z, 0, -forward.X) -- INKWAVE's "right-ish" perpendicular
	local centre = feet + forward * params.RollPaintAhead + UP * params.RollPaintHeight
	return {
		centre - right * params.RollPaintLateral,
		centre,
		centre + right * params.RollPaintLateral,
	}
end

return table.freeze(RollerRules)
