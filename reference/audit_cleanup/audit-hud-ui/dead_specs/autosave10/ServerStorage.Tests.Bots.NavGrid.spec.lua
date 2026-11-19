--!strict
-- NavGrid + PathFinder on test grids built from exact shapes (no Workspace): walls and gaps, ramps,
-- jump and drop edges, spawn zones, kill volumes, disconnected pieces, ink-aware costs, incremental
-- searches, nearest-node and water queries (INKWAVE nav.js, Reference/INKWAVE_Systems.md §7).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Bots = ServerScriptService:WaitForChild("Server"):WaitForChild("Bots")
local NavGrid = (require :: any)(Bots:WaitForChild("NavGrid"))
local PathFinder = (require :: any)(Bots:WaitForChild("PathFinder"))
local Navigator = (require :: any)(Bots:WaitForChild("Navigator"))

local BOUNDS = { MinX = -40, MaxX = 40, MinY = -10, MaxY = 40, MinZ = -40, MaxZ = 40 }

local function box(center: Vector3, size: Vector3): any
	return MapGeometry.fromBox(CFrame.new(center), size, "Block", true)
end

local function floor(): any
	return box(Vector3.new(0, -2, 0), Vector3.new(80, 4, 80))
end

local function build(shapes: { any }, extra: { [string]: any }?): any
	local input: { [string]: any } = { Shapes = shapes, Bounds = BOUNDS }
	local fields: { [string]: any } = extra or {}
	for key, value in fields do
		input[key] = value
	end
	return NavGrid.Build(input)
end

local function pathBetween(graph: any, from: Vector3, to: Vector3, options: any?): { number }?
	local start = NavGrid.Nearest(graph, from, 4.8)
	local goal = NavGrid.Nearest(graph, to, 1.2)
	assert(start ~= 0 and goal ~= 0, "no nav node near the path ends")
	return PathFinder.Find(graph, start, goal, options)
end

