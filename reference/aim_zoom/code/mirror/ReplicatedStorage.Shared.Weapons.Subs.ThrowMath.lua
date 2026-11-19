--!strict
--[[
	ThrowMath — INKWAVE's throw formula (weapons.js:995-999), shared by the Ink Grenade and the Ink
	Tempest canister on the server (authoritative), the client (prediction, arc preview) and bots.

		pitch    = clamp(aimPitch + PitchOffset, MinPitch, MaxPitch)
		velocity = flatAim * cos(pitch) * Speed + up * (sin(pitch) * Speed + UpBoost)
		           + InheritVelocity * (thrower's horizontal velocity, clamped to maxInherit)

	API (pure):
		ThrowMath.AimPitch(direction): number                                   -- radians
		ThrowMath.FlatDirection(direction, fallback?): Vector3                  -- horizontal unit
		ThrowMath.LaunchPitch(aimPitch, throw): number
		ThrowMath.LaunchVelocity(direction, throw, throwerVelocity?, maxInherit?, fallbackFlat?): Vector3
		ThrowMath.SpawnOrigin(feet, throw): Vector3                            -- feet + SpawnHeight
	`throw` is a SubWeaponConfig / SpecialConfig `Throw` block.
	Owner: Chat 11.
]]

export type ThrowParams = {
	SpawnHeight: number,
	Speed: number,
	PitchOffset: number,
	MinPitch: number,
	MaxPitch: number,
	UpBoost: number,
	InheritVelocity: number,
}

local DEFAULT_FLAT = Vector3.new(0, 0, -1)

local ThrowMath = {}

-- Aim pitch in radians of a (not necessarily unit) direction.
function ThrowMath.AimPitch(direction: Vector3): number
	local magnitude = direction.Magnitude
	if magnitude < 1e-9 then
		return 0
	end
	return math.asin(math.clamp(direction.Y / magnitude, -1, 1))
end

-- Horizontal unit direction; `fallback` (default -Z) when the aim is (nearly) vertical.
function ThrowMath.FlatDirection(direction: Vector3, fallback: Vector3?): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude > 1e-6 then
		return flat.Unit
	end
	local backup = fallback or DEFAULT_FLAT
	local flatBackup = Vector3.new(backup.X, 0, backup.Z)
	return if flatBackup.Magnitude > 1e-6 then flatBackup.Unit else DEFAULT_FLAT
end

function ThrowMath.LaunchPitch(aimPitch: number, throw: ThrowParams): number
	return math.clamp(aimPitch + throw.PitchOffset, throw.MinPitch, throw.MaxPitch)
end

--[[
	Launch velocity for an aim `direction` (the camera look direction). `throwerVelocity` is the
	thrower's velocity (only its horizontal part is inherited, clamped to `maxInherit` studs/s).
]]
function ThrowMath.LaunchVelocity(
	direction: Vector3,
	throw: ThrowParams,
	throwerVelocity: Vector3?,
	maxInherit: number?,
	fallbackFlat: Vector3?
): Vector3
	local flat = ThrowMath.FlatDirection(direction, fallbackFlat)
	local pitch = ThrowMath.LaunchPitch(ThrowMath.AimPitch(direction), throw)
	local speed = throw.Speed
	local velocity = flat * (math.cos(pitch) * speed) + Vector3.new(0, math.sin(pitch) * speed + throw.UpBoost, 0)
	if throwerVelocity ~= nil then
		local horizontal = Vector3.new(throwerVelocity.X, 0, throwerVelocity.Z)
		local cap = maxInherit or math.huge
		local magnitude = horizontal.Magnitude
		if magnitude ~= magnitude then
			horizontal = Vector3.zero
		elseif magnitude > cap then
			horizontal = horizontal * (cap / magnitude)
		end
		velocity += horizontal * throw.InheritVelocity
	end
	return velocity
end

function ThrowMath.SpawnOrigin(feet: Vector3, throw: ThrowParams): Vector3
	return feet + Vector3.new(0, throw.SpawnHeight, 0)
end

return table.freeze(ThrowMath)
