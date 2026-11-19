--!strict
-- Pure camera math: Hor+ FOV conversion, exact springs, frame-rate independent smoothing, easing,
-- angle wrapping, the yaw/pitch convention and the recoil/shake effects (INKWAVE_Movement.md §1, §14).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local CameraEffects = require(CameraFolder.CameraEffects)
local CameraMath = require(CameraFolder.CameraMath)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local Spring = require(ReplicatedStorage.Shared.Utilities.Spring)

local ASPECT = CameraConfig.Fov.ReferenceAspect

return function(t: TestKit.Context)
	t.describe("Hor+ FOV conversion", function()
		t.it("turns the 82 degree horizontal default into about 52.1 degrees vertical", function()
			local vertical = CameraMath.horizontalToVerticalFov(82, ASPECT)
			t.expect(vertical).toBeCloseTo(52.11, 0.02)
			-- the documented formula, written independently
			t.expect(vertical).toBeCloseTo(math.deg(2 * math.atan(math.tan(math.rad(41)) * 9 / 16)), 1e-5)
		end)

		t.it("maps the 65..100 settings range to about 39.4..67.7 degrees", function()
			t.expect(CameraMath.horizontalToVerticalFov(65, ASPECT)).toBeCloseTo(39.4, 0.05)
			t.expect(CameraMath.horizontalToVerticalFov(100, ASPECT)).toBeCloseTo(67.7, 0.05)
		end)

		t.it("is monotonic and equals the horizontal FOV at a 1:1 reference", function()
			t.expect(CameraMath.horizontalToVerticalFov(90, 1)).toBeCloseTo(90, 1e-5)
			t.expect(CameraMath.horizontalToVerticalFov(70, ASPECT)).toBeLessThan(
				CameraMath.horizontalToVerticalFov(71, ASPECT)
			)
		end)
	end)

	t.describe("rig smoothing primitives (Shared/Utilities Spring + MathUtil)", function()
		t.it("the boom/follow spring is exact: one 30 fps step equals eight 240 fps steps", function()
			local x1, v1 = Spring.step(0, 0, 10, 30, 1 / 30)
			local x2, v2 = 0, 0
			for _ = 1, 8 do
				x2, v2 = Spring.step(x2, v2, 10, 30, 1 / 240)
			end
			t.expect(x1).toBeCloseTo(x2, 1e-5)
			t.expect(v1).toBeCloseTo(v2, 1e-5)
		end)

		t.it("the landing-dip spring (omega 13, zeta 0.82) rings once and stays stable at 10 fps", function()
			local x, v = 0, -1.8
			local low = 0
			for _ = 1, 30 do
				x, v = Spring.stepDamped(x, v, 0, 13, 0.82, 1 / 10)
				low = math.min(low, x)
			end
			t.expect(low).toBeLessThan(0)
			t.expect(math.abs(x)).toBeLessThan(1e-3)
		end)

		t.it("the shoulder slide uses a falling smoothstep edge", function()
			t.expect(MathUtil.smoothstep(11.2, 4, 11.2)).toBe(0)
			t.expect(MathUtil.smoothstep(11.2, 4, 4)).toBe(1)
			t.expect(MathUtil.smoothstep(11.2, 4, 7.6)).toBeCloseTo(0.5, 1e-5)
		end)
	end)

	t.describe("easing and noise", function()
		t.it("easeInOutCubic runs 0 -> 0.5 -> 1 symmetrically", function()
			t.expect(CameraMath.easeInOutCubic(0)).toBe(0)
			t.expect(CameraMath.easeInOutCubic(0.5)).toBeCloseTo(0.5, 1e-5)
			t.expect(CameraMath.easeInOutCubic(1)).toBeCloseTo(1, 1e-5)
			t.expect(CameraMath.easeInOutCubic(0.25) + CameraMath.easeInOutCubic(0.75)).toBeCloseTo(1, 1e-5)
		end)

		t.it("noise stays within [-1, 1]", function()
			for step = 0, 400 do
				local value = CameraMath.noise(step * 0.37, 37.5)
				t.expect(math.abs(value)).toBeLessThanOrEqual(1)
			end
		end)
	end)

	t.describe("yaw/pitch convention", function()
		t.it("forward and right match Roblox CFrame orientation", function()
			local rng = Random.new(20260929)
			for _ = 1, 25 do
				local yaw = rng:NextNumber(-math.pi, math.pi)
				local pitch = rng:NextNumber(-1, 1)
				local orientation = CFrame.fromOrientation(pitch, yaw, 0)
				t.expect(CameraMath.forward(yaw, pitch)).toBeCloseTo(orientation.LookVector, 1e-5)
				t.expect(CameraMath.right(yaw)).toBeCloseTo(CFrame.Angles(0, yaw, 0).RightVector, 1e-5)
				local backYaw, backPitch = CameraMath.yawPitchFromDirection(orientation.LookVector)
				t.expect(MathUtil.angleDiff(backYaw, yaw)).toBeCloseTo(0, 1e-5)
				t.expect(backPitch).toBeCloseTo(pitch, 1e-5)
			end
		end)

		t.it("yaw 0 looks down -Z and positive yaw turns left", function()
			t.expect(CameraMath.forward(0, 0)).toBeCloseTo(Vector3.new(0, 0, -1), 1e-5)
			t.expect(CameraMath.forward(math.pi / 2, 0)).toBeCloseTo(Vector3.new(-1, 0, 0), 1e-5)
			t.expect(CameraMath.forward(0, 0.5).Y).toBeGreaterThan(0)
		end)
	end)

	t.describe("recoil", function()
		t.it("adds 55 rad/s of kick per unit, capped at 3 rad/s", function()
			local recoil = CameraEffects.newRecoil()
			CameraEffects.addRecoil(recoil, 0.012) -- blaster
			t.expect(recoil.Velocity).toBeCloseTo(0.66, 1e-6)
			CameraEffects.addRecoil(recoil, 1)
			t.expect(recoil.Velocity).toBeCloseTo(3, 1e-6)
		end)

		t.it("kicks the view up, clamps it to +2 degrees and settles", function()
			local recoil = CameraEffects.newRecoil()
			CameraEffects.addRecoil(recoil, 1)
			local peak = 0
			for _ = 1, 60 do
				peak = math.max(peak, CameraEffects.stepRecoil(recoil, 1 / 60))
			end
			t.expect(peak).toBeCloseTo(math.rad(CameraConfig.Recoil.MaxKick), 1e-5)
			t.expect(CameraEffects.stepRecoil(recoil, 1 / 60)).toBeCloseTo(0, 1e-4)
		end)
	end)

	t.describe("trauma shake", function()
		t.it("falls off from 4 m (16 studs) to nothing at 26 m (104 studs)", function()
			t.expect(CameraEffects.shakeFalloff(0)).toBe(1)
			t.expect(CameraEffects.shakeFalloff(16)).toBe(1)
			t.expect(CameraEffects.shakeFalloff(60)).toBeCloseTo(0.5, 1e-5)
			t.expect(CameraEffects.shakeFalloff(104)).toBe(0)
			t.expect(CameraEffects.shakeFalloff(500)).toBe(0)
		end)

		t.it("feeds trauma in at 14/s, then decays at 2.1/s", function()
			local shake = CameraEffects.newShake()
			CameraEffects.addShake(shake, 0.6)
			t.expect(shake.Pending).toBeCloseTo(0.45, 1e-5)
			CameraEffects.stepShake(shake, 1 / 60)
			t.expect(shake.Trauma).toBeCloseTo(14 / 60, 1e-5)
			CameraEffects.stepShake(shake, 1 / 60) -- feeds the remaining 0.2167: trauma 0.45
			t.expect(shake.Trauma).toBeCloseTo(0.45, 1e-5)
			for _ = 1, 9 do
				CameraEffects.stepShake(shake, 1 / 60)
			end
			t.expect(shake.Trauma).toBeCloseTo(0.45 - 9 * 2.1 / 60, 1e-5)
			CameraEffects.addShake(shake, 1, 200) -- too far away
			t.expect(shake.Pending).toBe(0)
		end)

		t.it("never exceeds full trauma and leaves the pose alone at zero intensity", function()
			local shake = CameraEffects.newShake()
			for _ = 1, 5 do
				CameraEffects.addShake(shake, 1)
				CameraEffects.stepShake(shake, 1 / 10)
			end
			t.expect(shake.Trauma).toBeLessThanOrEqual(1)
			local pose = CFrame.new(1, 2, 3)
			t.expect(CameraEffects.applyShake(pose, 1, 0)).toBe(pose)
			local shaken = CameraEffects.applyShake(pose, 1.3, 1)
			t.expect((shaken.Position - pose.Position).Magnitude).toBeLessThanOrEqual(math.sqrt(2) * 0.1 + 1e-9)
			t.expect(shaken.LookVector:Dot(pose.LookVector)).toBeGreaterThan(math.cos(math.rad(2)))
		end)
	end)
end