return function(t: TestKit.Context)
	t.describe("graph", function()
		t.it("puts one node per walkable 4-stud cell on an open floor, with 8-neighbour walk edges", function()
			local graph = build({ floor() })
			t.expect(graph.Count).toBe(400) -- 20 x 20 columns
			t.expect(#graph.ValidIds).toBe(400)
			local centre = NavGrid.Nearest(graph, Vector3.new(2, 0, 2), 1)
			t.expect(graph.EdgeCount[centre]).toBe(8)
			t.expect(NavGrid.Position(graph, centre)).toEqual(Vector3.new(2, 0, 2))
		end)

		t.it("routes around a wall through its gap", function()
			-- A wall along z = -4..0 from x = -40 to 24; the gap is x > 24.
			local wall = box(Vector3.new(-8, 6, -2), Vector3.new(64, 12, 4))
			local graph = build({ floor(), wall })
			local path = pathBetween(graph, Vector3.new(-30, 0, -20), Vector3.new(-30, 0, 20)) :: { number }
			t.expect(path).never.toBeNil()
			local throughGap = false
			for _, id in path do
				local p = NavGrid.Position(graph, id)
				t.expect(p.Z > -4 - 1.6 and p.Z < 0 + 1.6 and p.X < 24).toBe(false) -- never inside / against the wall
				if p.Z > -6 and p.Z < 2 then
					throughGap = throughGap or p.X > 24
				end
			end
			t.expect(throughGap).toBe(true)
			t.expect(PathFinder.Length(graph, path) > 2 * 54).toBe(true)
		end)

		t.it("walks up a ramp onto a platform too high to jump", function()
			local platform = box(Vector3.new(20, 4, 20), Vector3.new(16, 8, 16)) -- top y = 8, x 12..28, z 12..28
			local ramp = MapGeometry.fromWedge(CFrame.new(20, 4, 0), Vector3.new(8, 8, 24)) -- rises to +Z, z -12..12
			local graph = build({ floor(), platform, ramp })
			local path = pathBetween(graph, Vector3.new(-20, 0, -20), Vector3.new(20, 8, 20)) :: { number }
			t.expect(path).never.toBeNil()
			local last = NavGrid.Position(graph, path[#path])
			t.expect(last.Y).toBeCloseTo(8, 0.01)
			local onRamp = 0
			for index = 2, #path do
				local p = NavGrid.Position(graph, path[index])
				if p.Y > 0.5 and p.Y < 7.5 then
					onRamp += 1
					t.expect(p.X > 16 and p.X < 24).toBe(true)
				end
				t.expect(NavGrid.EdgeKindBetween(graph, path[index - 1], path[index])).toBe(NavGrid.Walk)
			end
			t.expect(onRamp >= 3).toBe(true)
		end)

		t.it("jumps up a low step and drops back down", function()
			local step = box(Vector3.new(-22, 2, 22), Vector3.new(12, 4, 12)) -- top y = 4
			local graph = build({ floor(), step })
			local up = pathBetween(graph, Vector3.new(-22, 0, -10), Vector3.new(-22, 4, 22)) :: { number }
			t.expect(up).never.toBeNil()
			local jumps = 0
			for index = 2, #up do
				if NavGrid.EdgeKindBetween(graph, up[index - 1], up[index]) == NavGrid.Jump then
					jumps += 1
				end
			end
			t.expect(jumps).toBe(1)
			local down = pathBetween(graph, Vector3.new(-22, 4, 22), Vector3.new(20, 0, 20)) :: { number }
			t.expect(down).never.toBeNil()
			local drops = 0
			for index = 2, #down do
				if NavGrid.EdgeKindBetween(graph, down[index - 1], down[index]) == NavGrid.Drop then
					drops += 1
				end
			end
			t.expect(drops).toBe(1)
		end)

		t.it("climbs a wall-swimmable block too high to jump, and only with climbs allowed", function()
			local tower = box(Vector3.new(-22, 6, 22), Vector3.new(12, 12, 12)) -- top y = 12, no ramp
			local climbable = { Front = true, Back = true, Left = true, Right = true }
			local graph = build({ floor(), tower }, { ClimbFaces = { [2] = climbable } })
			local up = pathBetween(graph, Vector3.new(-22, 0, -10), Vector3.new(-22, 12, 22)) :: { number }
			t.expect(up).never.toBeNil()
			local climbs = 0
			for index = 2, #up do
				local e = NavGrid.EdgeBetween(graph, up[index - 1], up[index])
				if graph.EdgeKind[e] == NavGrid.Climb then
					climbs += 1
					local normal = graph.ClimbNormal[e]
					local point = graph.ClimbPoint[e]
					local base = NavGrid.Position(graph, up[index - 1])
					-- The wall faces the base node, at the probe height above it.
					t.expect(math.abs(normal.Y) < 0.01).toBe(true)
					t.expect((base - point):Dot(normal) > 0).toBe(true)
					t.expect(point.Y).toBeCloseTo(base.Y + BotConfig.Nav.ClimbProbeHeight, 1e-4)
					t.expect(graph.Y[up[index]] - base.Y).toBeCloseTo(12, 0.01)
				end
			end
			t.expect(climbs).toBe(1)
			local start = NavGrid.Nearest(graph, Vector3.new(-22, 0, -10), 4.8)
			local top = NavGrid.Nearest(graph, Vector3.new(-22, 12, 22), 1)
			t.expect(PathFinder.Find(graph, start, top, { AllowClimb = false })).toBeNil()
			-- The way down is a drop (no climbing needed).
			t.expect(PathFinder.Find(graph, top, start, { AllowClimb = false })).never.toBeNil()
			-- The navigator hands the climb to the brain at the base of the wall.
			local nav = Navigator.new()
			Navigator.SetGraph(nav, graph)
			local baseNode, topNode = 0, 0
			for index = 2, #up do
				if NavGrid.EdgeKindBetween(graph, up[index - 1], up[index]) == NavGrid.Climb then
					baseNode, topNode = up[index - 1], up[index]
				end
			end
			t.expect(Navigator.RequestNodes(nav, baseNode, topNode)).toBe(true)
			Navigator.Advance(nav, 10000) -- the scheduler's A* budget in the game
			t.expect(nav.Path).toEqual({ baseNode, topNode })
			local feet = NavGrid.Position(graph, baseNode)
			local move = Navigator.Steer(nav, 1 / 30, feet, true, {}, function()
				return true
			end)
			t.expect(move).toEqual(Vector3.zero)
			t.expect(nav.Climb).never.toBeNil()
			t.expect(nav.Climb.TopY - nav.Climb.BaseY).toBeCloseTo(12, 0.01)
			t.expect((feet - nav.Climb.Point):Dot(nav.Climb.Normal) > 0).toBe(true)
			-- Without climbable faces there is no climb edge at all.
			local plain = build({ floor(), tower })
			local plainStart = NavGrid.Nearest(plain, Vector3.new(-22, 0, -10), 4.8)
			local plainTop = NavGrid.Nearest(plain, Vector3.new(-22, 12, 22), 1)
			t.expect(PathFinder.Find(plain, plainStart, plainTop)).toBeNil()
		end)

		t.it("respects grates, low gaps and rails (Chat 06B): kid nodes only, grate nodes flagged", function()
			-- A grate floor 3.6 .. 4.0 up (x -8..4, z -8..4) and a rail 1.5 .. 2 up along x = 22.
			local grate = box(Vector3.new(-2, 3.8, -2), Vector3.new(12, 0.4, 12))
			local rail = box(Vector3.new(22, 1.75, 0), Vector3.new(0.6, 0.5, 40))
			local graph = build({ floor(), grate, rail }, { GrateShapes = { [2] = true, [3] = true } })
			local onTop = NavGrid.Nearest(graph, Vector3.new(-2, 4.2, -2), 1)
			t.expect(graph.Y[onTop]).toBeCloseTo(4, 0.01)
			t.expect(graph.Grate[onTop]).toBe(true)
			-- No kid node under the grate (a 3.6-stud space is squid-only).
			for id = 1, graph.Count do
				local x, z = graph.X[id], graph.Z[id]
				if x > -8 and x < 4 and z > -8 and z < 4 then
					t.expect(graph.Y[id] > 3).toBe(true)
				end
			end
			-- Kids jump onto it.
			local up = pathBetween(graph, Vector3.new(-2, 0, -20), Vector3.new(-2, 4, -2)) :: { number }
			t.expect(up).never.toBeNil()
			-- Nobody walks through the rail: a path across it hops onto its top (a grate node) and drops
			-- off, or goes around its ends; never a walk edge through it.
			local across = pathBetween(graph, Vector3.new(18, 0, 2), Vector3.new(26, 0, 2)) :: { number }
			t.expect(across).never.toBeNil()
			for index = 2, #across do
				local a, b = across[index - 1], across[index]
				local crosses = (graph.X[a] - 22) * (graph.X[b] - 22) < 0
				local ontoRail = graph.Grate[b] == true and not graph.Grate[a]
				if crosses or ontoRail then
					t.expect(NavGrid.EdgeKindBetween(graph, a, b) ~= NavGrid.Walk).toBe(true)
				end
			end
			local railTop = NavGrid.Nearest(graph, Vector3.new(22, 2.1, 2), 0.5)
			t.expect(graph.Y[railTop]).toBeCloseTo(2, 0.01)
			t.expect(graph.Grate[railTop]).toBe(true)
		end)

		t.it("never enters the enemy's spawn zone and refuses goals inside it", function()
			local graph = build({ floor() }, { Pads = { { TeamId = 2, Top = Vector3.new(30, 0, 30) } } })
			local inZone = NavGrid.Nearest(graph, Vector3.new(30, 0, 30), 1)
			t.expect(graph.Zone[inZone]).toBe(2)
			local start = NavGrid.Nearest(graph, Vector3.new(-30, 0, -30), 1)
			t.expect(PathFinder.Find(graph, start, inZone, { BlockedZone = 2 })).toBeNil()
			t.expect(PathFinder.Find(graph, start, inZone)).never.toBeNil() -- own team may go home
			local around = pathBetween(graph, Vector3.new(10, 0, 38), Vector3.new(38, 0, 10), { BlockedZone = 2 }) :: { number }
			t.expect(around).never.toBeNil()
			for _, id in around do
				t.expect(graph.Zone[id]).toBe(0)
			end
			-- Zone nodes are never paint goals.
			for _, id in graph.FieldIds do
				t.expect(graph.Zone[id]).toBe(0)
			end
		end)

		t.it("drops nodes in kill volumes and treats them as water", function()
			local sea = { CFrame = CFrame.new(30, 0, 0), Size = Vector3.new(20, 20, 80) } -- x 20..40
			local graph = build({ floor() }, { KillVolumes = { sea } })
			for id = 1, graph.Count do
				t.expect(graph.X[id] < 20).toBe(true)
			end
			t.expect(NavGrid.IsWet(graph, 30, 0, 0, 2.4, -5.8)).toBe(true)
			t.expect(NavGrid.IsWet(graph, 0, 0, 0, 2.4, -5.8)).toBe(false)
			t.expect(NavGrid.IsWet(graph, 100, 0, 0, 2.4, -5.8)).toBe(true) -- off the map
			-- The edge guard turns away from the water.
			local turned = Navigator.EdgeGuard(graph, Vector3.new(17, 0, 0), 20, Vector3.new(1, 0, 0))
			t.expect(turned.X < 0.9).toBe(true)
		end)

		t.it("keeps only the largest connected piece valid", function()
			local floating = box(Vector3.new(0, 29, 0), Vector3.new(8, 2, 8)) -- top 30: no way up, too high to drop
			local graph = build({ floor(), floating })
			local high = NavGrid.Nearest(graph, Vector3.new(2, 30, 2), 1)
			t.expect(graph.Y[high] < 1).toBe(true) -- the island's nodes are not valid (nearest skips them)
			local invalid = 0
			for id = 1, graph.Count do
				if not graph.Valid[id] then
					invalid += 1
					t.expect(graph.Y[id]).toBeCloseTo(30, 0.01)
				end
			end
			t.expect(invalid).toBe(4)
		end)

		t.it("snaps BotNode hints to valid nodes", function()
			local lane: any = { Position = Vector3.new(9, 0.5, 9), TeamId = 0, Kind = "Lane" }
			local midAir: any = { Position = Vector3.new(0, 30, 0), TeamId = 0 }
			local graph = build({ floor() }, { Markers = { lane, midAir } })
			t.expect(#graph.Markers).toBe(1)
			t.expect(graph.Markers[1].Kind).toBe("Lane")
			t.expect(NavGrid.Position(graph, graph.Markers[1].Node)).toEqual(Vector3.new(10, 0, 10))
		end)
	end)

	t.describe("search", function()
		t.it("detours around enemy ink when the ink cost makes it cheaper", function()
			local graph = build({ floor() })
			local from, to = Vector3.new(-30, 0, 2), Vector3.new(30, 0, 2)
			local straight = pathBetween(graph, from, to) :: { number }
			local function inPatch(id: number): boolean
				return math.abs(graph.X[id]) < 10 and math.abs(graph.Z[id] - 2) < 10
			end
			local crosses = false
			for _, id in straight do
				crosses = crosses or inPatch(id)
			end
			t.expect(crosses).toBe(true)
			local inked = pathBetween(graph, from, to, {
				EdgeCost = function(_a: number, b: number, cost: number): number
					return if inPatch(b) then cost + 40 else cost
				end,
			}) :: { number }
			for _, id in inked do
				t.expect(inPatch(id)).toBe(false)
			end
			t.expect(PathFinder.Length(graph, inked) > PathFinder.Length(graph, straight)).toBe(true)
		end)

		t.it("gives the same path incrementally under a small expansion budget", function()
			local wall = box(Vector3.new(-8, 6, -2), Vector3.new(64, 12, 4))
			local graph = build({ floor(), wall })
			local start = NavGrid.Nearest(graph, Vector3.new(-30, 0, -20), 4.8)
			local goal = NavGrid.Nearest(graph, Vector3.new(-30, 0, 20), 1.2)
			local full = PathFinder.Find(graph, start, goal) :: { number }
			local search = PathFinder.new(graph, start, goal)
			local steps = 0
			while search.Status == "Running" do
				local _, used = PathFinder.Step(search, 5)
				t.expect(used <= 5).toBe(true)
				steps += 1
				t.expect(steps < 10000).toBe(true)
			end
			t.expect(search.Status).toBe("Found")
			t.expect(search.Path).toEqual(full)
			t.expect(steps > 1).toBe(true)
		end)

		t.it("fails cleanly: no path, too many iterations, invalid ends", function()
			local floating = box(Vector3.new(0, 29, 0), Vector3.new(8, 2, 8))
			local graph = build({ floor(), floating })
			local island = 0
			for id = 1, graph.Count do
				if not graph.Valid[id] then
					island = id
					break
				end
			end
			local start = NavGrid.Nearest(graph, Vector3.new(-30, 0, -30), 1)
			t.expect(PathFinder.Find(graph, start, island)).toBeNil()
			local far = NavGrid.Nearest(graph, Vector3.new(30, 0, 30), 1)
			t.expect(PathFinder.Find(graph, start, far, { MaxIterations = 3 })).toBeNil()
			t.expect(PathFinder.new(graph, 0, far).Status).toBe("Failed")
			t.expect(PathFinder.Find(graph, start, start)).toEqual({ start })
		end)

		t.it("finds the nearest valid node no higher than maxUp", function()
			local step = box(Vector3.new(-22, 2, 22), Vector3.new(12, 4, 12))
			local graph = build({ floor(), step })
			local onTop = NavGrid.Nearest(graph, Vector3.new(-22, 4.2, 22), 1)
			t.expect(graph.Y[onTop]).toBeCloseTo(4, 0.01)
			local below = NavGrid.Nearest(graph, Vector3.new(-30, 0.1, 22), 1)
			t.expect(graph.Y[below]).toBeCloseTo(0, 0.01)
			t.expect(NavGrid.Nearest(graph, Vector3.new(500, 0, 500), 1)).toBe(0)
		end)
	end)
end
