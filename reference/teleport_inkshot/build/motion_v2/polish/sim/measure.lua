-- motion v2 polish: Edit-mode measurements of a MapCamera module (old = after/, new = polish) with the real MapCursor.
-- loadstring(HttpService:GetAsync(".../sim/measure.lua"))() returns { crane, step85, wobble, flick, pad, normal }.
local M = {}

local STAGE = { MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 }

-- the rotation angle between two CFrames (atan2 form: precise for small angles)
local function angle(a: CFrame, b: CFrame): number
	local rel = a.Rotation:ToObjectSpace(b.Rotation)
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = rel:GetComponents()
	local s = Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2
	local c = (r00 + r11 + r22 - 1) / 2
	return math.atan2(s, c)
end
M.angle = angle

-- the angular velocity vector (world, rad per unit of the step) taking a to b
local function spin(a: CFrame, b: CFrame): Vector3
	local rel = b.Rotation * a.Rotation:Inverse()
	local axis, turned = rel:ToAxisAngle()
	return axis * turned
end

local function gameplayAt(spot: Vector3, headingDeg: number, pitchDeg: number?): CFrame
	local h = math.rad(headingDeg)
	local flat = Vector3.new(-math.sin(h), 0, -math.cos(h))
	local p = math.rad(pitchDeg or -12)
	local eye = spot + Vector3.new(0, 5, 0) - flat * 11
	return CFrame.lookAt(eye, eye + flat * math.cos(p) + Vector3.new(0, math.sin(p), 0))
end
M.gameplayAt = gameplayAt

M.SPOTS = { Vector3.new(0, 4, 150), Vector3.new(0, 4, 0), Vector3.new(80, 4, 60) }
M.CURSORS = { Vector2.zero, Vector2.new(1, 0), Vector2.new(-0.8, -0.6) }

-- one open (held `holdS` past the open) then close, MapController's order; returns per-frame deg/s list + accel
function M.replay(MapCamera, MapCursor, MAP, gameplay: CFrame, cursor: Vector2, fps: number, useTurn: boolean?)
	local fit = MapCamera.fit(STAGE, Vector3.zAxis, 16 / 9)
	local room = MapCamera.lookRoom(fit, STAGE)
	local settled = MapCamera.lookGoal(fit, cursor, room)
	local dt = 1 / fps
	local k, since, turn = 0, nil, nil
	local last: CFrame? = nil
	local lastSpin: Vector3? = nil
	local openFrames = math.ceil((MAP.OpenTime + 0.3) * fps)
	local worstSpeed, worstAccel, worstFrame = 0, 0, 0
	for frame = 1, openFrames + math.ceil((MAP.CloseTime + 0.05) * fps) do
		local opening = frame <= openFrames
		k = MapCursor.stepOpen(k, opening, MapCamera.craneDt(dt, opening))
		if since ~= nil then
			since += dt
		elseif k >= 1 then
			since = 0
		end
		local pose, look = MapCamera.lookPose(fit, settled, MapCamera.craneOrbit(k, since))
		local cframe, _, taken = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, if useTurn == false then nil else turn)
		turn = taken
		if last ~= nil then
			local w = spin(last :: CFrame, cframe) / dt
			worstFrame = math.max(worstFrame, angle(last :: CFrame, cframe))
			worstSpeed = math.max(worstSpeed, w.Magnitude)
			if lastSpin ~= nil then
				worstAccel = math.max(worstAccel, (w - (lastSpin :: Vector3)).Magnitude / dt)
			end
			lastSpin = w
		end
		last = cframe
		if k <= 0 and not opening then
			break
		end
	end
	return math.deg(worstFrame), math.deg(worstSpeed), math.deg(worstAccel)
end

function M.crane(MapCamera, MapCursor, MAP)
	local lines = {}
	for _, fps in { 30, 60, 144 } do
		local wf, ws, wa, where = 0, 0, 0, ""
		local away, base, side = 0, 0, 0
		for s, spot in M.SPOTS do
			for i = 0, 15 do
				for c, cursor in M.CURSORS do
					local f, sp, ac = M.replay(MapCamera, MapCursor, MAP, gameplayAt(spot, 22.5 * i), cursor, fps)
					if f > wf then
						wf, where = f, string.format("spot %d heading %.1f cursor %d", s, 22.5 * i, c)
					end
					ws, wa = math.max(ws, sp), math.max(wa, ac)
					if i == 0 then
						away = math.max(away, sp)
					elseif i == 8 then
						base = math.max(base, sp)
					elseif i == 4 or i == 12 then
						side = math.max(side, sp)
					end
				end
			end
		end
		table.insert(lines, string.format(
			"%d fps: worst frame %.1f deg (%s) | peak %.0f deg/s | peak accel %.0f deg/s^2 | facing away %.0f, sideways %.0f, the own base %.0f deg/s",
			fps, wf, where, ws, wa, away, side, base))
	end
	return table.concat(lines, "\n")
