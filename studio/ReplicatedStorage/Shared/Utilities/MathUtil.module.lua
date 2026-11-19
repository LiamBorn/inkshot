--!strict
--[[
	MathUtil — small pure math helpers shared by gameplay, camera and rendering code.

	Owner: Chat 01. Contract: Documentation/CONTRACTS.md §2 (MathUtil).
	Reference: INKWAVE src/core/ctx.js (lerp, damp, dampAngle, smoothstep, angleDiff) and
	src/game/weapons.js (cone spread) — MIT, same formulas unless noted.

	* Pure functions: no state, no allocation beyond the returned values. Hot-path helpers do not
	  validate their arguments (the type checker does); validate untrusted input with Assert/Schema
	  first. The exceptions (randomInCone) are documented on the function.
	* Angles are radians. Distances are studs (metersToStuds converts INKWAVE metres).
	* lerp/damp/approach accept numbers and vectors (Vector3, Vector2) of the same kind.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local TAU = 2 * math.pi
local PI = math.pi

-- Vectors shorter than this have no meaningful direction.
local EPSILON = 1e-6

local MathUtil = {}

MathUtil.EPSILON = EPSILON

-- a + (b - a) * t (not clamped).
function MathUtil.lerp<T>(a: T, b: T, t: number): T
	local from: any, to: any = a, b
	return from + (to - from) * t
end

--[[
	Frame-rate independent exponential smoothing of `a` towards `b`:
	lerp(a, b, 1 - exp(-lambda * dt)). Larger lambda = faster.
]]
function MathUtil.damp<T>(a: T, b: T, lambda: number, dt: number): T
	local from: any, to: any = a, b
	return from + (to - from) * (1 - math.exp(-lambda * dt))
end

-- Signed shortest rotation from angle `a` to angle `b`, wrapped to [-pi, pi].
function MathUtil.angleDiff(a: number, b: number): number
	local difference = (b - a) % TAU
	if difference > PI then
		difference -= TAU
	end
	return difference
end

-- Wraps an angle to [-pi, pi].
function MathUtil.wrapAngle(angle: number): number
	return MathUtil.angleDiff(0, angle)
end

-- damp for angles: takes the short way around (never spins through the long side of the circle).
function MathUtil.dampAngle(a: number, b: number, lambda: number, dt: number): number
	return a + MathUtil.angleDiff(a, b) * (1 - math.exp(-lambda * dt))
end

--[[
	Hermite smoothstep of x between edges a and b: 0 at/below a, 1 at/above b.
	When a == b it is a step: 0 below the edge, 1 at or above it.
]]
function MathUtil.smoothstep(a: number, b: number, x: number): number
	if a == b then
		return if x < a then 0 else 1
	end
	local t = (x - a) / (b - a)
	if t < 0 then
		t = 0
	elseif t > 1 then
		t = 1
	end
	return t * t * (3 - 2 * t)
end

-- Clamps x into [min, max] (INKWAVE semantics: min wins if the bounds are inverted; never errors).
function MathUtil.clamp(x: number, min: number, max: number): number
	if x < min then
		return min
	elseif x > max then
		return max
	end
	return x
end

-- (audit 2026-11-12, Modular) Each component of `v` clamped to [-limit, limit] (math.clamp per axis; ViewGun and
-- ViewFeel had a copy each).
function MathUtil.clampVector(v: Vector3, limit: Vector3): Vector3
	return Vector3.new(math.clamp(v.X, -limit.X, limit.X), math.clamp(v.Y, -limit.Y, limit.Y), math.clamp(v.Z, -limit.Z, limit.Z))
end

--[[
	Moves `current` towards `target` by at most `maxDelta` (>= 0) without overshooting. For vectors
	the step is measured along the straight line between them.
]]
function MathUtil.approach<T>(current: T, target: T, maxDelta: number): T
	local from: any, to: any = current, target
	local step = if maxDelta > 0 then maxDelta else 0
	if type(from) == "number" then
		if from < to then
			return math.min(from + step, to) :: any
		end
		return math.max(from - step, to) :: any
	end
	local offset = to - from
	local distance = offset.Magnitude
	if distance <= step then
		return to
	end
	return from + offset * (step / distance)
end

-- True for real numbers that are not NaN or +/-inf. False for every non-number.
function MathUtil.isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- True for a Vector3 whose components are all finite.
function MathUtil.isFiniteVector3(value: any): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local x, y, z = value.X, value.Y, value.Z
	return x == x
		and y == y
		and z == z
		and x ~= math.huge
		and x ~= -math.huge
		and y ~= math.huge
		and y ~= -math.huge
		and z ~= math.huge
		and z ~= -math.huge
end

-- v normalised, or `fallback` when v is (nearly) zero, NaN or infinite.
function MathUtil.safeUnit(v: Vector3, fallback: Vector3): Vector3
	local magnitude = v.Magnitude
	if magnitude > EPSILON and magnitude < math.huge then
		return v / magnitude
	end
	return fallback
end

-- v with its vertical component removed.
function MathUtil.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

--[[
	Rotates `v` towards the direction of `target` by at most `maxRadians`, keeping v's length.
	Returns target's direction scaled to |v| when within reach. Returns v unchanged when v or target
	is (nearly) zero or maxRadians <= 0. Opposite vectors turn about a horizontal axis when possible.
]]
function MathUtil.rotateTowards(v: Vector3, target: Vector3, maxRadians: number): Vector3
	local length = v.Magnitude
	local targetLength = target.Magnitude
	if not (length > EPSILON) or not (targetLength > EPSILON) or not (maxRadians > 0) then
		return v
	end
	local from = v / length
	local to = target / targetLength
	local cross = from:Cross(to)
	local sinAngle = cross.Magnitude
	local angle = math.atan2(sinAngle, from:Dot(to))
	if angle <= maxRadians then
		return to * length
	end
	local axis: Vector3
	if sinAngle > EPSILON then
		axis = cross / sinAngle
	else
		-- Opposite directions: any axis perpendicular to `from` works. Prefer the vertical axis (a
		-- horizontal turn); a vertical `from` turns about the x axis instead.
		axis = Vector3.yAxis - from * from.Y
		if axis.Magnitude < EPSILON then
			axis = Vector3.xAxis - from * from.X
		end
		axis = axis.Unit
	end
	-- Rodrigues' rotation for an axis perpendicular to `from`.
	local rotated = from * math.cos(maxRadians) + axis:Cross(from) * math.sin(maxRadians)
	return rotated * length
end

--[[
	A random unit vector within `halfAngleRadians` of `direction`, drawn from `rng` (a Random, so the
	result is deterministic for a seed). Like INKWAVE's weapon spread, the deviation angle is
	halfAngle * sqrt(u) (uniform over the cone's disc) around a random roll; unlike it there is no
	vertical squash (weapon-specific shaping belongs to the weapon code).
	Validates: `direction` must be a finite non-zero Vector3 and `rng` a Random (errors otherwise).
]]
function MathUtil.randomInCone(direction: Vector3, halfAngleRadians: number, rng: Random): Vector3
	if typeof(rng) ~= "Random" then
		error(string.format("MathUtil.randomInCone: rng must be a Random (got %s)", typeof(rng)), 2)
	end
	local length = if typeof(direction) == "Vector3" then direction.Magnitude else 0
	if not (length > EPSILON and length < math.huge) then
		error("MathUtil.randomInCone: direction must be a finite, non-zero Vector3", 2)
	end
	local axis = direction / length
	local halfAngle = if halfAngleRadians > PI then PI else halfAngleRadians
	if not (halfAngle > 0) then
		return axis
	end
	local deviation = halfAngle * math.sqrt(rng:NextNumber())
	local roll = rng:NextNumber() * TAU
	-- Orthonormal basis around the axis: horizontal "right" (INKWAVE), x-axis fallback when vertical.
	local right = Vector3.new(-axis.Z, 0, axis.X)
	if right.Magnitude < EPSILON then
		right = Vector3.xAxis - axis * axis.X
	end
	right = right.Unit
	local up = axis:Cross(right)
	local sideways = right * math.cos(roll) + up * math.sin(roll)
	return (axis * math.cos(deviation) + sideways * math.sin(deviation)).Unit
end

-- INKWAVE metres to studs (WorldConfig.StudsPerMeter, 4).
function MathUtil.metersToStuds(meters: number): number
	return meters * WorldConfig.StudsPerMeter
end

return MathUtil
