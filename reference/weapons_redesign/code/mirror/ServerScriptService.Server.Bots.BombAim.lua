--!strict
--[[
	BombAim — the camera-style aim a bot sends with a throw (Ink Grenade, Ink Tempest canister) so the
	arc's first contact lands on a target point. Closed form on the shared throw formula
	(Shared/Weapons/Subs/ThrowMath: launch pitch = aim pitch + PitchOffset, clamped; speed; UpBoost;
	InheritVelocity x the thrower's horizontal velocity, clamped) and the config gravity, no drag
	(BombSim has none): scan the launch pitch, keep the landing closest to the target on the low arc,
	refine. The sideways part of the inherited velocity is cancelled by turning the flat aim.
	`maxTime` caps the flight (the Ink Tempest canister forms its cloud at CanisterLifetime even in
	mid-air). A target beyond reach gets the farthest throw. Pure; cheap enough for a bot tick.
	SolveBomb: a bouncing bomb keeps rolling after its first floor contact until the fuse ends; the roll
	(simulated with the shared BombSim on a flat floor at the target's height) is taken off the aim so
	the EXPLOSION lands on the target.
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)

export type ThrowParams = {
	Speed: number,
	PitchOffset: number,
	MinPitch: number,
	MaxPitch: number,
	UpBoost: number,
	InheritVelocity: number,
}

local BombAim = {}

local COARSE = 0.05
local FINE = 0.005

--[[
	Horizontal distance travelled toward the target when a throw launched at `pitch` first descends
	through `height` (or when `maxTime` runs out), nil when it never gets that high. `along` / `side` are
	the inherited horizontal velocity along and across the line to the target.
]]
function BombAim.Landing(
	throw: ThrowParams,
	gravity: number,
	pitch: number,
	height: number,
	along: number,
	side: number?,
	maxTime: number?
): number?
	local horizontal = math.cos(pitch) * throw.Speed
	local across = side or 0
	local forward = math.sqrt(math.max(horizontal * horizontal - across * across, 0)) + along
	local vy = math.sin(pitch) * throw.Speed + throw.UpBoost
	local disc = vy * vy - 2 * gravity * height
	local t: number
	if disc < 0 then
		if maxTime == nil then
			return nil
		end
		t = maxTime
	else
		t = (vy + math.sqrt(disc)) / gravity
		if maxTime ~= nil and t > maxTime then
			t = maxTime
		end
	end
	return forward * t
end

--[[
	The aim direction (unit) for a throw from `origin` (the server's spawn point) to `target`, and the
	expected miss in studs (0 when reachable). `throwerVelocity` (optional) is inherited like the
	server does it (horizontal, clamped to `maxInherit`).
]]
function BombAim.Solve(
	origin: Vector3,
	target: Vector3,
	throw: ThrowParams,
	gravity: number,
	throwerVelocity: Vector3?,
	maxInherit: number?,
	maxTime: number?
): (Vector3, number)
	local delta = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	local distance = delta.Magnitude
	local flat = if distance > 1e-3 then delta / distance else Vector3.new(0, 0, -1)
	local perpendicular = Vector3.new(-flat.Z, 0, flat.X)
	local height = target.Y - origin.Y
	local along, side = 0, 0
	if throwerVelocity ~= nil then
		local horizontal = Vector3.new(throwerVelocity.X, 0, throwerVelocity.Z)
		local cap = maxInherit or math.huge
		local magnitude = horizontal.Magnitude
		if magnitude ~= magnitude then
			horizontal = Vector3.zero
		elseif magnitude > cap then
			horizontal *= cap / magnitude
		end
		horizontal *= throw.InheritVelocity
		along = horizontal:Dot(flat)
		side = horizontal:Dot(perpendicular)
	end

	-- Coarse scan, low arc first.
	local bestPitch, bestMiss, farthest, farthestPitch = throw.MinPitch, math.huge, -math.huge, throw.MinPitch
	local pitch = throw.MinPitch
	while pitch <= throw.MaxPitch + 1e-9 do
		local landing = BombAim.Landing(throw, gravity, pitch, height, along, side, maxTime)
		if landing ~= nil then
			if landing > farthest then
				farthest, farthestPitch = landing, pitch
			end
			local miss = math.abs(landing - distance)
			if miss < bestMiss - 1e-6 then
				bestPitch, bestMiss = pitch, miss
			end
		end
		pitch += COARSE
	end
	if bestMiss == math.huge then
		bestPitch = farthestPitch
	end
	-- Refine around the best coarse pitch.
	local low, high = math.max(throw.MinPitch, bestPitch - COARSE), math.min(throw.MaxPitch, bestPitch + COARSE)
	pitch = low
	while pitch <= high + 1e-9 do
		local landing = BombAim.Landing(throw, gravity, pitch, height, along, side, maxTime)
		if landing ~= nil then
			local miss = math.abs(landing - distance)
			if miss < bestMiss then
				bestPitch, bestMiss = pitch, miss
			end
		end
		pitch += FINE
	end
	-- Turn the flat aim against the sideways drift: flat*H + side*perpendicular must point at the target.
	local horizontal = math.cos(bestPitch) * throw.Speed
	local aimFlat = flat
	if horizontal > math.abs(side) + 1e-6 and side ~= 0 then
		aimFlat = (flat * math.sqrt(horizontal * horizontal - side * side) - perpendicular * side) / horizontal
	end
	local aimPitch = bestPitch - throw.PitchOffset
	local direction = aimFlat * math.cos(aimPitch) + Vector3.new(0, math.sin(aimPitch), 0)
	return direction.Unit, if bestMiss == math.huge then distance else bestMiss
end

-- A SubWeaponConfig.Subs entry's physics (Throw, Gravity, Bounce, Fuse).
export type BombParams = {
	Throw: ThrowParams,
	Gravity: number,
	Bounce: BombSim.BounceParams?,
	Fuse: number?,
}

local function flatFloor(y: number): BombSim.World
	return {
		Raycast = function(origin: Vector3, displacement: Vector3): BombSim.Hit?
			local startY, endY = origin.Y, origin.Y + displacement.Y
			if displacement.Y >= 0 or startY < y or endY > y then
				return nil
			end
			local fraction = (startY - y) / (startY - endY)
			return { Position = origin + displacement * fraction, Normal = Vector3.yAxis, Instance = nil, Fraction = fraction }
		end,
	}
end

--[[
	Where a bomb thrown with `direction` explodes on a flat floor at height `floorY` (BombSim: the same
	integrator, bounces and fuse as BombService), or nil when it never does.
]]
function BombAim.Explosion(
	origin: Vector3,
	direction: Vector3,
	bomb: BombParams,
	floorY: number,
	throwerVelocity: Vector3?,
	maxInherit: number?,
	step: number
): Vector3?
	local velocity = ThrowMath.LaunchVelocity(direction, bomb.Throw :: any, throwerVelocity, maxInherit)
	local state = BombSim.newState(origin, velocity)
	local params: BombSim.Params = {
		Gravity = bomb.Gravity,
		Bounce = bomb.Bounce,
		Fuse = bomb.Fuse,
		KillPlaneY = floorY - 64,
		MaxLifetime = 6,
	}
	local world = flatFloor(floorY)
	local events: { BombSim.Event } = {}
	while BombSim.Step(state, params, world, step, events) do
	end
	for _, event in events do
		if event.Kind == "Explode" or event.Kind == "Contact" then
			return event.Position
		end
	end
	return nil
end

--[[
	The aim for a bouncing bomb (Ink Grenade) so it EXPLODES at `target` on a flat floor: the first
	contact is solved in closed form, then the roll after it (bounces until the fuse ends, simulated with
	BombSim) is taken off the aim distance; two corrections. Returns (direction, expected miss).
]]
function BombAim.SolveBomb(
	origin: Vector3,
	target: Vector3,
	bomb: BombParams,
	throwerVelocity: Vector3?,
	maxInherit: number?,
	step: number
): (Vector3, number)
	local direction, miss = BombAim.Solve(origin, target, bomb.Throw, bomb.Gravity, throwerVelocity, maxInherit)
	if bomb.Bounce == nil or bomb.Fuse == nil then
		return direction, miss
	end
	local delta = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
	local distance = delta.Magnitude
	if distance < 1e-3 then
		return direction, miss
	end
	local flat = delta / distance
	local aimDistance = distance
	local bestDirection, bestMiss = direction, math.huge
	for _ = 1, 3 do
		local explosion = BombAim.Explosion(origin, direction, bomb, target.Y, throwerVelocity, maxInherit, step)
		if explosion == nil then
			break
		end
		local reached = Vector3.new(explosion.X - origin.X, 0, explosion.Z - origin.Z)
		local along = reached:Dot(flat)
		local offLine = (reached - flat * along).Magnitude
		local error = along - distance
		local total = math.sqrt(error * error + offLine * offLine)
		if total < bestMiss then
			bestDirection, bestMiss = direction, total
		end
		if math.abs(error) < 0.25 then
			break
		end
		aimDistance = math.max(1, aimDistance - error)
		local aimAt = Vector3.new(origin.X, target.Y, origin.Z) + flat * aimDistance
		direction = BombAim.Solve(origin, aimAt, bomb.Throw, bomb.Gravity, throwerVelocity, maxInherit)
	end
	return bestDirection, bestMiss
end

return table.freeze(BombAim)
