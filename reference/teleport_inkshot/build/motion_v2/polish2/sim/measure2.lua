-- motion v2 polish 2: Edit-mode measurements of MapCamera variants with the real MapCursor / PlayerConfig / CameraConfig.
-- local M = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8872/polish2/sim/measure2.lua"))()
-- M.load(name) -> the module ("lookat" = pre-polish, "turn" = polish, "arc" = fix round 1 (live before), "after" = work)
local Http = game:GetService("HttpService")
local BASE = "http://127.0.0.1:8872/"
local M = {}

M.SOURCES = {
	lookat = "polish/before/MapCamera.lua",
	turn = "polish/fix1/before/MapCamera.lua",
	arc = "polish2/before/MapCamera.lua",
	after = "polish2/work/MapCamera.lua",
}

local cache = {}
function M.source(name: string): string
	local path = M.SOURCES[name] or name
	if cache[path] == nil then
		cache[path] = Http:GetAsync(BASE .. path)
	end
	return cache[path]
end

function M.load(name: string, attrs: { [string]: any }?): any
	local fn, err = loadstring(M.source(name))
	if not fn then
		error(err)
	end
	local values = attrs or {}
	local stub = {
		GetAttribute = function(_, key: string): any
			return values[key]
		end,
	}
	setfenv(fn, setmetatable({ script = stub }, { __index = getfenv() }))
	return fn()
end

local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Folder = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController
M.MapCursor = F:Require(Folder.MapCursor)
M.MAP = F:Require(game.ReplicatedStorage.Shared.Config.PlayerConfig).SuperJump.Map
M.Flight = F:Require(game.ReplicatedStorage.Shared.Config.CameraConfig).Flight
M.Live = function()
	return F:Require(Folder.MapCamera)
end

M.STAGES = {
	Tidewater = { MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 },
	TestArena = { MinX = -68, MaxX = 68, MinZ = -100, MaxZ = 100, FloorY = 2, RoofY = 24 },
}

local function angle(a: CFrame, b: CFrame): number
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a.Rotation:ToObjectSpace(b.Rotation):GetComponents()
	return math.atan2(Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2, (r00 + r11 + r22 - 1) / 2)
end
M.angle = angle

local function spin(a: CFrame, b: CFrame): Vector3
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = (b.Rotation * a.Rotation:Inverse()):GetComponents()
	local v = Vector3.new(r21 - r12, r02 - r20, r10 - r01) / 2
	local s = v.Magnitude
	if s < 1e-12 then
		return Vector3.zero
	end
	return v * (math.atan2(s, (r00 + r11 + r22 - 1) / 2) / s)
end

function M.gameplayAt(spot: Vector3, headingDeg: number, pitchDeg: number?): CFrame
	local h = math.rad(headingDeg)
	local flat = Vector3.new(-math.sin(h), 0, -math.cos(h))
	local p = math.rad(pitchDeg or -12)
	local eye = spot + Vector3.new(0, 5, 0) - flat * 11
	return CFrame.lookAt(eye, eye + flat * math.cos(p) + Vector3.new(0, math.sin(p), 0))
end

M.SPOTS = { Vector3.new(0, 4, 150), Vector3.new(0, 4, 0), Vector3.new(80, 4, 60) }
M.CURSORS = { Vector2.zero, Vector2.new(1, 0), Vector2.new(-0.8, -0.6) }

-- MapController's order: crane factor (stepOpen + craneDt), settle, orbit, lookPose, blend with the turn fed back.
-- open + hold 0.3 s + close; returns worst frame (deg), peak speed (deg/s), peak accel (deg/s^2)
function M.replay(Cam, stage: any, gameplay: CFrame, cursor: Vector2, fps: number): (number, number, number)
	local MapCursor, MAP = M.MapCursor, M.MAP
	local fit = Cam.fit(stage, Vector3.zAxis, 16 / 9)
	local room = Cam.lookRoom(fit, stage)
	local settled = Cam.lookGoal(fit, cursor, room)
	local dt = 1 / fps
	local k, since, turn = 0, nil, nil
	local last: CFrame? = nil
	local lastSpin: Vector3? = nil
	local openFrames = math.ceil((MAP.OpenTime + 0.3) * fps)
	local wf, ws, wa = 0, 0, 0
	for frame = 1, openFrames + math.ceil((MAP.CloseTime + 0.05) * fps) do
		local opening = frame <= openFrames
		k = MapCursor.stepOpen(k, opening, Cam.craneDt(dt, opening))
		if since ~= nil then
			since += dt
		elseif k >= 1 then
			since = 0
		end
		local pose, look = Cam.lookPose(fit, settled, Cam.craneOrbit(k, since))
		local cframe, _, taken = Cam.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, turn)
		turn = taken
		if last ~= nil then
			local w = spin(last :: CFrame, cframe) / dt
			wf = math.max(wf, angle(last :: CFrame, cframe))
			ws = math.max(ws, w.Magnitude)
			if lastSpin ~= nil then
				wa = math.max(wa, (w - (lastSpin :: Vector3)).Magnitude / dt)
			end
			lastSpin = w
		end
		last = cframe
		if k <= 0 and not opening then
			break
		end
	end
	return math.deg(wf), math.deg(ws), math.deg(wa)