end

-- angular speed of the crane against the open factor k (per unit k), sampled densely on a settled stage pose; the
-- worst jump between neighbouring samples, as a share of the peak, and the speed just below / above e 0.85
function M.step85(MapCamera, MapCursor, MAP)
	local fit = MapCamera.fit(STAGE, Vector3.zAxis, 16 / 9)
	local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(1, 0)))
	local lines = {}
	for _, heading in { 0, 45, 90, 135, 180 } do
		local gameplay = gameplayAt(Vector3.new(0, 4, 0), heading)
		local delta = 0.0025
		local speeds = {}
		local function at(k: number): CFrame
			return (MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k)))
		end
		for i = 0, math.floor(0.98 / delta) do
			local k = 0.01 + i * delta
			table.insert(speeds, angle(at(k), at(k + delta)) / delta)
		end
		local peak, jump = 0, 0
		for i, s in speeds do
			peak = math.max(peak, s)
			if i > 1 then
				jump = math.max(jump, math.abs(s - speeds[i - 1]))
			end
		end
		-- e 0.85 (k 0.7316)
		local k85 = 1 - (2 * 0.15) ^ (1 / 3) / 2
		local below = angle(at(k85 - 0.004), at(k85 - 0.002)) / 0.002
		local above = angle(at(k85 + 0.002), at(k85 + 0.004)) / 0.002
		table.insert(lines, string.format("heading %3d: worst neighbour jump %.1f%% of the peak (%.0f deg per unit k) | e 0.85: %.1f -> %.1f deg/s (x%.2f)",
			heading, jump / peak * 100, math.deg(peak), math.deg(below) / MAP.OpenTime, math.deg(above) / MAP.OpenTime, above / below))
	end
	return table.concat(lines, "\n")
end

-- the gameplay camera faces the own base exactly; the cursor sweeps -0.6 -> 0.6 through the open, so the stage
-- heading crosses the half-turn mid-crane; worst frame with / without the turn fed back
function M.wobble(MapCamera, MapCursor, MAP)
	local fit = MapCamera.fit(STAGE, Vector3.zAxis, 16 / 9)
	local lines = {}
	for _, fps in { 30, 60, 144 } do
		local results = {}
		for _, useTurn in { true, false } do
			local gameplay = CFrame.lookAt(Vector3.new(0, 9, 100), Vector3.new(0, 7, 110))
			local dt = 1 / fps
			local k, turn = 0, nil
			local last: CFrame? = nil
			local worst = 0
			for frame = 1, math.ceil(MAP.OpenTime * fps) + 2 do
				k = MapCursor.stepOpen(k, true, MapCamera.craneDt(dt, true))
				local x = -0.6 + 1.2 * math.clamp(frame * dt / MAP.OpenTime, 0, 1)
				local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(x, 0)), MapCamera.craneOrbit(k, nil))
				local cframe, _, taken = MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k), nil, if useTurn then turn else nil)
				turn = taken
				if last ~= nil then
					worst = math.max(worst, angle(last :: CFrame, cframe))
				end
				last = cframe
			end
			table.insert(results, math.deg(worst))
		end
		table.insert(lines, string.format("%d fps: worst frame %.1f deg with the turn fed back, %.1f deg without", fps, results[1], results[2]))
	end
	return table.concat(lines, "\n")
end

local function minjerk(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (10 - 15 * u + 6 * u * u)
end
M.minjerk = minjerk

-- a look replay: aim (slewed unless `slew` is false), goal, springs (filter), the rendered stage pose
function M.lookReplay(MapCamera, fps: number, seconds: number, cursorAt: (number) -> Vector2, slew: boolean, filter: any?)
	local fit = MapCamera.fit(STAGE, Vector3.zAxis, 16 / 9)
	local room = MapCamera.lookRoom(fit, STAGE)
	local dt = 1 / fps
	local start = cursorAt(0)
	local aim = start
	local state = MapCamera.newLook()
	for _ = 1, 600 do
		state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, start, room), 1 / 120, filter)
	end
	local last = MapCamera.lookPose(fit, state.Pose)
	local out = {}
	for frame = 1, math.round(seconds * fps) do
		local now = frame * dt
		local target = cursorAt(now)
		aim = if slew and MapCamera.slewAim ~= nil then MapCamera.slewAim(aim, target, dt) else target
		state = MapCamera.stepLook(state, MapCamera.lookGoal(fit, aim, room), dt, filter)
		local cframe = MapCamera.lookPose(fit, state.Pose)
		table.insert(out, { T = now, Bank = state.Pose.Bank, Speed = angle(last, cframe) / dt, Aim = aim, Target = target,
			Ring = MapCamera.Look.Bank * MapCamera.lookCurve(target.X) * room.Turn })
		last = cframe
	end
	return out
