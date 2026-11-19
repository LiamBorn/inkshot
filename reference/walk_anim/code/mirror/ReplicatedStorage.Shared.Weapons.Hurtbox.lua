--!strict
--[[
	Hurtbox — logical combatant capsules (ARCHITECTURE §9) and the projectile-vs-capsule test.

	A combatant is a vertical capsule standing on its feet: radius PlayerConfig.Hurtbox.Radius, height
	KidHeight (5.8) or SquidHeight (2.2). As in INKWAVE (physics.js:305-334) a projectile step hits
	when the step segment passes within `Radius * ProjectileRadiusScale + projectileRadius` of the
	capsule AXIS (feet + r .. feet + max(r, h - r)); a squid's axis collapses to a point. The segment
	distance is exact (closest points of two segments) instead of INKWAVE's sampled search.

		Hurtbox.GetHeight(squid): number
		Hurtbox.GetAxis(feet, height): (Vector3, Vector3)
		Hurtbox.HitDistance(projectileRadius): number
		Hurtbox.SegmentDistance(p0, p1, q0, q1): (number, number)   -- distance, fraction along p0->p1
		Hurtbox.TestSegment(p0, p1, feet, height, projectileRadius): number?   -- first-contact fraction or nil
		Hurtbox.ToBox(feet, height): (CFrame, Vector3)   -- capsule centre CFrame and bounding size
	Owner: Chat 07 (hurtbox values: PlayerConfig.Hurtbox, Chat 08).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)

local HURTBOX = PlayerConfig.Hurtbox
local EPSILON = 1e-9

local Hurtbox = {}

Hurtbox.Radius = HURTBOX.Radius

function Hurtbox.GetHeight(squid: boolean): number
	return if squid then HURTBOX.SquidHeight else HURTBOX.KidHeight
end

function Hurtbox.GetAxis(feet: Vector3, height: number): (Vector3, Vector3)
	local radius = HURTBOX.Radius
	return feet + Vector3.new(0, radius, 0), feet + Vector3.new(0, math.max(radius, height - radius), 0)
end

function Hurtbox.HitDistance(projectileRadius: number): number
	return HURTBOX.Radius * HURTBOX.ProjectileRadiusScale + projectileRadius
end

--[[
	Closest distance between segments p0-p1 and q0-q1 (Ericson, Real-Time Collision Detection 5.1.9)
	and the fraction s in [0, 1] along p0-p1 of the closest point.
]]
function Hurtbox.SegmentDistance(p0: Vector3, p1: Vector3, q0: Vector3, q1: Vector3): (number, number)
	local d1 = p1 - p0
	local d2 = q1 - q0
	local r = p0 - q0
	local a = d1:Dot(d1)
	local e = d2:Dot(d2)
	local f = d2:Dot(r)
	local s, t
	if a <= EPSILON and e <= EPSILON then
		return r.Magnitude, 0
	end
	if a <= EPSILON then
		s = 0
		t = math.clamp(f / e, 0, 1)
	else
		local c = d1:Dot(r)
		if e <= EPSILON then
			t = 0
			s = math.clamp(-c / a, 0, 1)
		else
			local b = d1:Dot(d2)
			local denominator = a * e - b * b
			if denominator > EPSILON then
				s = math.clamp((b * f - c * e) / denominator, 0, 1)
			else
				s = 0
			end
			t = (b * s + f) / e
			if t < 0 then
				t = 0
				s = math.clamp(-c / a, 0, 1)
			elseif t > 1 then
				t = 1
				s = math.clamp((b - c) / a, 0, 1)
			end
		end
	end
	local closestP = p0 + d1 * s
	local closestQ = q0 + d2 * t
	return (closestP - closestQ).Magnitude, s
end

-- Distance from a point to the segment a-b.
local function pointSegmentDistance(point: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local lengthSquared = ab:Dot(ab)
	if lengthSquared <= EPSILON then
		return (point - a).Magnitude
	end
	local t = math.clamp((point - a):Dot(ab) / lengthSquared, 0, 1)
	return (point - (a + ab * t)).Magnitude
end

local CONTACT_ITERATIONS = 14

--[[
	Fraction along p0 -> p1 where the moving round first touches the capsule (its distance to the
	axis drops below the hit distance), or nil when the step misses. The distance along a segment is
	convex, so the first contact is found by bisection before the closest approach.
	Callers clip the segment at the first world hit first, so walls win over bodies behind them.
]]
function Hurtbox.TestSegment(p0: Vector3, p1: Vector3, feet: Vector3, height: number, projectileRadius: number): number?
	local bottom, top = Hurtbox.GetAxis(feet, height)
	local limit = Hurtbox.HitDistance(projectileRadius)
	local distance, closest = Hurtbox.SegmentDistance(p0, p1, bottom, top)
	if distance >= limit then
		return nil
	end
	if pointSegmentDistance(p0, bottom, top) < limit then
		return 0
	end
	local low, high = 0, closest
	local direction = p1 - p0
	for _ = 1, CONTACT_ITERATIONS do
		local mid = (low + high) / 2
		if pointSegmentDistance(p0 + direction * mid, bottom, top) < limit then
			high = mid
		else
			low = mid
		end
	end
	return high
end

function Hurtbox.ToBox(feet: Vector3, height: number): (CFrame, Vector3)
	local diameter = HURTBOX.Radius * 2
	return CFrame.new(feet + Vector3.new(0, height / 2, 0)), Vector3.new(diameter, height, diameter)
end

return table.freeze(Hurtbox)
