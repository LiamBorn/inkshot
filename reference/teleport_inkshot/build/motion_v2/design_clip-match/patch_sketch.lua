--[[
	clip-match (motion v2) — reference sketch of the MapCamera / MapController changes. NOT pushed anywhere.
	Python twin: camv2.py (same maths; bank sign cross-checked in Studio Edit mode with real CFrames:
	Tidewater 16:9, cursor (0.8, 0): ground point 60 studs right 0.165,0.000 -> 0.090,-0.022 NDC, RightVector.Y 0.2357,
	identical in both).
]]

---------------------------------------------------------------------------------------------- MapCamera
-- LookStyle attribute (read at load): unset -> "Clip" (this), "LookTo" -> the 2026-10-16 look (11/5/0.17/0.04, k42 c12),
-- "Lean" -> before 2026-10-16.
local STYLE = script:GetAttribute("LookStyle")
local LEAN_STYLE = STYLE == "Lean"
local CLIP = STYLE ~= "Lean" and STYLE ~= "LookTo"
local PITCH = if LEAN_STYLE then 1.1 else math.rad(55) -- unchanged (D5)

local LOOK = table.freeze({
	Style = if LEAN_STYLE then "Lean" elseif CLIP then "Clip" else "LookTo",
	Yaw = if CLIP then 0 else math.rad(11), -- orbit about the vertical per unit x (the clip has none)
	Bank = if CLIP then math.rad(17.4) else 0, -- tray tilt about the flat look axis per unit x (clip 17.36 +- 0.20)
	Pitch = if CLIP then math.rad(13) else math.rad(5), -- per unit y, low cursor = steeper (clip 13.6 / 12.7)
	Knee = if CLIP then 0.7 else 1, -- linear to |c| = Knee, eased to (1 + Knee) / 2 at the edge
	Pan = if CLIP then 0.09 else 0.17, -- Clip: of the half-width per unit x (the stage slides away); LookTo: of the way to the ground
	Zoom = if CLIP then 0 else 0.04,
	SpringK = if CLIP then 400 else 42, -- omega 20, zeta 1
	SpringC = if CLIP then 40 else 12,
	Smooth = if CLIP then 0.03 else 0, -- s, one-pole on the goal before the springs
	RoomEdge = 0.98, -- NDC every stage-box corner keeps inside (Clip only)
	RoomChase = 64, -- px at 1080p a parked cursor's floor spot may move (hover snap 72)
})

export type LookPose = { Yaw: number, Bank: number, Pitch: number, Pan: Vector3, Scale: number }
export type LookState = { Pose: LookPose, Velocity: LookPose, Aim: LookPose }
export type LookRoom = { Turn: number, Pan: number }

-- place(): new optional `bank`, applied after the lookAt, about the flat look axis through the look point
function MapCamera.place(center, down, distance, shift, yaw, pitch, bank: number?)
	local d = flatUnit(down)
	local forward = -d
	local right = Vector3.new(d.Z, 0, -d.X)
	local target = center + forward * shift
	local back = d * math.cos(yaw) + right * math.sin(yaw)
	local eye = target + back * (math.cos(pitch) * distance) + Vector3.yAxis * (math.sin(pitch) * distance)
	local cframe = CFrame.lookAt(eye, target)
	if bank ~= nil and bank ~= 0 then
		-- bank > 0 (cursor right): the lens swings left and looks right, the right half of the stage sinks
		cframe = CFrame.new(target) * CFrame.fromAxisAngle(flatUnit(target - eye), -bank) * CFrame.new(-target) * cframe
	end
	return cframe, target
end

function MapCamera.lookCurve(v: number): number
	local a = math.min(math.abs(v), 1)
	local knee = LOOK.Knee
	if knee < 1 and a > knee then
		local u = (a - knee) / (1 - knee)
		a = knee + (1 - knee) / 2 * (1 - (1 - u) * (1 - u))
	end
	return if v < 0 then -a else a
end

function MapCamera.restLook(): LookPose
	return { Yaw = 0, Bank = 0, Pitch = 0, Pan = Vector3.zero, Scale = 1 }
end

function MapCamera.newLook(): LookState
	return {
		Pose = MapCamera.restLook(),
		Velocity = { Yaw = 0, Bank = 0, Pitch = 0, Pan = Vector3.zero, Scale = 0 },
		Aim = MapCamera.restLook(),
	}
end

