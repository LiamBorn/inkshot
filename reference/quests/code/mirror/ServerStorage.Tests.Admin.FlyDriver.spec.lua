--!strict
--[[
	Admin panel 2026-10-08 (movement helper, CONTRACT §6): the admin fly path of CharacterDriver.
	FlyDirection (camera-relative 3D wish) and FlyVelocity (eased speed, Shared/Config/FlyConfig) are
	pure; StepFly runs on a real bot rig (CharacterRig) in a temporary Workspace folder far from the map:
	MovementCore skipped, anti-gravity on, ground hold off, kid form, KidAir, and the next Step hands the
	motor back at rest. Edit mode: nothing is simulated, only the writes are checked.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local FlyConfig = require(ReplicatedStorage.Shared.Config.FlyConfig)
local CharacterDriver = require(ReplicatedStorage.Shared.Movement.CharacterDriver)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Id = CharacterState.Id
local DT = 1 / 60

local function near(a: Vector3, b: Vector3, epsilon: number?): boolean
	return (a - b).Magnitude <= (epsilon or 1e-3)
end

return function(t: TestKit.Context)
	t.describe("FlyDirection", function()
		t.it("follows the camera in 3D and adds up / down", function()
			local camera = CFrame.lookAt(Vector3.zero, Vector3.new(0, 1, -1)) -- looking 45 degrees up
			local forward = CharacterDriver.FlyDirection(camera, Vector2.new(0, 1), 0)
			t.expect(forward.Y).toBeGreaterThan(0.6)
			t.expect(forward.Z).toBeLessThan(-0.6)
			t.expect(forward.Magnitude).toBeCloseTo(1, 1e-3)
			local right = CharacterDriver.FlyDirection(camera, Vector2.new(1, 0), 0)
			t.expect(near(right, Vector3.xAxis)).toBe(true)
			local up = CharacterDriver.FlyDirection(camera, Vector2.zero, 1)
			t.expect(near(up, Vector3.yAxis)).toBe(true)
			local down = CharacterDriver.FlyDirection(nil, Vector2.zero, -5)
			t.expect(near(down, -Vector3.yAxis)).toBe(true)
		end)

		t.it("never exceeds magnitude 1 and survives bad input", function()
			local diagonal = CharacterDriver.FlyDirection(nil, Vector2.new(1, 1), 1)
			t.expect(diagonal.Magnitude).toBeCloseTo(1, 1e-3)
			t.expect(near(CharacterDriver.FlyDirection(nil, Vector2.zero, 0), Vector3.zero)).toBe(true)
			t.expect(near(CharacterDriver.FlyDirection(nil, Vector2.zero, 0 / 0), Vector3.zero)).toBe(true)
			local nan = CharacterDriver.FlyDirection(nil, Vector2.new(0 / 0, 0), 0)
			t.expect(nan.Magnitude == nan.Magnitude).toBe(true)
		end)
	end)

	t.describe("FlyVelocity", function()
		t.it("eases to the cruise and fast speeds and back to a hover", function()
			local velocity = Vector3.zero
			local first = CharacterDriver.FlyVelocity(velocity, Vector3.xAxis, false, DT)
			t.expect(first.X).toBeGreaterThan(0)
			t.expect(first.X).toBeLessThan(FlyConfig.Speed)
			for _ = 1, 180 do
				velocity = CharacterDriver.FlyVelocity(velocity, Vector3.xAxis, false, DT)
			end
			t.expect(velocity.X).toBeCloseTo(FlyConfig.Speed, 0.05)
			for _ = 1, 180 do
				velocity = CharacterDriver.FlyVelocity(velocity, Vector3.xAxis, true, DT)
			end
			t.expect(velocity.X).toBeCloseTo(FlyConfig.FastSpeed, 0.1)
			for _ = 1, 240 do
				velocity = CharacterDriver.FlyVelocity(velocity, Vector3.zero, false, DT)
			end
			t.expect(velocity.Magnitude).toBeLessThan(0.05)
		end)

		t.it("is frame-rate independent and ignores a bad dt", function()
			local a = Vector3.zero
			for _ = 1, 60 do
				a = CharacterDriver.FlyVelocity(a, Vector3.xAxis, false, 1 / 60)
			end
			local b = Vector3.zero
			for _ = 1, 30 do
				b = CharacterDriver.FlyVelocity(b, Vector3.xAxis, false, 1 / 30)
			end
			t.expect(a.X).toBeCloseTo(b.X, 1e-3)
			t.expect(near(CharacterDriver.FlyVelocity(Vector3.one, Vector3.xAxis, false, 0), Vector3.one)).toBe(true)
			t.expect(near(CharacterDriver.FlyVelocity(Vector3.one, Vector3.xAxis, false, 0 / 0), Vector3.one)).toBe(true)
		end)
	end)

	t.describe("StepFly", function()
		local folder: Folder? = nil
		local driver: CharacterDriver.Driver? = nil

		local function build(): (CharacterDriver.Driver, BasePart)
			local holder = Instance.new("Folder")
			holder.Name = "AdminFlyDriverSpec"
			holder.Archivable = false
			holder.Parent = Workspace
			folder = holder
			local model = CharacterRig.BuildBotCharacter("FlySpecBot")
			local root = CharacterRig.ConfigureCharacter(model) :: BasePart
			model:PivotTo(CFrame.new(9000, 9000, 9000))
			model.Parent = holder
			local created = CharacterDriver.new(model, root)
			driver = created
			return created, root
		end

		t.afterEach(function()
			local current = driver
			driver = nil
			if current ~= nil then
				current:Destroy()
			end
			local holder = folder
			folder = nil
			if holder ~= nil then
				holder:Destroy()
			end
		end)

		local function parts(root: BasePart): (VectorForce, LinearVelocity)
			local names = CharacterRig.DriverNames
			return root:FindFirstChild(names.AntiGravity) :: VectorForce, root:FindFirstChild(names.Hold) :: LinearVelocity
		end

		t.it("skips MovementCore: writes the eased velocity, keeps anti-gravity on and stays KidAir", function()
			local created, root = build()
			local antiGravity, hold = parts(root)
			hold.Enabled = true
			created.Motor.Grounded = true
			created.Motor.State = Id.KidGround
			local changed = created:StepFly(DT, { Move = Vector3.new(0, 1, 0), Fast = false, AimYaw = nil })
			t.expect(changed).toBe(false)
			local expected = CharacterDriver.FlyVelocity(Vector3.zero, Vector3.new(0, 1, 0), false, DT)
			t.expect(near(root.AssemblyLinearVelocity, expected, 1e-2)).toBe(true)
			t.expect(near(created.Motor.Velocity, expected, 1e-4)).toBe(true)
			t.expect(antiGravity.Enabled).toBe(true)
			t.expect(antiGravity.Force.Y).toBeCloseTo(root.AssemblyMass * Workspace.Gravity, 1e-2)
			t.expect(hold.Enabled).toBe(false)
			t.expect(created.Motor.State).toBe(Id.KidAir)
			t.expect(created.Motor.Grounded).toBe(false)
			t.expect(created.Flying).toBe(true)
		end)

		t.it("leaves squid form for kid form", function()
			local created, root = build()
			created.Motor.Form = "Squid"
			created.Motor.State = Id.SquidSwimming
			CharacterRig.SetColliderForm(root, "Squid")
			;(created :: any)._colliderForm = "Squid" -- as a squid step would have left it
			local changed = created:StepFly(DT, { Move = Vector3.zero, Fast = false, AimYaw = nil })
			t.expect(changed).toBe(true)
			t.expect(created.Motor.Form).toBe("Kid")
			t.expect(CharacterRig.GetColliderForm(root)).toBe("Kid")
			t.expect(created.Motor.State).toBe(Id.KidAir)
		end)

		t.it("hands the motor back at rest on the next Step (no fly speed carried)", function()
			local created, root = build()
			for _ = 1, 120 do
				created:StepFly(DT, { Move = Vector3.xAxis, Fast = true, AimYaw = nil })
			end
			t.expect(created.Motor.Velocity.X).toBeGreaterThan(FlyConfig.Speed)
			created:Step(DT, { Move = Vector3.zero, JumpPressed = false, MoveSpeed = nil, Locked = false, AimYaw = nil, Squid = false })
			t.expect(created.Flying).toBe(false)
			local velocity = root.AssemblyLinearVelocity
			t.expect(Vector3.new(velocity.X, 0, velocity.Z).Magnitude).toBeLessThan(1)
			t.expect(created.Motor.State).toBe(Id.KidAir)
		end)

		t.it("does nothing while passive or destroyed", function()
			local created, root = build()
			created:StepFly(DT, { Move = Vector3.xAxis, Fast = false, AimYaw = nil })
			created:SetPassive(true)
			t.expect(created.Flying).toBe(false)
			root.AssemblyLinearVelocity = Vector3.zero
			t.expect(created:StepFly(DT, { Move = Vector3.xAxis, Fast = true, AimYaw = nil })).toBe(false)
			t.expect(near(root.AssemblyLinearVelocity, Vector3.zero)).toBe(true)
			t.expect(created.Flying).toBe(false)
			created:SetPassive(false)
			created:Destroy()
			t.expect(created:StepFly(DT, { Move = Vector3.xAxis, Fast = false, AimYaw = nil })).toBe(false)
			t.expect(created:StepFly(0, { Move = Vector3.xAxis, Fast = false, AimYaw = nil })).toBe(false)
		end)
	end)
end
