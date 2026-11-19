--!strict
--[[
	MovementCore specs: INKWAVE derived handling numbers (Reference/INKWAVE_Movement.md §3.1, §3.3)
	at 30, 60 and 144 fps, plus jump buffer, coyote time, hard landing, gravity bands, terminal
	velocity, steps, slopes, ledges, enemy ink, weapon speed, rolls, impulses and determinism.
	Reference values (studs = 4 x metres): apex 1.42 m = 5.69 studs in 0.35 s, airtime 0.67 s,
	touchdown 9.2 m/s = 36.8 studs/s; 0 -> 6 m/s in 0.13 s (90 % in 0.10 s); stop from 6 m/s in
	0.13 s over 0.32 m = 1.28 studs; 90-degree turn at full speed 0.10 s.
	Tolerances allow the documented "about one frame" of discretisation.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local GroundModel = require(ReplicatedStorage.Shared.Movement.GroundModel)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local FakeWorld = require(script.Parent.FakeWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Motor = MovementTypes.Motor
type StepInput = MovementTypes.StepInput
type Environment = MovementTypes.Environment

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement
local RATES = { 30, 60, 144 }

local function makeInput(move: Vector3?, jump: boolean?, moveSpeed: number?, locked: boolean?): StepInput
	return { Move = move or Vector3.zero, JumpPressed = jump == true, MoveSpeed = moveSpeed, Locked = locked == true }
end

local NO_INPUT = makeInput()
local FORWARD = makeInput(Vector3.xAxis)

local function flatWorld(): (FakeWorld.World, Environment)
	local world = FakeWorld.new():AddFloor(0)
	return world, world:Environment()
end

local function settle(motor: Motor, env: Environment, dt: number)
	for _ = 1, 60 do
		MovementCore.Step(motor, NO_INPUT, env, dt)
		if motor.Grounded then
			return
		end
	end
end

local function flatSpeed(motor: Motor): number
	return Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z).Magnitude
end

-- One simulation frame tolerance for times (plus a small margin).
local function frameTolerance(dt: number): number
	return dt + 0.01
end

return function(t: TestKit.Context)
	t.describe("jump (INKWAVE §3.3 derived numbers)", function()
		for _, rate in RATES do
			t.it(string.format("reaches a 5.69-stud apex in 0.35 s and lands after 0.67 s at %d fps", rate), function()
				local dt = 1 / rate
				local _, env = flatWorld()
				local motor = MovementCore.newMotor(Vector3.zero)
				settle(motor, env, dt)
				t.expect(motor.Grounded).toBe(true)
				t.expect(motor.State).toBe(Id.KidGround)

				local startY = motor.Position.Y
				local time, apex = 0, 0
				local apexTime: number? = nil
				local airtime: number? = nil
				local landSpeed = 0
				local jumped = false
				for frame = 1, rate * 2 do
					local events = MovementCore.Step(motor, makeInput(nil, frame == 1), env, dt)
					time += dt
					if events.Jumped then
						jumped = true
						t.expect(events.JumpVelocity).toBeCloseTo(MOVEMENT.JumpVelocity, 1e-4)
						t.expect(motor.State).toBe(Id.KidAir)
					end
					apex = math.max(apex, motor.Position.Y - startY)
					if apexTime == nil and jumped and motor.Velocity.Y <= 0 then
						apexTime = time
					end
					if events.Landed then
						airtime = time
						landSpeed = events.LandSpeed
						break
					end
				end
				t.expect(jumped).toBe(true)
				t.expect(apex).toBeCloseTo(5.69, 0.15)
				t.expect(apexTime).toBeCloseTo(0.35, frameTolerance(dt))
				t.expect(airtime).toBeCloseTo(0.67, frameTolerance(dt) + 0.01)
				local substep = if dt > WorldConfig.SubstepThreshold then dt / 2 else dt
				t.expect(landSpeed).toBeCloseTo(36.8, 120 * substep + 0.5)
				t.expect(motor.State).toBe(Id.KidGround)
			end)
		end

		t.it("applies x1.2 gravity when falling, x0.82 in the apex band, and both together", function()
			local env = FakeWorld.new():Environment()
			local dt = 1 / 60
			local cases = {
				{ vy = 20, gravity = 100 },
				{ vy = -20, gravity = 120 },
				{ vy = 3, gravity = 82 },
				{ vy = -3, gravity = 98.4 },
			}
			for _, case in cases do
				local motor = MovementCore.newMotor(Vector3.new(0, 500, 0))
				motor.Velocity = Vector3.new(0, case.vy, 0)
				MovementCore.Step(motor, NO_INPUT, env, dt)
				t.expect(motor.Velocity.Y).toBeCloseTo(case.vy - case.gravity * dt, 1e-4)
			end
		end)

		t.it("clamps the fall at the terminal velocity", function()
			local env = FakeWorld.new():Environment()
			local motor = MovementCore.newMotor(Vector3.new(0, 10000, 0))
			for _ = 1, 60 * 4 do
				MovementCore.Step(motor, NO_INPUT, env, 1 / 60)
			end
			t.expect(motor.Velocity.Y).toBe(-MOVEMENT.TerminalVelocity)
		end)
	end)

	t.describe("ground handling (INKWAVE §3.1 derived numbers)", function()
		for _, rate in RATES do
			-- (2026-11-05) the run top speed is 26.4 (24 before; the acceleration scaled with it, so the times hold)
			t.it(string.format("accelerates 0 -> the run top speed in 0.13 s (90 %% in 0.10 s) at %d fps", rate), function()
				local dt = 1 / rate
				local _, env = flatWorld()
				local motor = MovementCore.newMotor(Vector3.zero)
				settle(motor, env, dt)
				local time = 0
				local t90: number? = nil
				local tTop: number? = nil
				for _ = 1, rate do
					MovementCore.Step(motor, FORWARD, env, dt)
					time += dt
					local speed = flatSpeed(motor)
					if t90 == nil and speed >= 0.9 * MOVEMENT.Run.TopSpeed then
						t90 = time
					end
					if tTop == nil and speed >= MOVEMENT.Run.TopSpeed - 1e-6 then
						tTop = time
					end
				end
				t.expect(t90).toBeCloseTo(0.10, frameTolerance(dt))
				t.expect(tTop).toBeCloseTo(0.13, frameTolerance(dt))
				t.expect(flatSpeed(motor)).toBeCloseTo(MOVEMENT.Run.TopSpeed, 1e-4)
			end)

			t.it(string.format("stops from 24 in 0.13 s over 1.28 studs at %d fps", rate), function()
				local dt = 1 / rate
				local _, env = flatWorld()
				local motor = MovementCore.newMotor(Vector3.zero)
				settle(motor, env, dt)
				motor.Velocity = Vector3.new(24, 0, 0)
				local startX = motor.Position.X
				local time = 0
				for _ = 1, rate do
					MovementCore.Step(motor, NO_INPUT, env, dt)
					time += dt
					if flatSpeed(motor) == 0 then
						break
					end
				end
				t.expect(flatSpeed(motor)).toBe(0)
				t.expect(time).toBeCloseTo(0.13, frameTolerance(dt))
				t.expect(motor.Position.X - startX).toBeCloseTo(1.28, 0.12)
			end)

			t.it(string.format("carves a 90-degree turn at full speed in 0.10 s at %d fps", rate), function()
				local dt = 1 / rate
				local _, env = flatWorld()
				local motor = MovementCore.newMotor(Vector3.zero)
				settle(motor, env, dt)
				motor.Velocity = Vector3.new(24, 0, 0)
				local time = 0
				local turned: number? = nil
				local minSpeed = math.huge
				for _ = 1, rate do
					MovementCore.Step(motor, makeInput(Vector3.zAxis), env, dt)
					time += dt
					minSpeed = math.min(minSpeed, flatSpeed(motor))
					if turned == nil and motor.Heading:Dot(Vector3.zAxis) >= math.cos(math.rad(1)) then
						turned = time
					end
				end
				t.expect(turned).toBeCloseTo(0.105, frameTolerance(dt))
				t.expect(minSpeed).toBeGreaterThan(23.9) -- turns carve instead of dipping
			end)
		end

		t.it("reverses through a planted brake, then accelerates the other way", function()
			local dt = 1 / 60
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt)
			motor.Velocity = Vector3.new(24, 0, 0)
			local time = 0
			local flipped: number? = nil
			local reversed: number? = nil
			for _ = 1, 60 do
				MovementCore.Step(motor, makeInput(-Vector3.xAxis), env, dt)
				time += dt
				t.expect(math.abs(motor.Velocity.Z)).toBeLessThan(1e-9) -- straight line, no hook
				if flipped == nil and motor.Velocity.X < 0 then
					flipped = time
				end
				if reversed == nil and motor.Velocity.X <= -24 + 1e-6 then
					reversed = time
				end
			end
			-- The vector brake (312 studs/s^2) flips 24 studs/s in ~0.08 s; INKWAVE's ~0.15 s is this
			-- brake phase for 48 studs/s. The rest is the normal S-curve acceleration.
			t.expect(flipped).toBeCloseTo(24 / MOVEMENT.ReverseBrake, dt + 1e-6)
			t.expect(reversed).toBeGreaterThan(0.14)
			t.expect(reversed).toBeLessThan(0.25)
		end)

		t.it("covers the same distance in one second of running at 30, 60 and 144 fps", function()
			local distances = {}
			for _, rate in RATES do
				local dt = 1 / rate
				local _, env = flatWorld()
				local motor = MovementCore.newMotor(Vector3.zero)
				settle(motor, env, dt)
				local startX = motor.Position.X
				for _ = 1, rate do
					MovementCore.Step(motor, FORWARD, env, dt)
				end
				table.insert(distances, motor.Position.X - startX)
			end
			-- Continuous model: 22.70 studs at 24 studs/s (the 0.13 s S-curve costs ~1.3 studs); (2026-11-05) it scales with the
			-- run top speed (26.4 now: ~24.97 studs)
			t.expect(distances[1]).toBeCloseTo(distances[3], 0.1)
			t.expect(distances[2]).toBeCloseTo(distances[3], 0.1)
			t.expect(distances[3]).toBeCloseTo(22.70 * MOVEMENT.Run.TopSpeed / 24, 0.15)
		end)

		t.it("follows the weapon move speed on the ground but steers at >= 18.4 in the air", function()
			local dt = 1 / 60
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt)
			for _ = 1, 60 do
				MovementCore.Step(motor, makeInput(Vector3.xAxis, false, 7.2), env, dt)
			end
			t.expect(flatSpeed(motor)).toBeCloseTo(7.2, 1e-4)
			MovementCore.Step(motor, makeInput(Vector3.xAxis, true, 7.2), env, dt)
			local peak = 0
			for _ = 1, 30 do
				MovementCore.Step(motor, makeInput(Vector3.xAxis, false, 7.2), env, dt)
				peak = math.max(peak, flatSpeed(motor))
			end
			t.expect(peak).toBeCloseTo(MOVEMENT.Air.KidMinTargetSpeed, 1e-4)
		end)

		-- Chat 28 (handoff 12 §7): a zero weapon move speed (the Dualies turret lock) plants the kid.
		t.it("plants the kid at a zero weapon move speed: brakes to 0 without NaN, then runs again", function()
			local dt = 1 / 60
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt)
			local function finite(): boolean
				local v, h = motor.Velocity, motor.Heading
				return v.X == v.X and v.Z == v.Z and h.X == h.X and h.Z == h.Z
			end
			-- Reversed input (plant-and-reverse branch), then sideways input (heading-slew branch).
			for _, move in { -Vector3.xAxis, Vector3.zAxis } do
				for _ = 1, 30 do
					MovementCore.Step(motor, FORWARD, env, dt)
				end
				t.expect(flatSpeed(motor) > 20).toBe(true)
				for _ = 1, 30 do
					MovementCore.Step(motor, makeInput(move, false, 0), env, dt)
					t.expect(finite()).toBe(true)
				end
				t.expect(flatSpeed(motor)).toBeCloseTo(0, 1e-6)
				t.expect(motor.Grounded).toBe(true)
			end
			for _ = 1, 60 do
				MovementCore.Step(motor, FORWARD, env, dt)
			end
			t.expect(flatSpeed(motor)).toBeCloseTo(MOVEMENT.Run.TopSpeed, 1e-4)
		end)

		t.it("GroundModel.StepGround treats a zero, negative or NaN top speed as planted (also on enemy ink)", function()
			local dt = 1 / 60
			for _, top in { 0, -5, 0 / 0 } do
				for _, enemyInk in { false, true } do
					local motor = MovementCore.newMotor(Vector3.zero)
					motor.Velocity = Vector3.new(0, 0, -MOVEMENT.Run.TopSpeed)
					for _ = 1, 30 do
						GroundModel.StepGround(motor, Vector3.xAxis, MOVEMENT.Run, top, enemyInk, dt)
						local v = motor.Velocity
						t.expect(v.X == v.X and v.Z == v.Z).toBe(true)
					end
					t.expect(flatSpeed(motor)).toBeCloseTo(0, 1e-6)
					-- From a standstill the planted kid stays put.
					GroundModel.StepGround(motor, Vector3.xAxis, MOVEMENT.Run, top, enemyInk, dt)
					t.expect(flatSpeed(motor)).toBe(0)
				end
			end
		end)

		t.it("keeps air momentum: decelerates at 16 without input and steers at 80", function()
			local dt = 1 / 60
			local env = FakeWorld.new():Environment()
			local motor = MovementCore.newMotor(Vector3.new(0, 1000, 0))
			motor.Velocity = Vector3.new(24, 0, 0)
			for _ = 1, 30 do
				MovementCore.Step(motor, NO_INPUT, env, dt)
			end
			t.expect(flatSpeed(motor)).toBeCloseTo(24 - MOVEMENT.Air.KidDecel * 0.5, 1e-4)
			motor.Velocity = Vector3.new(24, 0, 0)
			for _ = 1, 18 do
				MovementCore.Step(motor, makeInput(-Vector3.xAxis), env, dt)
			end
			t.expect(motor.Velocity.X).toBeCloseTo(24 - MOVEMENT.Air.KidAccel * 0.3, 1e-4)
		end)
	end)

	t.describe("jump buffer and coyote time (INKWAVE §3.4)", function()
		local function runOffLedge(pressDelay: number): boolean
			local dt = 1 / 60
			local world = FakeWorld.new():AddBox(Vector3.new(-100, -10, -50), Vector3.new(0, 0, 50))
			local env = world:Environment()
			local motor = MovementCore.newMotor(Vector3.new(-30, 0, 0))
			settle(motor, env, dt)
			local leftAt: number? = nil
			local time = 0
			for _ = 1, 120 do
				local press = leftAt ~= nil and time - leftAt >= pressDelay - 1e-9 and time - leftAt < pressDelay + dt - 1e-9
				local events = MovementCore.Step(motor, makeInput(Vector3.xAxis, press), env, dt)
				time += dt
				if events.LeftGround and leftAt == nil then
					leftAt = time
				end
				if events.Jumped then
					return true
				end
			end
			return false
		end

		t.it("still jumps 0.08 s after running off a ledge", function()
			t.expect(runOffLedge(0.08)).toBe(true)
		end)

		t.it("does not jump 0.2 s after running off a ledge", function()
			t.expect(runOffLedge(0.2)).toBe(false)
		end)

		-- Drops from 10 studs; presses jump `before` seconds ahead of the measured touchdown (nil =
		-- never). Returns the touchdown time and whether a jump fired after landing.
		local function drop(before: number?, touchdown: number?): (number, boolean)
			local dt = 1 / 60
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.new(0, 10, 0))
			local time = 0
			local landedAt = -1
			for _ = 1, 90 do
				local press = before ~= nil and touchdown ~= nil and math.abs(time - (touchdown - before)) < dt / 2
				local events = MovementCore.Step(motor, makeInput(nil, press), env, dt)
				time += dt
				if events.Landed and landedAt < 0 then
					landedAt = time
				end
				if events.Jumped then
					return landedAt, landedAt > 0
				end
			end
			return landedAt, false
		end

		t.it("fires a press made 0.1 s before touchdown on landing, but not one made 0.2 s before", function()
			local touchdown = drop(nil, nil)
			t.expect(touchdown).toBeGreaterThan(0.3)
			local _, early = drop(0.1, touchdown)
			local _, tooEarly = drop(0.2, touchdown)
			t.expect(early).toBe(true)
			t.expect(tooEarly).toBe(false)
		end)
	end)

	t.describe("landing (INKWAVE §3.5)", function()
		local function drop(height: number, suppress: boolean?): (Motor, MovementTypes.StepEvents?)
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.new(0, height, 0))
			motor.SuppressHardLanding = suppress == true
			for _ = 1, 240 do
				local events = MovementCore.Step(motor, NO_INPUT, env, 1 / 60)
				if events.Landed then
					return motor, events
				end
			end
			return motor, nil
		end

		t.it("hard-lands above 46 studs/s with weight clamp((v - 46)/24 + 0.5, 0, 1) and slows the kid", function()
			local motor, events = drop(11)
			t.expect(events).never.toBeNil()
			if events then
				t.expect(events.LandSpeed).toBeGreaterThan(MOVEMENT.HardLanding.SpeedThreshold)
				t.expect(events.HardLanded).toBe(true)
				local expected = math.clamp((events.LandSpeed - 46) / 24 + 0.5, 0, 1)
				t.expect(motor.HardLand).toBeCloseTo(expected, 1e-4)
			end
			-- The top speed right after the landing is scaled by (1 - 0.28 * weight) and recovers.
			local _, env = flatWorld()
			local weight = motor.HardLand
			MovementCore.Step(motor, FORWARD, env, 1 / 60)
			t.expect(motor.HardLand).toBeCloseTo(math.max(0, weight - (1 / 60) / 0.16), 1e-4)
			for _ = 1, 30 do
				MovementCore.Step(motor, FORWARD, env, 1 / 60)
			end
			t.expect(motor.HardLand).toBe(0)
		end)

		t.it("never hard-lands soft landings or suppressed ones (respawn drop, super jump)", function()
			local _, soft = drop(2)
			t.expect(soft and soft.HardLanded).toBe(false)
			local motor, suppressed = drop(20, true)
			t.expect(suppressed and suppressed.LandSpeed or 0).toBeGreaterThan(46)
			t.expect(suppressed and suppressed.HardLanded).toBe(false)
			t.expect(motor.HardLand).toBe(0)
			t.expect(motor.SuppressHardLanding).toBe(false) -- one landing only
		end)
	end)

	t.describe("character controller geometry (INKWAVE §3.6)", function()
		t.it("steps up a 1-stud step without leaving the ground and smooths it visually", function()
			local dt = 1 / 60
			local world = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(5, -1, -50), Vector3.new(100, 1, 50))
			local env = world:Environment()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt)
			local minSmooth = 0
			for _ = 1, 30 do
				local events = MovementCore.Step(motor, FORWARD, env, dt)
				t.expect(events.LeftGround).toBe(false)
				minSmooth = math.min(minSmooth, motor.SmoothY)
			end
			t.expect(motor.Position.Y).toBeCloseTo(1, 1e-4)
			t.expect(minSmooth).toBeLessThan(-0.5)
			for _ = 1, 60 do
				MovementCore.Step(motor, NO_INPUT, env, dt)
			end
			t.expect(math.abs(motor.SmoothY)).toBeLessThan(0.01)
		end)

		t.it("does not climb a step taller than the step-up height", function()
			local dt = 1 / 60
			local world = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(5, -1, -50), Vector3.new(100, 2, 50))
			local env = world:Environment()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt)
			for _ = 1, 20 do
				MovementCore.Step(motor, FORWARD, env, dt)
			end
			t.expect(motor.Position.X).toBeGreaterThan(5)
			t.expect(motor.Position.Y).toBeCloseTo(0, 1e-4)
		end)

		t.it("sticks down a 1-stud step but leaves the ground over a 3-stud drop", function()
			local dt = 1 / 60
			for _, drop in { 1, 3 } do
				local world = FakeWorld.new():AddFloor(-drop):AddBox(Vector3.new(-100, -10, -50), Vector3.new(0, 0, 50))
				local env = world:Environment()
				local motor = MovementCore.newMotor(Vector3.new(-10, 0, 0))
				settle(motor, env, dt)
				local left, landed = false, false
				for _ = 1, 60 do
					local events = MovementCore.Step(motor, FORWARD, env, dt)
					left = left or events.LeftGround
					landed = landed or events.Landed
				end
				t.expect(motor.Position.Y).toBeCloseTo(-drop, 1e-4)
				t.expect(left).toBe(drop > PlayerConfig.Body.StepDown)
				t.expect(landed).toBe(drop > PlayerConfig.Body.StepDown)
			end
		end)

		t.it("walks up a 30-degree slope following the ground plane", function()
			local dt = 1 / 60
			local world = FakeWorld.new()
				:AddBox(Vector3.new(-100, -10, -50), Vector3.new(0, 0, 50))
				:AddSlopeX(0, 60, -50, 50, 0, 30)
			local env = world:Environment()
			local motor = MovementCore.newMotor(Vector3.new(-5, 0, 0))
			settle(motor, env, dt)
			local rose = false
			for _ = 1, 45 do
				local events = MovementCore.Step(motor, FORWARD, env, dt)
				t.expect(events.LeftGround).toBe(false)
				if motor.Position.X > 2 and motor.Velocity.Y > 0 then
					rose = true
				end
			end
			t.expect(rose).toBe(true)
			t.expect(motor.Grounded).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(motor.Position.X * math.tan(math.rad(30)), 0.05)
		end)

		t.it("never stands on a 50-degree slope (steeper than the walkable limit)", function()
			local world = FakeWorld.new():AddSlopeX(0, 60, -50, 50, 0, 50)
			local env = world:Environment()
			local motor = MovementCore.newMotor(Vector3.new(2, 2 * math.tan(math.rad(50)), 0))
			for _ = 1, 10 do
				MovementCore.Step(motor, NO_INPUT, env, 1 / 60)
				t.expect(motor.Grounded).toBe(false)
			end
		end)

		t.it("stands up onto a surface resting against the collider bottom (ledge assist reach)", function()
			-- The Roblox solver can hold the ball collider on a surface KidBodyLift above the feet
			-- (spawn pads, teleports); the landing probe must catch it and put the feet on top.
			local lift = PlayerConfig.Body.KidBodyLift
			local world = FakeWorld.new():AddBox(Vector3.new(-10, -10, -10), Vector3.new(10, lift, 10))
			local env = world:Environment()
			local motor = MovementCore.newMotor(Vector3.zero)
			local events = MovementCore.Step(motor, NO_INPUT, env, 1 / 60)
			t.expect(events.Landed).toBe(true)
			t.expect(motor.Grounded).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(lift, 1e-4)
			t.expect(motor.SmoothY).toBeLessThan(-1) -- the pop is smoothed visually
		end)

		t.it("keeps the feet on a ledge until the whole footprint is off it", function()
			local world = FakeWorld.new():AddBox(Vector3.new(-100, -10, -50), Vector3.new(0, 0, 50))
			local env = world:Environment()
			local onEdge = MovementCore.newMotor(Vector3.new(0.5, 0, 0))
			settle(onEdge, env, 1 / 60)
			t.expect(onEdge.Grounded).toBe(true)
			local offEdge = MovementCore.newMotor(Vector3.new(PlayerConfig.Body.FootProbeRadius + 0.2, 0, 0))
			settle(offEdge, env, 1 / 60)
			t.expect(offEdge.Grounded).toBe(false)
		end)
	end)

	t.describe("states and inputs", function()
		t.it("classifies kid ground/air and reports state changes", function()
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.new(0, 3, 0))
			t.expect(motor.State).toBe(Id.KidAir)
			local changed = false
			for _ = 1, 60 do
				local events = MovementCore.Step(motor, NO_INPUT, env, 1 / 60)
				if events.StateChanged then
					changed = true
					t.expect(events.PreviousState).toBe(Id.KidAir)
				end
			end
			t.expect(changed).toBe(true)
			t.expect(motor.State).toBe(Id.KidGround)
		end)

		t.it("caps speed and jump on enemy ink (KidEnemyInk)", function()
			local world, env = flatWorld()
			world.Relation = "Hostile"
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, 1 / 60)
			t.expect(motor.State).toBe(Id.KidEnemyInk)
			for _ = 1, 60 do
				MovementCore.Step(motor, FORWARD, env, 1 / 60)
			end
			t.expect(flatSpeed(motor)).toBeCloseTo(PlayerConfig.EnemyInk.SpeedCap, 1e-4)
			local events = MovementCore.Step(motor, makeInput(Vector3.xAxis, true), env, 1 / 60)
			t.expect(events.Jumped).toBe(true)
			t.expect(events.JumpVelocity).toBeCloseTo(MOVEMENT.JumpVelocity * PlayerConfig.EnemyInk.JumpMultiplier, 1e-4)
		end)

		t.it("ignores steering and jumps while control is locked", function()
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, 1 / 60)
			local start = motor.Position
			for _ = 1, 30 do
				local events = MovementCore.Step(motor, makeInput(Vector3.xAxis, true, nil, true), env, 1 / 60)
				t.expect(events.Jumped).toBe(false)
			end
			t.expect((motor.Position - start).Magnitude).toBeLessThan(1e-9)
		end)

		t.it("launches from an upward impulse without granting coyote time", function()
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, 1 / 60)
			MovementCore.ApplyImpulse(motor, Vector3.new(0, 20, 0))
			local events = MovementCore.Step(motor, NO_INPUT, env, 1 / 60)
			t.expect(events.LeftGround).toBe(true)
			t.expect(motor.Grounded).toBe(false)
			local jump = MovementCore.Step(motor, makeInput(nil, true), env, 1 / 60)
			t.expect(jump.Jumped).toBe(false)
		end)

		t.it("rolls the configured distance with INKWAVE's (1 - u^2) profile", function()
			local dt = 1 / 60
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt)
			t.expect(MovementCore.StartRoll(motor, Vector3.new(0, 0, -1), 11.2, 0.3)).toBe(true)
			t.expect(flatSpeed(motor)).toBeCloseTo(MOVEMENT.RollPeakFactor * 11.2 / 0.3, 1e-4)
			local startZ = motor.Position.Z
			local ended = false
			for _ = 1, 30 do
				local events = MovementCore.Step(motor, NO_INPUT, env, dt)
				ended = ended or events.RollEnded
			end
			t.expect(ended).toBe(true)
			t.expect(startZ - motor.Position.Z).toBeCloseTo(11.2, 0.25)
			t.expect(MovementCore.StartRoll(motor, Vector3.yAxis, 11.2, 0.3)).toBe(false)
			t.expect(MovementCore.StartRoll(motor, Vector3.xAxis, 0 / 0, 0.3)).toBe(false)
		end)
	end)

	t.describe("robustness", function()
		-- (2026-10-12, live fix: slow devices) a huge dt is cut to MaxFrameDt and stepped in full (it was MaxStepDt)
		t.it("ignores zero, negative and NaN dt and clamps huge dt to MaxFrameDt", function()
			local _, env = flatWorld()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, 1 / 60)
			for _ = 1, 60 do
				MovementCore.Step(motor, FORWARD, env, 1 / 60)
			end
			local start = motor.Position
			for _, bad in { 0, -1, 0 / 0 } do
				MovementCore.Step(motor, FORWARD, env, bad)
				t.expect(motor.Position).toBe(start)
			end
			MovementCore.Step(motor, FORWARD, env, 5)
			t.expect((motor.Position - start).Magnitude).toBeCloseTo(MOVEMENT.Run.TopSpeed * WorldConfig.MaxFrameDt, 1e-3)
		end)

		t.it("is deterministic for identical input sequences", function()
			local world = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(10, -1, -20), Vector3.new(20, 1, 20))
			local env = world:Environment()
			local a = MovementCore.newMotor(Vector3.zero)
			local b = MovementCore.newMotor(Vector3.zero)
			local rngA, rngB = Random.new(42), Random.new(42)
			for _ = 1, 600 do
				local moveA = Vector3.new(rngA:NextNumber(-1, 1), 0, rngA:NextNumber(-1, 1))
				local moveB = Vector3.new(rngB:NextNumber(-1, 1), 0, rngB:NextNumber(-1, 1))
				local dtA = 1 / rngA:NextInteger(30, 144)
				local dtB = 1 / rngB:NextInteger(30, 144)
				MovementCore.Step(a, makeInput(moveA, rngA:NextNumber() < 0.05), env, dtA)
				MovementCore.Step(b, makeInput(moveB, rngB:NextNumber() < 0.05), env, dtB)
			end
			t.expect(a.Position == b.Position).toBe(true)
			t.expect(a.Velocity == b.Velocity).toBe(true)
			t.expect(a.State).toBe(b.State)
		end)

		t.it("casts nine rays per ground probe and stays finite under random input", function()
			local world = FakeWorld.new():AddFloor(0)
			local env = world:Environment()
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, 1 / 60)
			world.RayCount = 0
			MovementCore.Step(motor, NO_INPUT, env, 1 / 60)
			t.expect(world.RayCount).toBe(9)
			local rng = Random.new(7)
			for _ = 1, 300 do
				local move = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
				MovementCore.Step(motor, makeInput(move, rng:NextNumber() < 0.1), env, 1 / rng:NextInteger(20, 240))
				local p, v = motor.Position, motor.Velocity
				t.expect(p.X == p.X and p.Y == p.Y and p.Z == p.Z).toBe(true)
				t.expect(v.X == v.X and v.Y == v.Y and v.Z == v.Z).toBe(true)
			end
		end)
	end)
end
