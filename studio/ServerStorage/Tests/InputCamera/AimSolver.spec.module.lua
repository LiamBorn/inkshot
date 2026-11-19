--!strict
-- Aim ray start, crosshair target, bullet magnetism and aim assist (INKWAVE_Movement.md §14.7, §14.8).
-- (2026-10-11, user request: "Aim Assist to be actually working ... only for console and Mobile Players") the assist's
-- device gate, the per-device "aimed" rule, the slow capped pull (magnetism) and the aim-origin angles, closed-loop in
-- third and first person: a still enemy near the crosshair is reached, a sweep passes through, steering away wins.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local CameraFolder = StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController
local AimSolver = require(CameraFolder.AimSolver)
local CameraMath = require(CameraFolder.CameraMath)

type AimTarget = AimSolver.AimTarget

local RADIUS = PlayerConfig.Hurtbox.Radius
local KID = PlayerConfig.Hurtbox.KidHeight

local function target(id: number, feet: Vector3, overrides: { [string]: any }?): AimTarget
	local value: { [string]: any } = {
		Id = id,
		Feet = feet,
		Height = KID,
		Radius = RADIUS,
		Squid = false,
		Hidden = false,
		Protected = false,
	}
	local extra: { [string]: any } = overrides or {}
	for key, item in extra do
		value[key] = item
	end
	return value :: any
end

