--!strict
--[[
	PathFinder — A* over a NavGrid graph (INKWAVE @ 53b9aa3 src/game/nav.js:142-174): binary heap,
	heuristic = horizontal distance + HeuristicDyWeight * |dy|, the enemy's spawn zone is never
	entered, at most MaxIterations expansions ((map bots 2026-10-09) or the graph's valid node count when larger:
	TestingMap's 12 000 nodes need up to ~9 000 for a reachable goal across the map).

	Searches are INCREMENTAL so the bots' fixed tick can share a node-expansion budget: create one with
	PathFinder.new, call PathFinder.Step(search, budget) until its Status is "Found" or "Failed".
	PathFinder.Find runs one to completion (tests, tiny searches).
	Ink-aware routing (ours): an optional EdgeCost(from, to, baseCost) hook lets callers make enemy
	ink expensive and own ink cheap (NavInk).
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local NavGrid = require(script.Parent.NavGrid)

local NAV = BotConfig.Nav

export type Graph = NavGrid.Graph
export type Status = "Running" | "Found" | "Failed"
export type EdgeCostHook = (from: number, to: number, baseCost: number) -> number

export type Options = {
	BlockedZone: number?, -- spawn zone (TeamId) that may not be entered (the goal may not lie in it)
	EdgeCost: EdgeCostHook?,
	MaxIterations: number?,
	AllowClimb: boolean?, -- false: climb edges are not used (a bot that just failed a climb); default true
}

export type Search = {
	Graph: Graph,
	Start: number,
	Goal: number,
	Status: Status,
	Path: { number }?, -- node ids start..goal once Found
	Iterations: number,
	_blocked: number,
	_cost: EdgeCostHook?,
	_max: number,
	_climb: boolean,
	_heapIds: { number },
	_heapF: { number },
	_g: { [number]: number },
	_parent: { [number]: number },
	_closed: { [number]: boolean },
	_goalX: number,
	_goalY: number,
	_goalZ: number,
}

local PathFinder = {}

local function heuristic(search: Search, id: number): number
	local graph = search.Graph
	local dx, dz = graph.X[id] - search._goalX, graph.Z[id] - search._goalZ
	return math.sqrt(dx * dx + dz * dz) + NAV.HeuristicDyWeight * math.abs(graph.Y[id] - search._goalY)
end

local function push(search: Search, id: number, f: number)
	local ids, fs = search._heapIds, search._heapF
	local n = #ids + 1
	ids[n], fs[n] = id, f
	while n > 1 do
		local p = n // 2
		if fs[p] <= fs[n] then
			break
		end
		ids[p], ids[n] = ids[n], ids[p]
		fs[p], fs[n] = fs[n], fs[p]
		n = p
	end
end

local function pop(search: Search): number
	local ids, fs = search._heapIds, search._heapF
	local top = ids[1]
	local last = #ids
	ids[1], fs[1] = ids[last], fs[last]
	ids[last], fs[last] = nil, nil
	last -= 1
	local n = 1
	while true do
		local l, r = n * 2, n * 2 + 1
		local smallest = n
		if l <= last and fs[l] < fs[smallest] then
			smallest = l
		end
		if r <= last and fs[r] < fs[smallest] then
			smallest = r
		end
		if smallest == n then
			break
		end
		ids[smallest], ids[n] = ids[n], ids[smallest]
		fs[smallest], fs[n] = fs[n], fs[smallest]
		n = smallest
	end
	return top
end

--[[
	Prepares a search from `start` to `goal` (node ids). A search whose ends are invalid, or whose goal
	lies in the blocked zone, starts Failed.
]]
function PathFinder.new(graph: Graph, start: number, goal: number, options: Options?): Search
	local opts: Options = options or {}
	local search: Search = {
		Graph = graph,
		Start = start,
		Goal = goal,
		Status = "Running",
		Path = nil,
		Iterations = 0,
		_blocked = opts.BlockedZone or 0,
		_cost = opts.EdgeCost,
		_max = opts.MaxIterations or math.max(NAV.MaxIterations, if graph.ValidIds ~= nil then #graph.ValidIds else 0),
		_climb = opts.AllowClimb ~= false,
		_heapIds = {},
		_heapF = {},
		_g = {},
		_parent = {},
		_closed = {},
		_goalX = 0,
		_goalY = 0,
		_goalZ = 0,
	}
	local count = graph.Count
	if start < 1 or start > count or goal < 1 or goal > count then
		search.Status = "Failed"
		return search
	end
	if search._blocked ~= 0 and graph.Zone[goal] == search._blocked then
		search.Status = "Failed"
		return search
	end
	search._goalX, search._goalY, search._goalZ = graph.X[goal], graph.Y[goal], graph.Z[goal]
	search._g[start] = 0
	if start == goal then
		search.Status = "Found"
		search.Path = { start }
		return search
	end
	push(search, start, heuristic(search, start))
	return search
end

--[[
	Expands at most `budget` nodes. Returns the status and the number of expansions used.
]]
function PathFinder.Step(search: Search, budget: number): (Status, number)
	if search.Status ~= "Running" then
		return search.Status, 0
	end
	local graph = search.Graph
	local g, parent, closed = search._g, search._parent, search._closed
	local edgeFirst, edgeCount, edgeTo, edgeCost = graph.EdgeFirst, graph.EdgeCount, graph.EdgeTo, graph.EdgeCost
	local edgeKind = graph.EdgeKind
	local climbKind = if search._climb then -1 else NavGrid.Climb
	local zone = graph.Zone
	local blocked = search._blocked
	local costHook = search._cost
	local goal = search.Goal
	local used = 0
	while used < budget do
		if #search._heapIds == 0 or search.Iterations >= search._max then
			search.Status = "Failed"
			return "Failed", used
		end
		local current = pop(search)
		if closed[current] then
			continue
		end
		used += 1
		search.Iterations += 1
		if current == goal then
			local path: { number } = {}
			local node = current
			while node ~= nil do
				table.insert(path, 1, node)
				node = parent[node]
			end
			search.Path = path
			search.Status = "Found"
			return "Found", used
		end
		closed[current] = true
		local base = g[current]
		local first = edgeFirst[current]
		for e = first, first + edgeCount[current] - 1 do
			local other = edgeTo[e]
			if closed[other] or (blocked ~= 0 and zone[other] == blocked) or edgeKind[e] == climbKind then
				continue
			end
			local step = edgeCost[e]
			if costHook ~= nil then
				step = costHook(current, other, step)
			end
			local candidate = base + step
			local known = g[other]
			if known == nil or candidate < known then
				g[other] = candidate
				parent[other] = current
				push(search, other, candidate + heuristic(search, other))
			end
		end
	end
	return "Running", used
end

-- Runs a search to completion. Returns the path (node ids) or nil.
function PathFinder.Find(graph: Graph, start: number, goal: number, options: Options?): { number }?
	local search = PathFinder.new(graph, start, goal, options)
	PathFinder.Step(search, math.huge)
	return search.Path
end

-- Length of a path in studs (straight segments between nodes).
function PathFinder.Length(graph: Graph, path: { number }): number
	local total = 0
	for index = 2, #path do
		local a, b = path[index - 1], path[index]
		local dx, dy, dz = graph.X[b] - graph.X[a], graph.Y[b] - graph.Y[a], graph.Z[b] - graph.Z[a]
		total += math.sqrt(dx * dx + dy * dy + dz * dz)
	end
	return total
end

return table.freeze(PathFinder)
