--!strict
--[[
	Navigator — one bot's path and steering (INKWAVE @ 53b9aa3 src/game/bots.js:352-362, 405-508):

	  * Request: nearest nodes for the bot (4.8 studs up) and the goal (caller's maxUp), then an
	    incremental A* (PathFinder) that the tick scheduler advances with a shared expansion budget;
	    the old path is followed until the new one is found;
	  * Steer: waypoints are reached within 2.4 studs horizontally and -7.2 < dy < 3.6; the look-ahead
	    (every 0.1 s or when the waypoint advances) aims at the farthest of the next 6 nodes reachable
	    in a straight line on this level: |dy| <= 1.6, walk edges only, a body-wide line of sight at
	    knee height (three rays 1.8 studs up: centre and +-1.36) and ground all along (no water);
	    a waypoint entered by a jump edge that is > 1.6 higher and < 6.4 away asks for a jump; a
	    waypoint > 3.6 above within 4.8 that is not a jump drops the path (replan); separation from
	    every living combatant within 5.6 studs pushes sideways ((1.4 - d m) * 0.7);
	  * progress toward the current waypoint feeds the stuck recovery (the brain hops, skips, replans);
	  * Smooth: the move command slews its heading (<= 11 rad/s), eases its magnitude (14/s), snaps on
	    reversals > 2.1 rad keeping 35 %; EdgeGuard never steers off a deck into the sea.
	Line of sight and the nav graph are injected, so specs drive it on fixtures.
	Owner: Chat 17.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local BotMath = require(script.Parent.BotMath)
local NavGrid = require(script.Parent.NavGrid)
local PathFinder = require(script.Parent.PathFinder)

local STEER = BotConfig.Steering
local SEA_Y = PlayerConfig.SeaDeath.Height
local START_MAX_UP = 4.8 -- nearest node to the bot itself: at most 1.2 m above its feet

export type Graph = NavGrid.Graph
export type LineOfSight = (from: Vector3, to: Vector3) -> boolean

-- The climb edge the bot is on (set by Steer while the current waypoint is entered by a climb edge).
export type Climb = {
	Edge: number,
	Point: Vector3, -- the wall point at the probe height above the base node
	Normal: Vector3, -- the wall's outward normal
	BaseY: number,
	TopY: number,
}

export type Navigator = {
	Graph: Graph?,
	Path: { number }?,
	Index: number,
	GoalNode: number, -- node id of the current (or pending) goal, 0 = none
	Pending: PathFinder.Search?,
	NoProgress: number,
	Skipped: boolean,
	NeedJump: boolean,
	MoveYaw: number,
	MoveMagnitude: number,
	ReplanRequested: boolean, -- the path was dropped by the steering (ledge) or the stuck recovery
	Climb: Climb?, -- the brain inks the wall and swims up it; Steer returns zero meanwhile
	_bestDistance: number,
	_lookTimer: number,
	_lookIndex: number,
	_lookPath: { number }?,
	_lookTarget: number,
}

local Navigator = {}

function Navigator.new(): Navigator
	return {
		Graph = nil,
		Path = nil,
		Index = 1,
		GoalNode = 0,
		Pending = nil,
		NoProgress = 0,
		Skipped = false,
		NeedJump = false,
		MoveYaw = 0,
		MoveMagnitude = 0,
		ReplanRequested = false,
		Climb = nil,
		_bestDistance = math.huge,
		_lookTimer = 0,
		_lookIndex = 0,
		_lookPath = nil,
		_lookTarget = 0,
	}
end

-- Drops the path and any pending search.
function Navigator.Clear(nav: Navigator)
	nav.Path = nil
	nav.Index = 1
	nav.GoalNode = 0
	nav.Pending = nil
	nav.NoProgress = 0
	nav.Skipped = false
	nav.NeedJump = false
	nav.Climb = nil
	nav._bestDistance = math.huge
	nav._lookPath = nil
end

function Navigator.SetGraph(nav: Navigator, graph: Graph?)
	if nav.Graph ~= graph then
		nav.Graph = graph
		Navigator.Clear(nav)
	end
end

function Navigator.HasPath(nav: Navigator): boolean
	local path = nav.Path
	return path ~= nil and nav.Index <= #path
end

function Navigator.IsSearching(nav: Navigator): boolean
	return nav.Pending ~= nil
end

--[[
	Starts a path search from `feet` to `target` (goal node no higher than target.Y + maxUp).
	Returns false (and drops the current path, like INKWAVE) when either end has no nav node.
]]
function Navigator.Request(nav: Navigator, feet: Vector3, target: Vector3, maxUp: number, options: PathFinder.Options?): boolean
	local graph = nav.Graph
	if graph == nil then
		return false
	end
	local start = NavGrid.Nearest(graph, feet, START_MAX_UP)
	-- (map bots 2026-10-09) the goal is a core node (one the bot can reach and leave again: climbs only when the
	-- search may use them), so a target on a wall top or a jump-pad deck snaps to the ground beside it; on
	-- TestingMap such goals failed after a search over the whole map and starved every other bot's search
	local climb = options == nil or options.AllowClimb ~= false
	local goal = NavGrid.Nearest(graph, target, maxUp, nil, if climb then graph.Core else graph.WalkCore)
	if start == 0 or goal == 0 then
		nav.Path = nil
		nav.Pending = nil
		nav.GoalNode = 0
		return false
	end
	return Navigator.RequestNodes(nav, start, goal, options)
end

-- Starts a search between two known nodes.
function Navigator.RequestNodes(nav: Navigator, start: number, goal: number, options: PathFinder.Options?): boolean
	local graph = nav.Graph
	if graph == nil then
		return false
	end
	nav.GoalNode = goal
	nav.ReplanRequested = false
	local search = PathFinder.new(graph, start, goal, options)
	if search.Status == "Failed" then
		nav.Pending = nil
		nav.Path = nil
		return false
	end
	nav.Pending = search
	if search.Status == "Found" then
		Navigator.Advance(nav, 0)
	end
	return true
end

--[[
	Advances the pending search by at most `budget` expansions and adopts the path when found.
	Returns the expansions used.
]]
function Navigator.Advance(nav: Navigator, budget: number): number
	local search = nav.Pending
	if search == nil then
		return 0
	end
	local status, used = PathFinder.Step(search, budget)
	if status == "Found" then
		local path = search.Path :: { number }
		nav.Pending = nil
		nav.Path = path
		nav.Index = math.min(2, #path) -- INKWAVE: skip the start node (the bot is on it)
		nav._bestDistance = math.huge
		nav.NoProgress = 0
		nav.Skipped = false
		nav._lookPath = nil
	elseif status == "Failed" then
		nav.Pending = nil
		nav.Path = nil
	end
	return used
end

-- The next waypoints (current and the look-ahead target) stand on a grate: no squid form (it would fall).
function Navigator.GrateAhead(nav: Navigator): boolean
	local graph, path = nav.Graph, nav.Path
	if graph == nil or path == nil or nav.Index > #path then
		return false
	end
	local grate = graph.Grate
	for k = nav.Index, math.min(#path, math.max(nav.Index, nav._lookTarget)) do
		if grate[path[k]] then
			return true
		end
	end
	return false
end

-- Straight-line horizontal distance from `feet` to the last node of the path (INKWAVE _pathRemaining).
function Navigator.PathRemaining(nav: Navigator, feet: Vector3): number
	local graph, path = nav.Graph, nav.Path
	if graph == nil or path == nil or #path == 0 then
		return 0
	end
	local last = path[#path]
	local dx, dz = graph.X[last] - feet.X, graph.Z[last] - feet.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Ground (not water) at every step along a straight walk from `from` to (x, z) (INKWAVE _dryLine).
function Navigator.DryLine(graph: Graph, from: Vector3, x: number, z: number): boolean
	local dx, dz = x - from.X, z - from.Z
	local distance = math.sqrt(dx * dx + dz * dz)
	local steps = math.ceil(distance / STEER.DryLineStep)
	for s = 1, steps do
		local t = s / steps
		if NavGrid.IsWet(graph, from.X + dx * t, from.Z + dz * t, from.Y, STEER.GroundProbeUp, SEA_Y) then
			return false
		end
	end
	return true
end

-- Water on a ring of 8 points at `radius` around the feet (INKWAVE _nearWater).
function Navigator.NearWater(graph: Graph?, feet: Vector3, radius: number): boolean
	if graph == nil then
		return false
	end
	for k = 0, 7 do
		local angle = k / 8 * math.pi * 2
		if NavGrid.IsWet(graph, feet.X + math.cos(angle) * radius, feet.Z + math.sin(angle) * radius, feet.Y, STEER.GroundProbeUp, SEA_Y) then
			return true
		end
	end
	return false
end

-- Body-wide line of sight at knee height (INKWAVE _fatLos): centre and both shoulders.
function Navigator.FatLineOfSight(lineOfSight: LineOfSight, from: Vector3, to: Vector3): boolean
	local dx, dz = to.X - from.X, to.Z - from.Z
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 1e-6 then
		return true
	end
	local px, pz = -dz / length * STEER.FatLosHalfWidth, dx / length * STEER.FatLosHalfWidth
	local lift = STEER.FatLosHeight
	for _, side in { 0, 1, -1 } do
		local a = Vector3.new(from.X + px * side, from.Y + lift, from.Z + pz * side)
		local b = Vector3.new(to.X + px * side, to.Y + lift, to.Z + pz * side)
		if not lineOfSight(a, b) then
			return false
		end
	end
	return true
end

--[[
	One steering step along the path. `others` are the feet of every other living combatant.
	Returns the wanted move direction (magnitude <= 1; zero without a path).
]]
function Navigator.Steer(nav: Navigator, dt: number, feet: Vector3, grounded: boolean, others: { Vector3 }, lineOfSight: LineOfSight): Vector3
	local graph, path = nav.Graph, nav.Path
	nav.Climb = nil
	if graph == nil or path == nil or nav.Index > #path then
		return Vector3.zero
	end
	local X, Y, Z = graph.X, graph.Y, graph.Z
	-- Advance the waypoints already reached (generous vertically when dropping down).
	while nav.Index <= #path do
		local id = path[nav.Index]
		local dx, dz, dy = X[id] - feet.X, Z[id] - feet.Z, Y[id] - feet.Y
		if dx * dx + dz * dz < STEER.WaypointRadius * STEER.WaypointRadius and dy < STEER.WaypointAbove and dy > -STEER.WaypointBelow then
			nav.Index += 1
			nav._bestDistance = math.huge
			nav.NoProgress = 0
		else
			break
		end
	end
	-- (map bots 2026-10-09) The look-ahead steers past the current waypoint straight toward a later node of the same
	-- walkable stretch, so a bot can cut a corner more than WaypointRadius away from the waypoint. Standing on one of
	-- those later nodes counts as having passed the ones before it. Before, TestingMap's east deck held bots on the
	-- next node for 10-40 s: never closer than 2.4 to the corner, stuck-hopping every 0.7 s, each hop resetting the
	-- skip timer.
	if nav._lookPath == path and nav._lookIndex == nav.Index and nav._lookTarget > nav.Index then
		for k = math.min(#path, nav._lookTarget), nav.Index + 1, -1 do
			local id = path[k]
			local dx, dz, dy = X[id] - feet.X, Z[id] - feet.Z, Y[id] - feet.Y
			if dx * dx + dz * dz < STEER.WaypointRadius * STEER.WaypointRadius and dy < STEER.WaypointAbove and dy > -STEER.WaypointBelow then
				nav.Index = k + 1
				nav._bestDistance = math.huge
				nav.NoProgress = 0
				break
			end
		end
	end
	if nav.Index > #path then
		return Vector3.zero
	end
	local current = path[nav.Index]
	local hx, hz = X[current] - feet.X, Z[current] - feet.Z
	local horizontal = math.sqrt(hx * hx + hz * hz)
	local previous = path[math.max(1, nav.Index - 1)]
	local edge = if nav.Index > 1 then NavGrid.EdgeBetween(graph, previous, current) else 0
	local enteredBy = if edge ~= 0 then graph.EdgeKind[edge] else 0
	if enteredBy == NavGrid.Climb then
		-- A climb: the brain inks the wall and swims up it (no stuck recovery meanwhile).
		nav.Climb = {
			Edge = edge,
			Point = graph.ClimbPoint[edge],
			Normal = graph.ClimbNormal[edge],
			BaseY = Y[previous],
			TopY = Y[current],
		}
		nav.NoProgress = 0
		return Vector3.zero
	end
	-- A waypoint above us that we cannot reach from here (slipped off a ledge, got pushed): replan.
	if grounded and Y[current] - feet.Y > STEER.LedgeReplanRise and horizontal < STEER.LedgeReplanDistance and enteredBy ~= NavGrid.Jump then
		nav.Path = nil
		nav.ReplanRequested = true
		return Vector3.zero
	end

	-- Look ahead to the farthest node walkable in a straight line (re-chosen every 0.1 s).
	local targetIndex = nav.Index
	nav._lookTimer -= dt
	if nav._lookTimer > 0 and nav._lookIndex == nav.Index and nav._lookPath == path and nav._lookTarget <= #path then
		targetIndex = nav._lookTarget
	else
		for k = nav.Index + 1, math.min(#path, nav.Index + STEER.LookAheadNodes) do
			local id = path[k]
			if math.abs(Y[id] - feet.Y) > STEER.LookAheadMaxRise then
				break
			end
			if NavGrid.EdgeKindBetween(graph, path[k - 1], id) ~= NavGrid.Walk then
				break
			end
			local point = Vector3.new(X[id], Y[id], Z[id])
			if not Navigator.FatLineOfSight(lineOfSight, feet, point) then
				break
			end
			if not Navigator.DryLine(graph, feet, X[id], Z[id]) then
				break
			end
			targetIndex = k
		end
		nav._lookTimer = STEER.LookAheadInterval
		nav._lookIndex = nav.Index
		nav._lookPath = path
		nav._lookTarget = targetIndex
	end
	local target = path[targetIndex]
	local ox, oz = X[target] - feet.X, Z[target] - feet.Z
	local length = math.sqrt(ox * ox + oz * oz)
	if length > 1e-3 then
		ox, oz = ox / length, oz / length
	else
		ox, oz = 0, 0
	end

	-- Jump edges.
	if enteredBy == NavGrid.Jump and Y[current] - feet.Y > STEER.JumpEdgeRise and horizontal < STEER.JumpEdgeDistance then
		nav.NeedJump = true
	end

	-- Separation from everyone close (sideways relative to travel, so it never stalls progress).
	local radius = STEER.SeparationRadius
	for _, other in others do
		local dx, dz = feet.X - other.X, feet.Z - other.Z
		local d2 = dx * dx + dz * dz
		if d2 < radius * radius and d2 > 1e-4 then
			local d = math.sqrt(d2)
			local k = BotMath.StudsToMeters(radius - d) * STEER.SeparationStrength
			local side = if dx * -oz + dz * ox >= 0 then 1 else -1
			local px, pz = ox, oz
			ox = px - pz * side * k
			oz = pz + px * side * k
		end
	end
	local magnitude = math.sqrt(ox * ox + oz * oz)
	if magnitude > 1 then
		ox, oz = ox / magnitude, oz / magnitude
	end

	-- Progress toward the current waypoint (stuck recovery).
	if horizontal < nav._bestDistance - STEER.ProgressEpsilon then
		nav._bestDistance = horizontal
		nav.NoProgress = 0
	else
		nav.NoProgress += dt
	end
	return Vector3.new(ox, 0, oz)
end

-- Skips the current waypoint once (stuck recovery stage 2).
function Navigator.SkipWaypoint(nav: Navigator): boolean
	local path = nav.Path
	if path == nil or nav.Index >= #path or nav.Skipped then
		return false
	end
	nav.Index += 1
	nav.Skipped = true
	nav._bestDistance = math.huge
	return true
end

--[[
	Smooths the wanted move (INKWAVE bots.js:268-279): heading slews at most HeadingSlewRate, the
	magnitude eases toward the wanted one, reversals past ReversalAngle snap the heading and keep
	ReversalKeep of the magnitude. Returns the command (world, horizontal, magnitude <= 1).
]]
function Navigator.Smooth(nav: Navigator, dt: number, move: Vector3): Vector3
	local wanted = math.min(1, move.Magnitude)
	if wanted > 0.01 then
		local desired = BotMath.YawOf(move)
		local d = BotMath.AngleDiff(nav.MoveYaw, desired)
		if nav.MoveMagnitude < 0.05 then
			nav.MoveYaw = desired
		elseif math.abs(d) > STEER.ReversalAngle then
			nav.MoveYaw = desired
			nav.MoveMagnitude *= STEER.ReversalKeep
		else
			local limit = STEER.HeadingSlewRate * dt
			nav.MoveYaw = BotMath.WrapAngle(nav.MoveYaw + BotMath.Clamp(d, -limit, limit))
		end
	end
	nav.MoveMagnitude += (wanted - nav.MoveMagnitude) * (1 - math.exp(-STEER.MagnitudeEaseRate * dt))
	return BotMath.FlatDirectionOf(nav.MoveYaw) * nav.MoveMagnitude
end

function Navigator.ResetSmoothing(nav: Navigator, yaw: number)
	nav.MoveYaw = yaw
	nav.MoveMagnitude = 0
end

--[[
	Edge guard (INKWAVE bots.js:423-435): when water lies EdgeProbeNear or (EdgeProbeBase +
	EdgeProbePerSpeed * speed) ahead, try +-0.8 then +-1.45 rad (same magnitude); none safe: stop.
]]
function Navigator.EdgeGuard(graph: Graph?, feet: Vector3, speed: number, move: Vector3): Vector3
	if graph == nil then
		return move
	end
	local magnitude = math.sqrt(move.X * move.X + move.Z * move.Z)
	if magnitude < 1e-4 then
		return move
	end
	local dx, dz = move.X / magnitude, move.Z / magnitude
	local look = STEER.EdgeProbeBase + speed * STEER.EdgeProbePerSpeed
	local near = STEER.EdgeProbeNear
	local function bad(ux: number, uz: number): boolean
		return NavGrid.IsWet(graph, feet.X + ux * near, feet.Z + uz * near, feet.Y, STEER.GroundProbeUp, SEA_Y)
			or NavGrid.IsWet(graph, feet.X + ux * look, feet.Z + uz * look, feet.Y, STEER.GroundProbeUp, SEA_Y)
	end
	if not bad(dx, dz) then
		return move
	end
	for _, angle in STEER.EdgeTurnAngles do
		local c, s = math.cos(angle), math.sin(angle)
		local nx, nz = dx * c + dz * s, -dx * s + dz * c
		if not bad(nx, nz) then
			return Vector3.new(nx * magnitude, 0, nz * magnitude)
		end
	end
	return Vector3.zero
end

return table.freeze(Navigator)
