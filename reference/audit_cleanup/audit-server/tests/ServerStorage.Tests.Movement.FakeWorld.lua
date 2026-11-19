--!strict
--[[
	FakeWorld — a deterministic raycast environment for MovementCore specs (no Instances, no physics).

	Shapes: axis-aligned boxes and one-sided sloped planes over an XZ rectangle. Like
	WorldRoot:Raycast, a ray that starts inside a box does not hit that box. `Relation` lets a spec
	pretend the ground is inked ("Hostile" = enemy ink).
	Owner: Chat 03 (test helper, not a spec).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)

type Box = { Min: Vector3, Max: Vector3 }
type Slope = { Point: Vector3, Normal: Vector3, MinX: number, MaxX: number, MinZ: number, MaxZ: number }

export type World = {
	Boxes: { Box },
	Slopes: { Slope },
	Relation: MovementTypes.InkRelation,
	RayCount: number,
	AddBox: (self: World, min: Vector3, max: Vector3) -> World,
	AddFloor: (self: World, topY: number) -> World,
	AddSlopeX: (self: World, x0: number, x1: number, z0: number, z1: number, y0: number, degrees: number) -> World,
	Raycast: (self: World, origin: Vector3, direction: Vector3) -> (Vector3?, Vector3?, Instance?),
	Environment: (self: World) -> MovementTypes.Environment,
}

local FakeWorld = {}

local EPSILON = 1e-9

local function inside(box: Box, point: Vector3): boolean
	return point.X > box.Min.X
		and point.X < box.Max.X
		and point.Y > box.Min.Y
		and point.Y < box.Max.Y
		and point.Z > box.Min.Z
		and point.Z < box.Max.Z
end

-- Slab test; returns (t, normal) of the entry point for t in [0, 1].
local function rayBox(box: Box, origin: Vector3, direction: Vector3): (number?, Vector3?)
	local tMin, tMax = -math.huge, math.huge
	local normal = Vector3.zero
	local axes = {
		{ o = origin.X, d = direction.X, lo = box.Min.X, hi = box.Max.X, n = Vector3.xAxis },
		{ o = origin.Y, d = direction.Y, lo = box.Min.Y, hi = box.Max.Y, n = Vector3.yAxis },
		{ o = origin.Z, d = direction.Z, lo = box.Min.Z, hi = box.Max.Z, n = Vector3.zAxis },
	}
	for _, axis in axes do
		if math.abs(axis.d) < EPSILON then
			if axis.o < axis.lo or axis.o > axis.hi then
				return nil, nil
			end
		else
			local t1 = (axis.lo - axis.o) / axis.d
			local t2 = (axis.hi - axis.o) / axis.d
			local entryNormal = if axis.d > 0 then -axis.n else axis.n
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			if t1 > tMin then
				tMin = t1
				normal = entryNormal
			end
			tMax = math.min(tMax, t2)
			if tMin > tMax then
				return nil, nil
			end
		end
	end
	if tMin < 0 or tMin > 1 then
		return nil, nil
	end
	return tMin, normal
end

local function raySlope(slope: Slope, origin: Vector3, direction: Vector3): number?
	local denominator = direction:Dot(slope.Normal)
	if denominator >= -EPSILON then
		return nil -- parallel or hitting the back side
	end
	local t = (slope.Point - origin):Dot(slope.Normal) / denominator
	if t < 0 or t > 1 then
		return nil
	end
	local hit = origin + direction * t
	if hit.X < slope.MinX or hit.X > slope.MaxX or hit.Z < slope.MinZ or hit.Z > slope.MaxZ then
		return nil
	end
	return t
end

function FakeWorld.new(): World
	local world = {
		Boxes = {},
		Slopes = {},
		Relation = "Neutral",
		RayCount = 0,
	} :: any

	function world.AddBox(self: World, min: Vector3, max: Vector3): World
		table.insert(self.Boxes, { Min = min, Max = max })
		return self
	end

	-- A large floor whose top is at topY.
	function world.AddFloor(self: World, topY: number): World
		return self:AddBox(Vector3.new(-5000, topY - 10, -5000), Vector3.new(5000, topY, 5000))
	end

	-- A slope rising toward +X from height y0 at x0, `degrees` steep, over [x0, x1] x [z0, z1].
	function world.AddSlopeX(self: World, x0: number, x1: number, z0: number, z1: number, y0: number, degrees: number): World
		local angle = math.rad(degrees)
		table.insert(self.Slopes, {
			Point = Vector3.new(x0, y0, 0),
			Normal = Vector3.new(-math.sin(angle), math.cos(angle), 0),
			MinX = x0,
			MaxX = x1,
			MinZ = z0,
			MaxZ = z1,
		})
		return self
	end

	function world.Raycast(self: World, origin: Vector3, direction: Vector3): (Vector3?, Vector3?, Instance?)
		self.RayCount += 1
		local bestT: number? = nil
		local bestNormal: Vector3? = nil
		for _, box in self.Boxes do
			if not inside(box, origin) then
				local t, normal = rayBox(box, origin, direction)
				if t ~= nil and (bestT == nil or t < bestT) then
					bestT, bestNormal = t, normal
				end
			end
		end
		for _, slope in self.Slopes do
			local t = raySlope(slope, origin, direction)
			if t ~= nil and (bestT == nil or t < bestT) then
				bestT, bestNormal = t, slope.Normal
			end
		end
		if bestT == nil then
			return nil, nil, nil
		end
		return origin + direction * bestT, bestNormal, nil
	end

	function world.Environment(self: World): MovementTypes.Environment
		return {
			Raycast = function(origin: Vector3, direction: Vector3): (Vector3?, Vector3?, Instance?)
				return self:Raycast(origin, direction)
			end,
			GroundRelation = function(_instance: Instance?, _position: Vector3, _normal: Vector3): MovementTypes.InkRelation
				return self.Relation
			end,
		}
	end

	return world :: World
end

return FakeWorld