end

-- the crane over 16 facings x 3 spots x 3 cursors x `pitches` at `fps` on Tidewater
function M.crane(Cam, fps: number, pitches: { number }): any
	local out = { Worst = 0, Peak = 0, Accel = 0, Where = "", Way = 0, Side = 0, Base = 0, ByPitch = {} }
	for _, pitch in pitches do
		local row = { Worst = 0, Peak = 0, Accel = 0, Where = "" }
		for i = 0, 15 do
			local heading = 22.5 * i
			for s, spot in M.SPOTS do
				for c, cursor in M.CURSORS do
					local f, v, a = M.replay(Cam, M.STAGES.Tidewater, M.gameplayAt(spot, heading, pitch), cursor, fps)
					if f > row.Worst then
						row.Worst, row.Where = f, string.format("facing %.1f spot %d cursor %d", heading, s, c)
					end
					row.Peak = math.max(row.Peak, v)
					row.Accel = math.max(row.Accel, a)
					if i == 0 or i == 1 or i == 15 then
						out.Way = math.max(out.Way, v)
					elseif i == 4 or i == 12 then
						out.Side = math.max(out.Side, v)
					elseif i >= 7 and i <= 9 then
						out.Base = math.max(out.Base, v)
					end
				end
			end
			task.wait()
		end
		out.ByPitch[pitch] = row
		if row.Worst > out.Worst then
			out.Worst, out.Where = row.Worst, string.format("pitch %+d %s", pitch, row.Where)
		end
		out.Peak = math.max(out.Peak, row.Peak)
		out.Accel = math.max(out.Accel, row.Accel)
	end
	return out
end

-- framing during the open at 60 fps: whole-box share (k 0.25..1), centre on screen from k 0.4, centre y per k band
function M.framing(Cam, stageName: string, headings: { number }, cursors: { Vector2 }?): any
	local MapCursor = M.MapCursor
	local stage = M.STAGES[stageName]
	local fit = Cam.fit(stage, Vector3.zAxis, 16 / 9)
	local room = Cam.lookRoom(fit, stage)
	local corners = Cam.corners(stage)
	local centre = Vector3.new((stage.MinX + stage.MaxX) / 2, (stage.FloorY + stage.RoofY) / 2, (stage.MinZ + stage.MaxZ) / 2)
	local spots = {
		Vector3.new(0, stage.FloorY + 4, stage.MaxZ - 26),
		Vector3.new(0, stage.FloorY + 4, (stage.MinZ + stage.MaxZ) / 2),
		Vector3.new(stage.MaxX * 0.8, stage.FloorY + 4, stage.MaxZ * 0.34),
	}
	local dt = 1 / 60
	local boxed, counted, centreOff, centreCount = 0, 0, 0, 0
	local bands = { { 0.25, 0.4 }, { 0.4, 0.6 }, { 0.6, 0.8 }, { 0.8, 1 } }
	local yMin, yMax = { 9, 9, 9, 9 }, { -9, -9, -9, -9 }
	for _, spot in spots do
		for _, heading in headings do
			for _, cursor in cursors or { Vector2.zero, Vector2.new(1, 0) } do
				local gameplay = M.gameplayAt(spot, heading)
				local settled = Cam.lookGoal(fit, cursor, room)
				local k = 0
				while true do
					k = MapCursor.stepOpen(k, true, Cam.craneDt(dt, true))
					if k >= 1 then
						break
					end
					local pose, look = Cam.lookPose(fit, settled, Cam.craneOrbit(k, nil))
					local cframe, fov = Cam.blend(gameplay, 70, pose, look, MapCursor.ease(k))
					if k >= 0.25 then
						counted += 1
						local inView = true
						for _, corner in corners do
							local x, y, front = Cam.project(cframe, fov, 16 / 9, corner)
							if not front or math.abs(x) > 1 or math.abs(y) > 1 then
								inView = false
								break
							end
						end
						if inView then
							boxed += 1
						end
						local x, y, front = Cam.project(cframe, fov, 16 / 9, centre)
						if not front then
							y = -9
						end
						for b, band in bands do
							if k >= band[1] and k < band[2] then
								yMin[b] = math.min(yMin[b], y)
								yMax[b] = math.max(yMax[b], y)
							end
						end
						if k >= 0.4 then
							centreCount += 1
							if not front or math.abs(x) > 1 or math.abs(y) > 1 then
								centreOff += 1
							end
						end
					end
				end
			end
		end
		task.wait()
	end
	return { Box = boxed / counted, CentreOff = centreOff, CentreCount = centreCount, YMin = yMin, YMax = yMax }
