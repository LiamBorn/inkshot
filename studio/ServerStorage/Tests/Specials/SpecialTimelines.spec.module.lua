--!strict
--[[
	Unit (Edit mode): the special timelines — TidalSlamSim on a flat floor (Rise 0.55 s -> Hang 0.25 s
	-> Fall -> Impact at ~0.92 s, apex ~11.7 studs; steering; a ceiling stops the rise; the fall
	timeout; the blast table and paint pattern) and InkTempestSim (the canister's contact / mid-air
	cloud, cloud height, drift, rain window, visual scale, the column, uniform rain, damage per tick
	and time to splat, the throw lock's decaying speed).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local InkTempestSim = require(ReplicatedStorage.Shared.Weapons.Specials.InkTempestSim)
local TidalSlamSim = require(ReplicatedStorage.Shared.Weapons.Specials.TidalSlamSim)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeWorld = require(script.Parent.Parent.Bombs.Support.FakeWorld)

local SLAM = (SpecialConfig.Specials :: any).TidalSlam
local STORM = (SpecialConfig.Specials :: any).InkTempest
local STEP = SpecialConfig.Framework.SimulationStep

-- A flat floor at y = floorY (nil = none) and an optional ceiling.
local function flatMover(floorY: number?, ceilingY: number?): TidalSlamSim.Mover
	return function(feet: Vector3, displacement: Vector3): TidalSlamSim.MoveResult
		local target = feet + displacement
		local blockedUp = false
		if ceilingY ~= nil and target.Y > ceilingY then
			target = Vector3.new(target.X, ceilingY, target.Z)
			blockedUp = true
		end
		local grounded = false
		if floorY ~= nil and displacement.Y <= 0 and target.Y <= floorY then
			target = Vector3.new(target.X, floorY, target.Z)
			grounded = true
		end
		return { Feet = target, Grounded = grounded, BlockedUp = blockedUp, BlockedNormal = if blockedUp then -Vector3.yAxis else nil }
	end
end

type SlamRun = { State: TidalSlamSim.State, Steps: { [string]: number }, Apex: number, Total: number }

local function runSlam(start: Vector3, velocity: Vector3, steer: Vector3, mover: TidalSlamSim.Mover): SlamRun
	local state = TidalSlamSim.new(start, velocity, SLAM)
	local events: { string } = {}
	local at: { [string]: number } = {}
	local apex = start.Y
	local steps = 0
	while steps < 600 do
		table.clear(events)
		local running = TidalSlamSim.Step(state, SLAM, steer, mover, STEP, events)
		steps += 1
		apex = math.max(apex, state.Feet.Y)
		for _, name in events do
			at[name] = steps
		end
		if not running then
			break
		end
	end
	return { State = state, Steps = at, Apex = apex - start.Y, Total = steps }
end

return function(t: TestKit.Context)
	t.describe("TidalSlamSim", function()
		t.it("rises 0.55 s, hangs 0.25 s, falls and impacts at ~0.92 s on flat ground", function()
			local result = runSlam(Vector3.zero, Vector3.zero, Vector3.zero, flatMover(0))
			t.expect(result.Steps.Hang).toBeGreaterThanOrEqual(33)
			t.expect(result.Steps.Hang).toBeLessThanOrEqual(34)
			t.expect(result.Steps.Fall - result.Steps.Hang).toBeGreaterThanOrEqual(15)
			t.expect(result.Steps.Fall - result.Steps.Hang).toBeLessThanOrEqual(16)
			t.expect(result.Steps.Impact).toBe(result.Total)
			t.expect(result.Total * STEP).toBeCloseTo(0.917, 0.04) -- INKWAVE derived ~0.89 s
			t.expect(result.Apex).toBeCloseTo(11.7, 0.2) -- INKWAVE derived 2.94 m
			t.expect(result.State.Phase).toBe("Done")
			t.expect(result.State.Grounded).toBe(true)
			t.expect(result.State.ImpactPosition).toEqual(Vector3.zero)
		end)

		t.it("keeps 30 % of the run speed and steers at up to 10 studs/s during the rise only", function()
			local still = runSlam(Vector3.zero, Vector3.zero, Vector3.zero, flatMover(0))
			local running = runSlam(Vector3.zero, Vector3.new(24, 0, 0), Vector3.zero, flatMover(0))
			local inherited = (running.State.Feet - still.State.Feet).X
			t.expect(inherited).toBeGreaterThan(0)
			t.expect(inherited).toBeLessThan(24 * 0.3 * 0.55 + 0.01)
			local steered = runSlam(Vector3.zero, Vector3.zero, Vector3.new(0, 0, 5), flatMover(0))
			t.expect(steered.State.Feet.Z).toBeCloseTo(3.97, 0.15) -- clamped to magnitude 1 -> 10 studs/s
			t.expect(steered.State.Feet.X).toBeCloseTo(0, 1e-6)
		end)

		t.it("stops rising under a ceiling and still slams", function()
			local result = runSlam(Vector3.zero, Vector3.zero, Vector3.zero, flatMover(0, 4))
			t.expect(result.Apex).toBeLessThanOrEqual(4 + 1e-6)
			t.expect(result.Steps.Impact).never.toBeNil()
		end)

		t.it("impacts after the 1.2 s fall timeout over a void", function()
			local result = runSlam(Vector3.new(0, 100, 0), Vector3.zero, Vector3.zero, flatMover(nil))
			local fallSteps = result.Steps.Impact - result.Steps.Fall
			t.expect(fallSteps).toBeGreaterThanOrEqual(72)
			t.expect(fallSteps).toBeLessThanOrEqual(74)
			t.expect(result.State.Grounded).toBe(false)
		end)

		-- (2026-11-03, weapon balance: BalanceConfig) 220 inside 8 studs, 140 -> 60 out to 16 (was 360 / 12.8, 185 -> 110 / 20.8)
		t.it("deals DamageMax inside KillRadius, then the OuterScale ring down to DamageMin at Radius, nothing beyond", function()
			local blast = SLAM.Blast
			local kill, radius = blast.KillRadius, blast.Radius
			local edge = blast.DamageMin + (blast.DamageMax - blast.DamageMin) * blast.OuterScale
			t.expect(TidalSlamSim.Damage(0, blast)).toBe(blast.DamageMax)
			t.expect(TidalSlamSim.Damage(kill - 0.01, blast)).toBe(blast.DamageMax)
			t.expect(TidalSlamSim.Damage(kill, blast) :: number).toBeCloseTo(edge, 1e-6)
			t.expect(TidalSlamSim.Damage((kill + radius) / 2, blast) :: number).toBeCloseTo((edge + blast.DamageMin) / 2, 1e-6)
			t.expect(TidalSlamSim.Damage(radius, blast) :: number).toBeCloseTo(blast.DamageMin, 1e-6)
			t.expect(TidalSlamSim.Damage(radius + 0.01, blast)).toBeNil()
			t.expect(blast.DamageMax).toBeGreaterThanOrEqual(200) -- the kill radius still splats (200 HP)
		end)

		t.it("paints a 15-stud centre splat and a ring of 9", function()
			local splats = TidalSlamSim.PaintPattern(Vector3.new(5, 0, 5), SLAM, Random.new(9))
			t.expect(#splats).toBe(10)
			t.expect(splats[1].Radius).toBeCloseTo(14.976, 1e-9)
			for index = 2, 10 do
				local offset = splats[index].Position - Vector3.new(5, 0, 5)
				local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
				t.expect(distance).toBeGreaterThanOrEqual(SLAM.Blast.Radius * 0.55 - 1e-3) -- (2026-11-03) the ring follows the blast radius
				t.expect(distance).toBeLessThanOrEqual(SLAM.Blast.Radius * 0.85 + 1e-3)
				t.expect(splats[index].Radius).toBeGreaterThanOrEqual(4.4)
				t.expect(splats[index].Radius).toBeLessThanOrEqual(6.8)
			end
		end)
	end)

	t.describe("InkTempestSim", function()
		local floor = FakeWorld.new({ FloorY = 0 })

		t.it("forms the cloud where a level-thrown canister first touches the ground (~40.6 studs)", function()
			local params = InkTempestSim.CanisterParams(STORM)
			local origin = ThrowMath.SpawnOrigin(Vector3.zero, STORM.Throw)
			local state = BombSim.newState(origin, ThrowMath.LaunchVelocity(Vector3.xAxis, STORM.Throw))
			local events: { BombSim.Event } = {}
			local steps = 0
			while state.Alive and steps < 200 do
				BombSim.Step(state, params, floor, STEP, events)
				steps += 1
			end
			t.expect(events[1].Kind).toBe("Contact")
			t.expect(steps).toBe(40)
			t.expect(events[1].Position.X).toBeCloseTo(40.6, 0.3) -- INKWAVE derived ~10.2 m
			local center = InkTempestSim.CloudCenter(events[1].Position, 0, STORM)
			t.expect(center.Y).toBeCloseTo(18.4, 1e-6)
		end)

		t.it("forms the cloud mid-air at 1.1 s when nothing is hit", function()
			local params = InkTempestSim.CanisterParams(STORM)
			local state = BombSim.newState(Vector3.new(0, 500, 0), Vector3.new(64, 20, 0))
			local events: { BombSim.Event } = {}
			local steps = 0
			while state.Alive and steps < 200 do
				BombSim.Step(state, params, FakeWorld.new({}), STEP, events)
				steps += 1
			end
			t.expect(events[1].Kind).toBe("Expired")
			t.expect(steps).toBe(66)
			local center = InkTempestSim.CloudCenter(events[1].Position, nil, STORM)
			t.expect(center.Y).toBeCloseTo(events[1].Position.Y + 18.4, 1e-4)
		end)

		t.it("drifts 4.4 studs/s along the throw, rains until 6.2 s and ends at 6.5 s", function()
			local direction = InkTempestSim.DriftDirection(Vector3.new(30, 12, 40))
			t.expect(direction.Magnitude).toBeCloseTo(1, 1e-6)
			t.expect(direction.Y).toBe(0)
			local start = Vector3.new(0, 20, 0)
			local later = InkTempestSim.CloudPosition(start, direction, 2, STORM)
			t.expect((later - start).Magnitude).toBeCloseTo(8.8, 1e-4)
			t.expect(InkTempestSim.DriftDirection(Vector3.new(0, 5, 0))).toEqual(Vector3.zero)
			t.expect(InkTempestSim.IsRaining(0, STORM)).toBe(true)
			t.expect(InkTempestSim.IsRaining(6.19, STORM)).toBe(true)
			t.expect(InkTempestSim.IsRaining(6.2, STORM)).toBe(false)
			t.expect(InkTempestSim.IsOver(6.49, STORM)).toBe(false)
			t.expect(InkTempestSim.IsOver(6.5, STORM)).toBe(true)
		end)

		t.it("grows over 0.5 s and fades over the last 0.6 s (visual only)", function()
			t.expect(InkTempestSim.VisualScale(0, STORM)).toBeCloseTo(0.3, 1e-6)
			t.expect(InkTempestSim.VisualScale(3, STORM)).toBeCloseTo(1, 1e-6)
			t.expect(InkTempestSim.VisualScale(6.5, STORM)).toBeCloseTo(0.2, 1e-6)
		end)

		t.it("hits feet inside the 13.6-stud column below the cloud only", function()
			local cloud = Vector3.new(0, 20, 0)
			t.expect(InkTempestSim.InColumn(cloud, Vector3.new(13.5, 0, 0), STORM)).toBe(true)
			t.expect(InkTempestSim.InColumn(cloud, Vector3.new(10, 0, 10), STORM)).toBe(false)
			t.expect(InkTempestSim.InColumn(cloud, Vector3.new(0, 21, 0), STORM)).toBe(false)
			local from, to = InkTempestSim.LosPoints(cloud, Vector3.new(3, 1, 4), STORM)
			t.expect((from - Vector3.new(3, 5.8, 4)).Magnitude).toBeLessThan(1e-4)
			t.expect((to - Vector3.new(3, 17.6, 4)).Magnitude).toBeLessThan(1e-4)
		end)

		t.it("spreads rain uniformly over the disc", function()
			local rng = Random.new(5)
			local sum = 0
			for _ = 1, 2000 do
				local offset = InkTempestSim.RainOffset(rng, STORM)
				t.expect(offset.Magnitude).toBeLessThanOrEqual(13.6 + 1e-4)
				sum += offset.Magnitude
				local radius = InkTempestSim.RainRadius(rng, STORM)
				t.expect(radius >= 1.8 and radius <= 3.2).toBe(true)
			end
			t.expect(sum / 2000).toBeCloseTo(13.6 * 2 / 3, 0.3) -- mean distance of a uniform disc
		end)

		t.it("deals PerSecond x TickInterval per tick: 200 HP in at most 30 ticks (3.0 s)", function()
			-- wave H (Chat 32): 6.8 a tick for 200 HP; (2026-11-03, weapon balance) 76 a second = 7.6 a tick, 27 ticks
			local perTick = InkTempestSim.DamagePerTick(STORM)
			t.expect(perTick).toBeCloseTo(STORM.Damage.PerSecond * STORM.Damage.TickInterval, 1e-9)
			t.expect(math.ceil(200 / perTick)).toBeLessThanOrEqual(30)
		end)

		t.it("decays the thrower's horizontal speed x e^(-6 dt) during the 0.35 s lock", function()
			local velocity = Vector3.new(24, 0, 0)
			for _ = 1, 21 do
				velocity = InkTempestSim.ThrowLockVelocity(velocity, STEP, STORM, 100, true)
			end
			t.expect(velocity.X).toBeCloseTo(24 * math.exp(-6 * 0.35), 1e-3)
			t.expect(velocity.Y).toBe(0)
			local airborne = InkTempestSim.ThrowLockVelocity(Vector3.new(0, 10, 0), STEP, STORM, 100, false)
			t.expect(airborne.Y).toBeCloseTo(10 - 100 * STEP, 1e-6)
		end)
	end)
end
