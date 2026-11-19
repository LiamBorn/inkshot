-- Polish 2 fix round 1: Edit-mode measurements of MapCamera variants (from source) with the real MapCursor / PlayerConfig.
-- local M = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:8894/polish2/fix1/sim/measure3.lua"))()
-- M.load(path, attrs) -> module; M.framing(MapCamera, stage, pitch, group) / M.turns(MapCamera, pitch, fps) / M.dense(...)
-- Both replays copy MapDiorama.spec's loops ("keeps the stage in frame" and "turns once and smoothly").
local Http = game:GetService("HttpService")
local BASE = "http://127.0.0.1:8894/"
local M = {}

local cache = {}
function M.source(path: string): string
	if cache[path] == nil then
		cache[path] = Http:GetAsync(BASE .. path)
	end
	return cache[path]
end

function M.load(path: string, attrs: { [string]: any }?): any
	local fn, err = loadstring(M.source(path))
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
M.CameraConfig = F:Require(game.ReplicatedStorage.Shared.Config.CameraConfig)
M.Flight = M.CameraConfig.Flight
local MapCursor, MAP = M.MapCursor, M.MAP

M.STAGES = {
	Tidewater = { MinX = -100, MaxX = 100, MinZ = -176, MaxZ = 176, FloorY = 0, RoofY = 20 },
	TestArena = { MinX = -68, MaxX = 68, MinZ = -100, MaxZ = 100, FloorY = 2, RoofY = 24 },
}

local function turnBetween(a: CFrame, b: CFrame): number
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a.Rotation:ToObjectSpace(b.Rotation):GetComponents()
	return math.atan2(Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2, (r00 + r11 + r22 - 1) / 2)
end
M.turnBetween = turnBetween

local function spinBetween(a: CFrame, b: CFrame): Vector3
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = (b.Rotation * a.Rotation:Inverse()):GetComponents()
	local v = Vector3.new(r21 - r12, r02 - r20, r10 - r01) / 2
	local s = v.Magnitude
	if s < 1e-12 then
		return Vector3.zero
	end
	return v * (math.atan2(s, (r00 + r11 + r22 - 1) / 2) / s)
end

local function gameplayFacing(spot: Vector3, headingDeg: number, pitchDeg: number?): CFrame
	local h = math.rad(headingDeg)
	local p = math.rad(pitchDeg or -12)
	local flat = Vector3.new(-math.sin(h), 0, -math.cos(h))
	local eye = spot + Vector3.new(0, 5, 0) - flat * 11
	return CFrame.lookAt(eye, eye + flat * math.cos(p) + Vector3.new(0, math.sin(p), 0))
end
M.gameplayFacing = gameplayFacing

M.GROUPS = {
	way = { 0, 22.5, -22.5, 45, -45 },
	side = { 90, -90 },
}

-- the spec's framing loop for one stage / gameplay pitch / heading group: boxed, counted, centre-off frames (k >= 0.4),
-- the lowest centre y (k >= 0.4)
function M.framing(MapCamera: any, stageName: string, pitch: number, group: string)
	local stage = M.STAGES[stageName]
	local dt = 1 / 60
	local aspect = 16 / 9
	local fit = MapCamera.fit(stage, Vector3.zAxis, aspect)
	local room = MapCamera.lookRoom(fit, stage)
	local corners = MapCamera.corners(stage)
	local centre = Vector3.new((stage.MinX + stage.MaxX) / 2, (stage.FloorY + stage.RoofY) / 2, (stage.MinZ + stage.MaxZ) / 2)
	local spots = {
		Vector3.new(0, stage.FloorY + 4, stage.MaxZ - 26),
		Vector3.new(0, stage.FloorY + 4, (stage.MinZ + stage.MaxZ) / 2),
		Vector3.new(stage.MaxX * 0.8, stage.FloorY + 4, stage.MaxZ * 0.34),
	}
	local boxed, counted, off, lowest = 0, 0, 0, math.huge
	for _, spot in spots do
		for _, heading in M.GROUPS[group] do
			for _, cursor in { Vector2.zero, Vector2.new(1, 0) } do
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
							off += 1
						end
						lowest = math.min(lowest, if front then y else -9)
					end
				end
			end
		end
	end
	return boxed, counted, off, lowest
end

-- the spec's turns-once loop for one gameplay pitch / frame rate over 16 facings x 3 spots x 3 cursors: peak speed,
-- peak acceleration, the peak facing the stage's way (heading 0), the worst place
function M.turns(MapCamera: any, pitch: number, fps: number, facings: number?)
	local stage = M.STAGES.Tidewater
	local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
	local room = MapCamera.lookRoom(fit, stage)
	local SPOTS = { Vector3.new(0, 4, 150), Vector3.new(0, 4, 0), Vector3.new(80, 4, 60) }
	local CURSORS = { Vector2.zero, Vector2.new(1, 0), Vector2.new(-0.8, -0.6) }
	local n = facings or 16
	local dt = 1 / fps
	local openFrames = math.ceil((MAP.OpenTime + 0.3) * fps)
	local speedMax, accelMax, wayMax, where = 0, 0, 0, ""
	for s, spot in SPOTS do
		for i = 0, n - 1 do
			local heading = 360 / n * i
			local gameplay = gameplayFacing(spot, heading, pitch)
			for c, cursor in CURSORS do
				local settled = MapCamera.lookGoal(fit, cursor, room)
				local k, since, turn = 0, nil, nil
				local last: CFrame? = nil
				local lastSpin: Vector3? = nil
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
						local speed = turnBetween(last :: CFrame, cframe) / dt
						if speed > speedMax then
							speedMax = speed
							where = string.format("spot %d facing %.1f cursor %d k %.3f %s", s, heading, c, k, if opening then "open" else "close")
						end
						if heading == 0 then
							wayMax = math.max(wayMax, speed)
						end
						if lastSpin ~= nil then
							accelMax = math.max(accelMax, (spin - (lastSpin :: Vector3)).Magnitude / dt)
						end
						lastSpin = spin
					end
					last = cframe
					if k <= 0 and not opening then
						break
					end
				end
			end
		end
	end
	return math.deg(speedMax), math.deg(accelMax), math.deg(wayMax), where
end

-- the spec's dense speed sweep along the open factor (a settled tilted tray; spot (0, 4, 0)) for one heading / pitch:
-- the worst neighbour jump (share of the peak) and the step across e 0.85
function M.dense(MapCamera: any, heading: number, pitch: number)
	local stage = M.STAGES.Tidewater
	local fit = MapCamera.fit(stage, Vector3.zAxis, 16 / 9)
	local room = MapCamera.lookRoom(fit, stage)
	local pose, look = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(1, 0), room))
	local gameplay = gameplayFacing(Vector3.new(0, 4, 0), heading, pitch)
	local function at(k: number): CFrame
		return (MapCamera.blend(gameplay, 70, pose, look, MapCursor.ease(k)))
	end
	local delta = 0.0025
	local speeds = {}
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
	local k85 = 1 - (2 * 0.15) ^ (1 / 3) / 2
	local below = turnBetween(at(k85 - 0.004), at(k85 - 0.002))
	local above = turnBetween(at(k85 + 0.002), at(k85 + 0.004))
	return jump / peak, above / below
end

return M
