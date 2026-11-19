--!strict
--[[
	Wall swimming specs (MovementCore + WallSwim; Reference/INKWAVE_Movement.md §7): attach only on
	own-inked, swimmable walls with the input within 60 degrees of "into the wall" (squid form only,
	also from mid-air keeping the upward speed), climb at 30 studs/s without gravity, sideways 20.8,
	cling with a neutral or backward stick (no swimming down), cap at the ink line, near-top speed cap,
	ledge pop onto the top, hop off, ink ran out, re-attach lockouts, leaving squid form, no wall
	jumps, the Dived/Emerged events and facing into the wall. Fake world: a floor at y = 0 and a block
	x 10..40, y 0..12 (its west face at x = 10, normal -X; a 30-stud-deep top at y = 12).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Facing = require(ReplicatedStorage.Shared.Movement.Facing)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local WallSwim = require(ReplicatedStorage.Shared.Movement.WallSwim)
local FakeWorld = require(script.Parent.Parent.Movement.FakeWorld)
local InkWorld = require(script.Parent.InkWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Motor = MovementTypes.Motor
type StepInput = MovementTypes.StepInput
type Environment = MovementTypes.Environment
type InkRelation = MovementTypes.InkRelation

local Id = CharacterState.Id
local WALL = PlayerConfig.WallSwim
local POP = WALL.LedgePop
local BODY = PlayerConfig.Body
local DT = 1 / 60
local WALL_X = 10
local WALL_TOP = 12
local INTO = Vector3.xAxis -- into the wall
local AWAY = -Vector3.xAxis

local function input(move: Vector3?, squid: boolean, jump: boolean?): StepInput
	return { Move = move or Vector3.zero, JumpPressed = jump == true, MoveSpeed = nil, Locked = false, Squid = squid }
end

-- The wall world; the west face painted from y = 0 to `inkTop` with `relation`.
local function wallWorld(inkTop: number?, relation: InkRelation?, swimmable: boolean?): (InkWorld.InkWorld, Environment, InkWorld.Zone?)
	local world = FakeWorld.new():AddFloor(0):AddBox(Vector3.new(WALL_X, 0, -30), Vector3.new(40, WALL_TOP, 30))
	local ink = InkWorld.new(world)
	local zone: InkWorld.Zone? = nil
	if inkTop ~= nil then
		zone = ink:Paint(Vector3.new(WALL_X, 0, -30), Vector3.new(WALL_X, inkTop, 30), relation or "Friendly", swimmable)
	end
	return ink, ink:Environment(), zone
end

local function squidAt(env: Environment, x: number): Motor
	local motor = MovementCore.newMotor(Vector3.new(x, 0, 0))
	for _ = 1, 10 do
		MovementCore.Step(motor, input(nil, true), env, DT)
	end
	return motor
end

-- Pushes along `move` until attached (or `seconds` pass). Returns the attach step's events copy.
local function pushUntilAttached(motor: Motor, env: Environment, move: Vector3, squid: boolean, seconds: number): boolean
	for _ = 1, math.floor(seconds / DT) do
		local events = MovementCore.Step(motor, input(move, squid), env, DT)
		if events.WallAttached then
			return true
		end
	end
	return false
end

local function run(motor: Motor, env: Environment, move: Vector3?, seconds: number, squid: boolean?)
	for _ = 1, math.floor(seconds / DT + 0.5) do
		MovementCore.Step(motor, input(move, squid ~= false), env, DT)
	end
end

return function(t: TestKit.Context)
	t.describe("attaching", function()
		t.it("attaches only to own-inked, swimmable walls, and only as a squid", function()
			local cases: { { Relation: InkRelation?, Swimmable: boolean?, Squid: boolean, Expect: boolean } } = {
				{ Relation = nil, Swimmable = nil, Squid = true, Expect = false }, -- dry wall
				{ Relation = "Hostile", Swimmable = nil, Squid = true, Expect = false }, -- enemy ink
				{ Relation = "Friendly", Swimmable = false, Squid = true, Expect = false }, -- face not swimmable
				{ Relation = "Friendly", Swimmable = nil, Squid = false, Expect = false }, -- kid form
				{ Relation = "Friendly", Swimmable = nil, Squid = true, Expect = true },
			}
			for _, case in cases do
				local _, env = wallWorld(if case.Relation ~= nil then WALL_TOP else nil, case.Relation, case.Swimmable)
				local motor = squidAt(env, 0)
				local attached = pushUntilAttached(motor, env, INTO, case.Squid, 1.5)
				t.expect(attached).toBe(case.Expect)
				t.expect(motor.Climbing).toBe(case.Expect)
				if case.Expect then
					t.expect(motor.State).toBe(Id.SquidWallSwimming)
					-- The probe (ProbeLength from the feet column) reaches the wall first.
					t.expect(motor.Position.X).toBeGreaterThan(WALL_X - WALL.ProbeLength - 0.5)
					t.expect(motor.Position.X).toBeLessThan(WALL_X - BODY.Radius)
				end
			end
		end)

		t.it("needs the input within 60 degrees of into-the-wall", function()
			for _, case in { { Degrees = 70, Expect = false }, { Degrees = 50, Expect = true } } do
				local _, env = wallWorld(WALL_TOP)
				local motor = squidAt(env, 9.3)
				local angle = math.rad(case.Degrees)
				local move = Vector3.new(math.cos(angle), 0, math.sin(angle))
				t.expect(pushUntilAttached(motor, env, move, true, 5 * DT)).toBe(case.Expect)
			end
		end)

		t.it("attaches in mid-air and keeps the upward speed as the climb speed", function()
			local _, env = wallWorld(WALL_TOP)
			local motor = MovementCore.newMotor(Vector3.new(4.6, 0, 0))
			MovementCore.Teleport(motor, Vector3.new(4.6, 0, 0), Vector3.new(PlayerConfig.Movement.DrySquid.TopSpeed, 0, 0))
			MovementCore.Step(motor, input(INTO, true), env, DT) -- lands
			t.expect(motor.Grounded).toBe(true)
			local attachedWith: number? = nil
			for frame = 1, 60 do
				local events = MovementCore.Step(motor, input(INTO, true, frame == 1), env, DT)
				if events.WallAttached then
					attachedWith = motor.ClimbSpeed
					t.expect(events.Dived).toBe(true) -- dry squid -> wall swim: into the ink
					break
				end
			end
			t.expect(attachedWith).never.toBeNil()
			t.expect(attachedWith :: number).toBeGreaterThan(10)
		end)
	end)

	t.describe("climbing", function()
		t.it("climbs at 30 studs/s without gravity and closes the gap to the wall without touching it", function()
			local _, env = wallWorld(WALL_TOP)
			local motor = squidAt(env, 0)
			t.expect(pushUntilAttached(motor, env, INTO, true, 2)).toBe(true)
			run(motor, env, INTO, 0.25)
			t.expect(motor.Climbing).toBe(true)
			t.expect(motor.Velocity.Y).toBeCloseTo(WALL.ClimbSpeed, 1e-6)
			t.expect(motor.Position.Y).toBeLessThan(WALL_TOP - WALL.InkLineProbeHeight) -- not near the top yet
			run(motor, env, Vector3.zero, 0.3) -- cling while the hug finishes
			local gap = WALL_X - motor.Position.X
			t.expect(gap).toBeCloseTo(BODY.Radius + WALL.WallGap, 1e-3)
		end)

		t.it("clings with a neutral stick and cannot swim down (a backward push within 117 degrees only clings)", function()
			local _, env = wallWorld(WALL_TOP)
			local motor = squidAt(env, 0)
			pushUntilAttached(motor, env, INTO, true, 2)
			run(motor, env, INTO, 0.1)
			run(motor, env, Vector3.zero, 0.2)
			t.expect(motor.Velocity.Y).toBeCloseTo(0, 1e-9)
			local y = motor.Position.Y
			run(motor, env, Vector3.zero, 1)
			t.expect(motor.Climbing).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(y, 1e-6) -- no gravity on the wall
			-- Pushing slightly away (into = -0.3 > DetachDot): clings, slides sideways, never down.
			local slight = Vector3.new(-0.3, 0, math.sqrt(1 - 0.09))
			local z = motor.Position.Z
			run(motor, env, slight, 0.5)
			t.expect(motor.Climbing).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(y, 1e-6)
			t.expect(motor.Velocity.Z).toBeCloseTo(WALL.SideSpeed * math.sqrt(1 - 0.09), 1e-3)
			t.expect(motor.Position.Z).toBeGreaterThan(z + 4)
		end)

		t.it("moves sideways along the wall at 20.8 studs/s", function()
			local _, env = wallWorld(WALL_TOP)
			local motor = squidAt(env, 0)
			pushUntilAttached(motor, env, INTO, true, 2)
			run(motor, env, Vector3.zAxis, 0.5)
			t.expect(motor.Climbing).toBe(true)
			t.expect(motor.Velocity.Z).toBeCloseTo(WALL.SideSpeed, 1e-6)
		end)

		t.it("caps the climb at the ink line and clings there", function()
			local inkTop = 6
			local _, env = wallWorld(inkTop)
			local motor = squidAt(env, 0)
			pushUntilAttached(motor, env, INTO, true, 2)
			local detached = false
			for _ = 1, 120 do
				local events = MovementCore.Step(motor, input(INTO, true), env, DT)
				detached = detached or events.WallDetached
			end
			t.expect(detached).toBe(false)
			t.expect(motor.Climbing).toBe(true)
			t.expect(motor.ClimbCapped).toBe(true)
			t.expect(motor.Velocity.Y).toBeCloseTo(0, 1e-9)
			t.expect(motor.Position.Y + WALL.ProbeHeight).toBeLessThan(inkTop) -- the probe is still in the ink
			t.expect(motor.Position.Y + WALL.InkLineProbeHeight).toBeGreaterThan(inkTop)
		end)

		t.it("slows near the top so the ledge pop is continuous", function()
			local _, env = wallWorld(WALL_TOP + 1)
			local motor = squidAt(env, 0)
			pushUntilAttached(motor, env, INTO, true, 2)
			local sawNearTop = false
			local speedBeforePop: number? = nil
			local lastSpeed = 0
			for _ = 1, 120 do
				local events = MovementCore.Step(motor, input(INTO, true), env, DT)
				if events.LedgePopped then
					speedBeforePop = lastSpeed
					break
				end
				sawNearTop = sawNearTop or motor.ClimbNearTop
				lastSpeed = motor.ClimbSpeed
			end
			t.expect(sawNearTop).toBe(true)
			t.expect(speedBeforePop).never.toBeNil()
			-- Braked from 30 down to the near-top cap before the pop.
			t.expect(speedBeforePop :: number).toBeLessThanOrEqual(WallSwim.NearTopSpeed + 1e-9)
			t.expect(speedBeforePop :: number).toBeGreaterThan(WallSwim.NearTopSpeed - 1)
			t.expect(WallSwim.NearTopSpeed).toBeCloseTo(21.73, 0.01) -- INKWAVE 5.43 m/s
		end)

		t.it("pops over the ledge onto the top", function()
			local _, env = wallWorld(WALL_TOP + 1)
			local motor = squidAt(env, 0)
			pushUntilAttached(motor, env, INTO, true, 2)
			local popped = false
			for _ = 1, 120 do
				local before = motor.Position.Y
				local events = MovementCore.Step(motor, input(INTO, true), env, DT)
				if events.LedgePopped then
					popped = true
					t.expect(events.WallDetached).toBe(true)
					t.expect(events.WallDetachReason).toBe("LedgePop")
					t.expect(events.Emerged).toBe(true)
					t.expect(motor.Climbing).toBe(false)
					t.expect(motor.ClimbLockout).toBeCloseTo(WALL.ReattachLockoutLedgePop, 1e-9)
					local rise = math.max(POP.MinRise, WALL_TOP + POP.Clearance - before)
					-- Launched at >= sqrt(2 g rise) (gravity then acts for the rest of the step).
					t.expect(motor.Velocity.Y).toBeGreaterThan(math.sqrt(2 * POP.Gravity * rise) - 2.5)
					t.expect(motor.Velocity.X).toBeGreaterThan(POP.ForwardCarry - 1)
					break
				end
			end
			t.expect(popped).toBe(true)
			local landed = false
			for _ = 1, 90 do
				MovementCore.Step(motor, input(Vector3.zero, true), env, DT)
				if motor.Grounded then
					landed = true
					break
				end
			end
			t.expect(landed).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(WALL_TOP, 1e-3) -- on the top, not back on the floor
			t.expect(motor.Position.X).toBeGreaterThan(WALL_X)
			t.expect(motor.State).toBe(Id.SquidDry)
		end)

		t.it("never jumps off a wall", function()
			local _, env = wallWorld(WALL_TOP)
			local motor = squidAt(env, 0)
			pushUntilAttached(motor, env, INTO, true, 2)
			for _ = 1, 10 do
				local events = MovementCore.Step(motor, input(Vector3.zero, true, true), env, DT)
				t.expect(events.Jumped).toBe(false)
			end
			t.expect(motor.Climbing).toBe(true)
		end)
	end)

	t.describe("detaching", function()
		t.it("hops off when pushing away (beyond 117 degrees), with a 0.3 s re-attach lockout", function()
			local _, env = wallWorld(WALL_TOP)
			local motor = squidAt(env, 0)
			pushUntilAttached(motor, env, INTO, true, 2)
			run(motor, env, INTO, 0.1)
			local events = MovementCore.Step(motor, input(AWAY, true), env, DT)
			t.expect(events.WallDetached).toBe(true)
			t.expect(events.WallDetachReason).toBe("HopOff")
			t.expect(motor.State).toBe(Id.SquidAir)
			t.expect(motor.Velocity.X).toBeCloseTo(-WALL.HopOffOutSpeed, 0.05)
			t.expect(motor.Velocity.Y).toBeGreaterThan(WALL.HopOffUpSpeed - 2.5)
			t.expect(motor.ClimbLockout).toBeCloseTo(WALL.ReattachLockoutHopOff, 1e-9)
			-- Pushing straight back inside the lockout does not re-attach.
			local reattached = false
			for _ = 1, math.floor(0.25 / DT) do
				reattached = reattached or MovementCore.Step(motor, input(INTO, true), env, DT).WallAttached
			end
			t.expect(reattached).toBe(false)
		end)

		t.it("lets go when the ink under it runs out (vy <= 6, pushed out 4.8, 0.2 s lockout)", function()
			local ink, env, zone = wallWorld(WALL_TOP)
			local motor = squidAt(env, 0)
			pushUntilAttached(motor, env, INTO, true, 2)
			run(motor, env, INTO, 0.2)
			t.expect(motor.Velocity.Y).toBeGreaterThan(WALL.InkRanOutMaxUpSpeed)
			ink:Remove(zone :: InkWorld.Zone)
			local events = MovementCore.Step(motor, input(INTO, true), env, DT)
			t.expect(events.WallDetached).toBe(true)
			t.expect(events.WallDetachReason).toBe("InkRanOut")
			t.expect(motor.Climbing).toBe(false)
			t.expect(motor.Velocity.Y).toBeLessThanOrEqual(WALL.InkRanOutMaxUpSpeed)
			t.expect(motor.ClimbLockout).toBeCloseTo(WALL.ReattachLockoutInkRanOut, 1e-9)
		end)

		t.it("drops off as a kid when squid form is left (no lockout)", function()
			local _, env = wallWorld(WALL_TOP)
			local motor = squidAt(env, 0)
			pushUntilAttached(motor, env, INTO, true, 2)
			run(motor, env, INTO, 0.2)
			run(motor, env, Vector3.zero, 0.2) -- cling
			local events = MovementCore.Step(motor, input(INTO, false), env, DT)
			t.expect(events.WallDetached).toBe(true)
			t.expect(events.WallDetachReason).toBe("Form")
			t.expect(events.Emerged).toBe(true)
			t.expect(motor.Form).toBe("Kid")
			t.expect(motor.State).toBe(Id.KidAir)
			t.expect(motor.ClimbLockout).toBe(0)
			local y = motor.Position.Y
			run(motor, env, Vector3.zero, 0.5, false)
			t.expect(motor.Position.Y).toBeLessThan(y - 1) -- falls under normal gravity
		end)
	end)

	t.it("faces into the wall while wall swimming", function()
		local yaw, profile = Facing.selectSquidTarget(Vector3.zAxis, Vector3.zero, false, Vector3.new(-1, 0, 0))
		t.expect(yaw).toBeCloseTo(Facing.yawFromDirection(Vector3.xAxis) :: number, 1e-9)
		t.expect(profile).toBe(Facing.Profiles.Climb)
		local swimYaw, swimProfile = Facing.selectSquidTarget(Vector3.zAxis, Vector3.zero, true, nil)
		t.expect(swimYaw).toBeCloseTo(Facing.yawFromDirection(Vector3.zAxis) :: number, 1e-9)
		t.expect(swimProfile).toBe(Facing.Profiles.Swim)
	end)
end
