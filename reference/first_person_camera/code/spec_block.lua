
	-- (2026-10-10, the user's reference video) the wide view, the lean and the head bob
	t.describe("FirstPerson feel", function()
		t.it("widens the FOV by FovExtra in first person, eased with the blend and capped", function()
			t.expect(FirstPerson.fov(82, 0)).toBe(82)
			t.expect(FirstPerson.fov(82, 1)).toBeCloseTo(math.min(82 + FIRST.FovExtra, FIRST.FovMaxHorizontal), 1e-6)
			t.expect(FirstPerson.fov(82, 0.5)).toBeCloseTo(82 + (FirstPerson.fov(82, 1) - 82) / 2, 1e-6)
			t.expect(FirstPerson.fov(100, 1)).toBeLessThan(FIRST.FovMaxHorizontal + 1e-6)
		end)

		t.it("leans into a strafe and into a turn, never past LeanMax, without moving the aim", function()
			local yaw = 0
			local right = CameraMath.right(yaw)
			local strafeRight = FirstPerson.new()
			local feel
			for _ = 1, 120 do
				feel = FirstPerson.stepFeel(strafeRight, DT, right * FIRST.BobSpeed, yaw, false)
			end
			t.expect(math.deg(feel.Roll)).toBeCloseTo(-FIRST.LeanStrafe, 0.05) -- tilts right
			local turnLeft = FirstPerson.new()
			local turning = 0
			for _ = 1, 120 do
				turning += FIRST.LeanTurnRate * 2 * DT
				feel = FirstPerson.stepFeel(turnLeft, DT, Vector3.zero, turning, true)
			end
			t.expect(math.deg(feel.Roll)).toBeCloseTo(FIRST.LeanTurn, 0.05) -- tilts left
			local both = FirstPerson.new()
			turning = 0
			for _ = 1, 120 do
				turning -= FIRST.LeanTurnRate * 2 * DT
				feel = FirstPerson.stepFeel(both, DT, right * FIRST.BobSpeed * 3, turning, false)
			end
			t.expect(math.abs(math.deg(feel.Roll))).toBeLessThan(FIRST.LeanMax + 1e-3)
			local eye = Vector3.new(0, 3, 0)
			local plain = FirstPerson.compose(CFrame.identity, eye, 0.3, -0.1, 0, 1)
			local leaned = FirstPerson.compose(CFrame.identity, eye, 0.3, -0.1, 0, 1, { Roll = math.rad(6), Offset = Vector3.zero })
			t.expect((plain.LookVector - leaned.LookVector).Magnitude).toBeLessThan(1e-5)
			t.expect((plain.UpVector - leaned.UpVector).Magnitude).toBeGreaterThan(0.05)
		end)

		t.it("bobs the eye only while running on the ground, within BobHeight / BobSide", function()
			local state = FirstPerson.new()
			local lowest, widest = 0, 0
			for _ = 1, 240 do
				local feel = FirstPerson.stepFeel(state, DT, Vector3.new(0, 0, -FIRST.BobSpeed), 0, true)
				lowest = math.min(lowest, feel.Offset.Y)
				widest = math.max(widest, math.abs(feel.Offset.X))
			end
			t.expect(-lowest).toBeGreaterThan(FIRST.BobHeight * 0.5)
			t.expect(-lowest).toBeLessThan(FIRST.BobHeight + 1e-4)
			t.expect(widest).toBeLessThan(FIRST.BobSide + 1e-4)
			local airborne = FirstPerson.new()
			local feel
			for _ = 1, 240 do
				feel = FirstPerson.stepFeel(airborne, DT, Vector3.new(0, 0, -FIRST.BobSpeed), 0, false)
			end
			t.expect(feel.Offset.Magnitude).toBeLessThan(1e-4)
		end)
	end)
