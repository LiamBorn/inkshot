--!strict
-- (2026-10-10, user request) CameraController/FirstPerson: the CameraView setting's first-person view. When it is
-- wanted (kid form only, never in flights; the gun inspect plays in first person since 2026-10-10), the eased third -> first blend, the eye (snap,
-- no lag at a steady speed, under low ceilings) and the composed pose. Pure: FakeWorld geometry, fixed steps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local FakeWorld = require(script.Parent.FakeWorld)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.SettingsConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local CameraMath = require(CameraFolder.CameraMath)
local FirstPerson = require(CameraFolder.FirstPerson)

local DT = 1 / 60
local FIRST = CameraConfig.FirstPerson

local function open(): any
	return FakeWorld.caster(FakeWorld.new({ FakeWorld.box(Vector3.new(0, -2, 0), Vector3.new(400, 4, 400)) }))
end

return function(t: TestKit.Context)
	t.describe("CameraView setting", function()
		t.it("is a persisted enum, third person by default", function()
			local field = (SettingsConfig.Fields :: any).CameraView
			t.expect(field).never.toBeNil()
			t.expect(field.Kind).toBe("enum")
			t.expect(field.Default).toBe("Third")
			t.expect(field.Values).toEqual({ "Third", "First" })
			t.expect(field.Hidden).toBeNil()
		end)
	end)

	t.describe("FirstPerson.wanted", function()
		t.it("only in the kid form with CameraView First", function()
			t.expect(FirstPerson.wanted("First", "Kid", false, {})).toBe(true)
			t.expect(FirstPerson.wanted("Third", "Kid", false, {})).toBe(false)
			t.expect(FirstPerson.wanted(nil, "Kid", false, {})).toBe(false)
			t.expect(FirstPerson.wanted("First", "Squid", false, {})).toBe(false)
			t.expect(FirstPerson.wanted("First", "Submerged", false, {})).toBe(false)
		end)

		-- (2026-10-10, gun inspect) the gun inspect plays in first person now (the view gun), so it no longer forces
		-- the third person
		t.it("keeps the third person in super-jump flights, not for boom modifiers (the gun inspect included)", function()
			t.expect(FirstPerson.wanted("First", "Kid", true, {})).toBe(false)
			t.expect(FirstPerson.wanted("First", "Kid", false, { Inspect = -9 })).toBe(true)
			t.expect(FirstPerson.wanted("First", "Kid", false, { Weapon = -2, Charge = -1 })).toBe(true)
			t.expect(table.find(FIRST.ThirdPersonBoomKeys, "Inspect")).toBeNil()
		end)
	end)

	t.describe("FirstPerson blend", function()
		t.it("eases in within about half a second, snaps at the ends and eases back out", function()
			local state = FirstPerson.new()
			local steps = 0
			while state.Blend < 1 and steps < 600 do
				FirstPerson.stepBlend(state, DT, true)
				steps += 1
			end
			t.expect(state.Blend).toBe(1)
			t.expect(steps * DT).toBeGreaterThan(0.25)
			t.expect(steps * DT).toBeLessThan(1)
			FirstPerson.stepBlend(state, DT, false)
			t.expect(state.Blend).toBeLessThan(1)
			t.expect(state.Blend).toBeGreaterThan(0.5)
			for _ = 1, 600 do
				FirstPerson.stepBlend(state, DT, false)
			end
			t.expect(state.Blend).toBe(0)
		end)

		t.it("hides the body only once the blend is past HideAt", function()
			t.expect(FirstPerson.hidesBody(0)).toBe(false)
			t.expect(FirstPerson.hidesBody(FIRST.HideAt - 0.01)).toBe(false)
			t.expect(FirstPerson.hidesBody(FIRST.HideAt)).toBe(true)
			t.expect(FirstPerson.hidesBody(1)).toBe(true)
		end)
	end)

	t.describe("FirstPerson eye", function()
		t.it("starts at the eyes: feet + EyeHeight, EyeForward along the aim", function()
			local state = FirstPerson.new()
			local feet = Vector3.new(10, 0, 20)
			local eye = FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 2.5, 0), feet, Vector3.zero, 0, open())
			local expected = feet + Vector3.new(0, FIRST.EyeHeight, 0) + CameraMath.forward(0, 0) * FIRST.EyeForward
			t.expect((eye - expected).Magnitude).toBeLessThan(1e-4)
		end)

		t.it("keeps up with a steady run (no lag) and snaps after a teleport", function()
			local state = FirstPerson.new()
			local cast = open()
			local velocity = Vector3.new(24, 0, -10)
			local feet = Vector3.zero
			for _ = 1, 120 do
				feet += velocity * DT
				FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 2.5, 0), feet, velocity, 0, cast)
			end
			local expected = feet + Vector3.new(0, FIRST.EyeHeight, 0) + CameraMath.forward(0, 0) * FIRST.EyeForward
			t.expect((state.Eye - expected).Magnitude).toBeLessThan(0.05)
			local far = feet + Vector3.new(200, 0, 0)
			local eye = FirstPerson.stepEye(state, DT, far + Vector3.new(0, 2.5, 0), far, Vector3.zero, 0, cast)
			t.expect((eye - (far + Vector3.new(0, FIRST.EyeHeight, 0) + CameraMath.forward(0, 0) * FIRST.EyeForward)).Magnitude).toBeLessThan(1e-4)
		end)

		t.it("eases a step up instead of jumping with it", function()
			local state = FirstPerson.new()
			local cast = open()
			local feet = Vector3.zero
			FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 2.5, 0), feet, Vector3.zero, 0, cast)
			local raised = Vector3.new(0, 1.5, 0)
			local eye = FirstPerson.stepEye(state, DT, raised + Vector3.new(0, 2.5, 0), raised, Vector3.zero, 0, cast)
			t.expect(eye.Y).toBeGreaterThan(FIRST.EyeHeight)
			t.expect(eye.Y).toBeLessThan(1.5 + FIRST.EyeHeight)
		end)

		t.it("stays under a low ceiling", function()
			local ceilingY = FIRST.EyeHeight - 0.5 -- the slab's underside is below the eye height
			local world = FakeWorld.new({
				FakeWorld.box(Vector3.new(0, -2, 0), Vector3.new(400, 4, 400)),
				FakeWorld.box(Vector3.new(0, ceilingY + 1, 0), Vector3.new(40, 2, 40)),
			})
			local state = FirstPerson.new()
			local feet = Vector3.zero
			local eye = FirstPerson.stepEye(state, DT, feet + Vector3.new(0, 1, 0), feet, Vector3.zero, 0, FakeWorld.caster(world))
			t.expect(eye.Y).toBeLessThan(ceilingY - FIRST.Clearance + 0.05)
			t.expect(FakeWorld.contains(world, eye)).toBe(false)
		end)
	end)

	t.describe("FirstPerson.compose", function()
		t.it("is the third-person pose at 0, the eye looking along the aim at 1, in between otherwise", function()
			local third = CFrame.new(0, 10, 18)
			local eye = Vector3.new(0, 5.4, 0)
			local yaw, pitch = 0.4, -0.2
			t.expect(FirstPerson.compose(third, eye, yaw, pitch, 0, 0)).toBe(third)
			local first = FirstPerson.compose(third, eye, yaw, pitch, 0, 1)
			t.expect((first.Position - eye).Magnitude).toBeLessThan(1e-4)
			t.expect((first.LookVector - CameraMath.forward(yaw, pitch)).Magnitude).toBeLessThan(1e-4)
			local half = FirstPerson.compose(third, eye, yaw, pitch, 0, 0.5)
			local d = (half.Position - eye).Magnitude
			t.expect(d).toBeGreaterThan(0.1)
			t.expect(d).toBeLessThan((third.Position - eye).Magnitude)
		end)
	end)
end
