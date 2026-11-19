		t.it("(motion v2 polish) the crane turns once and smoothly from every facing, with no flip toward the own base and no speed step at e 0.85", function()
			if MapCamera.Crane.Path ~= "Framed" then
				t.expect(MapCamera.Crane.Path).toBe("LookAt") -- V1 / Lean: the look-at crane, unchanged
				return
			end
			local stage = stageOf(STAGES[1])
			local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
			local room = MapCamera.lookRoom(fit, stage)
			local failures: { string } = {}
			-- MapController's replay (crane open factor, settle, orbit, blend with the turn fed back): open, hold, close,
			-- 16 facings x 3 spots (the own base's end, the middle, a side) x 3 cursors x 30 / 60 / 144 fps, the gameplay
			-- camera looking 60 degrees down to 66 up ((polish 2 fix round 1) also level, +10, +20 and +45: the upward tip
			-- peaks near 1260 deg/s at +66, 1160 at +30)
			local SPOTS = { Vector3.new(0, 4, 150), Vector3.new(0, 4, 0), Vector3.new(80, 4, 60) }
			local CURSORS = { Vector2.zero, Vector2.new(1, 0), Vector2.new(-0.8, -0.6) }
			-- (polish 2) the "Framed" crane keeps the look-at crane's framing, so it tips the view down onto the stage as the
			-- lens starts climbing and turns a sideways view toward it early: about 1060 deg/s at worst (17.7 degrees a frame
			-- at 60 fps; the look-at crane: 9300, and 155 degrees in one frame facing the own base), about 630 facing the
			-- stage's way; a half-turn (facing the own base) swings round evenly at about 960
			local MAX_SPEED = math.rad(1300) -- per second (under 22 degrees a frame at 60 fps)
			local MAX_AWAY = math.rad(800) -- facing the stage shot's way, 12 degrees down (about 630)
			local MAX_ACCEL = math.rad(32000) -- per second squared (about 25400 at worst; the look-at crane: 140k-3M)
			for _, fps in { 30, 60, 144 } do
				local dt = 1 / fps
				local openFrames = math.ceil((MAP.OpenTime + 0.3) * fps)
				for s, spot in SPOTS do
					for i = 0, 15 do
						for _, pitch in { -60, -12, 0, 10, 20, 30, 45, 66 } do
							local gameplay = gameplayFacing(spot, 22.5 * i, pitch)
							for c, cursor in CURSORS do
								local settled = MapCamera.lookGoal(fit, cursor, room)
								local k, since, turn = 0, nil, nil
								local last: CFrame? = nil
								local lastSpin: Vector3? = nil
								local speedPeak, accelPeak = 0, 0
								for frame = 1, openFrames + math.ceil((MAP.CloseTime + 0.05) * fps) do
									local opening = frame <= openFrames
									k = MapCursor.stepOpen(k, opening, MapCamera.craneDt(dt, opening))
									if since ~= nil then
										since += dt
									elseif k >= 1 then
										since = 0
									end
									local pose, look = MapCamera.lookPose(fit, settled, MapCamera.craneOrbit(k, since))
									local cframe, _, taken = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, turn)
									turn = taken
									if last ~= nil then
										local spin = spinBetween(last :: CFrame, cframe) / dt
										speedPeak = math.max(speedPeak, turnBetween(last :: CFrame, cframe) / dt)
										if lastSpin ~= nil then
											accelPeak = math.max(accelPeak, (spin - (lastSpin :: Vector3)).Magnitude / dt)
										end
										lastSpin = spin
									end
									last = cframe
									if k <= 0 and not opening then
										break
									end
								end
								local where = string.format("%d fps, spot %d, facing %.1f, pitch %d, cursor %d", fps, s, 22.5 * i, pitch, c)
								if speedPeak > (if i == 0 and pitch == -12 then MAX_AWAY else MAX_SPEED) then
									table.insert(failures, string.format("%s: turned %.0f deg/s (%.1f deg in a frame)", where, math.deg(speedPeak), math.deg(speedPeak * dt)))
								end
								if accelPeak > MAX_ACCEL then
									table.insert(failures, string.format("%s: angular acceleration %.0f deg/s^2", where, math.deg(accelPeak)))
								end
							end
						end
					end
				end
			end
			-- no speed step anywhere along the crane (the look-at crane's roll carry and its e > 0.85 lerp closed the
			-- last 15 % twice: x1.9 at e 0.85; (polish 2) "Framed" has no joins at all): the speed sampled densely along the
			-- open factor, a settled tilted tray, the gameplay camera 12 degrees down, 66 up or ((polish 2 fix round 1) the
			-- upward tip and its hand-back) 20 up
			local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(1, 0), room))
			for _, sample in { 0, 45, 90, 135, 180, 1000, 1045, 1090, 1135, 1180, 2000, 2045, 2090, 2135, 2180 } do
				local heading = sample % 1000
				local gameplay = gameplayFacing(Vector3.new(0, 4, 0), heading, if sample >= 2000 then 20 elseif sample >= 1000 then 66 else -12)
				local function at(k: number): CFrame
					return (MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k)))
				end
				local delta = 0.0025
				local speeds: { number } = {}
				for j = 0, math.floor(0.98 / delta) do
					local k = 0.01 + j * delta
					table.insert(speeds, turnBetween(at(k), at(k + delta)) / delta)
				end
				local peak, jump = 0, 0
				for j, speed in speeds do
					peak = math.max(peak, speed)
					if j > 1 then
						jump = math.max(jump, math.abs(speed - speeds[j - 1]))
					end
				end
				if jump > 0.03 * peak then
					table.insert(failures, string.format("facing %d (sample %d): the turn speed jumps %.1f %% of its peak between neighbours", heading, sample, jump / peak * 100))
				end
				local k85 = 1 - (2 * 0.15) ^ (1 / 3) / 2 -- e 0.85
				local below = turnBetween(at(k85 - 0.004), at(k85 - 0.002))
				local above = turnBetween(at(k85 + 0.002), at(k85 + 0.004))
				if math.abs(above / below - 1) > 0.1 then
					table.insert(failures, string.format("facing %d (sample %d): the turn speed steps x%.2f at e 0.85", heading, sample, above / below))
				end
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; ", 1, math.min(#failures, 10)))
			end
		end)

		t.it("(motion v2 polish fix) the crane keeps the stage in frame as it climbs from the stage's way or sideways", function()
			if MapCamera.Crane.Path ~= "Framed" then
				t.expect(MapCamera.Crane.Path).toBe("LookAt")
				return
			end
			-- (polish 2) the "Framed" crane's knobs
			local crane = MapCamera.Crane
			t.expect(crane.LeadMax).toBe(4)
			t.expect(crane.BigTurn).toBeCloseTo(math.rad(90), 1e-9)
			t.expect(crane.FullTurn).toBeCloseTo(math.rad(135), 1e-9)
			t.expect(crane.UpFrom).toBeCloseTo(math.rad(-15), 1e-9)
			t.expect(crane.UpTo).toBeCloseTo(math.rad(30), 1e-9)
			-- (polish 2 fix round 1) the upward view's tip and its hand-back to the look-at pitch
			t.expect(crane.TipBy).toBeCloseTo(0.45, 1e-9)
			t.expect(crane.TipSpan).toBeCloseTo(math.rad(90), 1e-9)
			t.expect(crane.TipBackFrom).toBeCloseTo(0.7, 1e-9)
			t.expect(crane.TipBackTo).toBeCloseTo(1.2, 1e-9)
			local failures: { string } = {}
			local dt = 1 / 60
			local aspect = 16 / 9
			-- (polish 2) the look-at crane's own framing: it had the whole box in view in 70-74 % of these frames (the "Turn"
			-- crane 25 %, fix round 1's "Arc" 48-66 %); "Framed" measured 73 % / 67 %
			local GROUPS = {
				{ Name = "the stage's way", Headings = { 0, 22.5, -22.5, 45, -45 }, Box = 0.65 },
				{ Name = "sideways", Headings = { 90, -90 }, Box = 0.6 },
			}
			-- (polish 2 fix round 1) at every common gameplay pitch, level and looking up included (polish 2's even tip: 61 / 52 %
			-- level, 29 % at +10, 21 % and the centre off screen in 150 frames at +20); the tip and hand-back measured
			-- 70.0-74.0 % / 64.0-67.5 % from -12 to +45
			local PITCHES = { -12, CameraConfig.Pitch.Respawn, 0, 10, 20, 30, 45 }
			for _, entry in { STAGES[1], STAGES[2] } do
				local stage = stageOf(entry)
				local fit = MapCamera.fit(stage, Vector3.zAxis, aspect)
				local room = MapCamera.lookRoom(fit, stage)
				local corners = MapCamera.corners(stage)
				local centre = Vector3.new((stage.MinX + stage.MaxX) / 2, (stage.FloorY + stage.RoofY) / 2, (stage.MinZ + stage.MaxZ) / 2)
				local spots = {
					Vector3.new(0, stage.FloorY + 4, stage.MaxZ - 26), -- the own base's end
					Vector3.new(0, stage.FloorY + 4, (stage.MinZ + stage.MaxZ) / 2), -- the middle
					Vector3.new(stage.MaxX * 0.8, stage.FloorY + 4, stage.MaxZ * 0.34), -- a side
				}
				for _, pitch in PITCHES do
					for _, group in GROUPS do
						local boxed, counted = 0, 0
						for s, spot in spots do
							for _, heading in group.Headings do
								for c, cursor in { Vector2.zero, Vector2.new(1, 0) } do
									local gameplay = gameplayFacing(spot, heading, pitch)
									local settled = MapCamera.lookGoal(fit, cursor, room)
									local k = 0
									while true do
										k = MapCursor.stepOpen(k, true, MapCamera.craneDt(dt, true))
										if k >= 1 then
											break
										end
										local pose, look = MapCamera.lookPose(fit, settled, MapCamera.craneOrbit(k, nil))
										local cframe, fov = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k))
										if k >= 0.25 then
											counted += 1
											local inView = true
											for _, corner in corners do
												local x, y, front = MapCamera.project(cframe, fov, aspect, corner)
												if not front or math.abs(x) > 1 or math.abs(y) > 1 then
													inView = false
													break
												end
											end
											if inView then
												boxed += 1
											end
										end
										if k >= 0.4 then
											local x, y, front = MapCamera.project(cframe, fov, aspect, centre)
											if not front or math.abs(x) > 1 or math.abs(y) > 1 then
												table.insert(failures, string.format("%s, pitch %.1f, spot %d, facing %.1f, cursor %d: the stage centre left the screen at k %.2f (%.2f, %.2f)",
													entry.Name, pitch, s, heading, c, k, x, y))
											end
										end
									end
								end
							end
						end
						if boxed / counted < group.Box then
							table.insert(failures, string.format("%s, pitch %.1f, facing %s: the whole stage was in view in %.0f %% of the open (want %.0f %%)",
								entry.Name, pitch, group.Name, boxed / counted * 100, group.Box * 100))
						end
					end
				end
			end
			if #failures > 0 then
				t.fail(table.concat(failures, "; ", 1, math.min(#failures, 8)))
			end
		end)