end

-- the speed along the open factor (dense), a settled tilted tray, middle spot: worst neighbour jump (share of peak)
-- and the ratio across e 0.85
function M.step85(Cam, heading: number, pitch: number?): (number, number, number)
	local MapCursor = M.MapCursor
	local stage = M.STAGES.Tidewater
	local fit = Cam.fit(stage, Vector3.zAxis, 16 / 9)
	local room = Cam.lookRoom(fit, stage)
	local pose, look = Cam.lookPose(fit, Cam.lookGoal(fit, Vector2.new(1, 0), room))
	local gameplay = M.gameplayAt(Vector3.new(0, 4, 0), heading, pitch)
	local function at(k: number): CFrame
		return (Cam.blend(gameplay, 70, pose, look, MapCursor.ease(k)))
	end
	local delta = 0.0025
	local speeds = {}
	for j = 0, math.floor(0.98 / delta) do
		local k = 0.01 + j * delta
		table.insert(speeds, angle(at(k), at(k + delta)) / delta)
	end
	local peak, jump = 0, 0
	for j, speed in speeds do
		peak = math.max(peak, speed)
		if j > 1 then
			jump = math.max(jump, math.abs(speed - speeds[j - 1]))
		end
	end
	local k85 = 1 - (2 * 0.15) ^ (1 / 3) / 2
	local below = angle(at(k85 - 0.004), at(k85 - 0.002))
	local above = angle(at(k85 + 0.002), at(k85 + 0.004))
	return jump / peak, above / below, math.deg(peak)
end

local function wrap(a: number): number
	return a - 2 * math.pi * math.floor((a + math.pi) / (2 * math.pi))
end

