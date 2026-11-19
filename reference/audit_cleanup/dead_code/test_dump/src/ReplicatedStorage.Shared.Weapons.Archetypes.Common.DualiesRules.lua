--!strict
--[[
	DualiesRules — (no weapon uses them since 2026-10-03) the Twinfin Dualies rules shared by the client archetype, the server behaviour, bots
	and specs (INKWAVE_Weapons.md §B.5; weapons.js:254-315).

		DualiesRules.Params(definition): Params               -- the typed `Dualies` block
		DualiesRules.Cone(definition, grounded, bloom, locked) -- degrees (locked turret: LockSpread)
		DualiesRules.Spacing(definition, locked)              -- seconds owed after a shot
		DualiesRules.HandOf(variant): Hand?                   -- "L" | "R" from a request Variant
		DualiesRules.NextHand(hand?): Hand                    -- alternation (INKWAVE fires left first)
		DualiesRules.MirrorOrigin(origin, direction): Vector3 -- the left pistol: the right muzzle mirrored
		DualiesRules.HandSolution(raw, hand, definition)       -- per-hand origin, convergence, ballistic pitch
		DualiesRules.RollDirection(moveInput, definition): Vector3?   -- unit roll direction or nil
		DualiesRules.RollTimes(startTime, definition): (rollEnd, lockUntil)
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type WeaponDefinition = WeaponData.WeaponDefinition

export type Hand = string -- "L" | "R"

export type Params = {
	RollDuration: number,
	RollPeakSpeed: number,
	RollDistance: number,
	RollInkCost: number,
	MaxRolls: number,
	RollMinMoveInput: number,
	LockTime: number,
	LockMoveSpeed: number,
	LockInterval: number,
	LockSpread: number,
	RollPaintRadius: number,
	RollPaintEvery: number,
	RollPaintHeight: number,
	RollGroundProbe: number,
	RollStateLead: number,
	RollTimeTolerance: number,
}

export type AimSolution = { Origin: Vector3, Direction: Vector3, AimPoint: Vector3 }

local FRAMEWORK = WeaponData.Framework
local UP = Vector3.yAxis

local DualiesRules = {}

function DualiesRules.Params(definition: WeaponDefinition): Params
	local block = definition.Dualies
	if block == nil then
		error(string.format("DualiesRules: weapon %s has no Dualies block", definition.Id), 2)
	end
	return block :: any
end

function DualiesRules.Cone(definition: WeaponDefinition, grounded: boolean, bloom: number, locked: boolean): number
	if locked then
		return DualiesRules.Params(definition).LockSpread
	end
	local spread = definition.Spread
	if spread == nil then
		error(string.format("DualiesRules: weapon %s has no Spread block", definition.Id), 2)
	end
	return Spread.ConeDegrees(spread, grounded, bloom)
end

function DualiesRules.Spacing(definition: WeaponDefinition, locked: boolean): number
	return if locked then DualiesRules.Params(definition).LockInterval else definition.FireInterval
end

function DualiesRules.HandOf(variant: any): Hand?
	if variant == "L" then
		return "L"
	elseif variant == "R" then
		return "R"
	end
	return nil
end

function DualiesRules.NextHand(hand: Hand?): Hand
	if hand == "L" then
		return "R"
	end
	return "L"
end

-- The left pistol: the gameplay (right) muzzle mirrored across the aim's vertical plane through the chest.
function DualiesRules.MirrorOrigin(origin: Vector3, direction: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local right = if flat.Magnitude < 1e-4 then Vector3.xAxis else flat.Unit:Cross(UP)
	return origin - right * (2 * FRAMEWORK.MuzzleRight)
end

--[[
	The launch solution for one hand from the context's raw solution (right muzzle, convergence, no
	ballistic correction): the left hand mirrors the origin and re-converges on the aim point; both get
	INKWAVE's ballistic pitch correction.
]]
function DualiesRules.HandSolution(raw: AimSolution, hand: Hand, definition: WeaponDefinition): AimSolution
	local origin = raw.Origin
	local direction = raw.Direction
	if hand == "L" then
		origin = DualiesRules.MirrorOrigin(raw.Origin, raw.Direction)
		direction = ShotMath.Converge(origin, raw.AimPoint, raw.Direction)
	end
	local projectile = definition.Projectile
	if projectile ~= nil and projectile.BallisticSolve then
		direction = Ballistics.CorrectDirection(origin, direction, raw.AimPoint, projectile.Speed, projectile, definition.Range)
	end
	return { Origin = origin, Direction = direction.Unit, AimPoint = raw.AimPoint }
end

-- The horizontal roll direction for a move input, or nil when the input is too small.
function DualiesRules.RollDirection(moveInput: Vector3, definition: WeaponDefinition): Vector3?
	local flat = Vector3.new(moveInput.X, 0, moveInput.Z)
	if flat.Magnitude < DualiesRules.Params(definition).RollMinMoveInput - 1e-3 or flat.Magnitude < 1e-3 then
		return nil
	end
	return flat.Unit
end

-- A roll starting at `startTime` ends at rollEnd; the planted turret lock lasts until lockUntil.
function DualiesRules.RollTimes(startTime: number, definition: WeaponDefinition): (number, number)
	local params = DualiesRules.Params(definition)
	local rollEnd = startTime + params.RollDuration
	return rollEnd, rollEnd + params.LockTime
end

return table.freeze(DualiesRules)