end

function M.flick(MapCamera)
	local lines = {}
	local goal = MapCamera.Look.Bank * MapCamera.lookCurve(1)
	for _, fps in { 30, 60, 144 } do
		for _, slew in { false, true } do
			local trace = M.lookReplay(MapCamera, fps, 1.6, function(t: number): Vector2
				return Vector2.new(-1 + 2 * minjerk(t / 0.1), 0)
			end, slew)
			local peak, t90, t99, over, accel = 0, nil, nil, -math.huge, 0
			for i, row in trace do
				peak = math.max(peak, row.Speed)
				if i > 1 then
					accel = math.max(accel, math.abs(row.Speed - trace[i - 1].Speed) * fps)
				end
				local part = (row.Bank + goal) / (2 * goal)
				over = math.max(over, part)
				if t90 == nil and part >= 0.9 then
					t90 = row.T
				end
				if t99 == nil and part >= 0.99 then
					t99 = row.T
				end
			end
			table.insert(lines, string.format("%d fps %s: peak %.1f deg/s, peak %.0f deg/s^2, 90 %% at %.3f s, 99 %% at %.3f s, max part %.6f",
				fps, if slew then "slewed" else "no slew", math.deg(peak), math.deg(accel), t90 or -1, t99 or -1, over))
		end
	end
	return table.concat(lines, "\n")
end

function M.normal(MapCamera)
	local lines = {}
	for _, move in { { 0.3, 0.3 }, { 0.5, 0.4 }, { 0.5, 0.25 }, { 0.7, 0.35 }, { 0.4, 0.15 } } do
		local amp, dur = move[1], move[2]
		local row = {}
		for _, slew in { false, true } do
			local trace = M.lookReplay(MapCamera, 60, 1.2, function(t: number): Vector2
				return Vector2.new(amp * minjerk(t / dur), 0)
			end, slew)
			local goal = MapCamera.Look.Bank * MapCamera.lookCurve(amp)
			local t90 = -1
			for _, r in trace do
				if r.Bank >= 0.9 * goal then
					t90 = r.T
					break
				end
			end
			table.insert(row, t90)
		end
		table.insert(lines, string.format("%.1f in %.2f s (peak %.2f units/s): 90 %% at %.3f s without the slew, %.3f s with (+%.3f)",
			amp, dur, amp / dur * 1.875, row[1], row[2], row[2] - row[1]))
	end
	return table.concat(lines, "\n")
end

-- the stick: full right for 0.6 s from the centre (MapCursor.stepStick, 1920 x 1080), then released
function M.pad(MapCamera, MapCursor, filter: any?, label: string)
	local lines = {}
	for _, fps in { 30, 60, 144 } do
		local dt = 1 / fps
		local px = Vector2.new(960, 540)
		local positions = { [0] = px }
		for frame = 1, math.round(1.6 * fps) do
			local stick = if frame * dt <= 0.6 + 1e-9 then Vector2.new(1, 0) else Vector2.zero
			local x, y = MapCursor.stepStick(px.X, px.Y, stick, dt, 1920, 1080)
			px = Vector2.new(x, y)
			positions[frame] = px
		end
		local trace = M.lookReplay(MapCamera, fps, 1.6, function(t: number): Vector2
			local frame = math.round(t * fps)
			return MapCamera.lookTarget(positions[frame] or positions[0], Vector2.new(1920, 1080))
		end, true, filter)
		local trail, settle, past, accel = 0, nil, 0, 0
		local stopFrame = math.round(0.6 * fps)
		local final = trace[#trace].Ring
		for i, row in trace do
			if i > 1 then
				accel = math.max(accel, math.abs(row.Speed - trace[i - 1].Speed) * fps)
			end
			if row.T <= 0.6 + 1e-9 then
				trail = math.max(trail, math.abs(row.Ring - row.Bank))
			end
			past = math.max(past, row.Bank - row.Ring)
		end
		for i = stopFrame + 1, #trace do
			local ok = true
			for j = i, #trace do
				if math.abs(trace[j].Bank - final) > math.rad(0.1) then
					ok = false
					break
				end
			end
			if ok then
				settle = i - stopFrame
				break
			end
		end
		table.insert(lines, string.format("%s %d fps: trail %.2f deg while moving, within 0.1 deg of the ring %s frames (%.3f s) after the stop, past the ring %.4f deg, peak %.0f deg/s^2",
			label, fps, math.deg(trail), tostring(settle), (settle or 0) * dt, math.deg(past), math.deg(accel)))
	end
	return table.concat(lines, "\n")
end

return M
