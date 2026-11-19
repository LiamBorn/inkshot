EDITS = [
    (
        "--!strict\n-- Aim ray start, crosshair target, bullet magnetism and aim assist (INKWAVE_Movement.md §14.7, §14.8).\n",
        "--!strict\n-- Aim ray start, crosshair target, bullet magnetism and aim assist (INKWAVE_Movement.md §14.7, §14.8).\n"
        "-- (2026-10-11, user request: \"Aim Assist to be actually working ... only for console and Mobile Players\") the assist's\n"
        "-- device gate, the per-device \"aimed\" rule, the slow capped pull (magnetism) and the aim-origin angles, closed-loop in\n"
        "-- third and first person: a still enemy near the crosshair is reached, a sweep passes through, steering away wins.\n",
    ),
    (
        "\t\t\tt.expect(AimSolver.updateMemory(memory, nil, 1)).toBeNil()\n\t\tend)\n\tend)\nend",
        """\t\t\tt.expect(AimSolver.updateMemory(memory, nil, 1)).toBeNil()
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
end""",
    ),
]