return function(t: TestKit.Context)
	t.describe("aim ray start", function()
		t.it("starts level with the player so nothing between camera and player blocks the aim", function()
			local start = AimSolver.aimStart(Vector3.new(0, 10, 20), Vector3.new(0, 0, -1), Vector3.zero)
			t.expect(start).toBeCloseTo(Vector3.new(0, 10, 0), 1e-5)
		end)

		t.it("never starts behind the camera and falls back to the camera without a subject", function()
			local camera = Vector3.new(0, 10, 20)
			t.expect(AimSolver.aimStart(camera, Vector3.new(0, 0, -1), Vector3.new(0, 0, 40))).toBe(camera)
			t.expect(AimSolver.aimStart(camera, Vector3.new(0, 0, -1), nil)).toBe(camera)
		end)
	end)

	t.describe("crosshair target and magnetism", function()
		t.it("measures segment-to-capsule distance", function()
			local through = AimSolver.segmentCapsuleDistance(Vector3.new(-10, 3, 0), Vector3.new(10, 3, 0), Vector3.zero, RADIUS, KID)
			t.expect(through).toBeCloseTo(0, 1e-5)
			local _, along = AimSolver.segmentCapsuleDistance(Vector3.new(-10, 3, 0), Vector3.new(10, 3, 0), Vector3.zero, RADIUS, KID)
			t.expect(along).toBeCloseTo(0.5, 1e-5)
			local beside = AimSolver.segmentCapsuleDistance(Vector3.new(-10, 3, 3), Vector3.new(10, 3, 3), Vector3.zero, RADIUS, KID)
			t.expect(beside).toBeCloseTo(3, 1e-5)
			local above = AimSolver.segmentCapsuleDistance(Vector3.new(-10, 10, 0), Vector3.new(10, 10, 0), Vector3.zero, RADIUS, KID)
			t.expect(above).toBeCloseTo(10 - (KID - RADIUS), 1e-5)
		end)

		t.it("finds the visible body under the crosshair before the world hit", function()
			local start = Vector3.new(0, 5, 0)
			local forward = Vector3.new(0, 0, -1)
			local near = target(1, Vector3.new(0.5, 0, -30))
			local hidden = target(2, Vector3.new(0, 0, -20), { Hidden = true })
			local found, distance = AimSolver.findCrosshairTarget(start, forward, 280, { hidden, near })
			t.expect(found).toBe(near)
			t.expect(distance).toBeCloseTo(30, 0.01)
			local blocked = AimSolver.findCrosshairTarget(start, forward, 10, { near })
			t.expect(blocked).toBeNil()
			local wide = AimSolver.findCrosshairTarget(start, forward, 280, { target(3, Vector3.new(3, 0, -30)) })
			t.expect(wide).toBeNil()
			local far = AimSolver.findCrosshairTarget(start, forward, 280, { target(4, Vector3.new(0, 0, -150)) })
			t.expect(far).toBeNil() -- beyond the 136-stud on-target reach
		end)

		t.it("magnetism moves the aim point onto the body axis at crosshair height, within the body", function()
			local body = target(1, Vector3.new(0.5, 0, -30))
			local level = AimSolver.magnetize(Vector3.new(0, 5, 0), Vector3.new(0, 0, -1), 30, body)
			t.expect(level).toBeCloseTo(Vector3.new(0.5, 5, -30), 1e-5)
			local upward = Vector3.new(0, 0.5, -1).Unit
			local high = AimSolver.magnetize(Vector3.new(0, 5, 0), upward, 30, body)
			t.expect(high.Y).toBeCloseTo(KID - CameraConfig.Aim.MagnetHeadMargin, 1e-5)
			local low = AimSolver.magnetize(Vector3.new(0, 5, 0), Vector3.new(0, -0.5, -1).Unit, 30, body)
			t.expect(low.Y).toBeCloseTo(CameraConfig.Aim.MagnetFeetMargin, 1e-5)
		end)
	end)

	t.describe("aim assist", function()
		local camera = Vector3.new(0, 8, 18)
		local forward = (Vector3.new(0, 3.8, -30) - camera).Unit
		local player = Vector3.zero

		t.it("picks a target near the crosshair inside the body-width cone", function()
			local enemy = target(7, Vector3.new(0.5, 0, -30))
			local pick = AimSolver.pickAssistTarget(camera, forward, player, { enemy }, 48, nil)
			t.expect(pick).never.toBeNil()
			if pick ~= nil then
				t.expect(pick.Target).toBe(enemy)
				t.expect(pick.Closeness).toBeGreaterThan(0.9)
				local expectedYaw, expectedPitch = CameraMath.yawPitchFromDirection(Vector3.new(0.5, 3.8, -30) - camera)
				t.expect(pick.Yaw).toBeCloseTo(expectedYaw, 1e-5)
				t.expect(pick.Pitch).toBeCloseTo(expectedPitch, 1e-5)
			end
		end)

		t.it("skips targets outside the cone, out of range, protected, hidden or out of sight", function()
			local wide = target(1, Vector3.new(8, 0, -30))
			t.expect(AimSolver.pickAssistTarget(camera, forward, player, { wide }, 48, nil)).toBeNil()
			local enemy = target(2, Vector3.new(0.5, 0, -30))
			t.expect(AimSolver.pickAssistTarget(camera, forward, player, { enemy }, 16, nil)).toBeNil()
			local protected = target(3, Vector3.new(0.5, 0, -30), { Protected = true })
			local hidden = target(4, Vector3.new(0.5, 0, -30), { Hidden = true })
			t.expect(AimSolver.pickAssistTarget(camera, forward, player, { protected, hidden }, 48, nil)).toBeNil()
			local function blocked(_from: Vector3, _to: Vector3): boolean
				return false
			end
			t.expect(AimSolver.pickAssistTarget(camera, forward, player, { enemy }, 48, blocked)).toBeNil()
		end)

		t.it("prefers the better-centred target and uses the squid aim height", function()
			local offCentre = target(1, Vector3.new(1.5, 0, -30))
			local centred = target(2, Vector3.new(0.2, 0, -30))
			local pick = AimSolver.pickAssistTarget(camera, forward, player, { offCentre, centred }, 48, nil)
			t.expect(pick and pick.Target).toBe(centred)
			local squidForward = (Vector3.new(0, 1.2, -30) - camera).Unit
			local squid = target(3, Vector3.new(0, 0, -30), { Squid = true, Height = PlayerConfig.Hurtbox.SquidHeight })
			local squidPick = AimSolver.pickAssistTarget(camera, squidForward, player, { squid }, 48, nil)
			t.expect(squidPick and squidPick.Closeness).toBe(1)
		end)

		t.it("assist range follows the weapon: min(128, range * 1.15 + 8)", function()
			t.expect(AimSolver.assistRange(48)).toBeCloseTo(63.2, 1e-5)
			t.expect(AimSolver.assistRange(400)).toBe(128)
		end)

		t.it("friction slows look near a target and tracking follows it while engaging", function()
			t.expect(AimSolver.friction(nil)).toBe(1)
			local memory = AimSolver.newMemory()
			local enemy = target(9, Vector3.new(0.5, 0, -30))
			local first = AimSolver.updateMemory(memory, { Target = enemy, Yaw = 0.1, Pitch = -0.05, Closeness = 1 }, 1)
			t.expect(first and first.PrevValid).toBe(false)
			t.expect(AimSolver.friction(first)).toBeCloseTo(CameraConfig.AimAssist.FrictionMin, 1e-5)
			local second = AimSolver.updateMemory(memory, { Target = enemy, Yaw = 0.12, Pitch = -0.04, Closeness = 0.5 }, 1)
			t.expect(second and second.PrevValid).toBe(true)
			local trackYaw, trackPitch = AimSolver.tracking(second, true)
			t.expect(trackYaw).toBeCloseTo(0.02 * 0.42 * 0.5, 1e-5)
			t.expect(trackPitch).toBeCloseTo(0.01 * 0.42 * 0.5 * 0.7, 1e-5)
			local idleYaw, idlePitch = AimSolver.tracking(second, false)
			t.expect(idleYaw).toBe(0)
			t.expect(idlePitch).toBe(0)
			local other = target(10, Vector3.new(0, 0, -30))
			local switched = AimSolver.updateMemory(memory, { Target = other, Yaw = 0.5, Pitch = 0, Closeness = 1 }, 1)
			t.expect(switched and switched.PrevValid).toBe(false)
			t.expect(AimSolver.updateMemory(memory, nil, 1)).toBeNil()
		end)
	end)

	-- (2026-10-11) The assist as CameraController applies it each frame (applyLook), on a fixed 60 Hz clock.
	t.describe("aim assist: console and mobile only, while aimed, a slow pull", function()
		local ASSIST = CameraConfig.AimAssist
		local DT = 1 / 60

		-- The camera for an aim (yaw, pitch) of a player standing at `feet`: third person = the boom behind the pivot.
		local function cameraFor(feet: Vector3, yaw: number, pitch: number, first: boolean?): (Vector3, Vector3)
			local forward = CFrame.fromOrientation(pitch, yaw, 0).LookVector
			if first then
				return feet + Vector3.yAxis * CameraConfig.FirstPerson.EyeHeight, forward
			end
			return feet + Vector3.yAxis * CameraConfig.Pivot.KidHeight - forward * CameraConfig.Boom.Kid, forward
		end

		type Run = {
			Device: string,
			Zoom: boolean?,
			Fire: boolean?,
			Stick: Vector2?, -- look input, radians/s
			First: boolean?,
			Target: (time: number) -> Vector3,
			Yaw: number?,
			Pitch: number?,
			Seconds: number,
		}

		-- Steps applyLook's assist; returns the share of frames the crosshair ray was on the body, the frames with a
		-- pick and the fastest pull (degrees/s).
		local function run(spec: Run): (number, number, number)
			local feet = Vector3.zero
			local yaw, pitch = spec.Yaw or 0, spec.Pitch or math.atan2(3.8 - 6.4, 30)
			local memory = AimSolver.newMemory()
			local strength = AimSolver.deviceStrength(spec.Device, true)
			local steer, time, frames, onBody, picked, fastest = 0, 0, 0, 0, 0, 0
			while time < spec.Seconds do
				local camera, forward = cameraFor(feet, yaw, pitch, spec.First)
				local body = spec.Target(time)
				local origin = AimSolver.aimStart(camera, forward, feet)
				frames += 1
				if AimSolver.segmentCapsuleDistance(origin, origin + forward * 200, body, RADIUS, KID) < RADIUS then
					onBody += 1
				end
				local look = (spec.Stick or Vector2.zero) * DT
				steer = if look.Magnitude > math.rad(ASSIST.SteerMinSpeed) * DT then ASSIST.SteerGrace else math.max(0, steer - DT)
				local aimed = strength > 0 and AimSolver.isAimed(spec.Device, spec.Zoom == true, spec.Fire == true, steer > 0)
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

		local function still(): Vector3
			return Vector3.new(2.5, 0, -30) -- about 5 degrees beside the crosshair, 30 studs out
		end

		t.it("is for gamepads and touch only: never mouse and keyboard, never with the setting off", function()
			t.expect(AimSolver.deviceStrength("Gamepad", true)).toBe(ASSIST.GamepadStrength)
			t.expect(AimSolver.deviceStrength("Touch", true)).toBe(ASSIST.TouchStrength)
			t.expect(AimSolver.deviceStrength("KeyboardMouse", true)).toBe(0)
			t.expect(AimSolver.deviceStrength("Gamepad", false)).toBe(0)
			t.expect(AimSolver.deviceStrength("Touch", false)).toBe(0)
			t.expect(AimSolver.deviceStrength("Unknown", true)).toBe(0)
			t.expect((ASSIST :: any).KeyboardMouseStrength).toBeNil()
			local onBody, picked = run({ Device = "KeyboardMouse", Zoom = true, Fire = true, Stick = Vector2.new(0.05, 0), Target = still, Seconds = 1 })
			t.expect(picked).toBe(0)
			t.expect(onBody).toBe(0)
		end)

		t.it("counts as aimed: pad zoom / fire / right stick, touch zoom / fire (a plain drag is free)", function()
			t.expect(AimSolver.isAimed("Gamepad", true, false, false)).toBe(true)
			t.expect(AimSolver.isAimed("Gamepad", false, true, false)).toBe(true)
			t.expect(AimSolver.isAimed("Gamepad", false, false, true)).toBe(true)
			t.expect(AimSolver.isAimed("Gamepad", false, false, false)).toBe(false)
			t.expect(AimSolver.isAimed("Touch", true, false, false)).toBe(true)
			t.expect(AimSolver.isAimed("Touch", false, true, false)).toBe(true)
			t.expect(AimSolver.isAimed("Touch", false, false, true)).toBe(false)
			t.expect(AimSolver.isAimed("KeyboardMouse", true, true, true)).toBe(false)
			local _, idle = run({ Device = "Gamepad", Target = still, Seconds = 1 })
			t.expect(idle).toBe(0) -- not aimed: nothing
			local _, drag = run({ Device = "Touch", Stick = Vector2.new(0.05, 0), Target = still, Seconds = 1 })
			t.expect(drag).toBe(0)
		end)

		t.it("slowly pulls the aim onto a still enemy near the crosshair, third and first person, pad and touch", function()
			local cases: { Run } = {
				{ Device = "Gamepad", Zoom = true, Target = still, Seconds = 2 },
				{
					Device = "Gamepad",
					Fire = true,
					Target = still,
					Seconds = 2,
					First = true,
					Pitch = math.atan2(3.8 - CameraConfig.FirstPerson.EyeHeight, 30),
				},
				{ Device = "Touch", Fire = true, Target = still, Seconds = 2 },
			}
			for _, case in cases do
				local onBody, picked, fastest = run(case)
				t.expect(picked).toBeGreaterThan(100) -- picked the whole time
				t.expect(onBody).toBeGreaterThan(0.6) -- on the body within the first second ...
				t.expect(onBody).toBeLessThan(1) -- ... not at once (no snap)
				t.expect(fastest).toBeLessThan(ASSIST.MagnetMaxSpeed + 1e-6)
			end
		end)

		t.it("helps follow a moving enemy, never follows one alone and never holds a sweeping stick", function()
			local function walker(time: number): Vector3
				return Vector3.new(8 * time, 0, -30) -- about 15 degrees/s across the view
			end
			local rate = 8 / 30
			local unaided = run({ Device = "KeyboardMouse", Zoom = true, Stick = Vector2.new(-rate * 0.7, 0), Target = walker, Seconds = 1.5 })
			local aided = run({ Device = "Gamepad", Zoom = true, Stick = Vector2.new(-rate * 0.7, 0), Target = walker, Seconds = 1.5 })
			t.expect(aided).toBeGreaterThan(unaided + 0.3) -- the stick at 70 % of the enemy's speed stays on far longer
			local alone = run({ Device = "Gamepad", Zoom = true, Target = walker, Seconds = 1.5 })
			t.expect(alone).toBeLessThan(0.5) -- without the player's own aim the enemy gets away (not too strong)
			local sweep = run({
				Device = "Gamepad",
				Zoom = true,
				Yaw = math.rad(20),
				Stick = Vector2.new(-1.5, 0),
				Target = function()
					return Vector3.new(0, 0, -30)
				end,
				Seconds = 0.6,
			})
			t.expect(sweep).toBeLessThan(0.3) -- a fast turn passes over the enemy: no lock
		end)

		t.it("pulls gently: nothing inside the dead zone, on a brand-new target or against the player's stick; capped", function()
			local enemy = target(5, Vector3.new(0, 0, -30))
			local pick: AimSolver.AssistPick =
				{ Target = enemy, Yaw = 0.1, Pitch = 0, Closeness = 1, AimYaw = 0.1, AimPitch = 0, Distance = 30 }
			local memory = AimSolver.newMemory()
			local fresh = AimSolver.updateMemory(memory, pick, 1, 0)
			local y0, p0 = AimSolver.magnetism(fresh, pick, 0, 0, Vector2.zero, DT)
			t.expect(y0).toBe(0) -- ramps in
			t.expect(p0).toBe(0)
			local settled = AimSolver.updateMemory(memory, pick, 1, ASSIST.MagnetRampTime)
			local y1 = AimSolver.magnetism(settled, pick, 0, 0, Vector2.zero, DT)
			t.expect(y1).toBeGreaterThan(0) -- toward the target (yaw + = left)
			t.expect(y1).toBeLessThan(math.rad(ASSIST.MagnetMaxSpeed) * DT + 1e-9)
			local away = AimSolver.magnetism(settled, pick, 0, 0, Vector2.new(-0.02, 0), DT)
			t.expect(away).toBe(0) -- steering away: the player wins
			local toward = AimSolver.magnetism(settled, pick, 0, 0, Vector2.new(0.02, 0), DT)
			t.expect(toward).toBeGreaterThan(0)
			local inside = AimSolver.magnetism(settled, pick, 0.1 - math.atan2(ASSIST.MagnetDeadZone, 30) * 0.5, 0, Vector2.zero, DT)
			t.expect(inside).toBe(0) -- close enough to the body axis: left alone
			t.expect((AimSolver.magnetism(nil, pick, 0, 0, Vector2.zero, DT))).toBe(0)
			t.expect((AimSolver.magnetism(settled, nil, 0, 0, Vector2.zero, DT))).toBe(0)
		end)

		t.it("measures the target from the aim origin, so turning a third-person camera is not target motion", function()
			local enemy = target(6, Vector3.new(0.5, 0, -30))
			local feet = Vector3.zero
			local memory = AimSolver.newMemory()
			local pitch = math.atan2(3.8 - 6.4, 30)
			local camera, forward = cameraFor(feet, 0, pitch)
			local first = AimSolver.pickAssistTarget(camera, forward, feet, { enemy }, 64, nil)
			t.expect(first and first.AimYaw).never.toBeNil()
			t.expect(first and first.Distance).never.toBeNil()
			AimSolver.updateMemory(memory, first, 1, DT)
			local turned, turnedForward = cameraFor(feet, math.rad(1), pitch) -- the camera orbits its pivot by 1 degree
			local second = AimSolver.pickAssistTarget(turned, turnedForward, feet, { enemy }, 64, nil)
			local effect = AimSolver.updateMemory(memory, second, 1, DT)
			t.expect(effect and effect.PrevValid).toBe(true)
			local moved = if effect ~= nil then math.abs(effect.DeltaYaw) else math.huge
			t.expect(moved).toBeLessThan(math.rad(0.15)) -- seen from the camera it would be ~0.37 degrees
		end)
	end)
end
