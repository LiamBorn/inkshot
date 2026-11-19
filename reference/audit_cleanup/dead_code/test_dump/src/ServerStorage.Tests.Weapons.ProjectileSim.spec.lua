--!strict
-- Server projectile specs: the fixed-step Simulator against a fake world, and the lag-compensation
-- HitHistory (Reference/INKWAVE_Weapons.md §A.5, §A.7, §A.8).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local Hurtbox = require(ReplicatedStorage.Shared.Weapons.Hurtbox)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ProjectileFolder = ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("ProjectileService")
local Simulator = (require :: any)(ProjectileFolder:WaitForChild("Simulator"))
local HitHistory = (require :: any)(ProjectileFolder:WaitForChild("HitHistory"))

local SPRITZER = WeaponData.Require("InkAK")
local PROJECTILE = assert(SPRITZER.Projectile)
local PAINT = assert(SPRITZER.Paint)
local STEP = WeaponData.Framework.SimulationStep

type Target = { CombatantId: number, Feet: Vector3, Height: number }

-- A world with a floor at y = 0 and optional wall planes x = wallX (facing -X).
local function fakeWorld(wallX: number?, targets: { Target }?, queried: { number }?)
	return {
		Raycast = function(origin: Vector3, displacement: Vector3)
			local best: any = nil
			local target = origin + displacement
			if origin.Y >= 0 and target.Y < 0 then
				local fraction = origin.Y / (origin.Y - target.Y)
				best = { Position = origin + displacement * fraction, Normal = Vector3.yAxis, Fraction = fraction }
			end
			if wallX ~= nil and origin.X <= wallX and target.X > wallX then
				local fraction = (wallX - origin.X) / (target.X - origin.X)
				if best == nil or fraction < best.Fraction then
					best = { Position = origin + displacement * fraction, Normal = -Vector3.xAxis, Fraction = fraction }
				end
			end
			return best
		end,
		GetTargets = function(_projectile: any, time: number, _center: Vector3, _reach: number)
			if queried ~= nil then
				table.insert(queried, time)
			end
			return targets or {}
		end,
	}
end

local function newProjectile(origin: Vector3, velocity: Vector3, trail: boolean?, viewDelay: number?): any
	return {
		Id = 1,
		OwnerId = 1,
		State = Ballistics.newState(origin, velocity),
		Params = PROJECTILE,
		Radius = PROJECTILE.Radius,
		SimTime = 100,
		ViewDelay = viewDelay or 0,
		HitCombatants = true,
		HitWorld = true,
		TrailEvery = if trail then PAINT.TrailEvery else nil,
		TrailCounter = if trail then -(PAINT.TrailFirst - PAINT.TrailEvery) else 0,
		Travelled = 0,
		Ignore = {},
		Alive = true,
	}
end

local function run(projectile: any, world: any): { any }
	local all = {}
	local guard = 0
	while projectile.Alive and guard < 200 do
		guard += 1
		local events = {}
		Simulator.Step(projectile, world, STEP, events)
		for _, event in events do
			table.insert(all, event)
		end
	end
	return all
end

