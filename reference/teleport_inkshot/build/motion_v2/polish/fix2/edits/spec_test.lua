		-- (polish fix round 2) a Super Jump launch that comes mid-crane (a peek let go during the charge, damage closing the
		-- map, a launch while the crane still opens): MapController asks seedTurn, which takes closeTurn's seed only where
		-- the switch moves the view no faster than SeedSpeed this frame. Fix round 1 always took it, and the other way round
		-- swung the view by 2 pi x the turn's progress in one frame (up to 180 degrees)
		t.it("(motion v2 polish fix 2) a Super Jump launch mid-crane never flips the view", function()
			local stage = stageOf(STAGES[1])
			local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
			local room = MapCamera.lookRoom(fit, stage)
			local restPose, restLook = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.zero, room), 0)
			local facingOwn = gameplayFacing(Vector3.new(0, 4, 0), 180)
			-- the helper, in every tuning
			if MapCamera.Crane.Path == "LookAt" then
				-- V1 / Lean: blend ignores the turn, so the seed is always "taken" (MapController never asks there)
				t.expect(MapCamera.seedTurn(facingOwn, 70, restPose, restLook, 0.5, 1, 1 - 2 * math.pi, 1 / 60)).toBe(1 - 2 * math.pi)
				return
			end
			t.expect(MapCamera.SeedSpeed).toBeCloseTo(math.rad(600), 1e-9)
			local _, _, current = MapCamera.blend(facingOwn, 70, restPose, restLook, 0.5)
			local now = current :: number
			local other = now + (if now > 0 then -2 * math.pi else 2 * math.pi) -- the other way round
			local function seedAt(e: number, kept: number?, seed: number, dt: number): number?
				return MapCamera.seedTurn(facingOwn, 70, restPose, restLook, e, kept, seed, dt)
			end
			t.expect(seedAt(1, now, other, 1 / 60)).toBe(other) -- at the top both ways show the stage pose
			t.expect(seedAt(0, now, other, 1 / 60)).toBe(other) -- down, both show the gameplay view
			t.expect(seedAt(0.5, now, other, 1 / 60)).toBe(now) -- mid-crane the crane keeps its way
			t.expect(seedAt(0.5, now, other, math.huge)).toBe(now) -- a hitch allows at most 1/20 s of SeedSpeed
			t.expect(seedAt(0.5, nil, other, 1 / 60)).toBe(other)
			t.expect(seedAt(0.5, now, 0 / 0, 1 / 60)).toBe(now)
			t.expect(seedAt(1, now, other, 0 / 0)).toBe(other)
			-- MapController's frame order: the launch at k = `at` while the crane closes (let go at the top, the hold settled)
			-- or still opens; craneShown, stepOpen, the settle orbit, the seed once (closeTurn of flightTurn through seedTurn,
			-- or round 1's closeTurn alone), blend with the turn fed back. The gameplay camera stands at the facing, then the
			-- flight camera swings toward the landing
			local Flight = CameraConfig.Flight
			local spot = Vector3.new(0, 4, 0)
			local cursor = Vector2.new(-0.8, -0.6)
			local settled = MapCamera.lookGoal(fit, cursor, room)
			local function wrap(a: number): number
				return a - 2 * math.pi * math.floor((a + math.pi) / (2 * math.pi))
			end
			local function launch(fps: number, facing: number, landing: number, opening: boolean, at: number, roundOne: boolean): (number, number, number, boolean)
				local dt = 1 / fps
				local to = spot + Vector3.new(-math.sin(landing), 0, -math.cos(landing)) * 120
				local function cameraAt(yaw: number, pitch: number, lift: number): CFrame
					local flat = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
					local eye = spot + Vector3.new(0, 5 + lift, 0) - flat * 11
					return CFrame.lookAt(eye, eye + flat * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0))
				end
				local standing = cameraAt(facing, math.rad(-12), 0)
				local k = if opening then 0 else 1
				local turn: number? = nil
				local function poseAt(open: number): (CFrame, Vector3)
					-- the settle orbit: riding in while it opens; settled (0) after the hold at the top
					return MapCamera.lookPose(fit, settled, if opening then MapCamera.craneOrbit(open, nil) else 0)
				end
				local pose, look = poseAt(k)
				local last, _, taken = MapCamera.blend(standing, 70, pose, look, MapCursor.ease(k), nil, turn)
				turn = taken
				-- before the launch
				while (opening and k < at) or (not opening and (k >= 1 or k > at)) do
					k = MapCursor.stepOpen(k, opening, MapCamera.craneDt(dt, opening))
					pose, look = poseAt(k)
					last, _, taken = MapCamera.blend(standing, 70, pose, look, MapCursor.ease(k), nil, turn)
					turn = taken
				end
				-- the launch and the close
				local worst, path, seconds = 0, 0, 0
				local lastGameplay = standing
				local heading = math.atan2(-last.LookVector.X, -last.LookVector.Z)
				local first = heading
				local seeded = false
				while k > 0 do
					seconds += dt
					local yaw = facing + wrap(landing - facing) * (1 - math.exp(-Flight.YawRate * seconds))
					local pitch = math.rad(-12) + (math.rad(Flight.PitchStart) + math.rad(12)) * (1 - math.exp(-Flight.PitchRate * seconds))
					local gameplay = cameraAt(yaw, pitch, 60 * seconds)
					local shown = k
					k = MapCursor.stepOpen(k, false, MapCamera.craneDt(dt, false))
					pose, look = poseAt(k)
					local cframe = gameplay
					if k > 0 then
						if not seeded then
							seeded = true
							local seed = MapCamera.closeTurn(gameplay, pose, MapCamera.flightTurn(gameplay, spot, to, Flight.YawRate, Flight.MinTurnDistance, k * MAP.CloseTime))
							turn = if roundOne then seed else MapCamera.seedTurn(gameplay, 70, pose, look, MapCursor.ease(shown), turn, seed, dt)
						end
						cframe, _, taken = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, turn)
						turn = taken
					end
					-- how much faster than the flight camera itself the view turned this frame
					worst = math.max(worst, (turnBetween(last, cframe) - turnBetween(lastGameplay, gameplay)) / dt)
					local looking = math.atan2(-cframe.LookVector.X, -cframe.LookVector.Z)
					path += math.abs(wrap(looking - heading))
					heading = looking
					last, lastGameplay = cframe, gameplay
				end
				return worst, path, math.abs(wrap(heading - first)), seeded
			end
			local failures: { string } = {}
			local roundOneFlips = 0
			-- a frame past the flight camera's own turn: the crane alone peaks near 1100 (a mid-crane launch kept its way);
			-- round 1's seed flipped at 2000-26000
			local LIMIT = math.rad(1500)
			for _, fps in { 30, 60, 144 } do
				for i = 0, 11 do
					local facing = math.rad(15 + 30 * i)
					for j = 0, 11 do
						local landing = math.rad(30 * j)
						for _, start in { { false, 0.9 }, { false, 0.75 }, { false, 0.6 }, { false, 0.45 }, { false, 0.3 }, { true, 0.5 }, { true, 0.8 } } do
							local worst = launch(fps, facing, landing, start[1], start[2], false)
							if worst > LIMIT then
								table.insert(failures, string.format("%d fps, facing %d, landing %d, launch at k %.2f %s: %.0f deg/s past the flight camera",
									fps, 15 + 30 * i, 30 * j, start[2], if start[1] then "opening" else "closing", math.deg(worst)))
							end
							if fps == 60 and launch(fps, facing, landing, start[1], start[2], true) > LIMIT then
								roundOneFlips += 1
							end
						end
						-- a launch one frame after the map was let go is still seeded (the short way)
						local _, path, direct = launch(fps, facing, landing, false, 0.999, false)
						if path > direct + math.rad(60) then
							table.insert(failures, string.format("%d fps, facing %d, landing %d, launch a frame after letting go: the close turned %.0f degrees for a %.0f degree turn",
								fps, 15 + 30 * i, 30 * j, math.deg(path), math.deg(direct)))
						end
					end
				end
			end
			-- (round 1's seed taken mid-crane flips some of these: the scenario bites)
			t.expect(roundOneFlips > 0).toBe(true)
			if #failures > 0 then
				t.fail(table.concat(failures, "; ", 1, math.min(#failures, 8)))
			end
		end)

