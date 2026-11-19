--!strict
--[[
	Spread — bloom and spread-cone sampling shared by client prediction and server resolution
	(INKWAVE weapons.js:68-85, 688-697).

	Bloom model (the SAME function on client and server, computed from shot times, so a client
	predicts the server's cone exactly):
		bloom before a shot = max(0, bloomAfterPrevious - max(0, gap - interval) / recoveryTime)
		bloom after a shot  = min(1, bloomBefore + bloomPerShot)
		cone (degrees)      = (grounded ? Ground : Air) * lerp(FirstShotScale, 1, bloom)
	Decision (GAMEPLAY.md §5 open question "bloom that never recovers while holding fire", owner
	Chat 07): bloom recovers whenever no shot left for longer than one fire interval (trigger released
	OR held while out of ink / unable to fire); continuous fire keeps it at the INKWAVE maximum.

	Sampling: offset angle r = cone * sqrt(U) (uniform over the disc), direction theta uniform,
	vertical component x Framework.SpreadVerticalScale (0.55). Offsets are applied in yaw/pitch space.
	Owner: Chat 07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)

export type Params = {
	Ground: number,
	Air: number,
	FirstShotScale: number,
	BloomPerShot: number,
	BloomRecoveryTime: number,
}

local VERTICAL_SCALE = WeaponConfig.Framework.SpreadVerticalScale
local MAX_PITCH = math.rad(89)

local Spread = {}

function Spread.BloomBeforeShot(bloomAfterPrevious: number, gap: number, interval: number, recoveryTime: number): number
	local idle = gap - interval
	if idle <= 0 then
		return math.clamp(bloomAfterPrevious, 0, 1)
	end
	return math.max(0, math.min(1, bloomAfterPrevious) - idle / recoveryTime)
end

function Spread.BloomAfterShot(bloomBefore: number, bloomPerShot: number): number
	return math.clamp(bloomBefore + bloomPerShot, 0, 1)
end

function Spread.ConeDegrees(params: Params, grounded: boolean, bloom: number): number
	local base = if grounded then params.Ground else params.Air
	local scale = params.FirstShotScale + (1 - params.FirstShotScale) * math.clamp(bloom, 0, 1)
	return base * scale
end

-- Yaw and pitch offsets (radians) for one shot; consumes two numbers from `rng`.
function Spread.Sample(rng: Random, coneDegrees: number, verticalScale: number?): (number, number)
	local radius = math.rad(math.max(coneDegrees, 0)) * math.sqrt(rng:NextNumber())
	local theta = rng:NextNumber() * 2 * math.pi
	return radius * math.cos(theta), radius * math.sin(theta) * (verticalScale or VERTICAL_SCALE)
end

-- Roblox yaw/pitch of a direction: CFrame.fromOrientation(pitch, yaw, 0).LookVector == direction.
function Spread.ToYawPitch(direction: Vector3): (number, number)
	local unit = direction.Unit
	return math.atan2(-unit.X, -unit.Z), math.asin(math.clamp(unit.Y, -1, 1))
end

function Spread.FromYawPitch(yaw: number, pitch: number): Vector3
	local cosPitch = math.cos(pitch)
	return Vector3.new(-math.sin(yaw) * cosPitch, math.sin(pitch), -math.cos(yaw) * cosPitch)
end

function Spread.Apply(direction: Vector3, yawOffset: number, pitchOffset: number): Vector3
	local yaw, pitch = Spread.ToYawPitch(direction)
	return Spread.FromYawPitch(yaw + yawOffset, math.clamp(pitch + pitchOffset, -MAX_PITCH, MAX_PITCH))
end

-- The spread direction of a shot: `direction` offset by a sample of the cone drawn from `rng`.
function Spread.Deviate(direction: Vector3, coneDegrees: number, rng: Random): Vector3
	local yawOffset, pitchOffset = Spread.Sample(rng, coneDegrees)
	if yawOffset == 0 and pitchOffset == 0 then
		return direction.Unit
	end
	return Spread.Apply(direction, yawOffset, pitchOffset)
end

return table.freeze(Spread)