return function(t: TestKit.Context)
	t.describe("Simulator", function()
		t.it("lands a level shot on the floor where the shared integrator says", function()
			local projectile = newProjectile(Vector3.new(0, 4, 0), Vector3.new(PROJECTILE.Speed, 0, 0))
			local events = run(projectile, fakeWorld())
			local last = events[#events]
			t.expect(last.Kind).toBe("World")
			t.expect(last.Normal).toEqual(Vector3.yAxis)
			-- where the shared integrator crosses the floor (Chat 42: the AK's own longer flight, no longer
			-- INKWAVE's 48.6)
			local state = Ballistics.newState(Vector3.new(0, 4, 0), Vector3.new(PROJECTILE.Speed, 0, 0))
			local previous = state.Position
			while state.Position.Y > 0 and state.Age < PROJECTILE.Lifetime do
				previous = state.Position
				Ballistics.Step(state, PROJECTILE)
			end
			local alpha = previous.Y / (previous.Y - state.Position.Y)
			t.expect(last.Position.X).toBeCloseTo(previous.X + (state.Position.X - previous.X) * alpha, 0.5)
			t.expect(last.Position.X).toBeGreaterThan(60) -- a level AK shot from 4 studs (was 48.6)
			t.expect(projectile.Alive).toBe(false)
		end)

		t.it("drips trail paint every TrailEvery studs, the first one TrailFirst studs out", function()
			local projectile = newProjectile(Vector3.new(0, 30, 0), Vector3.new(PROJECTILE.Speed, 0, 0), true)
			local events = run(projectile, fakeWorld())
			local drips = {}
			for _, event in events do
				if event.Kind == "Trail" then
					table.insert(drips, event.Position)
				end
			end
			t.expect(#drips).toBeGreaterThan(10)
			t.expect(drips[1].X).toBeCloseTo(PAINT.TrailFirst, 1e-4) -- straight phase: x = distance flown
			t.expect(drips[2].X - drips[1].X).toBeCloseTo(PAINT.TrailEvery, 1e-4)
		end)

		t.it("hits a body in front of a wall, but never one behind it", function()
			local wall = 20
			local inFront = { { CombatantId = 7, Feet = Vector3.new(18, 0, 0), Height = Hurtbox.GetHeight(false) } }
			-- its hurtbox surface (axis - 2.04 studs) is behind the wall plane
			local behind = { { CombatantId = 8, Feet = Vector3.new(23, 0, 0), Height = Hurtbox.GetHeight(false) } }
			local a = run(newProjectile(Vector3.new(0, 3, 0), Vector3.new(PROJECTILE.Speed, 0, 0)), fakeWorld(wall, inFront))
			t.expect(a[#a].Kind).toBe("Combatant")
			t.expect(a[#a].CombatantId).toBe(7)
			t.expect(a[#a].Position.X).toBeLessThan(18)
			local b = run(newProjectile(Vector3.new(0, 3, 0), Vector3.new(PROJECTILE.Speed, 0, 0)), fakeWorld(wall, behind))
			t.expect(b[#b].Kind).toBe("World")
			t.expect(b[#b].Position.X).toBeCloseTo(wall, 1e-4)
		end)

		t.it("samples victims at step time minus the view delay", function()
			local queried = {}
			local projectile = newProjectile(Vector3.new(0, 50, 0), Vector3.new(PROJECTILE.Speed, 0, 0), false, 0.2)
			local events = {}
			Simulator.Step(projectile, fakeWorld(nil, {}, queried), STEP, events)
			t.expect(queried[1]).toBeCloseTo(100 + STEP - 0.2, 1e-5)
		end)

		t.it("expires at the end of its lifetime", function()
			local projectile = newProjectile(Vector3.new(0, 500, 0), Vector3.new(PROJECTILE.Speed, 0, 0))
			local events = run(projectile, fakeWorld())
			t.expect(events[#events].Kind).toBe("Expired")
			t.expect(events[#events].Reason).toBe("Lifetime")
			t.expect(projectile.State.Age).toBeCloseTo(PROJECTILE.Lifetime, 1e-5)
		end)

		t.it("skips combatants it already pierced", function()
			local targets = { { CombatantId = 3, Feet = Vector3.new(10, 0, 0), Height = 5.8 } }
			local projectile = newProjectile(Vector3.new(0, 3, 0), Vector3.new(PROJECTILE.Speed, 0, 0))
			projectile.Ignore[3] = true
			local events = run(projectile, fakeWorld(nil, targets))
			for _, event in events do
				t.expect(event.Kind).never.toBe("Combatant")
			end
		end)
	end)

	t.describe("HitHistory", function()
		t.it("interpolates feet between samples and clamps outside the recorded span", function()
			local history = HitHistory.new(1)
			history:Record(1, 10.0, Vector3.new(0, 0, 0), 5.8, true)
			history:Record(1, 10.1, Vector3.new(10, 0, 0), 5.8, true)
			history:Record(1, 10.2, Vector3.new(10, 0, 10), 2.2, true)
			t.expect(history:Sample(1, 10.05).Feet).toBeCloseTo(Vector3.new(5, 0, 0), 1e-5)
			t.expect(history:Sample(1, 10.15).Feet).toBeCloseTo(Vector3.new(10, 0, 5), 1e-5)
			t.expect(history:Sample(1, 10.15).Height).toBe(5.8)
			t.expect(history:Sample(1, 9).Feet).toEqual(Vector3.zero)
			t.expect(history:Sample(1, 11).Feet).toEqual(Vector3.new(10, 0, 10))
			t.expect(history:Sample(2, 10)).toBeNil()
		end)

		t.it("keeps only the configured window (plus one older sample)", function()
			local history = HitHistory.new(0.5)
			for frame = 0, 300 do
				history:Record(4, frame / 60, Vector3.new(frame, 0, 0), 5.8, true)
			end
			-- 5 s recorded; anything older than 0.5 s clamps to the oldest kept sample
			local oldest = history:Sample(4, 0).Feet.X
			t.expect(oldest).toBeGreaterThanOrEqual(300 - 0.5 * 60 - 1)
			t.expect(oldest).toBeLessThanOrEqual(300 - 0.5 * 60)
		end)

		t.it("measures the smallest chest distance over a time window", function()
			local history = HitHistory.new(1)
			history:Record(1, 0, Vector3.new(0, 0, 0), 5.8, true)
			history:Record(1, 0.1, Vector3.new(10, 0, 0), 5.8, true)
			history:Record(1, 0.2, Vector3.new(20, 0, 0), 5.8, true)
			local chest = 4.2
			t.expect(history:MinChestDistance(1, Vector3.new(10, chest, 0), 0, 0.2, chest)).toBeCloseTo(0, 1e-5)
			t.expect(history:MinChestDistance(1, Vector3.new(0, chest, 0), 0.15, 0.2, chest)).toBeCloseTo(15, 1e-5)
		end)
	end)
end
