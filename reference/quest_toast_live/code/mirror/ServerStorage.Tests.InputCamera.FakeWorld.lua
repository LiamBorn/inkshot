--!strict
--[[
	FakeWorld — test helper (not a spec): axis-aligned boxes and a raycast with Roblox semantics
	(direction length = ray length; boxes that contain the origin are not hit), so the pure camera
	modules can be driven against known geometry in Edit mode.
	Owner: Chat 02 (tests).
]]

export type Box = { Min: Vector3, Max: Vector3 }

export type FakeWorld = {
	Boxes: { Box },
}

local FakeWorld = {}

local function component(vector: Vector3, axis: number): number
	if axis == 1 then
		return vector.X
	elseif axis == 2 then
		return vector.Y
	end
	return vector.Z
end

local AXES = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }

function FakeWorld.box(center: Vector3, size: Vector3): Box
	return { Min = center - size / 2, Max = center + size / 2 }
end

function FakeWorld.new(boxes: { Box }?): FakeWorld
	return { Boxes = boxes or {} }
end

function FakeWorld.contains(world: FakeWorld, point: Vector3): boolean
	for _, box in world.Boxes do
		if
			point.X > box.Min.X
			and point.X < box.Max.X
			and point.Y > box.Min.Y
			and point.Y < box.Max.Y
			and point.Z > box.Min.Z
			and point.Z < box.Max.Z
		then
			return true
		end
	end
	return false
end

-- Nearest hit distance and entry-face normal along `direction` (its length is the ray length).
function FakeWorld.cast(world: FakeWorld, origin: Vector3, direction: Vector3): (number?, Vector3?)
	local length = direction.Magnitude
	if length < 1e-12 then
		return nil, nil
	end
	local unit = direction / length
	local bestDistance: number? = nil
	local bestNormal: Vector3? = nil
	for _, box in world.Boxes do
		if FakeWorld.contains({ Boxes = { box } }, origin) then
			continue
		end
		local enter, exit = 0, length
		local normal = Vector3.zero
		local missed = false
		for axis = 1, 3 do
			local o = component(origin, axis)
			local d = component(unit, axis)
			local low = component(box.Min, axis)
			local high = component(box.Max, axis)
			if math.abs(d) < 1e-12 then
				if o < low or o > high then
					missed = true
					break
				end
			else
				local t1 = (low - o) / d
				local t2 = (high - o) / d
				if t1 > t2 then
					t1, t2 = t2, t1
				end
				if t1 > enter then
					enter = t1
					normal = AXES[axis] * (if d > 0 then -1 else 1)
				end
				exit = math.min(exit, t2)
				if enter > exit then
					missed = true
					break
				end
			end
		end
		if not missed and (bestDistance == nil or enter < bestDistance) then
			bestDistance = enter
			bestNormal = normal
		end
	end
	return bestDistance, bestNormal
end

function FakeWorld.caster(world: FakeWorld): (origin: Vector3, direction: Vector3) -> (number?, Vector3?)
	return function(origin: Vector3, direction: Vector3): (number?, Vector3?)
		return FakeWorld.cast(world, origin, direction)
	end
end

-- True when the segment a -> b passes through any box (starting outside it).
function FakeWorld.segmentBlocked(world: FakeWorld, a: Vector3, b: Vector3): boolean
	local distance = FakeWorld.cast(world, a, b - a)
	return distance ~= nil and distance < (b - a).Magnitude - 1e-6
end

return FakeWorld
