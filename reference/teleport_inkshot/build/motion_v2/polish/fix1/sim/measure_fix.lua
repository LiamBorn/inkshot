-- motion v2 polish, fix round 1: Edit-mode measurements of a MapCamera module (BEFORE = polish/after/ "Turn" crane,
-- AFTER = the live "Arc" crane) with the real MapCursor, in MapController's order.
-- loadstring(HttpService:GetAsync(".../measure_fix.lua"))() returns { framing, crane, step85, wobble, launch }.
local M = {}

local STAGE = { MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 }
local GAME_FOV = 70

local function angle(a: CFrame, b: CFrame): number
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a.Rotation:ToObjectSpace(b.Rotation):GetComponents()
	return math.atan2(Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2, (r00 + r11 + r22 - 1) / 2)
end

local function spin(a: CFrame, b: CFrame): Vector3
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = (b.Rotation * a.Rotation:Inverse()):GetComponents()
	local v = Vector3.new(r21 - r12, r02 - r20, r10 - r01) / 2
	local s = v.Magnitude
	if s < 1e-12 then
		return Vector3.zero
	end
	return v * (math.atan2(s, (r00 + r11 + r22 - 1) / 2) / s)
end

local function wrap(a: number): number
	return a - 2 * math.pi * math.floor((a + math.pi) / (2 * math.pi))
end

local function gameplayAt(spot: Vector3, headingDeg: number, pitchDeg: number?, lift: number?): CFrame
	local h = math.rad(headingDeg)
	local flat = Vector3.new(-math.sin(h), 0, -math.cos(h))
	local p = math.rad(pitchDeg or -12)
	local eye = spot + Vector3.new(0, 5 + (lift or 0), 0) - flat * 11
	return CFrame.lookAt(eye, eye + flat * math.cos(p) + Vector3.new(0, math.sin(p), 0))
end
M.gameplayAt = gameplayAt

M.SPOTS = { Vector3.new(0, 4, 150), Vector3.new(0, 4, 0), Vector3.new(80, 4, 60) }
M.CURSORS = { Vector2.zero, Vector2.new(1, 0), Vector2.new(-0.8, -0.6) }

local function corners(): { Vector3 }
	local out = {}
	for _, x in { STAGE.MinX, STAGE.MaxX } do
		for _, z in { STAGE.MinZ, STAGE.MaxZ } do
			for _, y in { STAGE.FloorY, STAGE.RoofY } do
				table.insert(out, Vector3.new(x, y, z))
			end
		end
	end
	return out
end
local CORNERS = corners()
local CENTRE = Vector3.new((STAGE.MinX + STAGE.MaxX) / 2, (STAGE.FloorY + STAGE.RoofY) / 2, (STAGE.MinZ + STAGE.MaxZ) / 2)

-- one open (+ hold) and close in MapController's order. gameplayAt(seconds into the close) moves the gameplay camera
-- during the close; seed(gameplay, pose, k) seeds the turn on the first close frame. Returns the frames.
function M.replay(MapCamera, MapCursor, MAP, gameplay: CFrame, cursor: Vector2, fps: number, options: any?)
	local opts = options or {}
	local fit = MapCamera.fit(STAGE, Vector3.zAxis, 16 / 9)
	local room = MapCamera.lookRoom(fit, STAGE)
	local settled = MapCamera.lookGoal(fit, cursor, room)
	local dt = 1 / fps
	local k, since, turn = 0, nil, nil
	local frames = {}
	local openFrames = math.ceil((MAP.OpenTime + (opts.Hold or 0.3)) * fps)
	local closeFrames = if opts.NoClose then 0 else math.ceil((MAP.CloseTime + 0.05) * fps)
	local closing = 0
	for frame = 1, openFrames + closeFrames do
		local opening = frame <= openFrames
		k = MapCursor.stepOpen(k, opening, MapCamera.craneDt(dt, opening))
		local g = gameplay
		if not opening then
			closing += dt
			if opts.GameplayAt ~= nil then
				g = opts.GameplayAt(closing)
			end
		end
		if k <= 0 and not opening then
			table.insert(frames, { CFrame = g, Fov = GAME_FOV, K = 0, Opening = false })
			break
		end
		if since ~= nil then
			since += dt
		elseif k >= 1 then
			since = 0
		end
		local pose, look = MapCamera.lookPose(fit, settled, MapCamera.craneOrbit(k, since))
		if not opening and frame == openFrames + 1 and opts.Seed ~= nil then
			turn = opts.Seed(g, pose, k)
		end
		local cframe, fov, taken = MapCamera.blend(g, GAME_FOV, pose, look, MapCursor.ease(k), nil, turn)
		turn = taken
		table.insert(frames, { CFrame = cframe, Fov = fov, K = k, Opening = opening })
	end
	return frames, dt
