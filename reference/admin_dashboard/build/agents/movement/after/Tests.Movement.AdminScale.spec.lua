--!strict
--[[
	Admin dashboard 2026-10-14 (movement helper; PLAN §5.2 N3 / N4, D3, D8): the Movement Speed and Super Jump powers
	reach the movement maths through StepInput.SpeedScale / JumpScale (Shared/Movement/AdminScale reads the Player
	attributes AdminSpeed / AdminJump), and nothing changes without them:
	  * AdminScale: nil / 1 / non-numbers are off (nil), values are clamped to 0.5-3 and 1-4;
	  * speed: kid run (and the weapon move speed), kid air steering, dry squid, swim, enemy-ink caps, wall climb and
	    side speed all x the scale; at 2x the top speed is reached in about the same time (not twice as long);
	  * jump: take-off x sqrt(JumpScale) (twice the height at 2x, the swim jump too), no hard landing after it;
	  * no change: a nil or 1 scale gives bit-identical motors; CharacterDriver hands the scales to MovementCore and
	    FlyVelocity scales the fly speeds.
	Deterministic, Edit mode (fake worlds; the driver check uses a real bot rig far from the map, nothing simulated).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local FlyConfig = require(ReplicatedStorage.Shared.Config.FlyConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local AdminScale = require(ReplicatedStorage.Shared.Movement.AdminScale)
local CharacterDriver = require(ReplicatedStorage.Shared.Movement.CharacterDriver)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local WallSwim = require(ReplicatedStorage.Shared.Movement.WallSwim)
local FakeWorld = require(script.Parent.FakeWorld)
local InkWorld = require(script.Parent.Parent.Squid.InkWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Motor = MovementTypes.Motor
type StepInput = MovementTypes.StepInput
type Environment = MovementTypes.Environment
type InkRelation = MovementTypes.InkRelation

local Id = CharacterState.Id
local MOVEMENT = PlayerConfig.Movement
local ENEMY = PlayerConfig.EnemyInk
local WALL = PlayerConfig.WallSwim
local DT = 1 / 60
local BIG_MIN = Vector3.new(-5000, -1, -5000)
local BIG_MAX = Vector3.new(5000, 0, 5000)

local function input(move: Vector3?, squid: boolean?, jump: boolean?, speed: number?, jumpScale: number?, moveSpeed: number?): StepInput
	return {
		Move = move or Vector3.zero,
		JumpPressed = jump == true,
		MoveSpeed = moveSpeed,
		Locked = false,
		Squid = squid == true,
		SpeedScale = speed,
		JumpScale = jumpScale,
	}
end

-- A flat floor at y = 0, painted everywhere with `relation` (nil = dry).
local function floorWorld(relation: InkRelation?): Environment
	local ink = InkWorld.new(FakeWorld.new():AddFloor(0))
	if relation ~= nil and relation ~= "Neutral" then
		ink:Paint(BIG_MIN, BIG_MAX, relation)
	end
	return ink:Environment()
end

local function settled(env: Environment, squid: boolean?): Motor
	local motor = MovementCore.newMotor(Vector3.zero)
	for _ = 1, 60 do
		MovementCore.Step(motor, input(nil, squid), env, DT)
		if motor.Grounded then
			break
		end
	end
	return motor
end

local function flatSpeed(motor: Motor): number
	return Vector3.new(motor.Velocity.X, 0, motor.Velocity.Z).Magnitude
end

-- Runs along +X for `seconds`; returns the flat speed and the first time it reached 90 % of `top` (or nil).
local function run(env: Environment, squid: boolean?, speed: number?, seconds: number, top: number?, moveSpeed: number?): (number, number?, Motor)
	local motor = settled(env, squid)
	local reached: number? = nil
	local time = 0
	for _ = 1, math.floor(seconds / DT + 0.5) do
		MovementCore.Step(motor, input(Vector3.xAxis, squid, false, speed, nil, moveSpeed), env, DT)
		time += DT
		if reached == nil and top ~= nil and flatSpeed(motor) >= top * 0.9 then
			reached = time
		end
	end
	return flatSpeed(motor), reached, motor
end

-- Jumps from standstill; returns the apex height, the take-off speed and whether the landing hard-landed.
local function jump(env: Environment, squid: boolean?, jumpScale: number?): (number, number, boolean)
	local motor = settled(env, squid)
	local startY = motor.Position.Y
	local apex, takeOff, hard = 0, 0, false
	for frame = 1, 240 do
		local events = MovementCore.Step(motor, input(nil, squid, frame == 1, nil, jumpScale), env, DT)
		if events.Jumped then
			takeOff = events.JumpVelocity
		end
		if events.HardLanded then
			hard = true
		end
		apex = math.max(apex, motor.Position.Y - startY)
		if frame > 2 and motor.Grounded then
			break
		end
	end
	return apex, takeOff, hard
end

local function sameMotor(a: Motor, b: Motor): boolean
	return a.Position == b.Position and a.Velocity == b.Velocity and a.State == b.State and a.Grounded == b.Grounded
end

return function(t: TestKit.Context)
	t.describe("AdminScale (the Player attributes)", function()
		t.it("reads nil, 1 and non-numbers as off and clamps to the dashboard ranges", function()
			t.expect(AdminScale.speed(nil)).toBeNil()
			t.expect(AdminScale.speed(1)).toBeNil()
			t.expect(AdminScale.speed("2")).toBeNil()
			t.expect(AdminScale.speed(0 / 0)).toBeNil()
			t.expect(AdminScale.speed(2)).toBe(2)
			t.expect(AdminScale.speed(10)).toBe(3)
			t.expect(AdminScale.speed(0.1)).toBe(0.5)
			t.expect(AdminScale.jump(nil)).toBeNil()
			t.expect(AdminScale.jump(0.5)).toBeNil() -- clamped to 1 = off
			t.expect(AdminScale.jump(2.5)).toBe(2.5)
			t.expect(AdminScale.jump(9)).toBe(4)
		end)

		t.it("reads both from an instance's attributes", function()
			local holder = Instance.new("Folder")
			local speed, jumpScale = AdminScale.forPlayer(holder)
			t.expect(speed).toBeNil()
			t.expect(jumpScale).toBeNil()
			holder:SetAttribute(AdminScale.SpeedAttribute, 1.5)
			holder:SetAttribute(AdminScale.JumpAttribute, 3)
			speed, jumpScale = AdminScale.forPlayer(holder)
			t.expect(speed).toBe(1.5)
			t.expect(jumpScale).toBe(3)
			t.expect(select(1, AdminScale.forPlayer(nil))).toBeNil()
			holder:Destroy()
		end)
	end)

	t.describe("SpeedScale reaches every top speed", function()
		t.it("runs at the run speed x scale and reaches it in the same time at 2x", function()
			local env = floorWorld(nil)
			local base, baseReach = run(env, false, nil, 2, MOVEMENT.Run.TopSpeed)
			local double, doubleReach = run(env, false, 2, 2, MOVEMENT.Run.TopSpeed * 2)
			local half = run(env, false, 0.5, 2)
			t.expect(base).toBeCloseTo(MOVEMENT.Run.TopSpeed, 0.05)
			t.expect(double).toBeCloseTo(MOVEMENT.Run.TopSpeed * 2, 0.1)
			t.expect(half).toBeCloseTo(MOVEMENT.Run.TopSpeed * 0.5, 0.05)
			t.expect(baseReach).never.toBeNil()
			t.expect(doubleReach).never.toBeNil()
			-- (accel and brakes x scale: the same time or a frame quicker, not twice as long)
			t.expect(doubleReach :: number).toBeLessThanOrEqual((baseReach :: number) + DT + 1e-6)
			t.expect(doubleReach :: number).toBeGreaterThan((baseReach :: number) * 0.6)
		end)

		t.it("scales the weapon move speed too (SetWeaponMoveSpeed's path is kept)", function()
			local env = floorWorld(nil)
			local plain = run(env, false, nil, 2, nil, 10)
			local scaled = run(env, false, 3, 2, nil, 10)
			t.expect(plain).toBeCloseTo(10, 0.05)
			t.expect(scaled).toBeCloseTo(30, 0.1)
		end)

		t.it("steers in the air toward the scaled target", function()
			local env = FakeWorld.new():AddFloor(-500):Environment()
			local function airSpeed(speed: number?): number
				local motor = MovementCore.newMotor(Vector3.new(0, 100, 0))
				for _ = 1, 60 do
					MovementCore.Step(motor, input(Vector3.xAxis, false, false, speed), env, DT)
				end
				return flatSpeed(motor)
			end
			t.expect(airSpeed(nil)).toBeCloseTo(MOVEMENT.Run.TopSpeed, 0.05)
			t.expect(airSpeed(2)).toBeCloseTo(MOVEMENT.Run.TopSpeed * 2, 0.1)
		end)

		t.it("scales the dry squid, swim and enemy-ink speeds", function()
			local dry = run(floorWorld(nil), true, 2, 2)
			local swim = run(floorWorld("Friendly"), true, 2, 2)
			local kidEnemy = run(floorWorld("Hostile"), false, 2, 2)
			t.expect(dry).toBeCloseTo(MOVEMENT.DrySquid.TopSpeed * 2, 0.1)
			t.expect(swim).toBeCloseTo(MOVEMENT.Swim.TopSpeed * 2, 0.2)
			t.expect(kidEnemy).toBeCloseTo(math.min(MOVEMENT.Run.TopSpeed, ENEMY.SpeedCap) * 2, 0.1)
			local _, _, swimmer = run(floorWorld("Friendly"), true, 2, 0.5)
			t.expect(swimmer.State).toBe(Id.SquidSwimming)
		end)

		t.it("scales the wall climb and the sideways wall speed", function()
			-- a 200-stud wall at x = 10 inked all the way up (no near-top cap while measuring)
			local world = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(10, 0, -30), Vector3.new(40, 200, 30))
			local ink = InkWorld.new(world)
			ink:Paint(Vector3.new(10, 0, -30), Vector3.new(10, 200, 30), "Friendly")
			local env = ink:Environment()
			local function climb(speed: number?): number
				local motor = MovementCore.newMotor(Vector3.new(4, 0, 0))
				for _ = 1, 10 do
					MovementCore.Step(motor, input(nil, true), env, DT)
				end
				local best = 0
				for _ = 1, 90 do
					MovementCore.Step(motor, input(Vector3.xAxis, true, false, speed), env, DT)
					if motor.Climbing then
						best = math.max(best, motor.ClimbSpeed)
					end
				end
				return best
			end
			t.expect(climb(nil)).toBeCloseTo(WALL.ClimbSpeed, 0.05)
			t.expect(climb(2)).toBeCloseTo(WALL.ClimbSpeed * 2, 0.1)

			local function side(speed: number?): number
				local motor = MovementCore.newMotor(Vector3.new(9, 5, 0))
				motor.Climbing = true
				motor.WallNormal = -Vector3.xAxis
				motor.WallPosition = Vector3.new(10, 5, 0)
				motor.Position = Vector3.new(10 - PlayerConfig.Body.Radius - WALL.WallGap, 5, 0)
				WallSwim.StepClimb(motor, Vector3.zAxis, input(Vector3.zAxis, true, false, speed), DT)
				return motor.Velocity.Z
			end
			t.expect(side(nil)).toBeCloseTo(WALL.SideSpeed, 1e-4) -- (Vector3 components are 32-bit floats)
			t.expect(side(2)).toBeCloseTo(WALL.SideSpeed * 2, 1e-4)
		end)
	end)

	t.describe("JumpScale reaches the jump", function()
		t.it("takes off at x sqrt(scale): twice the height at 2x, never a hard landing", function()
			local env = floorWorld(nil)
			local apex, takeOff, hard = jump(env, false, nil)
			t.expect(takeOff).toBeCloseTo(MOVEMENT.JumpVelocity, 1e-9)
			t.expect(hard).toBe(false)
			local apex2, takeOff2, hard2 = jump(env, false, 2)
			t.expect(takeOff2).toBeCloseTo(MOVEMENT.JumpVelocity * math.sqrt(2), 1e-9)
			t.expect(apex2 / apex).toBeGreaterThan(1.9)
			t.expect(apex2 / apex).toBeLessThan(2.1)
			t.expect(hard2).toBe(false)
			local apex4, takeOff4, hard4 = jump(env, false, 4)
			t.expect(takeOff4).toBeCloseTo(MOVEMENT.JumpVelocity * 2, 1e-9)
			t.expect(apex4 / apex).toBeGreaterThan(3.8)
			t.expect(apex4 / apex).toBeLessThan(4.2)
			t.expect(hard4).toBe(false) -- a 4x fall lands at ~2x speed: above the hard-landing threshold without the rule
		end)

		t.it("scales the squid and swim jumps too", function()
			local _, dry = jump(floorWorld(nil), true, 2)
			local _, swim = jump(floorWorld("Friendly"), true, 2)
			t.expect(dry).toBeCloseTo(MOVEMENT.JumpVelocity * math.sqrt(2), 1e-9)
			t.expect(swim).toBeCloseTo(MOVEMENT.SwimJumpVelocity * math.sqrt(2), 1e-9)
		end)

		t.it("ignores 1, below 1 and bad values", function()
			local env = floorWorld(nil)
			for _, value in { 1, 0.5, 0, -2, 0 / 0, math.huge } do
				local _, takeOff = jump(env, false, value)
				t.expect(takeOff).toBeCloseTo(MOVEMENT.JumpVelocity, 1e-9)
			end
		end)
	end)

	t.describe("no change without the powers", function()
		t.it("a nil or 1 scale gives bit-identical motors (run, air, squid, swim, jump, enemy ink)", function()
			for _, relation in { "Neutral", "Friendly", "Hostile" } do
				for _, squid in { false, true } do
					local env = floorWorld(relation :: InkRelation)
					local a = settled(env, squid)
					local b = settled(env, squid)
					for frame = 1, 150 do
						local move = if frame < 100 then Vector3.new(1, 0, 0.3).Unit else -Vector3.xAxis
						local jumpNow = frame == 40 or frame == 120
						MovementCore.Step(a, input(move, squid, jumpNow, nil, nil), env, DT)
						MovementCore.Step(b, input(move, squid, jumpNow, 1, 1), env, DT)
						if not sameMotor(a, b) then
							t.expect(string.format("%s squid=%s frame %d", relation, tostring(squid), frame)).toBe("identical")
							return
						end
					end
				end
			end
		end)
	end)

	t.describe("CharacterDriver", function()
		t.it("FlyVelocity scales the cruise speed, and nil changes nothing", function()
			local plain, scaled = Vector3.zero, Vector3.zero
			for _ = 1, 240 do
				plain = CharacterDriver.FlyVelocity(plain, Vector3.xAxis, false, DT)
				scaled = CharacterDriver.FlyVelocity(scaled, Vector3.xAxis, false, DT, 2)
			end
			t.expect(plain.X).toBeCloseTo(FlyConfig.Speed, 0.05)
			t.expect(scaled.X).toBeCloseTo(FlyConfig.Speed * 2, 0.1)
			local a = CharacterDriver.FlyVelocity(Vector3.one, Vector3.xAxis, true, DT)
			local b = CharacterDriver.FlyVelocity(Vector3.one, Vector3.xAxis, true, DT, nil)
			local c = CharacterDriver.FlyVelocity(Vector3.one, Vector3.xAxis, true, DT, 0 / 0)
			t.expect(a == b and b == c).toBe(true)
		end)

		t.it("hands SpeedScale and JumpScale to MovementCore's input", function()
			local holder = Instance.new("Folder")
			holder.Name = "AdminScaleDriverSpec"
			holder.Archivable = false
			holder.Parent = Workspace
			local model = CharacterRig.BuildBotCharacter("AdminScaleSpecBot")
			local root = CharacterRig.ConfigureCharacter(model) :: BasePart
			model:PivotTo(CFrame.new(9100, 9000, 9000))
			model.Parent = holder
			local driver = CharacterDriver.new(model, root)
			local ok, problem = pcall(function()
				local driverInput: CharacterDriver.DriverInput = {
					Move = Vector3.zero,
					JumpPressed = false,
					MoveSpeed = nil,
					Locked = false,
					AimYaw = nil,
					Squid = false,
					SpeedScale = 2,
					JumpScale = 3,
				}
				driver:Step(DT, driverInput)
				local core = (driver :: any)._coreInput
				t.expect(core.SpeedScale).toBe(2)
				t.expect(core.JumpScale).toBe(3)
				driverInput.SpeedScale = nil
				driverInput.JumpScale = nil
				driver:Step(DT, driverInput)
				t.expect(core.SpeedScale).toBeNil()
				t.expect(core.JumpScale).toBeNil()
			end)
			driver:Destroy()
			holder:Destroy()
			if not ok then
				error(problem, 0)
			end
		end)
	end)
end
