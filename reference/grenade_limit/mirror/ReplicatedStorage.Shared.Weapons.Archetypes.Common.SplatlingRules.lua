--!strict
--[[
	SplatlingRules — the Gyre Splatling rules shared by the client archetype, the server behaviour, bots
	and specs (INKWAVE_Weapons.md §B.7; weapons.js:337-383).

		SplatlingRules.Params(definition): Params
		SplatlingRules.ChargeAt(definition, seconds): number   -- linear spin-up, full at ChargeTime
		SplatlingRules.BurstDuration(definition, charge)       -- lerp(0.3, 1.7, c)
		SplatlingRules.MaxShots(definition, charge)            -- shots a stream holds (5 tap, 26 full)
		SplatlingRules.MoveSpeed(definition, charge)           -- lerp(18, 9.6, min(1, 2.5c)) while spinning up
		SplatlingRules.CameraEffects(definition, charge): (fovKick, boom)
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type WeaponDefinition = WeaponData.WeaponDefinition

export type Params = {
	ChargeTime: number,
	StartInk: number,
	BurstMin: number,
	BurstMax: number,
	CooldownAfterStream: number,
	MoveSpeedChargingStart: number,
	MoveSpeedCharging: number,
	ChargeRamp: number,
	FovKickFull: number,
	FovKickPerCharge: number,
	FullZoomThreshold: number,
	BoomPerCharge: number,
	ChargeTolerance: number,
	StreamTolerance: number,
	FirstShotDelay: number,
}

local SplatlingRules = {}

function SplatlingRules.Params(definition: WeaponDefinition): Params
	local block = definition.Splatling
	if block == nil then
		error(string.format("SplatlingRules: weapon %s has no Splatling block", definition.Id), 2)
	end
	return block :: any
end

function SplatlingRules.ChargeAt(definition: WeaponDefinition, seconds: number): number
	return math.clamp(seconds / SplatlingRules.Params(definition).ChargeTime, 0, 1)
end

function SplatlingRules.BurstDuration(definition: WeaponDefinition, charge: number): number
	local params = SplatlingRules.Params(definition)
	return params.BurstMin + (params.BurstMax - params.BurstMin) * math.clamp(charge, 0, 1)
end

-- Seconds from the first stream shot to the end of the burst (the first shot leaves FirstShotDelay
-- after the release).
function SplatlingRules.StreamWindow(definition: WeaponDefinition, charge: number): number
	return SplatlingRules.BurstDuration(definition, charge) - SplatlingRules.Params(definition).FirstShotDelay
end

-- Shots at first, first + interval, ... strictly inside the burst (INKWAVE: 5 tap, 10 / 15 / 21 at
-- 25 / 50 / 75 %, 26 full).
function SplatlingRules.MaxShots(definition: WeaponDefinition, charge: number): number
	return math.ceil(SplatlingRules.StreamWindow(definition, charge) / definition.FireInterval - 1e-9)
end

function SplatlingRules.MoveSpeed(definition: WeaponDefinition, charge: number): number
	local params = SplatlingRules.Params(definition)
	local t = math.min(1, charge * params.ChargeRamp)
	return params.MoveSpeedChargingStart + (params.MoveSpeedCharging - params.MoveSpeedChargingStart) * t
end

function SplatlingRules.CameraEffects(definition: WeaponDefinition, charge: number): (number, number)
	local params = SplatlingRules.Params(definition)
	local fov = if charge >= params.FullZoomThreshold then params.FovKickFull else params.FovKickPerCharge * charge
	return fov, params.BoomPerCharge * charge
end

return table.freeze(SplatlingRules)
