--!strict
--[[
	Admin dashboard 2026-10-14 (movement helper; PLAN §5.2 N5, D5 "the pad's aim assist at full strength on mouse"):
	the Auto Aim power in AimSolver (CameraController passes `admin` = the server-written AdminAutoAim attribute).
	  * without it (nil / false) deviceStrength and isAimed are exactly today's: mouse and keyboard get nothing;
	  * with it mouse and keyboard get the pad's strength and the pad's "aimed" rule (zoom, fire, the mouse moving),
	    whatever the AimAssist setting; pads and touch keep their own strength and rule (the setting no longer matters);
	  * closed loop as CameraController.applyLook runs it at 60 Hz: on mouse a still enemy near the crosshair is pulled
	    onto (slowly, capped) only with the power.
	(The task named Tests.Camera; the camera specs live in Tests.InputCamera, which the "Camera" filter matches.)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local AimSolver = require(CameraFolder.AimSolver)

type AimTarget = AimSolver.AimTarget

local ASSIST = CameraConfig.AimAssist
local RADIUS = PlayerConfig.Hurtbox.Radius
local KID = PlayerConfig.Hurtbox.KidHeight
local DT = 1 / 60

local function target(id: number, feet: Vector3): AimTarget
	return {
		Id = id,
		Feet = feet,
		Height = KID,
		Radius = RADIUS,
		Squid = false,
		Hidden = false,
		Protected = false,
	}
end

type Run = {
	Device: string,
	Setting: boolean,
	Admin: boolean?,
	Zoom: boolean?,
	Fire: boolean?,
	Stick: Vector2?, -- look input, radians/s
	Seconds: number,
}

-- CameraController.applyLook's assist on a fixed clock, third person, a still enemy ~5 degrees beside the crosshair 30
-- studs out. Returns the share of frames on the body, the frames with a pick and the fastest pull (degrees/s).
local function run(spec: Run): (number, number, number)
	local feet = Vector3.zero
	local body = Vector3.new(2.5, 0, -30)
	local yaw, pitch = 0, math.atan2(3.8 - 6.4, 30)
	local memory = AimSolver.newMemory()
	local strength = AimSolver.deviceStrength(spec.Device, spec.Setting, spec.Admin)
	local steer, time, frames, onBody, picked, fastest = 0, 0, 0, 0, 0, 0
	while time < spec.Seconds do
		local forward = CFrame.fromOrientation(pitch, yaw, 0).LookVector
		local camera = feet + Vector3.yAxis * CameraConfig.Pivot.KidHeight - forward * CameraConfig.Boom.Kid
		local origin = AimSolver.aimStart(camera, forward, feet)
		frames += 1
		if AimSolver.segmentCapsuleDistance(origin, origin + forward * 200, body, RADIUS, KID) < RADIUS then
			onBody += 1
		end
		local look = (spec.Stick or Vector2.zero) * DT
		steer = if look.Magnitude > math.rad(ASSIST.SteerMinSpeed) * DT then ASSIST.SteerGrace else math.max(0, steer - DT)
		local aimed = strength > 0 and AimSolver.isAimed(spec.Device, spec.Zoom == true, spec.Fire == true, steer > 0, spec.Admin)
		local pick: AimSolver.AssistPick? = nil
		local effect: AimSolver.AssistEffect? = nil
		if aimed then
			pick = AimSolver.pickAssistTarget(camera, forward, feet, { target(1, body) }, 64, nil)
			effect = AimSolver.updateMemory(memory, pick, strength, DT)
			if pick ~= nil then
				picked += 1
			end
		else
			AimSolver.updateMemory(memory, nil, 0)
		end
		local delta = look * AimSolver.friction(effect)
		yaw += delta.X
		pitch += delta.Y
		local trackYaw, trackPitch = AimSolver.tracking(effect, aimed)
		yaw += trackYaw
		pitch += trackPitch
		local pullYaw, pullPitch = AimSolver.magnetism(effect, pick, yaw, pitch, delta, DT)
		fastest = math.max(fastest, math.deg(Vector2.new(pullYaw, pullPitch).Magnitude / DT))
		yaw += pullYaw
		pitch += pullPitch
		time += DT
	end
	return onBody / frames, picked, fastest
end

return function(t: TestKit.Context)
	t.describe("deviceStrength", function()
		t.it("is today's without the power (nil or false): never mouse and keyboard", function()
			local function check(admin: boolean?)
				t.expect(AimSolver.deviceStrength("KeyboardMouse", true, admin)).toBe(0)
				t.expect(AimSolver.deviceStrength("KeyboardMouse", false, admin)).toBe(0)
				t.expect(AimSolver.deviceStrength("Gamepad", true, admin)).toBe(ASSIST.GamepadStrength)
				t.expect(AimSolver.deviceStrength("Gamepad", false, admin)).toBe(0)
				t.expect(AimSolver.deviceStrength("Touch", true, admin)).toBe(ASSIST.TouchStrength)
				t.expect(AimSolver.deviceStrength("Touch", false, admin)).toBe(0)
			end
			check(nil)
			check(false)
		end)

		t.it("gives mouse and keyboard the pad's strength with the power, whatever the setting", function()
			for _, setting in { true, false } do
				t.expect(AimSolver.deviceStrength("KeyboardMouse", setting, true)).toBe(ASSIST.GamepadStrength)
				t.expect(AimSolver.deviceStrength("Gamepad", setting, true)).toBe(ASSIST.GamepadStrength)
				t.expect(AimSolver.deviceStrength("Touch", setting, true)).toBe(ASSIST.TouchStrength)
				t.expect(AimSolver.deviceStrength("Unknown", setting, true)).toBe(0)
			end
			t.expect(ASSIST.GamepadStrength).toBeGreaterThan(0)
		end)
	end)

	t.describe("isAimed", function()
		t.it("never counts mouse and keyboard as aimed without the power", function()
			t.expect(AimSolver.isAimed("KeyboardMouse", true, true, true)).toBe(false)
			t.expect(AimSolver.isAimed("KeyboardMouse", true, true, true, nil)).toBe(false)
			t.expect(AimSolver.isAimed("KeyboardMouse", true, true, true, false)).toBe(false)
		end)

		t.it("uses the pad's rule for mouse and keyboard with the power (zoom, fire, the mouse moving)", function()
			t.expect(AimSolver.isAimed("KeyboardMouse", true, false, false, true)).toBe(true)
			t.expect(AimSolver.isAimed("KeyboardMouse", false, true, false, true)).toBe(true)
			t.expect(AimSolver.isAimed("KeyboardMouse", false, false, true, true)).toBe(true)
			t.expect(AimSolver.isAimed("KeyboardMouse", false, false, false, true)).toBe(false)
			-- pads and touch keep their own rule
			t.expect(AimSolver.isAimed("Gamepad", false, false, true, true)).toBe(true)
			t.expect(AimSolver.isAimed("Touch", false, false, true, true)).toBe(false)
			t.expect(AimSolver.isAimed("Touch", false, true, false, true)).toBe(true)
		end)
	end)

	t.describe("closed loop (CameraController.applyLook on mouse)", function()
		t.it("pulls slowly onto a still enemy near the crosshair only with the power", function()
			local offBody, offPicked = run({ Device = "KeyboardMouse", Setting = true, Zoom = true, Seconds = 2 })
			t.expect(offPicked).toBe(0)
			t.expect(offBody).toBe(0)
			local onBody, picked, fastest =
				run({ Device = "KeyboardMouse", Setting = false, Admin = true, Zoom = true, Seconds = 2 })
			t.expect(picked).toBeGreaterThan(100)
			t.expect(onBody).toBeGreaterThan(0.6) -- on the body within the first second ...
			t.expect(onBody).toBeLessThan(1) -- ... not at once (no snap)
			t.expect(fastest).toBeLessThan(ASSIST.MagnetMaxSpeed * ASSIST.GamepadStrength + 1e-6)
		end)

		t.it("matches the pad's assist exactly (same strength, same rule)", function()
			local padBody, padPicked, padFastest = run({ Device = "Gamepad", Setting = true, Fire = true, Seconds = 2 })
			local mouseBody, mousePicked, mouseFastest =
				run({ Device = "KeyboardMouse", Setting = false, Admin = true, Fire = true, Seconds = 2 })
			t.expect(mouseBody).toBe(padBody)
			t.expect(mousePicked).toBe(padPicked)
			t.expect(mouseFastest).toBe(padFastest)
		end)
	end)
end
