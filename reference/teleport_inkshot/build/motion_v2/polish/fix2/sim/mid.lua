-- motion v2 polish, fix round 2: Edit-mode replay of Super Jump launches that arrive mid-crane, in MapController's
-- exact frame order (craneShown = k; stepOpen; craneOrbit settle; the seed once on the first travelling frame; blend
-- with the turn fed back). Rules: "fix1" = closeTurn always (the live fix round 1), "fix2" = seedTurn's gate,
-- "none" = never seed. Gameplay camera: static at the facing (12 deg down, 11 studs behind) until the launch, then
-- CameraController's flight camera (yaw damped toward the landing at Flight.YawRate the short way, pitch toward
-- PitchStart at PitchRate, the body rising 60 studs/s), as the fix round 1 spec models it.
-- loadstring(src)() -> M; M.run(MapCamera, MapCursor, MAP, Flight, rule, opts) -> stats
local M = {}

local GAME_FOV = 70

local function angle(a: CFrame, b: CFrame): number
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a.Rotation:ToObjectSpace(b.Rotation):GetComponents()
	return math.atan2(Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2, (r00 + r11 + r22 - 1) / 2)
end
M.angle = angle

local function wrap(a: number): number
	return a - 2 * math.pi * math.floor((a + math.pi) / (2 * math.pi))
end

M.STAGES = {
	Tidewater = { MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 },
	TestArena = { MinX = -68, MaxX = 68, MinZ = -100, MaxZ = 100, FloorY = 2, RoofY = 24 },
}

