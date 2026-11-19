--!strict
--[[
	Unit (Edit mode): Shared/Weapons/Subs/BombSim against fake worlds — the throw arc (INKWAVE
	derived: a level throw lands ~32 studs out and arms at ~0.62 s), bounce restitution and damping,
	arming only on floors, the fuse (explodes 0.95 s after arming, still rolling), the kill plane, the
	safety lifetime, the no-bounce "Contact" mode (Ink Tempest canisters) and the arc preview.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local BlastMath = require(ReplicatedStorage.Shared.Weapons.Subs.BlastMath)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local FakeWorld = require(script.Parent.Support.FakeWorld)

local BOMB = (SubWeaponConfig.Subs :: any).InkGrenade
local STEP = SubWeaponConfig.Framework.SimulationStep
local PARAMS = BlastMath.BombParams(BOMB)

type Run = {
	State: BombSim.State,
	Events: { { Kind: BombSim.EventKind, Step: number, Position: Vector3, Speed: number? } },
	Steps: number,
}

local function run(state: BombSim.State, params: BombSim.Params, world: BombSim.World, maxSteps: number): Run
	local log = {}
	local events: { BombSim.Event } = {}
	local steps = 0
	while state.Alive and steps < maxSteps do
		table.clear(events)
		BombSim.Step(state, params, world, STEP, events)
		steps += 1
		for _, event in events do
			table.insert(log, { Kind = event.Kind, Step = steps, Position = event.Position, Speed = event.Speed })
		end
	end
	return { State = state, Events = log, Steps = steps }
end

local function first(result: Run, kind: string): any
	for _, event in result.Events do
		if event.Kind == kind then
			return event
		end
	end
	return nil
end

return function(t: TestKit.Context)
	local floor = FakeWorld.new({ FloorY = 0 })

	t.describe("BombSim throw arc", function()
		-- (grenade limit, 2026-10-10, user request "increase the throwing range") Speed 72 (was 54): the INKWAVE-derived
		-- 31.4 / 38.7 / 39.3 studs became 47.5 / 57.5 / 64.5
		t.it("lands a level throw ~47.5 studs out, arms on that step and explodes 0.95 s later", function()
			local origin = ThrowMath.SpawnOrigin(Vector3.zero, BOMB.Throw)
			local velocity = ThrowMath.LaunchVelocity(Vector3.xAxis, BOMB.Throw)
			local result = run(BombSim.newState(origin, velocity), PARAMS, floor, 1000)
			local bounce = first(result, "Bounce")
			local armed = first(result, "Armed")
			local explode = first(result, "Explode")
			t.expect(bounce).never.toBeNil()
			t.expect(armed.Step).toBe(bounce.Step)
			t.expect(armed.Step).toBeGreaterThanOrEqual(41) -- ~0.70 s (INKWAVE derived 0.62 s at Speed 54)
			t.expect(armed.Step).toBeLessThanOrEqual(43)
			t.expect(armed.Position.X).toBeCloseTo(47.5, 0.3) -- INKWAVE derived 8.0 m at Speed 54
			t.expect(armed.Position.Y).toBeCloseTo(0.84, 1e-4) -- re-placed 0.21 m off the floor
			t.expect(explode.Step - armed.Step).toBe(56) -- 0.95 s counted from the arming step
			t.expect(explode.Position.X).toBeGreaterThan(armed.Position.X) -- it kept rolling
			t.expect(explode.Position.X).toBeCloseTo(57.5, 1.5) -- INKWAVE derived ~9.9 m at Speed 54
			t.expect(result.State.Alive).toBe(false)
		end)

		t.it("reaches ~64.5 studs at best (aim ~ +25 degrees)", function()
			local best = 0
			for degrees = 0, 45 do
				local direction = Vector3.new(math.cos(math.rad(degrees)), math.sin(math.rad(degrees)), 0)
				local result = run(
					BombSim.newState(Vector3.new(0, 5.4, 0), ThrowMath.LaunchVelocity(direction, BOMB.Throw)),
					PARAMS,
					floor,
					400
				)
				local landing = first(result, "Bounce")
				if landing ~= nil then
					best = math.max(best, landing.Position.X)
				end
			end
			t.expect(best).toBeCloseTo(64.5, 0.6) -- INKWAVE derived ~10.0 m at Speed 54
		end)
	end)

	t.describe("BombSim bounce", function()
		t.it("returns 35 % of the normal speed then damps x0.45 on floors", function()
			local state = BombSim.newState(Vector3.new(0, 0.3, 0), Vector3.new(10, -30, 0))
			local events: { BombSim.Event } = {}
			BombSim.Step(state, PARAMS, floor, STEP, events)
			t.expect(events[1].Kind).toBe("Bounce")
			local vy = -30 - 96 * STEP
			t.expect(events[1].Speed :: number).toBeCloseTo(math.abs(vy), 1e-3)
			t.expect(state.Velocity.Y).toBeCloseTo(-vy * 0.35 * 0.45, 1e-3)
			t.expect(state.Velocity.X).toBeCloseTo(10 * 0.45, 1e-3)
			t.expect(state.Armed).toBe(true)
			t.expect(state.FuseLeft).toBeCloseTo(0.95 - STEP, 1e-9)
		end)

		t.it("damps x0.6 on walls and never arms on them", function()
			local wall = FakeWorld.new({ WallX = 5 })
			local state = BombSim.newState(Vector3.new(4.5, 10, 0), Vector3.new(60, 0, 0))
			local events: { BombSim.Event } = {}
			BombSim.Step(state, PARAMS, wall, STEP, events)
			t.expect(#events).toBe(1)
			t.expect(events[1].Kind).toBe("Bounce")
			t.expect(state.Armed).toBe(false)
			t.expect(state.Velocity.X).toBeCloseTo(-60 * 0.35 * 0.6, 1e-3)
			t.expect(state.Position.X).toBeCloseTo(5 - 0.84, 1e-4)
		end)

		t.it("arms on the first floor contact only once", function()
			local state = BombSim.newState(Vector3.new(0, 3, 0), Vector3.new(0, -40, 0))
			local result = run(state, PARAMS, floor, 20)
			local armedCount = 0
			for _, event in result.Events do
				if event.Kind == "Armed" then
					armedCount += 1
				end
			end
			t.expect(armedCount).toBe(1)
		end)
	end)

	t.describe("BombSim lifetime", function()
		t.it("is lost below the kill plane without a blast", function()
			local result = run(BombSim.newState(Vector3.new(0, 0, 0), Vector3.new(0, -50, 0)), PARAMS, FakeWorld.new({}), 200)
			t.expect(first(result, "Lost")).never.toBeNil()
			t.expect(first(result, "Explode")).toBeNil()
		end)

		t.it("expires at MaxLifetime when it never arms", function()
			local params = table.clone(PARAMS)
			params.MaxLifetime = 0.5
			params.KillPlaneY = -math.huge
			local result = run(BombSim.newState(Vector3.new(0, 100, 0), Vector3.zero), params, FakeWorld.new({}), 200)
			t.expect(first(result, "Expired").Step).toBe(30)
		end)

		t.it("stops at the first contact without Bounce params (canister mode)", function()
			local params: BombSim.Params = {
				Gravity = 96,
				Bounce = nil,
				ContactOffset = 0.84,
				KillPlaneY = -13.6,
				MaxLifetime = 1.1,
			}
			local state = BombSim.newState(Vector3.new(0, 5.8, 0), ThrowMath.LaunchVelocity(Vector3.xAxis, (SubWeaponConfig.Subs :: any).InkGrenade.Throw))
			local result = run(state, params, floor, 200)
			local contact = first(result, "Contact")
			t.expect(contact).never.toBeNil()
			t.expect(contact.Position.Y).toBeCloseTo(0.84, 1e-4)
			t.expect(state.Alive).toBe(false)
			t.expect(#result.Events).toBe(1)
		end)

		t.it("Advance runs whole steps only", function()
			local state = BombSim.newState(Vector3.new(0, 1000, 0), Vector3.zero)
			t.expect(BombSim.Advance(state, PARAMS, FakeWorld.new({}), 0.1, STEP)).toBe(6)
			t.expect(state.Age).toBeCloseTo(0.1, 1e-9)
		end)
	end)

	t.describe("BombSim arc preview", function()
		t.it("ends at the same landing point as the simulated bomb", function()
			local origin = Vector3.new(0, 5.4, 0)
			local velocity = ThrowMath.LaunchVelocity(Vector3.new(0.9, 0.2, 0.3).Unit, BOMB.Throw)
			local points, landing = BombSim.PredictArc(origin, velocity, BOMB.Gravity, floor, STEP, 44, 2)
			t.expect(landing).never.toBeNil()
			local result = run(BombSim.newState(origin, velocity), PARAMS, floor, 400)
			local bounce = first(result, "Bounce")
			local landed = (landing :: BombSim.Landing).Position
			-- The preview ends on the raw hit point; the bomb is re-placed 0.84 off it.
			t.expect((landed - (bounce.Position - Vector3.new(0, 0.84, 0))).Magnitude).toBeLessThan(1e-3)
			t.expect(points[1]).toEqual(origin)
			t.expect(points[#points]).toEqual(landed)
			t.expect(#points).toBeLessThanOrEqual(44)
		end)

		t.it("returns no landing when nothing is hit within the preview", function()
			local points, landing = BombSim.PredictArc(Vector3.new(0, 500, 0), Vector3.new(10, 0, 0), 96, FakeWorld.new({}), STEP, 10, 2)
			t.expect(landing).toBeNil()
			t.expect(#points).toBe(10)
		end)
	end)
end
