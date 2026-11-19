--!strict
--[[
	Grates and rails in MovementCore (Chat 06B, Reference/INKWAVE_Movement.md §3.6, §4.2):
	  * the environment is told the form (SetForm) in the very step the form changes, so squid probes
	    skip grates at once;
	  * kids stand on grates, squids fall through them and land on the floor below;
	  * kid feet snap to a rail top the footprint circle overlaps even when no footprint ray hits the
	    thin rail (INKWAVE _railFeet), are eased back to its centre line at <= RailEaseSpeed unless the
	    input pushes off, walk along it and drop off its end; squids never stand on rails; a rail top
	    above the step height is never snapped to from the floor.
	Deterministic fakes (GrateWorld), 60 fps.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MovementCore = require(ReplicatedStorage.Shared.Movement.MovementCore)
local MovementTypes = require(ReplicatedStorage.Shared.Movement.MovementTypes)
local GrateWorld = require(script.Parent.GrateWorld)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

type Motor = MovementTypes.Motor
type StepInput = MovementTypes.StepInput
type Environment = MovementTypes.Environment

local Id = CharacterState.Id
local BODY = PlayerConfig.Body
local DT = 1 / 60

local GRATE_TOP = 4
local RAIL_TOP = 2
local RAIL_HALF_WIDTH = 0.3

local function input(squid: boolean, move: Vector3?): StepInput
	return { Move = move or Vector3.zero, JumpPressed = false, Squid = squid }
end

local function run(motor: Motor, env: Environment, squid: boolean, seconds: number, move: Vector3?)
	local stepInput = input(squid, move)
	for _ = 1, math.ceil(seconds / DT) do
		MovementCore.Step(motor, stepInput, env, DT)
	end
end

-- Steps until grounded (max `seconds`); returns true when it landed.
local function land(motor: Motor, env: Environment, squid: boolean, seconds: number, move: Vector3?): boolean
	local stepInput = input(squid, move)
	for _ = 1, math.ceil(seconds / DT) do
		MovementCore.Step(motor, stepInput, env, DT)
		if motor.Grounded then
			return true
		end
	end
	return false
end

-- Floor at y = 0 and a 12 x 0.4 x 12 grate whose top is GRATE_TOP, centred on the origin.
local function grateWorld(): (GrateWorld.GrateWorld, Environment)
	local world = GrateWorld.new()
	world.Solid:AddFloor(0)
	world.Grates:AddBox(Vector3.new(-6, GRATE_TOP - 0.4, -6), Vector3.new(6, GRATE_TOP, 6))
	return world, world:Environment()
end

-- Floor at y = 0 and a 0.6-wide, 16-long rail along Z whose top is RAIL_TOP (rail probe only).
local function railWorld(): (GrateWorld.GrateWorld, Environment, Instance)
	local world = GrateWorld.new()
	world.Solid:AddFloor(0)
	local rail = world:AddRail(CFrame.new(0, RAIL_TOP - 0.25, 0), Vector3.new(2 * RAIL_HALF_WIDTH, 0.5, 16))
	return world, world:Environment(), rail
end

return function(t: TestKit.Context)
	t.describe("form-aware probes", function()
		t.it("tells the environment the new form in the very step the form changes", function()
			local world, env = grateWorld()
			local motor = MovementCore.newMotor(Vector3.new(20, 0.5, 0))
			t.expect(land(motor, env, false, 1)).toBe(true)
			local calls = world.SetFormCalls
			MovementCore.Step(motor, input(true), env, DT)
			t.expect(motor.Form).toBe("Squid")
			t.expect(world.Form).toBe("Squid")
			t.expect(world.SetFormCalls).toBeGreaterThan(calls)
			MovementCore.Step(motor, input(false), env, DT)
			t.expect(motor.Form).toBe("Kid")
			t.expect(world.Form).toBe("Kid")
			world:Destroy()
		end)
	end)

	t.describe("grates", function()
		t.it("a kid stands on a grate; turning squid drops it through the grate onto the floor", function()
			local world, env = grateWorld()
			local motor = MovementCore.newMotor(Vector3.new(0, GRATE_TOP + 0.5, 0))
			t.expect(land(motor, env, false, 1)).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(GRATE_TOP, 1e-3)
			run(motor, env, false, 0.5)
			t.expect(motor.Grounded).toBe(true)
			t.expect(motor.State).toBe(Id.KidGround)
			t.expect(motor.Position.Y).toBeCloseTo(GRATE_TOP, 1e-3)

			-- The first squid step already falls: the probes skip the grate in that step.
			local events = MovementCore.Step(motor, input(true), env, DT)
			t.expect(events.FormChanged).toBe(true)
			t.expect(events.LeftGround).toBe(true)
			t.expect(motor.Grounded).toBe(false)
			t.expect(land(motor, env, true, 2)).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(0, 1e-3)
			t.expect(motor.State).toBe(Id.SquidDry)
			world:Destroy()
		end)

		t.it("a squid dropped over a grate falls through it; a kid dropped there lands on it", function()
			local world, env = grateWorld()
			local squid = MovementCore.newMotor(Vector3.new(1, 9, -1), "Squid")
			t.expect(land(squid, env, true, 2)).toBe(true)
			t.expect(squid.Position.Y).toBeCloseTo(0, 1e-3)
			local kid = MovementCore.newMotor(Vector3.new(1, 9, -1))
			t.expect(land(kid, env, false, 2)).toBe(true)
			t.expect(kid.Position.Y).toBeCloseTo(GRATE_TOP, 1e-3)
			world:Destroy()
		end)

		t.it("a squid swims under the grate while a kid walking there is on the floor", function()
			local world, env = grateWorld()
			local squid = MovementCore.newMotor(Vector3.new(-12, 0.2, 0), "Squid")
			t.expect(land(squid, env, true, 1)).toBe(true)
			run(squid, env, true, 1.5, Vector3.xAxis)
			t.expect(squid.Grounded).toBe(true)
			t.expect(squid.Position.X).toBeGreaterThan(0) -- under the grate, still on the floor
			t.expect(squid.Position.Y).toBeCloseTo(0, 1e-3)
			world:Destroy()
		end)
	end)

	t.describe("rails (INKWAVE _railFeet)", function()
		t.it("a kid lands on a thin rail the footprint rays miss and is eased onto its centre line", function()
			local world, env, rail = railWorld()
			local motor = MovementCore.newMotor(Vector3.new(0.45, RAIL_TOP + 1, 0))
			t.expect(land(motor, env, false, 1)).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(RAIL_TOP, 1e-3)
			t.expect(motor.GroundInstance).toBe(rail)
			local before = math.abs(motor.Position.X)
			run(motor, env, false, 0.05)
			local after = math.abs(motor.Position.X)
			t.expect(after).toBeLessThan(before)
			t.expect(before - after).toBeLessThanOrEqual(BODY.RailEaseSpeed * 0.05 + 0.02)
			run(motor, env, false, 0.5)
			t.expect(math.abs(motor.Position.X)).toBeLessThan(0.01)
			t.expect(motor.Grounded).toBe(true)
			t.expect(motor.State).toBe(Id.KidGround)
			world:Destroy()
		end)

		t.it("walks along the rail and drops off its end", function()
			local world, env = railWorld()
			local motor = MovementCore.newMotor(Vector3.new(0, RAIL_TOP + 0.5, -6))
			t.expect(land(motor, env, false, 1)).toBe(true)
			run(motor, env, false, 0.4, Vector3.zAxis) -- about 9 studs along the rail
			t.expect(motor.Grounded).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(RAIL_TOP, 1e-3)
			run(motor, env, false, 1.5, Vector3.zAxis) -- past the end (z = 8 + footprint)
			t.expect(motor.Position.Z).toBeGreaterThan(8 + BODY.FootProbeRadius)
			t.expect(motor.Position.Y).toBeCloseTo(0, 1e-3)
			world:Destroy()
		end)

		t.it("pushing off the rail is not eased back: the kid steps off sideways", function()
			local world, env = railWorld()
			local motor = MovementCore.newMotor(Vector3.new(0.45, RAIL_TOP + 0.5, 0))
			t.expect(land(motor, env, false, 1)).toBe(true)
			run(motor, env, false, 1, Vector3.xAxis)
			t.expect(motor.Position.X).toBeGreaterThan(RAIL_HALF_WIDTH + BODY.FootProbeRadius)
			t.expect(motor.Position.Y).toBeCloseTo(0, 1e-3)
			world:Destroy()
		end)

		t.it("squids never stand on rails", function()
			local world, env = railWorld()
			local motor = MovementCore.newMotor(Vector3.new(0, RAIL_TOP + 0.5, 0), "Squid")
			t.expect(land(motor, env, true, 1)).toBe(true)
			t.expect(motor.Position.Y).toBeCloseTo(0, 1e-3)
			world:Destroy()
		end)

		t.it("a rail top above the step height is not snapped to from the floor", function()
			local world, env = railWorld()
			local motor = MovementCore.newMotor(Vector3.new(0.9, 0.3, 0)) -- the footprint overlaps the rail
			t.expect(land(motor, env, false, 1)).toBe(true)
			run(motor, env, false, 0.3)
			t.expect(motor.Position.Y).toBeCloseTo(0, 1e-3)
			t.expect(motor.Position.X).toBeCloseTo(0.9, 1e-3)
			world:Destroy()
		end)
	end)
end
