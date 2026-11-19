--!strict
--[[
	Squid locomotion specs (MovementCore + SquidMovement; Reference/INKWAVE_Movement.md §3.1, §3.3, §4,
	§6, §13): instant form switch, the profiles (swim 47.2, dry squid 11.6, enemy ink 7.6 for kid and
	squid) at 30/60/144 fps, INKWAVE's derived swim numbers (90 % in ~0.18 s, full in ~0.25 s, the
	swim-exit glide and the pop-out), jumps (swim 37.6 -> apex 7.1, dry 33.6, enemy ink x0.72), the
	dolphin air and — GAMEPLAY Q7 — the ink relation recomputed AFTER every move: the state always
	matches the ink at the current ground-probe hit, landing in own ink swims in that very step and a
	swim jump has left the ink in the jump step. Deterministic fake world (InkWorld).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local FakeWorld = require(script.Parent.Parent.Movement.FakeWorld)
local InkWorld = require(script.Parent.InkWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Motor = MovementTypes.Motor
type StepInput = MovementTypes.StepInput
type Environment = MovementTypes.Environment
type InkRelation = MovementTypes.InkRelation

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement
local ENEMY = PlayerConfig.EnemyInk
local RATES = { 30, 60, 144 }
local BIG_MIN = Vector3.new(-500, -1, -500)
local BIG_MAX = Vector3.new(500, 0, 500)

local function input(move: Vector3?, squid: boolean, jump: boolean?): StepInput
	return { Move = move or Vector3.zero, JumpPressed = jump == true, MoveSpeed = nil, Locked = false, Squid = squid }
end

-- A flat floor at y = 0, optionally painted everywhere with `relation`.
local function floorWorld(relation: InkRelation?): (InkWorld.InkWorld, Environment)
	local ink = InkWorld.new(FakeWorld.new():AddFloor(0))
	if relation ~= nil and relation ~= "Neutral" then
		ink:Paint(BIG_MIN, BIG_MAX, relation)
	end
	return ink, ink:Environment()
end

local function settle(motor: Motor, env: Environment, dt: number, squid: boolean)
	for _ = 1, 60 do
		MovementCore.Step(motor, input(nil, squid), env, dt)
		if motor.Grounded then
			return
		end
	end
end

local function flatSpeed(motor: Motor): number
	return Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z).Magnitude
end

-- Expected state for a grounded motor from the ink at its CURRENT ground-probe hit.
local function expectedGrounded(ink: InkWorld.InkWorld, motor: Motor): number
	local relation = ink:RelationAt(motor.GroundPosition)
	if motor.Form == "Squid" then
		return if relation == "Friendly" then Id.SquidSwimming elseif relation == "Hostile" then Id.SquidEnemyInk else Id.SquidDry
	end
	return if relation == "Hostile" then Id.KidEnemyInk else Id.KidGround
end

-- Top speed reached after running `seconds` along +X on a floor painted with `relation`.
local function topSpeed(relation: InkRelation, squid: boolean, rate: number): (number, number)
	local dt = 1 / rate
	local _, env = floorWorld(relation)
	local motor = MovementCore.newMotor(Vector3.zero)
	settle(motor, env, dt, squid)
	for _ = 1, rate * 2 do
		MovementCore.Step(motor, input(Vector3.xAxis, squid), env, dt)
	end
	return flatSpeed(motor), motor.State
end

-- Apex height of a jump from standstill in the given ink and form.
local function jumpApex(relation: InkRelation, squid: boolean, dt: number): (number, number, boolean)
	local _, env = floorWorld(relation)
	local motor = MovementCore.newMotor(Vector3.zero)
	settle(motor, env, dt, squid)
	local startY = motor.Position.Y
	local apex = 0
	local takeOff = 0
	local swimJump = false
	for frame = 1, math.floor(2 / dt) do
		local events = MovementCore.Step(motor, input(nil, squid, frame == 1), env, dt)
		if events.Jumped then
			takeOff = events.JumpVelocity
			swimJump = events.SwimJump
		end
		apex = math.max(apex, motor.Position.Y - startY)
		if frame > 2 and motor.Grounded then
			break
		end
	end
	return apex, takeOff, swimJump
end

return function(t: TestKit.Context)
	t.describe("form switch (INKWAVE §4.1: instant, same frame)", function()
		t.it("switches kid <-> squid in the step it is asked for", function()
			local dt = 1 / 60
			local _, env = floorWorld(nil)
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt, false)
			t.expect(motor.State).toBe(Id.KidGround)
			local events = MovementCore.Step(motor, input(nil, true), env, dt)
			t.expect(events.FormChanged).toBe(true)
			t.expect(events.StateChanged).toBe(true)
			t.expect(motor.Form).toBe("Squid")
			t.expect(motor.State).toBe(Id.SquidDry)
			events = MovementCore.Step(motor, input(nil, true), env, dt)
			t.expect(events.FormChanged).toBe(false)
			events = MovementCore.Step(motor, input(nil, false), env, dt)
			t.expect(events.FormChanged).toBe(true)
			t.expect(motor.Form).toBe("Kid")
			t.expect(motor.State).toBe(Id.KidGround)
		end)

		t.it("uses the new form's profile in the switching step", function()
			local dt = 1 / 60
			-- Running kid (24) dives into own ink: the swim profile accelerates in that very step.
			local _, inkEnv = floorWorld("Friendly")
			local swimmer = MovementCore.newMotor(Vector3.zero)
			settle(swimmer, inkEnv, dt, false)
			for _ = 1, 60 do
				MovementCore.Step(swimmer, input(Vector3.xAxis, false), inkEnv, dt)
			end
			t.expect(flatSpeed(swimmer)).toBeCloseTo(MOVEMENT.Run.TopSpeed, 1e-3)
			local events = MovementCore.Step(swimmer, input(Vector3.xAxis, true), inkEnv, dt)
			t.expect(events.Dived).toBe(true)
			t.expect(swimmer.State).toBe(Id.SquidSwimming)
			t.expect(flatSpeed(swimmer)).toBeGreaterThan(MOVEMENT.Run.TopSpeed + 1)
			-- Running kid turns into a dry squid: it sheds speed toward 11.6 in that step.
			local _, dryEnv = floorWorld(nil)
			local runner = MovementCore.newMotor(Vector3.zero)
			settle(runner, dryEnv, dt, false)
			for _ = 1, 60 do
				MovementCore.Step(runner, input(Vector3.xAxis, false), dryEnv, dt)
			end
			MovementCore.Step(runner, input(Vector3.xAxis, true), dryEnv, dt)
			t.expect(runner.State).toBe(Id.SquidDry)
			t.expect(flatSpeed(runner)).toBeLessThan(MOVEMENT.Run.TopSpeed - 1)
		end)

		t.it("dives and emerges with the form in own ink (Dived / Emerged)", function()
			local dt = 1 / 60
			local _, env = floorWorld("Friendly")
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt, false)
			t.expect(motor.State).toBe(Id.KidGround) -- own ink does nothing for kids
			t.expect(motor.GroundRelation).toBe("Friendly")
			local events = MovementCore.Step(motor, input(nil, true), env, dt)
			t.expect(motor.State).toBe(Id.SquidSwimming)
			t.expect(events.Dived).toBe(true)
			t.expect(events.Emerged).toBe(false)
			events = MovementCore.Step(motor, input(nil, false), env, dt)
			t.expect(motor.State).toBe(Id.KidGround)
			t.expect(events.Emerged).toBe(true)
		end)

		t.it("keeps kid form during a dodge roll", function()
			local dt = 1 / 60
			local _, env = floorWorld(nil)
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt, false)
			t.expect(MovementCore.StartRoll(motor, Vector3.xAxis, 10, 0.2)).toBe(true)
			MovementCore.Step(motor, input(nil, true), env, dt)
			t.expect(motor.Form).toBe("Kid")
			for _ = 1, 20 do
				MovementCore.Step(motor, input(nil, true), env, dt)
			end
			t.expect(motor.Roll).toBeNil()
			t.expect(motor.Form).toBe("Squid")
		end)
	end)

	t.describe("squid and enemy-ink speeds (INKWAVE §4.3, §6)", function()
		for _, rate in RATES do
			t.it(string.format("swims 47.2, dry squid 11.6, 7.6 on enemy ink for squid and kid at %d fps", rate), function()
				local swim, swimState = topSpeed("Friendly", true, rate)
				t.expect(swimState).toBe(Id.SquidSwimming)
				t.expect(swim).toBeCloseTo(MOVEMENT.Swim.TopSpeed, 1e-3)
				local dry, dryState = topSpeed("Neutral", true, rate)
				t.expect(dryState).toBe(Id.SquidDry)
				t.expect(dry).toBeCloseTo(MOVEMENT.DrySquid.TopSpeed, 1e-3)
				local squidEnemy, squidEnemyState = topSpeed("Hostile", true, rate)
				t.expect(squidEnemyState).toBe(Id.SquidEnemyInk)
				t.expect(squidEnemy).toBeCloseTo(ENEMY.SpeedCap, 1e-3)
				local kidEnemy, kidEnemyState = topSpeed("Hostile", false, rate)
				t.expect(kidEnemyState).toBe(Id.KidEnemyInk)
				t.expect(kidEnemy).toBeCloseTo(ENEMY.SpeedCap, 1e-3)
				local kidOwn, kidOwnState = topSpeed("Friendly", false, rate)
				t.expect(kidOwnState).toBe(Id.KidGround) -- own ink never speeds up a kid
				t.expect(kidOwn).toBeCloseTo(MOVEMENT.Run.TopSpeed, 1e-3)
			end)
		end

		t.it("reaches 90 % of swim speed in ~0.18 s and full speed in ~0.25 s (derived)", function()
			local dt = 1 / 144
			local _, env = floorWorld("Friendly")
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt, true)
			local time = 0
			local ninety: number? = nil
			local full: number? = nil
			while time < 1 and full == nil do
				MovementCore.Step(motor, input(Vector3.xAxis, true), env, dt)
				time += dt
				local speed = flatSpeed(motor)
				if ninety == nil and speed >= 0.9 * MOVEMENT.Swim.TopSpeed then
					ninety = time
				end
				if speed >= MOVEMENT.Swim.TopSpeed - 1e-6 then
					full = time
				end
			end
			t.expect(ninety).never.toBeNil()
			t.expect(full).never.toBeNil()
			t.expect(math.abs((ninety :: number) - 0.18)).toBeLessThan(0.02)
			t.expect(math.abs((full :: number) - 0.25)).toBeLessThan(0.03)
		end)

		t.it("glides out of own ink at swim speed down to dry speed in ~0.34 s over ~10 studs", function()
			local dt = 1 / 144
			local ink = InkWorld.new(FakeWorld.new():AddFloor(0))
			ink:Paint(Vector3.new(-500, -1, -500), Vector3.new(0, 0, 500), "Friendly")
			local env = ink:Environment()
			local motor = MovementCore.newMotor(Vector3.new(-60, 0, 0))
			settle(motor, env, dt, true)
			local exitTime: number? = nil
			local exitX = 0
			local time = 0
			while time < 3 do
				MovementCore.Step(motor, input(Vector3.xAxis, true), env, dt)
				time += dt
				if exitTime == nil and motor.State == Id.SquidDry then
					exitTime, exitX = time, motor.Position.X
				end
				if exitTime ~= nil and flatSpeed(motor) <= MOVEMENT.DrySquid.TopSpeed + 1e-6 then
					break
				end
			end
			t.expect(exitTime).never.toBeNil()
			local glide = time - (exitTime :: number)
			t.expect(glide).toBeGreaterThan(0.28)
			t.expect(glide).toBeLessThan(0.44)
			local distance = motor.Position.X - exitX
			t.expect(distance).toBeGreaterThan(8.5)
			t.expect(distance).toBeLessThan(12.5)
		end)

		t.it("pops out to a kid at swim speed and sheds to run speed in ~0.1 s", function()
			local dt = 1 / 144
			local _, env = floorWorld("Friendly")
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt, true)
			for _ = 1, 144 do
				MovementCore.Step(motor, input(Vector3.xAxis, true), env, dt)
			end
			t.expect(flatSpeed(motor)).toBeCloseTo(MOVEMENT.Swim.TopSpeed, 1e-3)
			local startX = motor.Position.X
			local time = 0
			repeat
				MovementCore.Step(motor, input(Vector3.xAxis, false), env, dt)
				time += dt
			until flatSpeed(motor) <= MOVEMENT.Run.TopSpeed + 1e-6 or time > 1
			t.expect(time).toBeGreaterThan(0.07)
			t.expect(time).toBeLessThan(0.16)
			t.expect(motor.Position.X - startX).toBeLessThan(5.5)
		end)
	end)

	t.describe("ink relation recomputed after the move (GAMEPLAY Q7)", function()
		for _, rate in RATES do
			t.it(string.format("always matches the ink at the current ground hit, squid and kid, at %d fps", rate), function()
				local dt = 1 / rate
				local ink = InkWorld.new(FakeWorld.new():AddFloor(0))
				ink:Paint(Vector3.new(-500, -1, -500), Vector3.new(5, 0, 500), "Friendly")
				ink:Paint(Vector3.new(20, -1, -500), Vector3.new(30, 0, 500), "Hostile")
				local env = ink:Environment()
				for _, squid in { true, false } do
					local motor = MovementCore.newMotor(Vector3.new(-10, 0, 0))
					settle(motor, env, dt, squid)
					local mismatches = 0
					local visited: { [number]: boolean } = {}
					for _ = 1, math.floor(3 / dt) do
						MovementCore.Step(motor, input(Vector3.xAxis, squid), env, dt)
						if motor.Grounded then
							visited[motor.State] = true
							if motor.State ~= expectedGrounded(ink, motor) then
								mismatches += 1
							end
						end
					end
					t.expect(mismatches).toBe(0)
					if squid then
						t.expect(visited[Id.SquidSwimming]).toBe(true)
						t.expect(visited[Id.SquidDry]).toBe(true)
						t.expect(visited[Id.SquidEnemyInk]).toBe(true)
					else
						t.expect(visited[Id.KidGround]).toBe(true)
						t.expect(visited[Id.KidEnemyInk]).toBe(true)
					end
				end
			end)
		end

		t.it("is swimming in the very step it lands in own ink", function()
			local dt = 1 / 60
			local ink = InkWorld.new(FakeWorld.new():AddFloor(0))
			ink:Paint(Vector3.new(2, -1, -500), Vector3.new(500, 0, 500), "Friendly")
			local env = ink:Environment()
			local motor = MovementCore.newMotor(Vector3.new(-3, 0, 0))
			MovementCore.Teleport(motor, Vector3.new(-3, 0, 0), Vector3.new(MOVEMENT.DrySquid.TopSpeed, 0, 0))
			MovementCore.Step(motor, input(Vector3.xAxis, true), env, dt) -- lands on dry ground
			t.expect(motor.State).toBe(Id.SquidDry)
			local landed = false
			local previous = motor.State
			for frame = 1, 120 do
				local events = MovementCore.Step(motor, input(Vector3.xAxis, true, frame == 1), env, dt)
				if events.Landed then
					landed = true
					t.expect(previous).toBe(Id.SquidAir)
					t.expect(motor.State).toBe(Id.SquidSwimming) -- not one step later (INKWAVE's stale flag)
					t.expect(events.Dived).toBe(true)
					break
				end
				previous = motor.State
			end
			t.expect(landed).toBe(true)
		end)

		t.it("has left the ink in the swim-jump step (refill/regen never see a stale swim)", function()
			local dt = 1 / 60
			local _, env = floorWorld("Friendly")
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt, true)
			t.expect(motor.State).toBe(Id.SquidSwimming)
			local events = MovementCore.Step(motor, input(nil, true, true), env, dt)
			t.expect(events.Jumped).toBe(true)
			t.expect(events.SwimJump).toBe(true)
			t.expect(events.JumpVelocity).toBe(MOVEMENT.SwimJumpVelocity)
			t.expect(motor.State).toBe(Id.SquidAir)
			t.expect(events.Emerged).toBe(true)
		end)
	end)

	t.describe("squid jump and dolphin air (INKWAVE §3.3, §4.4)", function()
		t.it("jumps 37.6 from own ink (apex 7.1), 33.6 dry (5.69), x0.72 on enemy ink (3.0) — squid and kid", function()
			local dt = 1 / 144
			local swimApex, swimTakeOff, swimFlag = jumpApex("Friendly", true, dt)
			t.expect(swimTakeOff).toBe(MOVEMENT.SwimJumpVelocity)
			t.expect(swimFlag).toBe(true)
			t.expect(swimApex).toBeCloseTo(7.11, 0.1)
			local dryApex, dryTakeOff, dryFlag = jumpApex("Neutral", true, dt)
			t.expect(dryTakeOff).toBe(MOVEMENT.JumpVelocity)
			t.expect(dryFlag).toBe(false)
			t.expect(dryApex).toBeCloseTo(5.69, 0.1)
			local enemyApex, enemyTakeOff = jumpApex("Hostile", true, dt)
			t.expect(enemyTakeOff).toBeCloseTo(MOVEMENT.JumpVelocity * ENEMY.JumpMultiplier, 1e-9)
			t.expect(enemyApex).toBeCloseTo(2.97, 0.1)
			local kidEnemyApex, kidEnemyTakeOff = jumpApex("Hostile", false, dt)
			t.expect(kidEnemyTakeOff).toBeCloseTo(MOVEMENT.JumpVelocity * ENEMY.JumpMultiplier, 1e-9)
			t.expect(kidEnemyApex).toBeCloseTo(2.97, 0.1)
			local kidOwnApex, kidOwnTakeOff = jumpApex("Friendly", false, dt)
			t.expect(kidOwnTakeOff).toBe(MOVEMENT.JumpVelocity) -- kids never swim-jump
			t.expect(kidOwnApex).toBeCloseTo(5.69, 0.1)
		end)

		t.it("keeps full swim speed through a swim jump and lands ~35 studs ahead", function()
			local dt = 1 / 60
			local _, env = floorWorld("Friendly")
			local motor = MovementCore.newMotor(Vector3.zero)
			settle(motor, env, dt, true)
			for _ = 1, 60 do
				MovementCore.Step(motor, input(Vector3.xAxis, true), env, dt)
			end
			local startX = motor.Position.X
			local minAirSpeed = math.huge
			local jumped = false
			for frame = 1, 120 do
				local events = MovementCore.Step(motor, input(Vector3.xAxis, true, frame == 1), env, dt)
				jumped = jumped or events.Jumped
				if motor.State == Id.SquidAir then
					minAirSpeed = math.min(minAirSpeed, flatSpeed(motor))
				end
				if jumped and frame > 2 and motor.Grounded then
					break
				end
			end
			t.expect(jumped).toBe(true)
			t.expect(motor.State).toBe(Id.SquidSwimming)
			t.expect(minAirSpeed).toBeGreaterThan(MOVEMENT.Swim.TopSpeed - 0.05)
			local distance = motor.Position.X - startX
			t.expect(distance).toBeGreaterThan(32)
			t.expect(distance).toBeLessThan(38)
		end)

		t.it("steers a slow squid in the air at the squid air rate toward at least dry speed", function()
			local dt = 1 / 60
			local _, env = floorWorld(nil)
			local motor = MovementCore.newMotor(Vector3.new(0, 20, 0))
			for _ = 1, 30 do
				MovementCore.Step(motor, input(Vector3.xAxis, true), env, dt)
			end
			t.expect(motor.State).toBe(Id.SquidAir)
			-- 0.5 s at SquidAccel from rest: min(accel * t, SquidMinTargetSpeed)
			local expected = math.min(MOVEMENT.Air.SquidAccel * 0.5, MOVEMENT.Air.SquidMinTargetSpeed)
			t.expect(flatSpeed(motor)).toBeCloseTo(expected, 0.2)
		end)
	end)
end
