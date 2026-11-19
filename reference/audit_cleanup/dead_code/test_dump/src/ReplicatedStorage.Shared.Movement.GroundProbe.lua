--!strict
--[[
	GroundProbe — INKWAVE's flat-footprint ground probe (Reference/INKWAVE_Movement.md §3.6).

	Nine vertical rays: one at the centre of the feet plus eight on a ring (45-degree steps), each cast
	from `up` studs above the feet to `down` studs below them. Only walkable hits count
	(normal.Y >= WalkableNormalY). The centre hit wins, unless a ring hit is a clear step above the
	centre (ClearStepThreshold) or the centre misses — so the feet stay on a ledge until the whole
	footprint is off it.

	Deliberate refinement: "above the centre" is measured against the centre surface's PLANE
	extrapolated to the ring sample, not the centre's height. On flat ground and steps this is
	identical to INKWAVE; on a uniform slope steeper than ~26.6 degrees INKWAVE's rule would put the
	feet on the uphill ring sample (hovering up to 0.24 m above the slope); this rule keeps them on
	the surface. Pure: all world access goes through the injected environment.

	Owner: Chat 03.
]]

local Types = require(script.Parent.MovementTypes)

type Environment = Types.Environment
type ProbeHit = Types.ProbeHit

local RING_COUNT = 8
local RING_COS: { number } = {}
local RING_SIN: { number } = {}
for index = 1, RING_COUNT do
	local angle = (index - 1) * (2 * math.pi / RING_COUNT)
	RING_COS[index] = math.cos(angle)
	RING_SIN[index] = math.sin(angle)
end

local GroundProbe = {}

GroundProbe.RayCount = RING_COUNT + 1

function GroundProbe.newHit(): ProbeHit
	return { Hit = false, Position = Vector3.zero, Normal = Vector3.yAxis, Instance = nil }
end

local function write(out: ProbeHit, position: Vector3, normal: Vector3, instance: Instance?): boolean
	out.Hit = true
	out.Position = position
	out.Normal = normal
	out.Instance = instance
	return true
end

--[[
	Probes under `feet`. Writes the chosen walkable hit into `out` and returns true; on a miss sets
	out.Hit = false and returns false. `up` and `down` are distances above/below the feet.
]]
function GroundProbe.Probe(
	env: Environment,
	feet: Vector3,
	up: number,
	down: number,
	radius: number,
	walkableNormalY: number,
	clearStep: number,
	out: ProbeHit
): boolean
	if not (up + down > 0) then
		out.Hit = false
		out.Instance = nil
		return false
	end
	local direction = Vector3.new(0, -(up + down), 0)

	local centerPosition, centerNormal, centerInstance = env.Raycast(feet + Vector3.new(0, up, 0), direction)
	local centerWalkable = centerPosition ~= nil and centerNormal ~= nil and centerNormal.Y >= walkableNormalY

	-- Best ring sample: the largest rise above the centre plane (centre hit) or the highest (centre miss).
	local ringPosition: Vector3? = nil
	local ringNormal: Vector3? = nil
	local ringInstance: Instance? = nil
	local ringScore = -math.huge
	for index = 1, RING_COUNT do
		local origin = Vector3.new(feet.X + RING_COS[index] * radius, feet.Y + up, feet.Z + RING_SIN[index] * radius)
		local position, normal, instance = env.Raycast(origin, direction)
		if position ~= nil and normal ~= nil and normal.Y >= walkableNormalY then
			local score = position.Y
			if centerWalkable and centerPosition ~= nil and centerNormal ~= nil then
				local planeY = centerPosition.Y
					- (centerNormal.X * (position.X - centerPosition.X) + centerNormal.Z * (position.Z - centerPosition.Z))
						/ centerNormal.Y
				score = position.Y - planeY
			end
			if score > ringScore then
				ringScore = score
				ringPosition, ringNormal, ringInstance = position, normal, instance
			end
		end
	end

	if centerWalkable and centerPosition ~= nil and centerNormal ~= nil then
		if ringPosition ~= nil and ringNormal ~= nil and ringScore > clearStep then
			return write(out, ringPosition, ringNormal, ringInstance)
		end
		return write(out, centerPosition, centerNormal, centerInstance)
	elseif ringPosition ~= nil and ringNormal ~= nil then
		return write(out, ringPosition, ringNormal, ringInstance)
	end
	out.Hit = false
	out.Instance = nil
	return false
end

return GroundProbe