-- one scenario. mode: "top" (launch with the crane held at the top), "closing" (let go at the top, the launch comes
-- at k <= at), "opening" (the launch comes at k >= at while it still opens)
function M.close(MapCamera, MapCursor, MAP, Flight, rule: string, o: any)
	local fps, facing, landing, cursor, mode, at = o.Fps, o.Facing, o.Landing, o.Cursor, o.Mode, o.At
	local stage = o.Stage or M.STAGES.Tidewater
	local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
	local room = MapCamera.lookRoom(fit, stage)
	local settled = MapCamera.lookGoal(fit, cursor, room)
	local spot = o.Spot or Vector3.new(0, 4, 0)
	local to = spot + Vector3.new(-math.sin(landing), 0, -math.cos(landing)) * 120
	local pitch0 = math.rad(o.Pitch or -12)
	local function cameraAt(yaw: number, pitch: number, lift: number): CFrame
		local flat = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local eye = spot + Vector3.new(0, 5 + lift, 0) - flat * 11
		return CFrame.lookAt(eye, eye + flat * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0))
	end
	local static = cameraAt(facing, pitch0, 0)
	local function flightAt(seconds: number): CFrame
		local yaw = facing + wrap(landing - facing) * (1 - math.exp(-Flight.YawRate * seconds))
		local pitch = pitch0 + (math.rad(Flight.PitchStart) - pitch0) * (1 - math.exp(-Flight.PitchRate * seconds))
		return cameraAt(yaw, pitch, 60 * seconds)
	end
	local dt = 1 / fps
	local k, since, turn = 0, nil, nil
	local travelling, seeded, kept = false, false, false
	local launchedAt = 0
	local released = false
	local holdLeft = 0.3
	local last: CFrame? = nil
	local lastGameplay: CFrame? = nil
	local rows = {} -- after the launch: { view turn, gameplay turn, heading }
	local preWorst = 0
	for frame = 1, 100000 do
		-- the launch arrives at the start of a frame
		if not travelling then
			if mode == "top" and k >= 1 and holdLeft <= 0 then
				travelling = true
			elseif mode == "closing" and released and k <= at then
				travelling = true
			elseif mode == "opening" and k >= at then
				travelling = true
			end
			if travelling then
				launchedAt = 0
			end
		end
		local craneOpen: boolean
		if travelling then
			craneOpen = false
		elseif mode == "closing" then
			if k >= 1 and holdLeft <= 0 then
				released = true
			end
			craneOpen = not released
		else
			craneOpen = true
		end
		local gameplay = static
		if travelling then
			launchedAt += dt
			gameplay = flightAt(launchedAt)
		end
		local craneShown = k
		k = MapCursor.stepOpen(k, craneOpen, MapCamera.craneDt(dt, craneOpen))
		if k >= 1 and not travelling then
			holdLeft -= dt
		end
		if k <= 0 and travelling then
			break
		end
		if since ~= nil then
			since += math.min(dt, 0.1)
		elseif k >= 1 then
			since = 0
		end
		local pose, look = MapCamera.lookPose(fit, settled, MapCamera.craneOrbit(k, since))
		if travelling and not seeded and MapCamera.Crane.Path ~= "LookAt" then
			seeded = true
			if rule ~= "none" then
				local seconds = k * MAP.CloseTime
				local seed = MapCamera.closeTurn(gameplay, pose, MapCamera.flightTurn(gameplay, spot, to, Flight.YawRate, Flight.MinTurnDistance, seconds))
				if rule == "fix1" then
					turn = seed
				else
					local way = MapCamera.seedTurn(gameplay, GAME_FOV, pose, look, MapCursor.ease(craneShown), turn, seed, dt)
					kept = way ~= seed
					turn = way
				end
			end
		end
		local cframe, _, taken = MapCamera.blend(gameplay, GAME_FOV, pose, look, MapCursor.ease(k), nil, turn)
		turn = taken
		if last ~= nil then
			local view = angle(last :: CFrame, cframe)
			if travelling then
				local direction = cframe.LookVector
				table.insert(rows, { view, angle(lastGameplay :: CFrame, gameplay), math.atan2(-direction.X, -direction.Z), k })
			else
				preWorst = math.max(preWorst, view)
			end
		end
		last, lastGameplay = cframe, gameplay
		if frame > 20000 then
			error("runaway")
		end
	end
	-- the close ends on the flight camera itself
	local final = flightAt(launchedAt)
	if last ~= nil then
		local direction = final.LookVector
		table.insert(rows, { angle(last :: CFrame, final), angle(lastGameplay :: CFrame, final), math.atan2(-direction.X, -direction.Z), 0 })
	end
	local worst, worstExcess, over30 = 0, -math.huge, 0
	for _, r in rows do
		worst = math.max(worst, r[1])
		worstExcess = math.max(worstExcess, (r[1] - r[2]) / dt)
		if r[1] > math.rad(30) * 60 / fps then
			over30 += 1
		end
	end
	local path = 0
	for h = 2, #rows do
		path += math.abs(wrap(rows[h][3] - rows[h - 1][3]))
	end
	local direct = if #rows > 0 then math.abs(wrap(rows[#rows][3] - rows[1][3])) else 0
	return { Worst = worst, Excess = worstExcess, Over30 = over30, Path = path, Direct = direct, Kept = kept, Frames = #rows, Pre = preWorst }
end

M.STARTS = {
	{ "top", 1 },
	{ "closing", 0.97 },
	{ "closing", 0.9 },
	{ "closing", 0.75 },
	{ "closing", 0.6 },
	{ "closing", 0.45 },
	{ "closing", 0.3 },
	{ "closing", 0.1 },
	{ "opening", 0.5 },
	{ "opening", 0.8 },
	{ "opening", 0.95 },
}

-- every facing x landing x cursor for one rule / fps / start; summary line
function M.sweep(MapCamera, MapCursor, MAP, Flight, rule: string, fps: number, mode: string, at: number, opts: any?)
	local options = opts or {}
	local facings = options.Facings or 24
	local landings = options.Landings or 12
	local cursors = options.Cursors or { Vector2.zero, Vector2.new(1, 0), Vector2.new(-0.8, -0.6) }
	local s = { Closes = 0, Worst = 0, WorstAt = "", Excess = -math.huge, ExcessAt = "", Over30 = 0, Long = 0, ExtraWorst = 0, ExtraAt = "", Kept = 0, Frames = 0, Pre = 0 }
	for i = 0, facings - 1 do
		local facing = 2 * math.pi * i / facings
		for j = 0, landings - 1 do
			local landing = 2 * math.pi * j / landings
			for c, cursor in cursors do
				local r = M.close(MapCamera, MapCursor, MAP, Flight, rule, {
					Fps = fps, Facing = facing, Landing = landing, Cursor = cursor, Mode = mode, At = at,
					Stage = options.Stage, Pitch = options.Pitch,
				})
				s.Closes += 1
				s.Frames += r.Frames
				s.Pre = math.max(s.Pre, r.Pre)
				local tag = string.format("facing %d landing %d cursor %d", math.round(math.deg(facing)), math.round(math.deg(landing)), c)
				if r.Worst > s.Worst then
					s.Worst, s.WorstAt = r.Worst, tag
				end
				if r.Excess > s.Excess then
					s.Excess, s.ExcessAt = r.Excess, tag
				end
				s.Over30 += r.Over30
				if r.Path > r.Direct + math.rad(120) then
					s.Long += 1
				end
				if r.Path - r.Direct > s.ExtraWorst then
					s.ExtraWorst, s.ExtraAt = r.Path - r.Direct, tag .. (if r.Kept then " kept" else "")
				end
				if r.Kept then
					s.Kept += 1
				end
			end
		end
	end
	return s
end

function M.line(rule: string, fps: number, mode: string, at: number, s: any): string
	return string.format("%-4s %3d fps %-7s k %.2f: closes %d kept %d | worst frame %.1f deg (%s) | over 30deg@60 %d | excess over the flight camera %.0f deg/s (%s) | long-way %d, extra worst %.0f deg (%s)",
		rule, fps, mode, at, s.Closes, s.Kept, math.deg(s.Worst), s.WorstAt, s.Over30, math.deg(s.Excess), s.ExcessAt, s.Long, math.deg(s.ExtraWorst), s.ExtraAt)
end

return M
