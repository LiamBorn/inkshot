--!strict
--[[
	ChargerRules — the Ink Sniper rules shared by the client archetype, the server behaviour, remote
	rendering, bots and specs (INKWAVE_Weapons.md §B.3; weapons.js:142-174, 915-960).

		ChargerRules.Params(definition): Params
		ChargerRules.Curve(definition, t): number         -- charge for a hold fraction t (S-curve)
		ChargerRules.ChargeAt(definition, seconds): number -- charge after holding `seconds`
		ChargerRules.Range(definition, charge)             -- lerp(44, 108, c)
		ChargerRules.Damage(definition, charge)            -- 160 at full, else lerp(40, 99.2, c)
		ChargerRules.InkCost(definition, charge)           -- 18 x max(0.12, c)
		ChargerRules.HitRadius(definition)                 -- the Hitscan radius (added to the hurtbox radius)
		ChargerRules.LinePoints(definition, length): { number }   -- distances of the line splats
		ChargerRules.MoveSpeed(definition, charge)         -- lerp(16.8, 7.2, min(1, 3c))
		ChargerRules.CameraEffects(definition, charge): (fovKick, boom)
		ChargerRules.LaserWidth(definition, charge)
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type WeaponDefinition = WeaponData.WeaponDefinition

export type Params = {
	ChargeTime: number,
	TapPortion: number,
	TapCharge: number,
	MinCharge: number,
	StartInkFraction: number,
	RangeMin: number,
	RangeMax: number,
	DamageMin: number,
	DamagePartialMax: number,
	FullChargeThreshold: number,
	HitRadius: number,
	LinePaintEvery: number,
	LinePaintEndMargin: number,
	LinePaintProbe: number,
	LinePaintRadius: number,
	LinePaintStretch: number,
	EndSplatRadius: number,
	EndSplatStretch: number,
	MoveSpeedChargingStart: number,
	MoveSpeedCharging: number,
	ChargeSpeedRamp: number,
	RecoilPerCharge: number,
	FovKickFull: number,
	FovKickPerCharge: number,
	FullZoomThreshold: number,
	BoomPerCharge: number,
	ChargeTolerance: number,
	TelegraphInterval: number,
	TelegraphTtl: number,
	LaserWidthMin: number,
	LaserWidthMax: number,
	BeamWidth: number,
}

local ChargerRules = {}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function ChargerRules.Params(definition: WeaponDefinition): Params
	local block = definition.Charger
	if block == nil then
		error(string.format("ChargerRules: weapon %s has no Charger block", definition.Id), 2)
	end
	return block :: any
end

-- INKWAVE's S-curve: a quick first TapPortion (taps are useful), then linear to full at t = 1.
function ChargerRules.Curve(definition: WeaponDefinition, t: number): number
	local params = ChargerRules.Params(definition)
	local x = math.clamp(t, 0, 1)
	if x < params.TapPortion then
		return x * params.TapCharge / params.TapPortion
	end
	return params.TapCharge + (x - params.TapPortion) * (1 - params.TapCharge) / (1 - params.TapPortion)
end

function ChargerRules.ChargeAt(definition: WeaponDefinition, seconds: number): number
	local params = ChargerRules.Params(definition)
	return ChargerRules.Curve(definition, seconds / params.ChargeTime)
end

function ChargerRules.IsFull(definition: WeaponDefinition, charge: number): boolean
	return charge >= ChargerRules.Params(definition).FullChargeThreshold
end

function ChargerRules.Range(definition: WeaponDefinition, charge: number): number
	local params = ChargerRules.Params(definition)
	return lerp(params.RangeMin, params.RangeMax, math.clamp(charge, 0, 1))
end

function ChargerRules.Damage(definition: WeaponDefinition, charge: number): number
	local params = ChargerRules.Params(definition)
	if ChargerRules.IsFull(definition, charge) then
		return definition.Damage
	end
	return lerp(params.DamageMin, params.DamagePartialMax, math.clamp(charge, 0, 1))
end

function ChargerRules.InkCost(definition: WeaponDefinition, charge: number): number
	local params = ChargerRules.Params(definition)
	return definition.InkCost * math.max(params.MinCharge, math.clamp(charge, 0, 1))
end

-- Hitscan radius: INKWAVE hits within 0.52 m of the capsule axis; the hurtbox already covers
-- Radius x ProjectileRadiusScale of it.
function ChargerRules.HitRadius(definition: WeaponDefinition): number
	return math.max(0, ChargerRules.Params(definition).HitRadius - Hurtbox.HitDistance(0))
end

-- Distances along the beam where the line splats land (from LinePaintEvery to length - margin).
function ChargerRules.LinePoints(definition: WeaponDefinition, length: number): { number }
	local params = ChargerRules.Params(definition)
	local points: { number } = {}
	local s = params.LinePaintEvery
	while s < length - params.LinePaintEndMargin do
		table.insert(points, s)
		s += params.LinePaintEvery
	end
	return points
end

function ChargerRules.MoveSpeed(definition: WeaponDefinition, charge: number): number
	local params = ChargerRules.Params(definition)
	return lerp(params.MoveSpeedChargingStart, params.MoveSpeedCharging, math.min(1, charge * params.ChargeSpeedRamp))
end

function ChargerRules.CameraEffects(definition: WeaponDefinition, charge: number): (number, number)
	local params = ChargerRules.Params(definition)
	local fov = if charge >= params.FullZoomThreshold then params.FovKickFull else params.FovKickPerCharge * charge
	return fov, params.BoomPerCharge * charge
end

function ChargerRules.LaserWidth(definition: WeaponDefinition, charge: number): number
	local params = ChargerRules.Params(definition)
	return lerp(params.LaserWidthMin, params.LaserWidthMax, math.clamp(charge, 0, 1))
end

return table.freeze(ChargerRules)