function MapCamera.lookGoal(fit: Fit, look: Vector2, room: LookRoom?): LookPose
	local x, y = math.clamp(look.X, -1, 1), math.clamp(look.Y, -1, 1)
	local turn = if room ~= nil then room.Turn else 1
	local slide = if room ~= nil then room.Pan else 1
	local sx, sy = MapCamera.lookCurve(x), MapCamera.lookCurve(y)
	local pan = Vector3.zero
	if LOOK.Style == "Clip" then
		local d = fit.Down
		local half = fit.Distance * math.tan(math.rad(fit.Fov) / 2) -- studs per half screen height at the look point
		pan = Vector3.new(d.Z, 0, -d.X) * (LOOK.Pan * x * half * fit.Aspect * slide)
	else
		local ground = if x ~= 0 or y ~= 0 then MapCamera.groundUnder(fit, x, y) else nil
		if ground ~= nil then
			local _, target = MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, 0, PITCH)
			local s = (ground - target) * LOOK.Pan
			pan = Vector3.new(s.X, 0, s.Z)
		end
	end
	return {
		Yaw = -LOOK.Yaw * sx * turn,
		Bank = LOOK.Bank * sx * turn,
		Pitch = LOOK.Pitch * sy * turn,
		Pan = pan,
		Scale = 1 - LOOK.Zoom * math.min(1, math.sqrt(x * x + y * y)),
	}
end

-- goal -> Aim (one-pole, Smooth s) -> spring (k, c); fixed 1/240 s sub-steps, dt clamped to 0.25 s
function MapCamera.stepLook(state: LookState, goal: LookPose, dt: number): LookState
	local k, c, tau = LOOK.SpringK, LOOK.SpringC, LOOK.Smooth
	local p, v, a = state.Pose, state.Velocity, state.Aim or state.Pose
	local yaw, bank, pitch, px, pz, scale = p.Yaw, p.Bank, p.Pitch, p.Pan.X, p.Pan.Z, p.Scale
	local vYaw, vBank, vPitch, vX, vZ, vScale = v.Yaw, v.Bank, v.Pitch, v.Pan.X, v.Pan.Z, v.Scale
	local aYaw, aBank, aPitch, aX, aZ, aScale = a.Yaw, a.Bank, a.Pitch, a.Pan.X, a.Pan.Z, a.Scale
	local remaining = math.clamp(if dt == dt then dt else 0, 0, SPRING_MAX_DT)
	while remaining > 1e-7 do
		local h = math.min(remaining, SPRING_STEP)
		local f = if tau > 0 then 1 - math.exp(-h / tau) else 1
		aYaw += (goal.Yaw - aYaw) * f
		aBank += (goal.Bank - aBank) * f
		aPitch += (goal.Pitch - aPitch) * f
		aX += (goal.Pan.X - aX) * f
		aZ += (goal.Pan.Z - aZ) * f
		aScale += (goal.Scale - aScale) * f
		vYaw += (k * (aYaw - yaw) - c * vYaw) * h
		vBank += (k * (aBank - bank) - c * vBank) * h
		vPitch += (k * (aPitch - pitch) - c * vPitch) * h
		vX += (k * (aX - px) - c * vX) * h
		vZ += (k * (aZ - pz) - c * vZ) * h
		vScale += (k * (aScale - scale) - c * vScale) * h
		yaw += vYaw * h
		bank += vBank * h
		pitch += vPitch * h
		px += vX * h
		pz += vZ * h
		scale += vScale * h
		remaining -= h
	end
	return {
		Pose = { Yaw = yaw, Bank = bank, Pitch = pitch, Pan = Vector3.new(px, 0, pz), Scale = scale },
		Velocity = { Yaw = vYaw, Bank = vBank, Pitch = vPitch, Pan = Vector3.new(vX, 0, vZ), Scale = vScale },
		Aim = { Yaw = aYaw, Bank = aBank, Pitch = aPitch, Pan = Vector3.new(aX, 0, aZ), Scale = aScale },
	}
end

function MapCamera.lookPose(fit: Fit, look: LookPose, orbit: number?): (CFrame, Vector3)
	return MapCamera.place(fit.Center + look.Pan, fit.Down, fit.Distance * look.Scale, fit.Shift,
		look.Yaw + (orbit or 0), PITCH + look.Pitch, look.Bank)
end

