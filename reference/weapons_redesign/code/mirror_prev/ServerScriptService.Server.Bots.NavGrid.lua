--!strict
--[[
	NavGrid — the bots' navigation graph (INKWAVE @ 53b9aa3 src/game/nav.js, Reference/INKWAVE_Systems.md
	§7), built from the map's exact collidable shapes (Shared/Maps/MapGeometry), so it needs no
	raycasts, works on unparented fixtures and gives the same graph on every server.

	  * uniform XZ grid (Nav.CellSize = 4 studs = 1 m), cell centres at bounds.min + cell / 2;
	  * one node per walkable top in each column (normal Y >= PlayerConfig.Body.WalkableNormalY),
	    heights within HeightMerge merged (keeping the highest), clearance: probes at 1.28 / 3.2 /
	    5.6 studs above the node, centre + a ring of 8 at ClearanceRing, all outside solids; nodes in
	    a kill volume are dropped;
	  * 8-neighbourhood edges: walk |dy| <= 2 (diagonals only when both orthogonal neighbours hold a
	    node at a similar height), jump 2 < dy <= 5 (orthogonal, + JumpCost), drop -Nav.DropMax <= dy
	    < -2 (orthogonal, + DropCost); every edge needs a free straight path at EdgeClearHeights above
	    the higher end (a rail or thin wall between two cells blocks it, INKWAVE HEAD); a jump or drop
	    may reach one column further when the next column gave nothing (ledges off the cell grid);
	  * climb edges (INKWAVE HEAD): a wall-swimmable, inkable face (Input.ClimbFaces) met head-on
	    within ClimbReach of a node, whose block's top holds a node ClimbMinRise..ClimbMaxRise higher
	    (the wall point and normal are kept per edge for the bot that climbs it);
	  * the largest connected component (edges undirected) is "valid";
	  * (map bots 2026-10-09) the cores: the largest strongly connected piece of the valid nodes (every node in it
	    reaches every other one and gets back), with climb edges (Core) and without (WalkCore). Paint goals
	    (FieldIds) come from Core, and path goals snap to a core node (Navigator.Request), so a wall top or a deck
	    only a jump pad reaches is never a goal whose search walks the whole map and fails;
	  * spawn zones: nodes within SpawnBarrierRadius + SpawnZoneExtra of a team pad (horizontally) and
	    above pad top - SpawnZoneBelow belong to that team (A* never enters the enemy's zone);
	  * (2026-10-11, base forcefields) base zones (BuildInput.BaseZones, Shared/Maps/BaseFields): a node whose point
	    BaseFieldConfig.Bots.NodeLift above it lies in a team's base zone belongs to that team as well;
	  * BotNode markers (MAP_AUTHORING §10) are snapped to their nearest valid node as hints.
	Storage is struct-of-arrays (node ids 1..Count; edges in flat arrays per node) for speed.
	The build can yield: Input.Yield is called every Nav.BuildSliceMs of work.
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local BaseFieldConfig = require(ReplicatedStorage.Shared.Config.BaseFieldConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex)

type Shape = MapGeometry.Shape

local NAV = BotConfig.Nav
local STRICT = -0.01

export type EdgeKind = number -- 1 walk, 2 jump, 3 drop, 4 climb
local WALK, JUMP, DROP, CLIMB = 1, 2, 3, 4

export type Bounds = { MinX: number, MaxX: number, MinY: number, MaxY: number, MinZ: number, MaxZ: number }

export type Pad = { TeamId: number, Top: Vector3 }
export type Volume = { CFrame: CFrame, Size: Vector3 }
-- (2026-10-11, base forcefields) a team base's protected zone (an oriented box)
export type BaseZone = { TeamId: number, CFrame: CFrame, Size: Vector3 }
export type Marker = { Position: Vector3, TeamId: number, Kind: string? }

export type Settings = {
	CellSize: number,
	HeightMerge: number,
	ClearanceHeights: { number },
	ClearanceRing: number,
	FootProbe: number,
	WalkStep: number,
	JumpMax: number,
	DropMax: number,
	JumpCost: number,
	DropCost: number,
	EdgeClearHeights: { number },
	SpawnZoneRadius: number,
	SpawnZoneBelow: number,
	WalkableNormalY: number,
	MaxColumns: number,
	MarkerSnapDistance: number,
	ClimbReach: number,
	ClimbProbeHeight: number,
	ClimbMinRise: number,
	ClimbMaxRise: number,
	ClimbBaseCost: number,
	ClimbRiseCost: number,
	ClimbFacing: number,
	ClimbWallMaxNormalY: number,
}

export type BuildInput = {
	Shapes: { Shape },
	Bounds: Bounds,
	Pads: { Pad }?,
	KillVolumes: { Volume }?,
	BaseZones: { BaseZone }?, -- (2026-10-11, base forcefields) nodes inside belong to the zone's team
	Markers: { Marker }?,
	Settings: Settings?,
	-- Shape index -> names of its faces bots may climb (paintable and wall-swimmable). nil: no climbs.
	ClimbFaces: { [number]: { [string]: boolean } }?,
	-- Shape indices of grates and rails (Chat 06B): kids stand on them, squids fall through.
	GrateShapes: { [number]: boolean }?,
	Yield: (() -> ())?, -- called every Nav.BuildSliceMs of work (nil: never yields)
}

export type MarkerNode = { Node: number, TeamId: number, Kind: string }

export type Graph = {
	CellSize: number,
	MinX: number,
	MinZ: number,
	ColumnsX: number,
	ColumnsZ: number,
	Count: number,
	X: { number },
	Y: { number },
	Z: { number },
	I: { number },
	J: { number },
	Zone: { number }, -- 0 = none, else the TeamId whose spawn zone holds the node
	Grate: { [number]: boolean }, -- nodes standing on a grate or rail (no squid form there)
	Valid: { boolean },
	ValidIds: { number },
	FieldIds: { number }, -- in Core and outside every spawn zone (paint goals)
	Core: { boolean }, -- (map bots 2026-10-09) reachable from every other core node and back, climbs included
	WalkCore: { boolean }, -- (map bots 2026-10-09) the same without climb edges
	ColumnFirst: { [number]: number }, -- column key -> first node id (a column's nodes are consecutive, ascending Y)
	ColumnSize: { [number]: number },
	Tops: { number }, -- every walkable top outside kill volumes (ground test), per column ascending
	TopFirst: { [number]: number },
	TopSize: { [number]: number },
	EdgeFirst: { number }, -- node -> index of its first edge in the edge arrays
	EdgeCount: { number },
	EdgeTo: { number },
	EdgeCost: { number },
	EdgeKind: { number },
	ClimbPoint: { [number]: Vector3 }, -- climb edge -> the wall point at the probe height
	ClimbNormal: { [number]: Vector3 }, -- climb edge -> the wall's outward normal
	Markers: { MarkerNode },
	PadTops: { [number]: Vector3 },
	Stats: { Columns: number, Nodes: number, Edges: number, Valid: number, Core: number, WalkCore: number, BuildMs: number, CpuMs: number },
}

local NavGrid = {}

NavGrid.Walk = WALK
NavGrid.Jump = JUMP
NavGrid.Drop = DROP
NavGrid.Climb = CLIMB

function NavGrid.DefaultSettings(): Settings
	return {
		CellSize = NAV.CellSize,
		HeightMerge = NAV.HeightMerge,
		ClearanceHeights = NAV.ClearanceHeights,
		ClearanceRing = NAV.ClearanceRing,
		FootProbe = NAV.FootProbe,
		WalkStep = NAV.WalkStep,
		JumpMax = NAV.JumpMax,
		DropMax = NAV.DropMax,
		JumpCost = NAV.JumpCost,
		DropCost = NAV.DropCost,
		EdgeClearHeights = NAV.EdgeClearHeights,
		SpawnZoneRadius = PlayerConfig.SpawnBarrierRadius + NAV.SpawnZoneExtra,
		SpawnZoneBelow = NAV.SpawnZoneBelow,
		WalkableNormalY = PlayerConfig.Body.WalkableNormalY,
		MaxColumns = NAV.MaxColumns,
		MarkerSnapDistance = NAV.MarkerSnapDistance,
		ClimbReach = NAV.ClimbReach,
		ClimbProbeHeight = NAV.ClimbProbeHeight,
		ClimbMinRise = NAV.ClimbMinRise,
		ClimbMaxRise = NAV.ClimbMaxRise,
		ClimbBaseCost = NAV.ClimbBaseCost,
		ClimbRiseCost = NAV.ClimbRiseCost,
		ClimbFacing = NAV.ClimbFacing,
		ClimbWallMaxNormalY = NAV.ClimbWallMaxNormalY,
	}
end

local function columnKey(i: number, j: number): number
	return i * 65536 + j
end
NavGrid.ColumnKey = columnKey

local function insideVolume(volume: Volume, point: Vector3): boolean
	local localPoint = volume.CFrame:PointToObjectSpace(point)
	local half = volume.Size / 2
	return math.abs(localPoint.X) <= half.X and math.abs(localPoint.Y) <= half.Y and math.abs(localPoint.Z) <= half.Z
end

--[[
	(map bots 2026-10-09) The largest strongly connected piece of the valid nodes (Kosaraju, iterative), over every
	edge or every edge but the climbs. Returns the membership per node and its size; no piece at all: the valid nodes.
]]
local function strongCore(
	count: number,
	edgeFirst: { number },
	edgeCount: { number },
	edgeTo: { number },
	edgeKind: { number },
	skipClimb: boolean,
	valid: { boolean },
	maybeYield: () -> ()
): ({ boolean }, number)
	local function usable(e: number): boolean
		return not (skipClimb and edgeKind[e] == CLIMB) and valid[edgeTo[e]]
	end
	-- Reverse edges (compressed rows).
	local inCount = table.create(count, 0)
	for id = 1, count do
		if valid[id] then
			for e = edgeFirst[id], edgeFirst[id] + edgeCount[id] - 1 do
				if usable(e) then
					local to = edgeTo[e]
					inCount[to] += 1
				end
			end
		end
	end
	local revFirst = table.create(count, 0)
	local total = 0
	for id = 1, count do
		revFirst[id] = total + 1
		total += inCount[id]
	end
	local fill = table.clone(revFirst)
	local revFrom = table.create(total, 0)
	for id = 1, count do
		if valid[id] then
			for e = edgeFirst[id], edgeFirst[id] + edgeCount[id] - 1 do
				if usable(e) then
					local to = edgeTo[e]
					revFrom[fill[to]] = id
					fill[to] += 1
				end
			end
		end
	end
	maybeYield()
	-- Pass 1: finish order over the edges.
	local visited = table.create(count, false)
	local order = table.create(count, 0)
	local finished = 0
	local stackNode: { number } = {}
	local stackEdge: { number } = {}
	for root = 1, count do
		if valid[root] and not visited[root] then
			visited[root] = true
			local top = 1
			stackNode[1], stackEdge[1] = root, edgeFirst[root]
			while top > 0 do
				local node = stackNode[top]
				local e = stackEdge[top]
				local last = edgeFirst[node] + edgeCount[node] - 1
				local pushed = false
				while e <= last do
					local current = e
					e += 1
					if usable(current) then
						local other = edgeTo[current]
						if not visited[other] then
							visited[other] = true
							stackEdge[top] = e
							top += 1
							stackNode[top], stackEdge[top] = other, edgeFirst[other]
							pushed = true
							break
						end
					end
				end
				if not pushed then
					finished += 1
					order[finished] = node
					top -= 1
				end
			end
		end
		if root % 2000 == 0 then
			maybeYield()
		end
	end
	-- Pass 2: the reverse edges in reverse finish order; each tree is one strongly connected piece.
	local piece = table.create(count, 0)
	local pieces, best, bestSize = 0, 0, 0
	local stack: { number } = {}
	for k = finished, 1, -1 do
		local root = order[k]
		if piece[root] == 0 then
			pieces += 1
			piece[root] = pieces
			local size = 0
			local top = 1
			stack[1] = root
			while top > 0 do
				local node = stack[top]
				top -= 1
				size += 1
				for r = revFirst[node], revFirst[node] + inCount[node] - 1 do
					local other = revFrom[r]
					if piece[other] == 0 then
						piece[other] = pieces
						top += 1
						stack[top] = other
					end
				end
			end
			if size > bestSize then
				best, bestSize = pieces, size
			end
		end
		if k % 2000 == 0 then
			maybeYield()
		end
	end
	if bestSize == 0 then
		return table.clone(valid), 0
	end
	local core = table.create(count, false)
	for id = 1, count do
		core[id] = piece[id] == best
	end
	return core, bestSize
end

--[[
	Builds the graph. Errors on bad input; an empty map gives an empty graph (Count 0).
]]
function NavGrid.Build(input: BuildInput): Graph
	if type(input) ~= "table" or type(input.Shapes) ~= "table" or type(input.Bounds) ~= "table" then
		error("NavGrid.Build: expected { Shapes, Bounds, ... }", 2)
	end
	local began = os.clock()
	local settings = input.Settings or NavGrid.DefaultSettings()
	local shapes = input.Shapes
	local bounds = input.Bounds
	local step = settings.CellSize
	local yield = input.Yield
	local sliceStart = os.clock()
	local slice = NAV.BuildSliceMs / 1000
	local cpu = 0 -- seconds of work (the wall time also counts the frames spent yielding)
	local function maybeYield()
		if yield ~= nil and os.clock() - sliceStart > slice then
			cpu += os.clock() - sliceStart
			yield()
			sliceStart = os.clock()
		end
	end

	local columnsX = math.max(1, math.floor((bounds.MaxX - bounds.MinX) / step))
	local columnsZ = math.max(1, math.floor((bounds.MaxZ - bounds.MinZ) / step))
	if columnsX * columnsZ > settings.MaxColumns then
		error(string.format("NavGrid.Build: %d x %d columns exceed MaxColumns", columnsX, columnsZ), 2)
	end
	local index = MapSpatialIndex.new(shapes)
	local scratch: { number } = {}
	local rayTop = bounds.MaxY + 1
	local volumes: { Volume } = input.KillVolumes or {}

	local function blocked(point: Vector3): boolean
		return MapSpatialIndex.findContaining(index, point, STRICT) ~= 0
	end

	local ring: { Vector3 } = {}
	for k = 0, 7 do
		local angle = k * math.pi / 4
		table.insert(ring, Vector3.new(math.cos(angle), 0, math.sin(angle)) * settings.ClearanceRing)
	end
	local heights = settings.ClearanceHeights
	local stepUp = PlayerConfig.Body.KidStepUp

	local footProbe = settings.FootProbe
	local bodyHeight = PlayerConfig.Body.KidHeight
	local upScratch: { number } = {}
	local UP = Vector3.new(0, 1, 0)
	local function clear(position: Vector3): boolean
		-- Centre first (the usual failure: inside a wall or under a low ceiling), then the ring, only
		-- above the step height (INKWAVE HEAD): a low curb or platform side beside the node does not
		-- remove it, so floor nodes next to ledges survive and keep their jump/drop edges.
		local base = position + Vector3.new(0, footProbe, 0)
		if blocked(base) then
			return false
		end
		for _, h in heights do
			if blocked(position + Vector3.new(0, h, 0)) then
				return false
			end
		end
		-- A thin slab overhead between the probe heights (a grate floor, a low gap's underside: squid-only
		-- spaces, Chat 06B): one ray up the kid's height.
		for _, shapeIndex in MapSpatialIndex.query(index, position.X, position.Z, position.X, position.Z, upScratch) do
			if MapGeometry.raycast(shapes[shapeIndex], base, UP, bodyHeight - footProbe) ~= nil then
				return false
			end
		end
		for _, h in heights do
			if h < stepUp then
				continue
			end
			local lifted = position + Vector3.new(0, h, 0)
			for _, offset in ring do
				if blocked(lifted + offset) then
					return false
				end
			end
		end
		return true
	end

	local function inKillVolume(position: Vector3): boolean
		local probe = position + Vector3.new(0, 0.5, 0)
		for _, volume in volumes do
			if insideVolume(volume, probe) then
				return true
			end
		end
		return false
	end

	-- 1. Nodes.
	local X, Y, Z, I, J = {}, {}, {}, {}, {}
	local support: { number } = {} -- node -> index of the shape it stands on
	local onGrate: { [number]: boolean } = {}
	local grateShapes: { [number]: boolean } = input.GrateShapes or {}
	local columnFirst: { [number]: number } = {}
	local columnSize: { [number]: number } = {}
	local count = 0
	type Top = { Y: number, Shape: number }
	local found: { Top } = {}
	-- Every walkable top outside kill volumes, clear or not (the "is there ground" / water test).
	local tops: { number } = {}
	local topFirst: { [number]: number } = {}
	local topSize: { [number]: number } = {}
	local topCount = 0
	for i = 0, columnsX - 1 do
		local x = bounds.MinX + (i + 0.5) * step
		for j = 0, columnsZ - 1 do
			local z = bounds.MinZ + (j + 0.5) * step
			table.clear(found)
			for _, shapeIndex in MapSpatialIndex.query(index, x, z, x, z, scratch) do
				local y, normal = MapGeometry.topAt(shapes[shapeIndex], x, z, rayTop)
				if y ~= nil and normal ~= nil and normal.Y >= settings.WalkableNormalY then
					table.insert(found, { Y = y, Shape = shapeIndex })
				end
			end
			if #found == 0 then
				continue
			end
			table.sort(found, function(a: Top, b: Top): boolean
				return a.Y < b.Y
			end)
			local first = count + 1
			local previous: number? = nil
			local merged: { Top } = {}
			for _, top in found do
				if previous ~= nil and top.Y - (previous :: number) < settings.HeightMerge then
					merged[#merged] = top -- keep the highest of close tops (a pad on a deck, a slab lip)
				else
					table.insert(merged, top)
				end
				previous = top.Y
			end
			local topsBefore = topCount
			for _, top in merged do
				local y = top.Y
				local position = Vector3.new(x, y, z)
				if inKillVolume(position) then
					continue
				end
				topCount += 1
				tops[topCount] = y
				if clear(position) then
					count += 1
					X[count], Y[count], Z[count], I[count], J[count] = x, y, z, i, j
					support[count] = top.Shape
					if grateShapes[top.Shape] then
						onGrate[count] = true -- kids stand here; a squid falls through (Chat 06B)
					end
				end
			end
			local key = columnKey(i, j)
			if count >= first then
				columnFirst[key] = first
				columnSize[key] = count - first + 1
			end
			if topCount > topsBefore then
				topFirst[key] = topsBefore + 1
				topSize[key] = topCount - topsBefore
			end
			maybeYield()
		end
	end

	-- Interior points of a segment, about one per stud (the ends are node probes already).
	local function segmentClear(from: Vector3, to: Vector3): boolean
		local delta = to - from
		local samples = math.max(2, math.ceil(delta.Magnitude))
		for s = 1, samples - 1 do
			if blocked(from + delta * (s / samples)) then
				return false
			end
		end
		return true
	end

	-- The horizontal part of an edge at the higher end's level (symmetric: cached per node pair).
	local pairCache: { [number]: boolean } = {}
	local function levelPathClear(a: number, b: number): boolean
		local low, high = math.min(a, b), math.max(a, b)
		local key = low * 1048576 + high
		local cached = pairCache[key]
		if cached ~= nil then
			return cached
		end
		local top = math.max(Y[a], Y[b])
		local from = Vector3.new(X[a], top, Z[a])
		local to = Vector3.new(X[b], top, Z[b])
		local ok = true
		for _, h in settings.EdgeClearHeights do
			local lift = Vector3.new(0, h, 0)
			if not segmentClear(from + lift, to + lift) then
				ok = false
				break
			end
		end
		pairCache[key] = ok
		return ok
	end

	-- A node at height ~y in column (i, j) (walk tolerance), or nil.
	local function nodeNear(i: number, j: number, y: number): number?
		local key = columnKey(i, j)
		local first = columnFirst[key]
		if first == nil then
			return nil
		end
		for id = first, first + columnSize[key] - 1 do
			if math.abs(Y[id] - y) <= settings.WalkStep then
				return id
			end
		end
		return nil
	end

	-- 2. Edges.
	local edgeFirst, edgeCount = table.create(count, 0), table.create(count, 0)
	local edgeTo, edgeCost, edgeKind = {}, {}, {}
	local directions = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
	local diagonal = step * math.sqrt(2)
	local lowProbe, highProbe = heights[1], heights[#heights]
	local edges = 0

	-- Links `id` to the nodes of column (ni, nj) that `span` cells away (1 or 2) accepts. Returns
	-- whether any edge was made.
	local function linkColumn(id: number, ni: number, nj: number, isDiagonal: boolean, span: number): boolean
		local key = columnKey(ni, nj)
		local first = columnFirst[key]
		if first == nil then
			return false
		end
		local x, y, z = X[id], Y[id], Z[id]
		local made = false
		for other = first, first + columnSize[key] - 1 do
			local dy = Y[other] - y
			-- Along one surface (a ramp) a walk may rise WalkStep per cell; onto another piece only the
			-- step height (a curb, a rail top: higher needs a jump).
			local walkStep = if support[other] == support[id] then settings.WalkStep else math.min(settings.WalkStep, stepUp)
			local kind = 0
			if span == 1 and math.abs(dy) <= walkStep then
				kind = WALK
			elseif not isDiagonal and dy > walkStep and dy <= settings.JumpMax then
				kind = JUMP
			elseif not isDiagonal and dy < -walkStep and dy >= -settings.DropMax then
				kind = DROP
			end
			if kind == 0 or not levelPathClear(id, other) then
				continue
			end
			if kind ~= WALK then
				-- The body rises (jump) or falls (drop) through the lower end's column.
				local low = if kind == JUMP then Vector3.new(x, y, z) else Vector3.new(X[other], Y[other], Z[other])
				local top = math.max(y, Y[other])
				if not segmentClear(low + Vector3.new(0, lowProbe, 0), Vector3.new(low.X, top + highProbe, low.Z)) then
					continue
				end
			end
			local cost = (if isDiagonal then diagonal else step) * span
			if kind == JUMP then
				cost += settings.JumpCost
			elseif kind == DROP then
				cost += settings.DropCost
			end
			edges += 1
			edgeTo[edges] = other
			edgeCost[edges] = cost
			edgeKind[edges] = kind
			made = true
		end
		return made
	end

	-- Climb edges (INKWAVE HEAD): a climbable face met head-on, whose block's top holds a node high enough.
	local climbFaces = input.ClimbFaces
	local climbPoint: { [number]: Vector3 } = {}
	local climbNormal: { [number]: Vector3 } = {}
	local climbScratch: { number } = {}
	local climbDirections = { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }
	local function linkClimb(id: number, direction: Vector3)
		local faces = climbFaces :: { [number]: { [string]: boolean } }
		local reach = settings.ClimbReach
		local origin = Vector3.new(X[id], Y[id] + settings.ClimbProbeHeight, Z[id])
		local finish = origin + direction * reach
		local bestDistance, bestShape = math.huge, 0
		local bestNormal: Vector3? = nil
		local bestFace: string? = nil
		local candidates = MapSpatialIndex.query(
			index,
			math.min(origin.X, finish.X),
			math.min(origin.Z, finish.Z),
			math.max(origin.X, finish.X),
			math.max(origin.Z, finish.Z),
			climbScratch
		)
		for _, shapeIndex in candidates do
			local distance, normal, face = MapGeometry.raycast(shapes[shapeIndex], origin, direction, reach)
			if distance ~= nil and distance < bestDistance then
				bestDistance, bestShape, bestNormal, bestFace = distance, shapeIndex, normal, face
			end
		end
		local normal = bestNormal
		if bestShape == 0 or normal == nil or bestFace == nil then
			return
		end
		if math.abs(normal.Y) > settings.ClimbWallMaxNormalY or normal:Dot(direction) > -settings.ClimbFacing then
			return
		end
		local climbable = faces[bestShape]
		if climbable == nil or not climbable[bestFace :: string] then
			return
		end
		local wallPoint = origin + direction * bestDistance
		-- The top: a column just beyond the face (up to two cells in) with a node on this block's top.
		for k = 1, 2 do
			local probe = wallPoint + direction * (step * (k - 0.5))
			local ci, cj = math.floor((probe.X - bounds.MinX) / step), math.floor((probe.Z - bounds.MinZ) / step)
			local key = columnKey(ci, cj)
			local first = columnFirst[key]
			if first == nil then
				continue
			end
			for other = first, first + columnSize[key] - 1 do
				local rise = Y[other] - Y[id]
				if rise < settings.ClimbMinRise or rise > settings.ClimbMaxRise then
					continue
				end
				local top = MapGeometry.topAt(shapes[bestShape], X[other], Z[other], Y[other] + 1)
				if top == nil or math.abs(top - Y[other]) > 0.1 then
					continue -- the node stands on something else
				end
				local dx, dz = X[other] - X[id], Z[other] - Z[id]
				edges += 1
				edgeTo[edges] = other
				edgeCost[edges] = math.sqrt(dx * dx + dz * dz) + settings.ClimbBaseCost + settings.ClimbRiseCost * rise
				edgeKind[edges] = CLIMB
				climbPoint[edges] = wallPoint
				climbNormal[edges] = normal
				return
			end
		end
	end

	for id = 1, count do
		edgeFirst[id] = edges + 1
		local y, i, j = Y[id], I[id], J[id]
		for _, d in directions do
			local di, dj = d[1], d[2]
			local isDiagonal = di ~= 0 and dj ~= 0
			if isDiagonal and (nodeNear(i + di, j, y) == nil or nodeNear(i, j + dj, y) == nil) then
				continue
			end
			local made = linkColumn(id, i + di, j + dj, isDiagonal, 1)
			-- Look one column further for a jump or drop when the next column gave nothing (a ledge
			-- whose side does not sit on a cell boundary removes the column next to it).
			if not made and not isDiagonal then
				linkColumn(id, i + 2 * di, j + 2 * dj, false, 2)
			end
		end
		if climbFaces ~= nil then
			for _, direction in climbDirections do
				linkClimb(id, direction)
			end
		end
		edgeCount[id] = edges - edgeFirst[id] + 1
		maybeYield()
	end

	-- 3. Largest connected component (edges undirected): union-find.
	local parent = table.create(count, 0)
	for id = 1, count do
		parent[id] = id
	end
	local function find(a: number): number
		local root = a
		while parent[root] ~= root do
			root = parent[root]
		end
		while parent[a] ~= root do
			local nextId = parent[a]
			parent[a] = root
			a = nextId
		end
		return root
	end
	for id = 1, count do
		for e = edgeFirst[id], edgeFirst[id] + edgeCount[id] - 1 do
			local a, b = find(id), find(edgeTo[e])
			if a ~= b then
				parent[a] = b
			end
		end
	end
	local sizes: { [number]: number } = {}
	local component = table.create(count, 0)
	local bestComponent, bestSize = 0, 0
	for id = 1, count do
		local root = find(id)
		component[id] = root
		local size = (sizes[root] or 0) + 1
		sizes[root] = size
		if size > bestSize then
			bestComponent, bestSize = root, size
		end
	end
	maybeYield()

	-- 4. Spawn zones, validity, id lists.
	local padTops: { [number]: Vector3 } = {}
	local zone = table.create(count, 0)
	local pads: { Pad } = input.Pads or {}
	for _, pad in pads do
		padTops[pad.TeamId] = pad.Top
	end
	local radius2 = settings.SpawnZoneRadius * settings.SpawnZoneRadius
	local baseZones: { BaseZone } = input.BaseZones or {}
	local zoneLift = BaseFieldConfig.Bots.NodeLift
	local valid: { boolean } = table.create(count, false)
	local validIds, fieldIds = {}, {}
	for id = 1, count do
		for _, pad in pads do
			local dx, dz = X[id] - pad.Top.X, Z[id] - pad.Top.Z
			if dx * dx + dz * dz <= radius2 and Y[id] > pad.Top.Y - settings.SpawnZoneBelow then
				zone[id] = pad.TeamId
				break
			end
		end
		-- (2026-10-11, base forcefields) inside a team's base zone: that team's (enemy bots never path in)
		if zone[id] == 0 and #baseZones > 0 then
			local point = Vector3.new(X[id], Y[id] + zoneLift, Z[id])
			for _, base in baseZones do
				if insideVolume(base, point) then
					zone[id] = base.TeamId
					break
				end
			end
		end
		if component[id] == bestComponent then
			valid[id] = true
			table.insert(validIds, id)
		end
	end
	-- (map bots 2026-10-09) The cores (see the header): paint goals only where a bot can go and come back from.
	local core, coreSize = strongCore(count, edgeFirst, edgeCount, edgeTo, edgeKind, false, valid, maybeYield)
	local walkCore, walkCoreSize = strongCore(count, edgeFirst, edgeCount, edgeTo, edgeKind, true, valid, maybeYield)
	for _, id in validIds do
		if core[id] and zone[id] == 0 then
			table.insert(fieldIds, id)
		end
	end

	local graph: Graph = {
		CellSize = step,
		MinX = bounds.MinX,
		MinZ = bounds.MinZ,
		ColumnsX = columnsX,
		ColumnsZ = columnsZ,
		Count = count,
		X = X,
		Y = Y,
		Z = Z,
		I = I,
		J = J,
		Zone = zone,
		Grate = onGrate,
		Valid = valid,
		ValidIds = validIds,
		FieldIds = fieldIds,
		Core = core,
		WalkCore = walkCore,
		ColumnFirst = columnFirst,
		ColumnSize = columnSize,
		Tops = tops,
		TopFirst = topFirst,
		TopSize = topSize,
		EdgeFirst = edgeFirst,
		EdgeCount = edgeCount,
		EdgeTo = edgeTo,
		EdgeCost = edgeCost,
		EdgeKind = edgeKind,
		ClimbPoint = climbPoint,
		ClimbNormal = climbNormal,
		Markers = {},
		PadTops = padTops,
		Stats = {
			Columns = columnsX * columnsZ,
			Nodes = count,
			Edges = edges,
			Valid = #validIds,
			Core = coreSize,
			WalkCore = walkCoreSize,
			BuildMs = 0,
			CpuMs = 0,
		},
	}

	-- 5. Marker hints.
	local markers: { Marker } = input.Markers or {}
	for _, marker in markers do
		local node = NavGrid.Nearest(graph, marker.Position, settings.MarkerSnapDistance)
		if node ~= 0 and (NavGrid.Position(graph, node) - marker.Position).Magnitude <= settings.MarkerSnapDistance + 6 then
			table.insert(graph.Markers, { Node = node, TeamId = marker.TeamId, Kind = marker.Kind or "" })
		end
	end

	graph.Stats.BuildMs = (os.clock() - began) * 1000
	graph.Stats.CpuMs = (cpu + os.clock() - sliceStart) * 1000
	return graph
end

-- Column indices of a world point (may be outside the grid).
function NavGrid.ColumnOf(graph: Graph, x: number, z: number): (number, number)
	return math.floor((x - graph.MinX) / graph.CellSize), math.floor((z - graph.MinZ) / graph.CellSize)
end

function NavGrid.Position(graph: Graph, id: number): Vector3
	return Vector3.new(graph.X[id], graph.Y[id], graph.Z[id])
end

--[[
	Nearest VALID node to `position` (INKWAVE nav.nearest): rings of 0..NearestRings cells, nodes no
	higher than position.Y + maxUp, metric dx^2 + dz^2 + (2.5 dy)^2. 0 when none.
	(Chat 37) `rings` (optional) searches further out (an idle bot's rescue walk).
	(map bots 2026-10-09) `among` (optional) replaces Valid as the allowed nodes (graph.Core / graph.WalkCore).
]]
function NavGrid.Nearest(graph: Graph, position: Vector3, maxUp: number, rings: number?, among: { boolean }?): number
	if graph.Count == 0 then
		return 0
	end
	local ci, cj = NavGrid.ColumnOf(graph, position.X, position.Z)
	local best, bestScore = 0, math.huge
	local weight = NAV.NearestDyWeight
	local allowed = among or graph.Valid
	for r = 0, rings or NAV.NearestRings do
		for i = ci - r, ci + r do
			for j = cj - r, cj + r do
				if math.max(math.abs(i - ci), math.abs(j - cj)) ~= r then
					continue -- ring r only
				end
				local key = columnKey(i, j)
				local first = graph.ColumnFirst[key]
				if first == nil then
					continue
				end
				for id = first, first + graph.ColumnSize[key] - 1 do
					if not allowed[id] or graph.Y[id] > position.Y + maxUp then
						continue
					end
					local dx, dy, dz = graph.X[id] - position.X, graph.Y[id] - position.Y, graph.Z[id] - position.Z
					local score = dx * dx + dz * dz + (weight * dy) * (weight * dy)
					if score < bestScore then
						best, bestScore = id, score
					end
				end
			end
		end
		if best ~= 0 then
			return best -- the closest ring with a candidate wins (INKWAVE)
		end
	end
	return best
end

-- Index of the edge a -> b in the edge arrays, or 0 when there is none.
function NavGrid.EdgeBetween(graph: Graph, a: number, b: number): number
	if a < 1 or a > graph.Count then
		return 0
	end
	for e = graph.EdgeFirst[a], graph.EdgeFirst[a] + graph.EdgeCount[a] - 1 do
		if graph.EdgeTo[e] == b then
			return e
		end
	end
	return 0
end

-- Kind of the edge a -> b (NavGrid.Walk / Jump / Drop / Climb), or 0 when there is none.
function NavGrid.EdgeKindBetween(graph: Graph, a: number, b: number): number
	local e = NavGrid.EdgeBetween(graph, a, b)
	return if e ~= 0 then graph.EdgeKind[e] else 0
end

-- A random valid node outside every spawn zone (0 when none).
function NavGrid.RandomFieldNode(graph: Graph, rng: Random): number
	local ids = graph.FieldIds
	if #ids == 0 then
		return 0
	end
	return ids[rng:NextInteger(1, #ids)]
end

--[[
	Highest walkable top (any clearance, outside kill volumes) in the column at (x, z) no higher than
	y + maxUp, or nil (INKWAVE level.groundHeight).
]]
function NavGrid.GroundAt(graph: Graph, x: number, z: number, y: number, maxUp: number): number?
	local i, j = NavGrid.ColumnOf(graph, x, z)
	if i < 0 or j < 0 or i >= graph.ColumnsX or j >= graph.ColumnsZ then
		return nil
	end
	local key = columnKey(i, j)
	local first = graph.TopFirst[key]
	if first == nil then
		return nil
	end
	local best: number? = nil
	local tops = graph.Tops
	for k = first, first + graph.TopSize[key] - 1 do
		local top = tops[k]
		if top <= y + maxUp and (best == nil or top > (best :: number)) then
			best = top
		end
	end
	return best
end

--[[
	INKWAVE's water test `_wet(x, z, y)` (bots.js:412): no ground at (x, z) no higher than y + maxUp,
	or that ground lies below `seaY` (the sea death height).
]]
function NavGrid.IsWet(graph: Graph, x: number, z: number, y: number, maxUp: number, seaY: number): boolean
	local ground = NavGrid.GroundAt(graph, x, z, y, maxUp)
	return ground == nil or ground < seaY
end

return table.freeze(NavGrid)
