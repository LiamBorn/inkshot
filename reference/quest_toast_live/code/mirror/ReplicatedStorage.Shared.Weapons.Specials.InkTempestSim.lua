--!strict
--[[
	InkTempestSim — Ink Tempest's canister and cloud rules (INKWAVE weapons.js:1019-1031, 1062-1086,
	1302-1328), pure so the server (authoritative rain paint and damage), clients (visual cloud) and
	specs agree.

	* Canister: thrown like a Ink Grenade (ThrowMath, 64 studs/s), simulated by BombSim WITHOUT bounce:
	  the cloud forms at the first contact with the world ("Contact") or at CanisterLifetime mid-air
	  ("Expired"); a canister that falls below the kill plane is lost.
	* Cloud: centred Cloud.Height above the ground under the canister (probe <= GroundProbeLength
	  from GroundProbeLift above it; no ground -> above the canister). It drifts at DriftSpeed along
	  the horizontal throw direction (through walls) for Duration seconds; rain and damage while
	  t < Duration - RainStopsBefore.
	* Rain paint: one splat every Rain.Interval at a uniform random point of the Radius disc,
	  projected down; damage: DamagePerSecond x TickInterval per tick to hostile combatants whose feet
	  are inside the column (horizontal distance <= Radius, feet below the cloud centre) with a clear
	  line from feet + BodyHeight to (feet.X, cloud.Y - CloudClearance, feet.Z).

	API:
		InkTempestSim.CanisterParams(def): BombSim.Params
		InkTempestSim.CloudCenter(canister, groundY?, def): Vector3
		InkTempestSim.DriftDirection(velocity): Vector3
		InkTempestSim.CloudPosition(start, direction, elapsed, def): Vector3
		InkTempestSim.IsRaining(elapsed, def): boolean
		InkTempestSim.IsOver(elapsed, def): boolean
		InkTempestSim.VisualScale(elapsed, def): number
		InkTempestSim.InColumn(cloud, feet, def): boolean
		InkTempestSim.RainOffset(rng, def): Vector3                      -- horizontal offset in the disc
		InkTempestSim.RainRadius(rng, def): number
		InkTempestSim.DamagePerTick(def): number
		InkTempestSim.LosPoints(cloud, feet, def): (Vector3, Vector3)
		InkTempestSim.ThrowLockVelocity(velocity, dt, def, gravity, grounded): Vector3
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)

local InkTempestSim = {}

function InkTempestSim.CanisterParams(def: any): BombSim.Params
	return {
		Gravity = def.Gravity,
		Bounce = nil,
		ContactOffset = def.CanisterSurfaceOffset,
		Fuse = nil,
		KillPlaneY = SubWeaponConfig.Framework.KillPlaneY,
		MaxLifetime = def.CanisterLifetime,
	}
end

function InkTempestSim.CloudCenter(canister: Vector3, groundY: number?, def: any): Vector3
	local base = if groundY ~= nil then groundY else canister.Y
	return Vector3.new(canister.X, base + def.Cloud.Height, canister.Z)
end

-- Horizontal unit direction of the throw (the drift); zero when thrown straight up.
function InkTempestSim.DriftDirection(velocity: Vector3): Vector3
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	return if flat.Magnitude > 1e-6 then flat.Unit else Vector3.zero
end

function InkTempestSim.CloudPosition(start: Vector3, direction: Vector3, elapsed: number, def: any): Vector3
	return start + direction * (def.Cloud.DriftSpeed * math.max(0, elapsed))
end

function InkTempestSim.IsRaining(elapsed: number, def: any): boolean
	return elapsed >= 0 and elapsed < def.Cloud.Duration - def.Cloud.RainStopsBefore
end

function InkTempestSim.IsOver(elapsed: number, def: any): boolean
	return elapsed >= def.Cloud.Duration
end

-- INKWAVE's cloud scale: grows over GrowTime (ease-out cubic), fades over the last FadeTime.
function InkTempestSim.VisualScale(elapsed: number, def: any): number
	local cloud = def.Cloud
	local grow = math.clamp(elapsed / cloud.GrowTime, 0, 1)
	local fade = math.clamp((cloud.Duration - elapsed) / cloud.FadeTime, 0, 1)
	return (0.3 + 0.7 * (1 - (1 - grow) ^ 3)) * (0.2 + 0.8 * fade)
end

function InkTempestSim.InColumn(cloud: Vector3, feet: Vector3, def: any): boolean
	local dx = feet.X - cloud.X
	local dz = feet.Z - cloud.Z
	local radius = def.Cloud.Radius
	return dx * dx + dz * dz <= radius * radius and feet.Y <= cloud.Y
end

-- Uniform point of the rain disc (INKWAVE: angle U(0, 2pi), r = sqrt(U) * radius).
function InkTempestSim.RainOffset(rng: Random, def: any): Vector3
	local angle = rng:NextNumber() * math.pi * 2
	local distance = math.sqrt(rng:NextNumber()) * def.Cloud.Radius
	return Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
end

function InkTempestSim.RainRadius(rng: Random, def: any): number
	local rain = def.Rain
	return rain.RadiusMin + rng:NextNumber() * (rain.RadiusMax - rain.RadiusMin)
end

function InkTempestSim.DamagePerTick(def: any): number
	return def.Damage.PerSecond * def.Damage.TickInterval
end

-- Line of sight endpoints: the victim's body -> just under the cloud, straight above the victim.
function InkTempestSim.LosPoints(cloud: Vector3, feet: Vector3, def: any): (Vector3, Vector3)
	local damage = def.Damage
	return feet + Vector3.new(0, damage.BodyHeight, 0), Vector3.new(feet.X, cloud.Y - damage.CloudClearance, feet.Z)
end

-- The thrower during the throw lock: horizontal speed decays, gravity while airborne (INKWAVE actor.js:785-793).
function InkTempestSim.ThrowLockVelocity(velocity: Vector3, dt: number, def: any, gravity: number, grounded: boolean): Vector3
	local decay = math.exp(-def.ThrowSpeedDecay * dt)
	local vertical = if grounded then 0 else velocity.Y - gravity * dt
	return Vector3.new(velocity.X * decay, vertical, velocity.Z * decay)
end

return table.freeze(InkTempestSim)
