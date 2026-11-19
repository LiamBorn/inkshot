--!strict
--[[
	SuperJumpMath — the pure Super Jump rules and arc (INKWAVE 53b9aa3 src/game/actor.js:690-761,
	Documentation/Reference/INKWAVE_Movement.md §11). No Roblox services, no state: SuperJumpModel and
	the specs call it.

	Every position here is a FEET point (the character's root centre sits
	CharacterRig.GetFeetOffset() above it). Distances are 3D (INKWAVE `from.distanceTo(to)`).

	  flight   duration = FlightBase + min(FlightExtraMax, distance * FlightPerStud)   (1.15 .. 1.75 s)
	  apex     ApexBase + ApexPerStud * distance studs above the straight from -> to line
	  arc      P(k) = lerp(from, to, easeInOut(k)) + up * sin(pi * k^ArcExponent) * apex, k = t / duration
	  form     kid once k > KidFormAtProgress (the landing pose)
	  invuln   duration + InvulnerableAfterFlight
	  landing  near a teammate: TeammateOffset short of them on the jumper's side, if the probe finds a
	           walkable, clear floor there; otherwise the teammate's own feet
	Owner: Chat 13.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)

local CONFIG = PlayerConfig.SuperJump
local UP = Vector3.yAxis

export type Flight = {
	From: Vector3,
	To: Vector3,
	Distance: number,
	Duration: number,
	Apex: number,
}

export type GroundHit = {
	Position: Vector3,
	Normal: Vector3,
}

local SuperJumpMath = {}

local function clamp01(x: number): number
	if x ~= x or x <= 0 then
		return 0
	elseif x >= 1 then
		return 1
	end
	return x
end

local function finiteVector(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < math.huge and math.abs(v.Y) < math.huge and math.abs(v.Z) < math.huge
end

-- Seconds of flight for a jump of `distance` studs.
function SuperJumpMath.FlightDuration(distance: number): number
	local d = if distance == distance and distance > 0 then distance else 0
	return CONFIG.FlightBase + math.min(CONFIG.FlightExtraMax, d * CONFIG.FlightPerStud)
end

-- Apex height (studs above the from -> to line) for a jump of `distance` studs.
function SuperJumpMath.ApexHeight(distance: number): number
	local d = if distance == distance and distance > 0 then distance else 0
	return CONFIG.ApexBase + CONFIG.ApexPerStud * d
end

-- Seconds of Invulnerable granted at launch (flight + tail).
function SuperJumpMath.InvulnerableTime(duration: number): number
	return duration + CONFIG.InvulnerableAfterFlight
end

-- Quadratic ease-in-out of the horizontal travel (0 -> 0, 0.5 -> 0.5, 1 -> 1).
function SuperJumpMath.HorizontalEase(k: number): number
	local x = clamp01(k)
	if x < 0.5 then
		return 2 * x * x
	end
	local u = -2 * x + 2
	return 1 - u * u / 2
end

-- Height above the from -> to line at progress k.
function SuperJumpMath.Lift(k: number, apex: number): number
	local x = clamp01(k)
	return math.sin(math.pi * (x ^ CONFIG.ArcExponent)) * apex
end

-- Progress at which the lift peaks (k^ArcExponent = 0.5, about 0.447).
function SuperJumpMath.ApexProgress(): number
	return 0.5 ^ (1 / CONFIG.ArcExponent)
end

-- Flight progress 0..1 after `elapsed` seconds.
function SuperJumpMath.Progress(elapsed: number, duration: number): number
	if not (duration > 0) then
		return 1
	end
	return clamp01(elapsed / duration)
end

-- True once the jumper shows the kid form (the landing pose).
function SuperJumpMath.IsKidForm(k: number): boolean
	return k > CONFIG.KidFormAtProgress
end

-- The whole flight from `from` to `to`.
function SuperJumpMath.PlanFlight(from: Vector3, to: Vector3): Flight
	if not finiteVector(from) or not finiteVector(to) then
		error("SuperJumpMath.PlanFlight: from and to must be finite Vector3s", 2)
	end
	local distance = (to - from).Magnitude
	return {
		From = from,
		To = to,
		Distance = distance,
		Duration = SuperJumpMath.FlightDuration(distance),
		Apex = SuperJumpMath.ApexHeight(distance),
	}
end

-- Feet position at progress k (clamped): exactly `From` at 0 and `To` at 1.
function SuperJumpMath.PositionAt(flight: Flight, k: number): Vector3
	local x = clamp01(k)
	if x >= 1 then
		return flight.To
	end
	return flight.From:Lerp(flight.To, SuperJumpMath.HorizontalEase(x)) + UP * SuperJumpMath.Lift(x, flight.Apex)
end

--[[
	Feet velocity at progress k, as a finite difference over `dt` seconds of flight (INKWAVE derives
	the velocity from the per-frame displacement; the analytic slope of k^0.86 is infinite at k = 0).
]]
function SuperJumpMath.VelocityAt(flight: Flight, k: number, dt: number): Vector3
	local step = if dt > 1e-4 then dt else 1e-4
	local duration = if flight.Duration > 0 then flight.Duration else 1
	local k0 = clamp01(k)
	local k1 = math.min(1, k0 + step / duration)
	if k1 <= k0 then
		k0 = math.max(0, k1 - step / duration)
	end
	local span = (k1 - k0) * duration
	if span <= 0 then
		return Vector3.zero
	end
	return (SuperJumpMath.PositionAt(flight, k1) - SuperJumpMath.PositionAt(flight, k0)) / span
end

-- Yaw (Roblox CFrame.Angles(0, yaw, 0) convention: look = (-sin yaw, 0, -cos yaw)) from a to b.
function SuperJumpMath.FacingYaw(from: Vector3, to: Vector3, fallback: number): number
	local dx, dz = to.X - from.X, to.Z - from.Z
	if dx * dx + dz * dz < 1e-6 then
		return fallback
	end
	return math.atan2(-dx, -dz)
end

--[[
	The point TeammateOffset studs short of the teammate, on the jumper's side (horizontally). When the
	jumper stands right above/below the teammate there is no side: the teammate's own feet.
]]
function SuperJumpMath.TeammateApproach(jumperFeet: Vector3, targetFeet: Vector3): Vector3
	local dx, dz = jumperFeet.X - targetFeet.X, jumperFeet.Z - targetFeet.Z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		return targetFeet
	end
	local offset = CONFIG.TeammateOffset
	return Vector3.new(targetFeet.X + dx / d * offset, targetFeet.Y, targetFeet.Z + dz / d * offset)
end

-- Where the landing probe starts (above the approach point) and its downward length.
function SuperJumpMath.LandingProbe(approach: Vector3): (Vector3, number)
	return approach + UP * CONFIG.LandingProbeHeight, CONFIG.LandingProbeLength
end

-- The point that must be clear of geometry for a probed spot to be used, and its radius.
function SuperJumpMath.ClearanceSphere(hitPosition: Vector3): (Vector3, number)
	return hitPosition + UP * CONFIG.LandingClearanceLift, CONFIG.LandingClearanceRadius
end

--[[
	INKWAVE's teammate landing choice: the probed floor when it is walkable (normal Y above
	LandingMinNormalY) and clear; otherwise the teammate's feet.
]]
function SuperJumpMath.ChooseTeammateLanding(targetFeet: Vector3, hit: GroundHit?, clear: boolean): Vector3
	if hit ~= nil and clear and hit.Normal.Y > CONFIG.LandingMinNormalY and finiteVector(hit.Position) then
		return hit.Position
	end
	return targetFeet
end

-- Where the landing splat is centred for a landing at `feet`.
function SuperJumpMath.LandingSplatCenter(feet: Vector3): Vector3
	return feet + UP * CONFIG.LandingSplatLift
end

-- Velocity handed to the character at touchdown (straight down).
function SuperJumpMath.LandingVelocity(): Vector3
	return Vector3.new(0, -CONFIG.LandingVelocity, 0)
end

return table.freeze(SuperJumpMath)
