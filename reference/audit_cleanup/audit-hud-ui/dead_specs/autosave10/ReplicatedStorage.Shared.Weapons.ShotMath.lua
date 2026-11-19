--!strict
--[[
	ShotMath — deterministic shot helpers shared by clients, the server and bots.

		ShotMath.ShotSeed(combatantId, seq): number         -- spread/visual seed both sides derive
		ShotMath.MixSeed(seed, salt): number                -- derived streams (paint jitter, drops, ...)
		ShotMath.GetFeet(rootPosition): Vector3              -- gameplay root centre -> feet
		ShotMath.GetChest(feet, squid?): Vector3            -- INKWAVE chest (feet + 1.05 m / 0.4 m)
		ShotMath.GetMuzzle(chest, aimDirection): Vector3     -- gameplay muzzle (Framework.Muzzle*)
		ShotMath.GetFallbackOrigin(chest, aimDirection): Vector3   -- muzzle inside geometry
		ShotMath.Converge(muzzle, aimPoint, cameraForward): Vector3 -- muzzle -> aim point (INKWAVE :680-686)

	The gameplay muzzle comes from the root and config offsets only (never from visual rig parts), so
	the server validates the same point a client fires from whatever its avatar looks like.
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)

local FRAMEWORK = WeaponConfig.Framework
local UP = Vector3.yAxis
local TWO_32 = 4294967296
local SEED_MODULO = 2147483647

local ShotMath = {}

-- (a * b) mod 2^32 without losing precision in doubles.
local function mul32(a: number, b: number): number
	local low = a % 65536
	local high = (a - low) / 65536
	return (low * b + ((high * b) % 65536) * 65536) % TWO_32
end

local function avalanche(value: number): number
	local h = value % TWO_32
	h = bit32.bxor(h, bit32.rshift(h, 16))
	h = mul32(h, 0x45D9F3B)
	h = bit32.bxor(h, bit32.rshift(h, 16))
	h = mul32(h, 0x45D9F3B)
	h = bit32.bxor(h, bit32.rshift(h, 16))
	return h
end

-- Seed for shot `seq` of `combatantId` (identical on every machine; 0 .. 2^31 - 2).
function ShotMath.ShotSeed(combatantId: number, seq: number): number
	local mixed = avalanche(bit32.bxor(avalanche(combatantId % TWO_32), seq % TWO_32))
	return mixed % SEED_MODULO
end

-- A second, independent stream derived from a shot seed (e.g. salt 1 = paint jitter).
function ShotMath.MixSeed(seed: number, salt: number): number
	return avalanche(bit32.bxor(avalanche(seed % TWO_32), mul32(salt % TWO_32, 0x9E3779B1))) % SEED_MODULO
end

function ShotMath.GetFeet(rootPosition: Vector3): Vector3
	return rootPosition - Vector3.new(0, CharacterRig.GetFeetOffset(), 0)
end

function ShotMath.GetChest(feet: Vector3, squid: boolean?): Vector3
	local height = if squid then FRAMEWORK.ChestHeightSquid else FRAMEWORK.ChestHeightKid
	return feet + Vector3.new(0, height, 0)
end

-- Right-hand side of an aim direction (horizontal; +X when aiming along -Z).
local function rightOf(direction: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 1e-4 then
		return Vector3.xAxis
	end
	return flat.Unit:Cross(UP)
end

function ShotMath.GetMuzzle(chest: Vector3, aimDirection: Vector3): Vector3
	local aim = aimDirection.Unit
	return chest + rightOf(aim) * FRAMEWORK.MuzzleRight + UP * FRAMEWORK.MuzzleUp + aim * FRAMEWORK.MuzzleForward
end

function ShotMath.GetFallbackOrigin(chest: Vector3, aimDirection: Vector3): Vector3
	return chest + aimDirection.Unit * FRAMEWORK.MuzzleFallbackForward
end

--[[
	Shot direction from the muzzle to the crosshair point; the plain camera direction when the aim
	point is closer than Framework.MinConvergeDistance or behind the shooter.
]]
function ShotMath.Converge(muzzle: Vector3, aimPoint: Vector3, cameraForward: Vector3): Vector3
	local offset = aimPoint - muzzle
	if offset.Magnitude < FRAMEWORK.MinConvergeDistance or offset:Dot(cameraForward) <= 0 then
		return cameraForward.Unit
	end
	return offset.Unit
end

return table.freeze(ShotMath)