-- the Super Jump launch close (the spec's replay): worst extra path over the direct turn, closes over +60 / +120
function M.launch(Cam, fps: number, seeded: boolean, facings: number?): any
	local MapCursor, MAP, Flight = M.MapCursor, M.MAP, M.Flight
	local stage = M.STAGES.Tidewater
	local fit = Cam.fit(stage, Vector3.zAxis, 16 / 9)
	local room = Cam.lookRoom(fit, stage)
	local spot = Vector3.new(0, 4, 0)
	local dt = 1 / fps
	local n = facings or 24
	local out = { Extra = 0, Over60 = 0, Over120 = 0, Count = 0, WorstFrame = 0, Where = "" }
	for i = 0, n - 1 do
		local facing = math.rad(360 / n * i)
		for j = 0, 11 do
			local landing = math.rad(30 * j)
			local to = spot + Vector3.new(-math.sin(landing), 0, -math.cos(landing)) * 120
			local function gameplayAt(seconds: number): CFrame
				local yaw = facing + wrap(landing - facing) * (1 - math.exp(-Flight.YawRate * seconds))
				local pitch = math.rad(-12) + (math.rad(Flight.PitchStart) + math.rad(12)) * (1 - math.exp(-Flight.PitchRate * seconds))
				local flat = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
				local eye = spot + Vector3.new(0, 5 + 60 * seconds, 0) - flat * 11
				return CFrame.lookAt(eye, eye + flat * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0))
			end
			for c, cursor in { Vector2.zero, Vector2.new(1, 0) } do
				local settled = Cam.lookGoal(fit, cursor, room)
				local pose, look = Cam.lookPose(fit, settled, 0)
				local _, _, turn = Cam.blend(gameplayAt(0), 70, pose, look, 1)
				local k, closing = 1, 0
				local headings = {}
				local first = true
				local last: CFrame? = nil
				while k > 0 do
					closing += dt
					k = MapCursor.stepOpen(k, false, Cam.craneDt(dt, false))
					local gameplay = gameplayAt(closing)
					if first and seeded and Cam.closeTurn ~= nil then
						turn = Cam.closeTurn(gameplay, pose, Cam.flightTurn(gameplay, spot, to, Flight.YawRate, Flight.MinTurnDistance, k * MAP.CloseTime))
					end
					first = false
					local cframe, _, taken = Cam.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, turn)
					turn = taken
					if last ~= nil then
						out.WorstFrame = math.max(out.WorstFrame, math.deg(angle(last :: CFrame, cframe)))
					end
					last = cframe
					local direction = cframe.LookVector
					table.insert(headings, math.atan2(-direction.X, -direction.Z))
				end
				local path = 0
				for h = 2, #headings do
					path += math.abs(wrap(headings[h] - headings[h - 1]))
				end
				local direct = math.abs(wrap(headings[#headings] - headings[1]))
				local extra = math.deg(path - direct)
				out.Count += 1
				if extra > out.Extra then
					out.Extra, out.Where = extra, string.format("facing %d landing %d cursor %d", 360 / n * i, 30 * j, c)
				end
				if extra > 60 then
					out.Over60 += 1
				end
				if extra > 120 then
					out.Over120 += 1
				end
			end
		end
		task.wait()
	end
	return out
end

-- the look filters: replay MapController's look path (aim -> lookGoal -> stepLook) for a cursor trace
-- source "Mouse" / "Pad" / "Touch"; returns rows { time, bank, aimed bank (unfiltered goal), turn speed }
function M.look(Cam, cursorAt: (number) -> Vector2, fps: number, seconds: number, source: string, filterOverride: any?): { { number } }
	local stage = M.STAGES.Tidewater
	local fit = Cam.fit(stage, Vector3.zAxis, 16 / 9)
	local room = Cam.lookRoom(fit, stage)
	local dt = 1 / fps
	local aim = cursorAt(0)
	local filter = filterOverride
	if filter == nil and Cam.lookFilter ~= nil then
		filter = Cam.lookFilter(source)
	elseif filter == nil and source == "Pad" then
		filter = Cam.Look.Pad
	end
	if filter == false then
		filter = nil
	end
	local state = Cam.newLook()
	for _ = 1, 600 do
		state = Cam.stepLook(state, Cam.lookGoal(fit, aim, room), 1 / 120, filter)
	end
	local last = Cam.lookPose(fit, state.Pose)
	local rows = {}
	for frame = 1, math.round(seconds * fps) do
		local cursor = cursorAt(frame * dt)
		if Cam.aimFor ~= nil then
			aim = Cam.aimFor(source, aim, cursor, dt)
		else
			aim = if source == "Touch" then cursor else Cam.slewAim(aim, cursor, dt)
		end
		local goal = Cam.lookGoal(fit, aim, room)
		state = Cam.stepLook(state, goal, dt, filter)
		local cframe = Cam.lookPose(fit, state.Pose)
		local ideal = Cam.lookGoal(fit, cursor, room)
		table.insert(rows, { frame * dt, state.Pose.Bank, ideal.Bank, angle(last, cframe) / dt, state.Pose.Pitch, ideal.Pitch })
		last = cframe
	end
	return rows
end

-- the best time shift (s) of the bank behind the ideal (cursor) bank, RMS-fitted over t >= from
function M.lag(rows: { { number } }, fps: number, from: number): (number, number)
	local best, bestShift = math.huge, 0
	for shift = 0, math.round(0.3 * fps * 4) do
		local d = shift / (fps * 4) -- quarter-frame steps
		local sum, n = 0, 0
		for i, row in rows do
			if row[1] >= from then
				-- ideal at time - d (linear interpolation between frames)
				local tt = row[1] - d
				local idx = tt * fps
				local i0 = math.floor(idx)
				local f = idx - i0
				local a, b = rows[i0], rows[i0 + 1]
				if a ~= nil and b ~= nil then
					local ideal = a[3] + (b[3] - a[3]) * f
					sum += (row[2] - ideal) ^ 2
					n += 1
				end
			end
		end
		local rms = math.sqrt(sum / math.max(n, 1))
		if rms < best then
			best, bestShift = rms, d
		end
	end
	return bestShift, math.deg(best)
end

return M