-- (Clip) how much of the look this fit can take: the turn first, then the slide. Each 0..1; one pass (8 cursors x 8
-- corners + a 5 x 5 floor grid) when everything fits, else 10-step bisections. Cached with the fit.
local ROOM_CURSORS = {
	Vector2.new(-1, -1), Vector2.new(0, -1), Vector2.new(1, -1), Vector2.new(-1, 0),
	Vector2.new(1, 0), Vector2.new(-1, 1), Vector2.new(0, 1), Vector2.new(1, 1),
}
function MapCamera.lookRoom(fit: Fit, stage: Stage): LookRoom
	if LOOK.Style ~= "Clip" then
		return { Turn = 1, Pan = 1 }
	end
	local corners = MapCamera.corners(stage)
	local rest = MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, 0, PITCH)
	local floor: { { World: Vector3, X: number, Y: number } } = {}
	for i = 0, 4 do
		for j = 0, 4 do
			local world = Vector3.new(
				stage.MinX + (stage.MaxX - stage.MinX) * (0.05 + 0.225 * i),
				stage.FloorY,
				stage.MinZ + (stage.MaxZ - stage.MinZ) * (0.05 + 0.225 * j)
			)
			local x, y, inFront = MapCamera.project(rest, fit.Fov, fit.Aspect, world)
			if inFront then
				table.insert(floor, { World = world, X = x, Y = -y })
			end
		end
	end
	local function scaled(goal: LookPose, turn: number, pan: number): LookPose
		return { Yaw = goal.Yaw * turn, Bank = goal.Bank * turn, Pitch = goal.Pitch * turn, Pan = goal.Pan * pan, Scale = goal.Scale }
	end
	local function fits(turn: number, pan: number): boolean
		for _, c in ROOM_CURSORS do
			local pose = MapCamera.lookPose(fit, scaled(MapCamera.lookGoal(fit, c), turn, pan))
			for _, point in corners do
				local x, y, inFront = MapCamera.project(pose, fit.Fov, fit.Aspect, point)
				if not inFront or math.abs(x) > LOOK.RoomEdge or math.abs(y) > LOOK.RoomEdge then
					return false
				end
			end
		end
		for _, spot in floor do
			local pose = MapCamera.lookPose(fit, scaled(MapCamera.lookGoal(fit, Vector2.new(spot.X, spot.Y)), turn, pan))
			local x, y = MapCamera.project(pose, fit.Fov, fit.Aspect, spot.World)
			local dx, dy = (x - spot.X) * fit.Aspect, -y - spot.Y
			if 540 * math.sqrt(dx * dx + dy * dy) > LOOK.RoomChase then
				return false
			end
		end
		return true
	end
	local function bisect(test: (number) -> boolean): number
		local lo, hi = 0, 1
		for _ = 1, 10 do
			local mid = (lo + hi) / 2
			if test(mid) then lo = mid else hi = mid end
		end
		return lo
	end
	if fits(1, 1) then
		return { Turn = 1, Pan = 1 }
	end
	if not fits(1, 0) then
		return { Turn = bisect(function(r) return fits(r, 0) end), Pan = 0 }
	end
	return { Turn = 1, Pan = bisect(function(r) return fits(1, r) end) }
end

-- blend(): (Clip) the roll rides in with the crane instead of in its last 15 %
--   rotation = CFrame.lookAt(position, look, if LOOK.Style == "Clip" then Vector3.yAxis:Lerp(stagePose.UpVector, t) else nil).Rotation

---------------------------------------------------------------------------------------------- MapController
-- upvalues: cameraRoom: MapCamera.LookRoom = { Turn = 1, Pan = 1 }; craneSince: number? (replaces craneArrivedAt)
-- local TOUCH_LOOK_GAIN = 2 -- a drag of a quarter of the screen width = a full sideways look
--
-- resetLook(): craneSince = nil (was craneArrivedAt = nil)
--
-- lookCursor(), touch branch:
--   local drag = touchLook
--   return if drag ~= nil then viewportSize() / 2 + (drag.Position - drag.Start) * TOUCH_LOOK_GAIN else nil
--
-- stepCamera(), fit branch:
--   fit = MapCamera.fit(stage, projection.Down, aspect)
--   cameraFit, cameraFitKey = fit, key
--   cameraRoom = MapCamera.lookRoom(fit, stage)
-- goal:
--   cameraGoal = MapCamera.lookGoal(fit, MapCamera.lookTarget(lookCursor(), viewport), cameraRoom)
-- crane settle on frame time (a hitch while the markers build can't skip it):
--   if craneSince ~= nil then craneSince += math.min(dt, 0.1) elseif cameraK >= 1 then craneSince = 0 end
--   local orbit = MapCamera.craneOrbit(cameraK, craneSince)
--
-- onRenderStep(): move `updateCursor(dt, isOpen and not wasOpen)` to just before `stepCamera(dt, ...)` so the look
-- reads this frame's mouse / stick cursor (hover still snaps to last frame's pin positions, as today).
--
-- DevBridge State.Look += { Bank = deg(pose.Bank), GoalBank = deg(goal.Bank), Room = { Turn, Pan } }
