--!strict
--[[
	Slow frames (2026-10-12, live fix: slow devices; reference/live_fix_movement/CHANGES.md): MovementCore steps a
	frame longer than WorldConfig.MaxStepDt in equal pieces (each with the two-sub-step rule) instead of clamping it
	to one piece, so phones below 24 fps keep full speed (the clamp ran 83 % at 20 fps, 62 % at 15 fps); only a hitch
	past WorldConfig.MaxFrameDt is cut short.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local FakeWorld = require(script.Parent.FakeWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Motor = MovementTypes.Motor
type StepInput = MovementTypes.StepInput
type Environment = MovementTypes.Environment

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement

local function input(move: Vector3, jump: boolean?, squid: boolean?): StepInput
	return { Move = move, JumpPressed = jump == true, MoveSpeed = nil, Locked = false, Squid = squid == true }
end

local NO_INPUT = input(Vector3.zero)

-- A motor standing on a flat floor of `relation` ink, settled at `dt`.
local function standing(dt: number, relation: MovementTypes.InkRelation?): (Motor, Environment, FakeWorld.World)
	local world = FakeWorld.new():AddFloor(0)
	world.Relation = relation or "Neutral"
	local env = world:Environment()
	local motor = MovementCore.newMotor(Vector3.zero)
	for _ = 1, 60 do
		MovementCore.Step(motor, NO_INPUT, env, dt)
		if motor.Grounded then
			break
		end
	end
	return motor, env, world
end

-- Distance covered along +X in `seconds` from a standstill at `rate` fps (kid run, or squid swim in own ink).
local function distance(rate: number, seconds: number, squid: boolean?): number
	local dt = 1 / rate
	local motor, env = standing(dt, if squid then "Friendly" else nil)
	local start = motor.Position.X
	local forward = input(Vector3.xAxis, false, squid)
	for _ = 1, math.floor(rate * seconds + 0.5) do
		MovementCore.Step(motor, forward, env, dt)
	end
	return motor.Position.X - start
end

return function(t: TestKit.Context)
	t.describe("frames longer than MaxStepDt (2026-10-12)", function()
		t.it("runs the same distance per second at 10, 15 and 20 fps as at 60 fps", function()
			local reference = distance(60, 2)
			t.expect(reference).toBeGreaterThan(MOVEMENT.Run.TopSpeed * 2 - 2)
			for _, rate in { 10, 15, 20 } do
				t.expect(distance(rate, 2)).toBeCloseTo(reference, 0.15)
			end
		end)

		t.it("swims at full speed at 15 fps", function()
			local reference = distance(60, 2, true)
			t.expect(reference).toBeGreaterThan(MOVEMENT.Swim.TopSpeed * 1.5) -- well past the run speed: it swam
			t.expect(distance(15, 2, true)).toBeCloseTo(reference, 0.3)
		end)

		t.it("jumps the INKWAVE apex and airtime at 15 fps", function()
			local dt = 1 / 15
			local motor, env = standing(dt)
			local startY = motor.Position.Y
			local apex, time = 0, 0
			local airtime: number? = nil
			for frame = 1, 30 do
				local events = MovementCore.Step(motor, input(Vector3.zero, frame == 1), env, dt)
				time += dt
				apex = math.max(apex, motor.Position.Y - startY)
				if events.Landed then
					airtime = time
					break
				end
			end
			t.expect(apex).toBeCloseTo(5.69, 0.15)
			t.expect(airtime).toBeCloseTo(0.67, dt + 0.02)
			t.expect(motor.State).toBe(Id.KidGround)
		end)

		t.it("steps a frame in equal pieces of at most MaxStepDt, two sub-steps each (nine probe rays per sub-step)", function()
			-- 1/60: one sub-step; 1/24: one piece, two sub-steps (as before); 1/15: two pieces; a 1 s hitch: MaxFrameDt
			-- in ceil(0.2 * 24) = 5 pieces.
			local hitchPieces = math.ceil(WorldConfig.MaxFrameDt / WorldConfig.MaxStepDt - 1e-9)
			local cases = { { 1 / 60, 1 }, { 1 / 24, 2 }, { 1 / 15, 4 }, { 1, hitchPieces * 2 } }
			for _, case in cases do
				local motor, env, world = standing(1 / 60)
				world.RayCount = 0
				MovementCore.Step(motor, input(Vector3.xAxis), env, case[1])
				t.expect(world.RayCount).toBe(9 * case[2])
			end
		end)

		t.it("a 1 s hitch still simulates only MaxFrameDt (about 0.2 s)", function()
			local motor, env = standing(1 / 60)
			local forward = input(Vector3.xAxis)
			for _ = 1, 60 do
				MovementCore.Step(motor, forward, env, 1 / 60)
			end
			local start = motor.Position
			MovementCore.Step(motor, forward, env, 1)
			t.expect((motor.Position - start).Magnitude).toBeCloseTo(MOVEMENT.Run.TopSpeed * WorldConfig.MaxFrameDt, 1e-3)
			t.expect(WorldConfig.MaxFrameDt).toBeCloseTo(0.2, 0.05)
		end)
	end)
end