end

local function motion(frames, dt: number): (number, number, number)
	local worst, peak, accel = 0, 0, 0
	local last: Vector3? = nil
	for i = 2, #frames do
		local a, b = frames[i - 1].CFrame, frames[i].CFrame
		local w = spin(a, b) / dt
		worst = math.max(worst, angle(a, b))
		peak = math.max(peak, angle(a, b) / dt)
		if last ~= nil then
			accel = math.max(accel, (w - (last :: Vector3)).Magnitude / dt)
		end
		last = w
	end
	return math.deg(worst), math.deg(peak), math.deg(accel)
end

-- shares of the moving open's frames (kmin <= k < 1) with the whole stage box / its centre on screen; lowest centre y
local function framing(MapCamera, frames, kmin: number): (number, number, number)
	local n, box, centre, low = 0, 0, 0, math.huge
	for _, f in frames do
		if f.Opening and f.K >= kmin and f.K < 1 then
			n += 1
			local all = true
			for _, p in CORNERS do
				local x, y, front = MapCamera.project(f.CFrame, f.Fov, 16 / 9, p)
				if not front or math.abs(x) > 1 or math.abs(y) > 1 then
					all = false
					break
				end
			end
			if all then
				box += 1
			end
			local x, y, front = MapCamera.project(f.CFrame, f.Fov, 16 / 9, CENTRE)
			if front and math.abs(x) <= 1 and math.abs(y) <= 1 then
				centre += 1
			end
			low = math.min(low, if front then y else -9)
		end
	end
	return box / math.max(1, n), centre / math.max(1, n), low
end
M.framingOf = framing

function M.framing(MapCamera, MapCursor, MAP)
	local groups = {
		{ "stage way (0, +-22.5)", { 0, 22.5, -22.5 } },
		{ "within 45 (+-45)", { 45, -45 } },
		{ "sideways (+-90)", { 90, -90 } },
		{ "own base (180, +-157.5)", { 180, 157.5, -157.5 } },
	}
	local lines = {}
	for _, cursor in { Vector2.zero, Vector2.new(1, 0) } do
		local parts = {}
		for _, group in groups do
			local b, c, n, low, worstC4, worstBox = 0, 0, 0, math.huge, 1, 1
			for _, spot in M.SPOTS do
				for _, heading in group[2] do
					local frames = M.replay(MapCamera, MapCursor, MAP, gameplayAt(spot, heading), cursor, 60, { NoClose = true })
					local bb, cc, ll = framing(MapCamera, frames, 0.25)
					local _, c4 = framing(MapCamera, frames, 0.4)
					b += bb
					c += cc
					n += 1
					low = math.min(low, ll)
					worstC4 = math.min(worstC4, c4)
					worstBox = math.min(worstBox, bb)
				end
			end
			table.insert(parts, string.format("%s: box %.1f%% (worst %.1f%%) centre %.1f%% (k>=0.4 worst %.1f%%) low %.2f",
				group[1], b / n * 100, worstBox * 100, c / n * 100, worstC4 * 100, low))
		end
		table.insert(lines, string.format("cursor (%g, %g): ", cursor.X, cursor.Y) .. table.concat(parts, " | "))
	end
	return table.concat(lines, "\n")
end

function M.crane(MapCamera, MapCursor, MAP, fpsList: { number }?)
	local lines = {}
	for _, fps in fpsList or { 30, 60, 144 } do
		local wf, ws, wa, where = 0, 0, 0, ""
		local away, base, side = 0, 0, 0
		for s, spot in M.SPOTS do
			for i = 0, 15 do
				for c, cursor in M.CURSORS do
					local frames, dt = M.replay(MapCamera, MapCursor, MAP, gameplayAt(spot, 22.5 * i), cursor, fps)
					local f, sp, ac = motion(frames, dt)
					if f > wf then
						wf, where = f, string.format("spot %d heading %.1f cursor %d", s, 22.5 * i, c)
					end
					ws, wa = math.max(ws, sp), math.max(wa, ac)
					if i == 0 or i == 1 or i == 15 then
						away = math.max(away, sp)
					elseif i == 8 or i == 7 or i == 9 then
						base = math.max(base, sp)
					elseif i == 4 or i == 12 then
						side = math.max(side, sp)
					end
				end
			end
			task.wait()
		end
		table.insert(lines, string.format(
			"%d fps: worst frame %.1f deg (%s) | peak %.0f deg/s | peak accel %.0f deg/s^2 | stage way (0, +-22.5) %.0f, sideways %.0f, own base (180, +-157.5) %.0f deg/s",
			fps, wf, where, ws, wa, away, side, base))
	end
	return table.concat(lines, "\n")
