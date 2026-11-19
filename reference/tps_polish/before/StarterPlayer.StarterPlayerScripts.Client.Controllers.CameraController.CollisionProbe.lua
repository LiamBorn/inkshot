--!strict
--[[
	CollisionProbe — the soft camera collision probe and the boom spring (INKWAVE physics.js
	cameraProbe + cameraRig.js:370-383). Pure: world queries go through an injected `Cast` function,
	so specs can run it against fake geometry and the controller against workspace raycasts.

	The probe is a cylinder of 15 rays parallel to the boom, cast from the pivot: the centre ray
	(weight 1) gives the HARD limit (line of sight), a ring of 6 at half radius (weight 0.75) and a ring
	of 8 at full radius (weight 0.4) blend into the SOFT limit, so an obstacle sweeping toward the line
	of sight starts pulling the lens in several frames early. FLOOR = the centre ray hit an
	upward-facing surface (the lens never goes under a floor).
	Owner: Chat 02 (private helper of CameraController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

-- Casts a ray from `origin` along `direction` (its length is the ray length). Returns the hit
-- distance from the origin and the surface normal, or nil when nothing was hit.
export type Cast = (origin: Vector3, direction: Vector3) -> (number?, Vector3?)

export type ProbeRay = { Side: number, Up: number, Weight: number } -- offsets in probe radii

export type ProbeResult = {
	Hard: number,
	Soft: number,
	Floor: boolean,
}

local COLLISION = CameraConfig.Collision
local BOOM = CameraConfig.Boom

local CollisionProbe = {}

local function buildLayout(): { ProbeRay }
	local rays: { ProbeRay } = { { Side = 0, Up = 0, Weight = 1 } }
	for index = 0, COLLISION.InnerRingCount - 1 do
		local angle = index / COLLISION.InnerRingCount * 2 * math.pi
		table.insert(rays, {
			Side = math.cos(angle) * COLLISION.InnerRingScale,
			Up = math.sin(angle) * COLLISION.InnerRingScale,
			Weight = COLLISION.InnerRingWeight,
		})
	end
	local phase = math.rad(COLLISION.OuterRingPhase)
	for index = 0, COLLISION.OuterRingCount - 1 do
		local angle = index / COLLISION.OuterRingCount * 2 * math.pi + phase
		table.insert(rays, {
			Side = math.cos(angle) * COLLISION.OuterRingScale,
			Up = math.sin(angle) * COLLISION.OuterRingScale,
			Weight = COLLISION.OuterRingWeight,
		})
	end
	return rays
end

CollisionProbe.Layout = table.freeze(buildLayout())

function CollisionProbe.newResult(): ProbeResult
	return { Hard = 0, Soft = 0, Floor = false }
end

--[[
	Probes from `pivot` along the unit boom direction `back` (pivot -> lens) for a boom of `want`
	studs. Writes Hard (centre-ray limit), Soft (blended limit, <= Hard) and Floor into `out`.
]]
function CollisionProbe.probe(pivot: Vector3, back: Vector3, want: number, cast: Cast, out: ProbeResult): ProbeResult
	local reference = if math.abs(back.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local side = back:Cross(reference).Unit
	local up = side:Cross(back).Unit
	local radius = COLLISION.ProbeRadius
	local padding = COLLISION.Padding
	local rayVector = back * (want + padding)
	local hard, soft = want, want
	local floor = false
	for _, ray in CollisionProbe.Layout do
		local origin = pivot + side * (ray.Side * radius) + up * (ray.Up * radius)
		local distance, normal = cast(origin, rayVector)
		if distance ~= nil then
			local limit = math.max(0, distance - padding)
			if ray.Weight >= 1 and limit < hard then
				hard = limit
				floor = normal ~= nil and normal.Y > COLLISION.FloorNormalY
			end
			local blended = limit + (want - limit) * (1 - ray.Weight)
			if blended < soft then
				soft = blended
			end
		end
	end
	out.Hard = hard
	out.Soft = math.min(soft, hard)
	out.Floor = floor
	return out
end

--[[
	Advances the boom length toward the probe's soft limit: fast in (faster the deeper the lens sits
	past the line of sight), slow out, then the hard clamps (never past Hard + MaxPastHard, never past
	Hard over a floor, never shorter than Boom.Min). Returns the new length and velocity.
]]
function CollisionProbe.resolveBoom(boom: number, velocity: number, probe: ProbeResult, dt: number): (number, number)
	local target = probe.Soft
	local deep = MathUtil.clamp((boom - probe.Hard) / BOOM.DeepRange, 0, 1)
	local omega = if target < boom then BOOM.InOmega + BOOM.InOmegaDeep * deep else BOOM.OutOmega
	boom, velocity = Spring.step(boom, velocity, target, omega, dt)
	local maxBoom = probe.Hard + BOOM.MaxPastHard
	if boom > maxBoom then
		boom = maxBoom
		velocity = math.min(velocity, 0)
	end
	if probe.Floor and boom > probe.Hard then
		boom = probe.Hard
		velocity = math.min(velocity, 0)
	end
	if boom < BOOM.Min then
		boom = BOOM.Min
		velocity = math.max(0, velocity)
	end
	return boom, velocity
end

return CollisionProbe
