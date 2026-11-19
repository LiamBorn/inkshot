--!strict
--[[
	MapReachability — a coarse walk / jump / drop / climb graph over a map's walkable tops, used by
	MapValidator to find level pieces nobody can stand on ("floating unreachable" geometry).

	Modelled on INKWAVE's navigation grid (53b9aa3 src/game/nav.js, climb edges from HEAD nav.js):
	a uniform XZ grid of columns, one node per walkable surface height in each column (normal
	Y >= PlayerConfig.Body.WalkableNormalY, clearance probes at 1.28 / 3.2 / 5.6 studs clear of
	solids), and edges
	  walk  |dy| <= 2 studs to a neighbouring column (diagonals only when both sides are open),
	  jump  2 < dy <= 5 studs up, straight ahead, path clear above the higher node,
	  drop  any height down, straight ahead, path and landing column clear,
	  climb an inkable, wall-swimmable wall faced head-on (facing dot <= -0.7) leads to a node on
	        top of the piece where the wall ends; squids climb inked walls to any height, straight
	        across stacked pieces whose faces continue the same plane.
	Nodes reachable from the spawn pads by these edges are "reachable". It is a heuristic for
	authoring feedback, not the bots' navigation (Chat 17 owns that).
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions) -- (audit 2026-11-13, round 4: shared#37) server only
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry) -- (audit 2026-11-13, round 4: shared#37) server only
local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex) -- (audit 2026-11-13, round 4: shared#37) server only

type Shape = MapGeometry.Shape

local SETTINGS = MapConventions.Reachability
local STRICT = -0.01 -- probe points must be strictly inside a solid to count as blocked
local CLIMB_FACING = 0.7 -- HEAD nav: the wall must be faced head-on (dot <= -0.7)

local MapReachability = {}

export type Solid = {
	Part: BasePart,
	Shape: Shape,
	ClimbFaces: { [string]: boolean }, -- face names that are inkable and wall-swimmable
}

export type Node = {
	Id: number,
	I: number,
	J: number,
	Position: Vector3,
	Solid: number, -- index into the solids list (the supporting piece)
	Reachable: boolean,
}

export type UnreachableGroup = {
	Part: BasePart,
	Nodes: number,
	Example: Vector3,
}

export type Result = {
	Nodes: { Node },
	Walkable: number,
	Reachable: number,
	Starts: number,
	Unreachable: { UnreachableGroup },
	DurationMs: number,
}

export type Bounds = { MinX: number, MaxX: number, MinY: number, MaxY: number, MinZ: number, MaxZ: number }

export type Options = {
	GridStep: number?,
	MinReportNodes: number?,
}

--[[
	Builds the graph and floods it from `starts` (spawn pad tops). `solids` are the map's collidable
	convex pieces; `bounds` limits the grid (MapBounds).
]]
function MapReachability.analyze(solids: { Solid }, bounds: Bounds, starts: { Vector3 }, options: Options?): Result
	if type(solids) ~= "table" or type(bounds) ~= "table" or type(starts) ~= "table" then
		error("MapReachability.analyze: expected (solids, bounds, starts) tables", 2)
	end
	local began = os.clock()
	local opts: Options = options or {}
	local step = opts.GridStep or SETTINGS.GridStep
	local minReport = opts.MinReportNodes or SETTINGS.MinReportNodes
	local walkableY = PlayerConfig.Body.WalkableNormalY
	local shapes: { Shape } = table.create(#solids)
	for _, solid in solids do
		table.insert(shapes, solid.Shape)
	end
	local index = MapSpatialIndex.new(shapes)
	local scratch: { number } = {}

	local columnsX = math.max(1, math.floor((bounds.MaxX - bounds.MinX) / step))
	local columnsZ = math.max(1, math.floor((bounds.MaxZ - bounds.MinZ) / step))
	local rayTop = bounds.MaxY + 1

	local function blocked(point: Vector3): boolean
		return MapSpatialIndex.findContaining(index, point, STRICT) ~= 0
	end

	-- Probe offsets: the centre at every height plus a ring of 8 at every height.
	local ring: { Vector3 } = { Vector3.zero }
	for k = 0, 7 do
		local angle = k * math.pi / 4
		table.insert(ring, Vector3.new(math.cos(angle), 0, math.sin(angle)) * SETTINGS.ClearanceRing)
	end

	local function clear(position: Vector3): boolean
		for _, height in SETTINGS.ClearanceHeights do
			for _, offset in ring do
				if blocked(position + offset + Vector3.new(0, height, 0)) then
					return false
				end
			end
		end
		return true
	end

	-- 1. Nodes: one per walkable, clear surface height in each column.
	local nodes: { Node } = {}
	local columns: { [number]: { number } } = {} -- column key -> node ids (ascending height)
	local function columnKey(i: number, j: number): number
		return i * 65536 + j
	end
	type Candidate = { Y: number, Solid: number }
	for i = 0, columnsX - 1 do
		local x = bounds.MinX + (i + 0.5) * step
		for j = 0, columnsZ - 1 do
			local z = bounds.MinZ + (j + 0.5) * step
			local found: { Candidate } = {}
			for _, solidIndex in MapSpatialIndex.query(index, x, z, x, z, scratch) do
				local y, normal = MapGeometry.topAt(shapes[solidIndex], x, z, rayTop)
				if y and normal and normal.Y >= walkableY then
					table.insert(found, { Y = y, Solid = solidIndex })
				end
			end
			if #found == 0 then
				continue
			end
			table.sort(found, function(a: Candidate, b: Candidate)
				return a.Y < b.Y
			end)
			-- Merge heights closer than HeightMerge, keeping the highest (a pad on a deck, a slab lip).
			local merged: { Candidate } = {}
			for _, candidate in found do
				local last = merged[#merged]
				if last and candidate.Y - last.Y < SETTINGS.HeightMerge then
					merged[#merged] = candidate
				else
					table.insert(merged, candidate)
				end
			end
			local ids: { number } = {}
			for _, candidate in merged do
				local position = Vector3.new(x, candidate.Y, z)
				if clear(position) then
					local node: Node = { Id = #nodes + 1, I = i, J = j, Position = position, Solid = candidate.Solid, Reachable = false }
					table.insert(nodes, node)
					table.insert(ids, node.Id)
				end
			end
			if #ids > 0 then
				columns[columnKey(i, j)] = ids
			end
		end
	end

	local function nodesAt(i: number, j: number): { number }?
		if i < 0 or j < 0 or i >= columnsX or j >= columnsZ then
			return nil
		end
		return columns[columnKey(i, j)]
	end

	-- Straight segment at a fixed height must be free of solids (sampled every stud).
	local function segmentClear(from: Vector3, to: Vector3): boolean
		local delta = to - from
		local samples = math.max(1, math.ceil(delta.Magnitude))
		for s = 0, samples do
			if blocked(from + delta * (s / samples)) then
				return false
			end
		end
		return true
	end

	-- Squids climb an inked wall straight up across stacked pieces whose faces continue the same
	-- plane (a crate on a crate, a container on a container). Returns the piece whose top ends
	-- the climb.
	local climbScratch: { number } = {}
	local function climbColumn(startSolid: number, wallPoint: Vector3, normal: Vector3): number
		local current = startSolid
		local inside = wallPoint - normal * 0.1
		local y = wallPoint.Y
		while y < bounds.MaxY do
			y += 1
			local probe = Vector3.new(inside.X, y, inside.Z)
			if MapGeometry.contains(shapes[current], probe, STRICT) then
				continue
			end
			local nextSolid = 0
			for _, candidate in MapSpatialIndex.query(index, probe.X, probe.Z, probe.X, probe.Z, climbScratch) do
				if candidate == current or not MapGeometry.contains(shapes[candidate], probe, STRICT) then
					continue
				end
				for _, bound in shapes[candidate].Planes do
					if
						bound.Normal:Dot(normal) > 0.99
						and math.abs(bound.Normal:Dot(wallPoint) - bound.Offset) < 0.25
						and solids[candidate].ClimbFaces[bound.Face]
					then
						nextSolid = candidate
						break
					end
				end
				break
			end
			if nextSolid == 0 then
				break
			end
			current = nextSolid
		end
		return current
	end

	local lift = PlayerConfig.Body.KidBodyLift
	local maxAhead = math.max(1, math.ceil(SETTINGS.LookAhead / step)) + 1
	local directions = {
		{ 1, 0 },
		{ -1, 0 },
		{ 0, 1 },
		{ 0, -1 },
		{ 1, 1 },
		{ 1, -1 },
		{ -1, 1 },
		{ -1, -1 },
	}

	-- 2. Edges (adjacency lists of directed edges).
	local edges: { [number]: { number } } = {}
	local function link(a: number, b: number)
		local list = edges[a]
		if list == nil then
			list = {}
			edges[a] = list
		end
		table.insert(list, b)
	end

	local function hasNear(i: number, j: number, y: number): boolean
		local list = nodesAt(i, j)
		if list then
			for _, id in list do
				if math.abs(nodes[id].Position.Y - y) <= SETTINGS.WalkStep then
					return true
				end
			end
		end
		return false
	end

	local climbFacing = -CLIMB_FACING
	for _, node in nodes do
		local a = node.Position
		for _, direction in directions do
			local di, dj = direction[1], direction[2]
			local diagonal = di ~= 0 and dj ~= 0
			-- walk
			local neighbours = nodesAt(node.I + di, node.J + dj)
			if neighbours then
				if not diagonal or (hasNear(node.I + di, node.J, a.Y) and hasNear(node.I, node.J + dj, a.Y)) then
					for _, id in neighbours do
						if math.abs(nodes[id].Position.Y - a.Y) <= SETTINGS.WalkStep then
							link(node.Id, id)
						end
					end
				end
			end
			if not diagonal then
				-- jump / drop (orthogonal only, as in INKWAVE): the first column ahead that has nodes
				for k = 1, maxAhead do
					local ahead = nodesAt(node.I + di * k, node.J + dj * k)
					if ahead == nil then
						continue
					end
					for _, id in ahead do
						local b = nodes[id].Position
						local dy = b.Y - a.Y
						if dy > SETTINGS.WalkStep and dy <= SETTINGS.JumpHeight then
							local height = b.Y + lift
							if segmentClear(Vector3.new(a.X, height, a.Z), Vector3.new(b.X, height, b.Z)) then
								link(node.Id, id)
							end
						elseif dy < -SETTINGS.WalkStep then
							local height = a.Y + lift
							if
								segmentClear(Vector3.new(a.X, height, a.Z), Vector3.new(b.X, height, b.Z))
								and segmentClear(Vector3.new(b.X, height, b.Z), Vector3.new(b.X, b.Y + lift, b.Z))
							then
								link(node.Id, id)
							end
						end
					end
					break
				end
			end
			-- climb: an inkable wall faced head-on leads to the top of the same piece. Only probed
			-- when there is something higher ahead, so open floors stay cheap.
			local higher: { number }? = nil
			for k = 1, maxAhead + 1 do
				local ahead = nodesAt(node.I + di * k, node.J + dj * k)
				if ahead then
					for _, id in ahead do
						if nodes[id].Position.Y > a.Y + SETTINGS.WalkStep then
							local list = higher or {}
							table.insert(list, id)
							higher = list
						end
					end
				end
			end
			if higher == nil then
				continue
			end
			local unit = Vector3.new(di, 0, dj).Unit
			local origin = a + Vector3.new(0, SETTINGS.ClimbProbeHeight, 0)
			local reach = SETTINGS.LookAhead
			local target = origin + unit * reach
			local bestDistance, bestSolid = math.huge, 0
			local bestNormal = Vector3.zero
			for _, solidIndex in
				MapSpatialIndex.query(
					index,
					math.min(origin.X, target.X),
					math.min(origin.Z, target.Z),
					math.max(origin.X, target.X),
					math.max(origin.Z, target.Z),
					scratch
				)
			do
				local distance, normal, face = MapGeometry.raycast(shapes[solidIndex], origin, unit, reach)
				if distance and distance > 0 and distance < bestDistance then
					-- the closest hit decides: a climbable wall faced head-on, or a blocker
					local climbable = normal ~= nil
						and face ~= nil
						and normal:Dot(unit) <= climbFacing
						and solids[solidIndex].ClimbFaces[face] == true
					bestDistance, bestSolid = distance, if climbable then solidIndex else 0
					bestNormal = normal or Vector3.zero
				end
			end
			if bestSolid ~= 0 then
				local topSolid = climbColumn(bestSolid, origin + unit * bestDistance, bestNormal)
				for _, id in higher do
					if nodes[id].Solid == topSolid then
						link(node.Id, id)
					end
				end
			end
		end
	end

	-- 3. Flood from the spawn pads.
	local frontier: { number } = {}
	local startCount = 0
	for _, start in starts do
		local si = math.floor((start.X - bounds.MinX) / step)
		local sj = math.floor((start.Z - bounds.MinZ) / step)
		local best, bestScore = 0, math.huge
		for i = si - 4, si + 4 do
			for j = sj - 4, sj + 4 do
				local list = nodesAt(i, j)
				if list then
					for _, id in list do
						local p = nodes[id].Position
						local dy = math.abs(p.Y - start.Y)
						if dy <= 3 then
							local score = (p.X - start.X) ^ 2 + (p.Z - start.Z) ^ 2 + (2.5 * dy) ^ 2
							if score < bestScore then
								best, bestScore = id, score
							end
						end
					end
				end
			end
		end
		if best ~= 0 and not nodes[best].Reachable then
			nodes[best].Reachable = true
			table.insert(frontier, best)
			startCount += 1
		end
	end
	local head = 1
	while head <= #frontier do
		local id = frontier[head]
		head += 1
		local list = edges[id]
		if list then
			for _, nextId in list do
				local other = nodes[nextId]
				if not other.Reachable then
					other.Reachable = true
					table.insert(frontier, nextId)
				end
			end
		end
	end

	-- 4. Group unreachable nodes by supporting piece; report pieces with no reachable node at all.
	local reachableCount = 0
	type Tally = { Reachable: number, Unreachable: number, Example: Vector3 }
	local tally: { [number]: Tally } = {}
	for _, node in nodes do
		local entry = tally[node.Solid]
		if entry == nil then
			entry = { Reachable = 0, Unreachable = 0, Example = node.Position }
			tally[node.Solid] = entry
		end
		if node.Reachable then
			reachableCount += 1
			entry.Reachable += 1
		else
			entry.Unreachable += 1
		end
	end
	local unreachable: { UnreachableGroup } = {}
	for index, entry in tally do
		if entry.Reachable == 0 and entry.Unreachable >= minReport then
			table.insert(unreachable, { Part = solids[index].Part, Nodes = entry.Unreachable, Example = entry.Example })
		end
	end
	table.sort(unreachable, function(x: UnreachableGroup, y: UnreachableGroup)
		return x.Part:GetFullName() < y.Part:GetFullName()
	end)

	return {
		Nodes = nodes,
		Walkable = #nodes,
		Reachable = reachableCount,
		Starts = startCount,
		Unreachable = unreachable,
		DurationMs = (os.clock() - began) * 1000,
	}
end

return MapReachability