end

-- turn speed along the open factor (per unit k), sampled densely on a settled tilted tray: worst neighbour jump and the
-- step across e 0.85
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
		local k85 = 1 - (2 * 0.15) ^ (1 / 3) / 2
		local below = angle(at(k85 - 0.004), at(k85 - 0.002)) / 0.002
		local above = angle(at(k85 + 0.002), at(k85 + 0.004)) / 0.002
		table.insert(lines, string.format("heading %3d: worst neighbour jump %.1f%% of the peak (%.0f deg per unit k = %.0f deg/s open) | e 0.85: x%.2f",
			heading, jump / peak * 100, math.deg(peak), math.deg(peak) / MAP.OpenTime, above / below))
	end
	return table.concat(lines, "\n")
end

-- the gameplay camera faces the own base exactly; the cursor sweeps -0.6 -> 0.6 through the open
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

-- the Super Jump launch: the map closes while the flight camera's yaw damps toward the landing (Flight.YawRate, the
-- short way), its pitch toward PitchStart (PitchRate) and the body rises 60 studs/s. `seeded`: MapController's seed
-- (closeTurn of flightTurn) on the first close frame; else the turn carried from the hold (the polish build).
function M.launch(MapCamera, MapCursor, MAP, Flight, seeded: boolean, fpsList: { number }?, facings: number?, landings: number?)
	local lines = {}
	local nFacing, nLanding = facings or 48, landings or 12
	local spot = Vector3.new(0, 4, 0)
	for _, fps in fpsList or { 30, 60, 144 } do
		local longs, total, worstExtra, worstFrame, worstWhere = 0, 0, 0, 0, ""
		for i = 0, nFacing - 1 do
			local phi = 360 / nFacing * i
			for j = 0, nLanding - 1 do
				local land = 360 / nLanding * j
				local landRad = math.rad(land)
				local to = spot + Vector3.new(-math.sin(landRad), 0, -math.cos(landRad)) * 120
				for _, cursor in M.CURSORS do
					local function at(seconds: number): CFrame
						local g0 = math.rad(phi)
						local yaw = g0 + wrap(landRad - g0) * (1 - math.exp(-Flight.YawRate * seconds))
						local p0 = math.rad(-12)
						local pitch = p0 + (math.rad(Flight.PitchStart) - p0) * (1 - math.exp(-Flight.PitchRate * seconds))
						return gameplayAt(spot, math.deg(yaw), math.deg(pitch), 60 * seconds)
					end
					local seed = nil
					if seeded then
						seed = function(g: CFrame, pose: CFrame, k: number): number
							return MapCamera.closeTurn(g, pose, MapCamera.flightTurn(g, spot, to, Flight.YawRate, Flight.MinTurnDistance, k * MAP.CloseTime))
						end
					end
					local frames, dt = M.replay(MapCamera, MapCursor, MAP, gameplayAt(spot, phi), cursor, fps, { GameplayAt = at, Seed = seed })
					local headings = {}
					local closeFrames = {}
					for _, f in frames do
						if not f.Opening then
							local look = f.CFrame.LookVector
							table.insert(headings, math.atan2(-look.X, -look.Z))
							table.insert(closeFrames, f)
						end
					end
					local path = 0
					for h = 2, #headings do
						path += math.abs(wrap(headings[h] - headings[h - 1]))
					end
					local direct = math.abs(wrap(headings[#headings] - headings[1]))
					total += 1
					local extra = math.deg(path - direct)
					if extra > 120 then
						longs += 1
					end
					if extra > worstExtra then
						worstExtra, worstWhere = extra, string.format("facing %.1f landing %.0f", phi, land)
					end
					local f = motion(closeFrames, dt)
					worstFrame = math.max(worstFrame, f)
				end
			end
			if i % 4 == 3 then
				task.wait()
			end
		end
		table.insert(lines, string.format("%d fps: long-way closes %d / %d | worst extra path %.1f deg (%s) | worst frame %.1f deg",
			fps, longs, total, worstExtra, worstWhere, worstFrame))
	end
	return table.concat(lines, "\n")
end

return M
