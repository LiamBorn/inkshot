--[[
	Super Jump map motion v2: FINAL reference patch (judge synthesis, 2026-10-16). NOT pushed anywhere.
	Design: ../DESIGN.md. Base: design_clip-match/patch_sketch.lua, with these changes:
	  * the filter is k256 c32 + Smooth 0.04 (not k400 c40 + 0.03);
	  * the rollback is a separate LookTuning attribute; LookStyle keeps its meaning;
	  * lookRoom checks 16 border cursors (not 8);
	  * blend carries the stage pose's own roll (rollOf x t). clip-match's up-vector lerp is NOT used: it rolls an
	    UNtilted shot by up to 6.4 degrees mid-crane when the player faces away from the map's Down
	    (final/crane_rate.txt);
	  * touch uses safety-first's dragTarget (the slop is subtracted, so nothing jumps);
	  * the crane's open factor caps dt at 1/20 s (from feel-first / safety-first).
	Edit the live sources with multi_edit exact strings, as RULES.md says. This file shows the target code only.
]]

------------------------------------------------------------------------------------------------ MapCamera (pure)

-- [A] Below `local LEAN_STYLE = ...` add:
-- (2026-10-16, motion v2) the LookTuning attribute "V1" brings back the first Look-to numbers (rollback; read at load)
local V1_TUNING = script:GetAttribute("LookTuning") == "V1"

-- [B] Replace the LOOK table:
local LOOK = table.freeze({
	Style = if LEAN_STYLE then "Lean" else "LookTo",
	Tuning = if V1_TUNING then "V1" else "V2", -- (motion v2) V2 = the clip's tray tilt; V1 = the 2026-10-16 numbers
	Yaw = if V1_TUNING then math.rad(11) else 0, -- orbit about the vertical per unit x (the clip has none)
	Bank = if V1_TUNING then 0 else math.rad(17.4), -- tray tilt about the flat look axis per unit x (clip 17.36 ± 0.20)
	Pitch = if V1_TUNING then math.rad(5) else math.rad(13), -- per unit y; a low cursor is steeper (clip 13.6 / 12.7)
	Knee = if V1_TUNING then 1 else 0.7, -- linear to |c| = Knee (the clip's cursor reach), eased to (1 + Knee) / 2 at the edge
	Pan = if V1_TUNING then 0.17 else 0.09, -- V1: of the way to the ground under the cursor; V2: of the half-width per unit x
	PanMode = if V1_TUNING then "Ground" else "Screen",
	Zoom = if V1_TUNING then 0.04 else 0, -- closer at a full look (the clip has none)
	SpringK = if V1_TUNING then 42 else 256, -- 1/s^2 (V2: omega 16, critically damped)
	SpringC = if V1_TUNING then 12 else 32, -- 1/s
	Smooth = if V1_TUNING then 0 else 0.04, -- s: a one-pole on the goal before the springs (a soft start)
	TouchRange = if V1_TUNING then 0 else 0.4, -- x viewport height of drag past the slop for a full look (0 = the finger's place)
	RoomEdge = 0.98, -- NDC: every stage-box corner stays inside at every border cursor (lookRoom)
	RoomChase = 64, -- px at 1080p: how far the floor spot under a parked cursor may move (hover snap 72)
})

-- [C] CRANE gains MaxDt:
local CRANE = table.freeze({
	Overshoot = if LEAN_STYLE then 0 else math.rad(3),
	From = 0.55,
	Settle = 0.25,
	MaxDt = if LEAN_STYLE or V1_TUNING then math.huge else 1 / 20, -- (motion v2) s of crane per frame at most (a hitch can't jump it)
})

-- [D] Types:
export type LookPose = { Yaw: number, Bank: number, Pitch: number, Pan: Vector3, Scale: number }
export type LookState = { Pose: LookPose, Velocity: LookPose, Aim: LookPose }
export type LookRoom = { Turn: number, Pan: number }

-- [E] place(): a new optional `bank`, applied after the lookAt, about the flat look axis through the look point
function MapCamera.place(center: Vector3, down: Vector3, distance: number, shift: number, yaw: number, pitch: number, bank: number?): (CFrame, Vector3)
	local d = flatUnit(down)
	local forward = -d
	local right = Vector3.new(d.Z, 0, -d.X) -- MapProjection's screen right for this Down
	local target = center + forward * shift
	local back = d * math.cos(yaw) + right * math.sin(yaw)
	local eye = target + back * (math.cos(pitch) * distance) + Vector3.yAxis * (math.sin(pitch) * distance)
	local cframe = CFrame.lookAt(eye, target)
	if bank ~= nil and bank ~= 0 then
		-- (motion v2) bank > 0 (cursor right): the rig tips about the flat look axis, RightVector gains +Y, the right half
		-- of the stage sinks and its walls lean toward the cursor (the clip's tray tilt)
		cframe = CFrame.new(target) * CFrame.fromAxisAngle(flatUnit(target - eye), -bank) * CFrame.new(-target) * cframe
	end
	return cframe, target
end

-- [F] New: the response curve. Linear to Look.Knee, then a quadratic ease to (1 + Knee) / 2 at |v| = 1 (C1 at the knee,
-- flat at the edge). Knee 1 (V1) = the identity on -1..1.
function MapCamera.lookCurve(v: number): number
	local a = math.min(math.abs(v), 1)
	local knee = LOOK.Knee
	if knee < 1 and a > knee then
		local u = (a - knee) / (1 - knee)
		a = knee + (1 - knee) / 2 * (1 - (1 - u) * (1 - u))
	end
	return if v < 0 then -a else a
end

-- [G] restLook / newLook:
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

-- [H] lookGoal(fit, look, room?):
function MapCamera.lookGoal(fit: Fit, look: Vector2, room: LookRoom?): LookPose
	local x, y = math.clamp(look.X, -1, 1), math.clamp(look.Y, -1, 1)
	local turn = if room ~= nil then room.Turn else 1
	local slide = if room ~= nil then room.Pan else 1
	local sx, sy = MapCamera.lookCurve(x), MapCamera.lookCurve(y)
	local pan = Vector3.zero
	if LOOK.PanMode == "Screen" then
		-- (V2) the look point slides Pan of the half-width per unit x toward the cursor's side, so the stage slides a
		-- little the other way (clip: 4.6 % of the width per unit x); no vertical slide, no perspective blow-up
		local d = fit.Down
		local halfWidth = fit.Distance * math.tan(math.rad(fit.Fov) / 2) * fit.Aspect
		pan = Vector3.new(d.Z, 0, -d.X) * (LOOK.Pan * x * halfWidth * slide)
	else
		-- (V1) Pan of the way toward the ground point under the cursor
		local ground = if x ~= 0 or y ~= 0 then MapCamera.groundUnder(fit, x, y) else nil
		if ground ~= nil then
			local _, target = MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, 0, PITCH)
			local s = (ground - target) * (LOOK.Pan * slide)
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

-- [I] stepLook: goal -> Aim (one-pole, Look.Smooth s) -> spring (SpringK / SpringC) on six channels, fixed 1/240 s
-- sub-steps, dt clamped to 0.25 s. Smooth 0 (V1) sets Aim = goal exactly: bit-identical to the 2026-10-16 step.
function MapCamera.stepLook(state: LookState, goal: LookPose, dt: number): LookState
	local k, c, tau = LOOK.SpringK, LOOK.SpringC, LOOK.Smooth
	local p, v, a = state.Pose, state.Velocity, state.Aim or state.Pose
	local yaw, bank, pitch, panX, panZ, scale = p.Yaw, p.Bank, p.Pitch, p.Pan.X, p.Pan.Z, p.Scale
	local vYaw, vBank, vPitch, vX, vZ, vScale = v.Yaw, v.Bank, v.Pitch, v.Pan.X, v.Pan.Z, v.Scale
	local aYaw, aBank, aPitch, aX, aZ, aScale = a.Yaw, a.Bank, a.Pitch, a.Pan.X, a.Pan.Z, a.Scale
	local remaining = math.clamp(if dt == dt then dt else 0, 0, SPRING_MAX_DT)
	while remaining > 1e-7 do
		local h = math.min(remaining, SPRING_STEP)
		if tau > 0 then
			local f = 1 - math.exp(-h / tau)
			aYaw += (goal.Yaw - aYaw) * f
			aBank += (goal.Bank - aBank) * f
			aPitch += (goal.Pitch - aPitch) * f
			aX += (goal.Pan.X - aX) * f
			aZ += (goal.Pan.Z - aZ) * f
			aScale += (goal.Scale - aScale) * f
		else
			aYaw, aBank, aPitch, aX, aZ, aScale = goal.Yaw, goal.Bank, goal.Pitch, goal.Pan.X, goal.Pan.Z, goal.Scale
		end
		vYaw += (k * (aYaw - yaw) - c * vYaw) * h
		vBank += (k * (aBank - bank) - c * vBank) * h
		vPitch += (k * (aPitch - pitch) - c * vPitch) * h
		vX += (k * (aX - panX) - c * vX) * h
		vZ += (k * (aZ - panZ) - c * vZ) * h
		vScale += (k * (aScale - scale) - c * vScale) * h
		yaw += vYaw * h
		bank += vBank * h
		pitch += vPitch * h
		panX += vX * h
		panZ += vZ * h
		scale += vScale * h
		remaining -= h
	end
	return {
		Pose = { Yaw = yaw, Bank = bank, Pitch = pitch, Pan = Vector3.new(panX, 0, panZ), Scale = scale },
		Velocity = { Yaw = vYaw, Bank = vBank, Pitch = vPitch, Pan = Vector3.new(vX, 0, vZ), Scale = vScale },
		Aim = { Yaw = aYaw, Bank = aBank, Pitch = aPitch, Pan = Vector3.new(aX, 0, aZ), Scale = aScale },
	}
end

-- [J] lookPose passes the bank:
function MapCamera.lookPose(fit: Fit, look: LookPose, orbit: number?): (CFrame, Vector3)
	return MapCamera.place(
		fit.Center + look.Pan,
		fit.Down,
		fit.Distance * look.Scale,
		fit.Shift,
		look.Yaw + (orbit or 0),
		PITCH + look.Pitch,
		look.Bank
	)
end

-- [K] New: how much of the look this fit can take (V2 only; V1 = {1, 1}). One pass when everything fits (16 border
-- cursors x 8 box corners + a 5 x 5 floor grid); else 10-step bisections: the slide gives way first, then the turn.
-- Cached by MapController with the fit (same key).
local ROOM_CURSORS = table.freeze({
	Vector2.new(-1, -1), Vector2.new(0, -1), Vector2.new(1, -1), Vector2.new(-1, 0),
	Vector2.new(1, 0), Vector2.new(-1, 1), Vector2.new(0, 1), Vector2.new(1, 1),
	Vector2.new(-0.5, -1), Vector2.new(0.5, -1), Vector2.new(-0.5, 1), Vector2.new(0.5, 1),
	Vector2.new(-1, -0.5), Vector2.new(-1, 0.5), Vector2.new(1, -0.5), Vector2.new(1, 0.5),
})
MapCamera.RoomCursors = ROOM_CURSORS

function MapCamera.lookRoom(fit: Fit, stage: Stage): LookRoom
	if LOOK.Tuning == "V1" then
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
				table.insert(floor, { World = world, X = x, Y = -y }) -- the cursor that parks on it (y down)
			end
		end
	end
	local function fits(turn: number, pan: number): boolean
		local room = { Turn = turn, Pan = pan }
		for _, c in ROOM_CURSORS do
			local pose = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, c, room))
			for _, point in corners do
				local x, y, inFront = MapCamera.project(pose, fit.Fov, fit.Aspect, point)
				if not inFront or math.abs(x) > LOOK.RoomEdge or math.abs(y) > LOOK.RoomEdge then
					return false
				end
			end
		end
		for _, spot in floor do
			local pose = MapCamera.lookPose(fit, MapCamera.lookGoal(fit, Vector2.new(spot.X, spot.Y), room))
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
			if test(mid) then
				lo = mid
			else
				hi = mid
			end
		end
		return lo
	end
	if fits(1, 1) then
		return { Turn = 1, Pan = 1 }
	end
	if not fits(1, 0) then
		return { Turn = bisect(function(r)
			return fits(r, 0)
		end), Pan = 0 }
	end
	return { Turn = 1, Pan = bisect(function(r)
		return fits(1, r)
	end) }
end

-- [L] New: a touch drag as a look target. The drag past `slop` px, over `range` px for a full look, each way -1..1
-- (y down). Zero inside the slop, so nothing jumps when the drag starts.
function MapCamera.dragTarget(start: Vector2, position: Vector2, slop: number, range: number): Vector2
	local d = position - start
	local m = d.Magnitude
	if m <= slop or range <= 0 then
		return Vector2.zero
	end
	local e = d * ((m - slop) / m) / range
	return Vector2.new(math.clamp(e.X, -1, 1), math.clamp(e.Y, -1, 1))
end

-- [M] New: the roll (radians) of `cframe` about its own look axis, measured from the world-up framing of the same look
-- (+ = RightVector tipped up). 0 for every pose without a bank.
function MapCamera.rollOf(cframe: CFrame): number
	local look = cframe.LookVector
	if math.abs(look.Y) > 0.9999 then
		return 0
	end
	local relative = CFrame.lookAt(Vector3.zero, look):ToObjectSpace(cframe.Rotation)
	return math.atan2(relative.RightVector.Y, relative.RightVector.X)
end

-- [N] blend(): mid-crane the rotation carries the stage pose's own roll x t (it rides in with the crane instead of
-- twisting in the last 15 %). Replace
--     rotation = CFrame.lookAt(position, look).Rotation
-- with
--     rotation = CFrame.lookAt(position, look).Rotation
--     if math.abs(roll) > 1e-6 then
--         rotation *= CFrame.Angles(0, 0, roll * t)
--     end
-- and compute `local roll = MapCamera.rollOf(stagePose)` once near the top of blend (after the t >= 0.999 return).
-- The t < 0.15 / t > 0.85 lerps stay; ends stay exact. Without a bank, roll is 0 and the result is today's.

---------------------------------------------------------------------------------------------- MapController
--[[
[1] Upvalues (near `local craneArrivedAt`):
	local cameraRoom: MapCamera.LookRoom = { Turn = 1, Pan = 1 } -- (motion v2) how much of the look this fit takes
	local craneSince: number? = nil -- (motion v2) frame-time seconds since the crane arrived (the settle)
    and delete `local craneArrivedAt: number? = nil`.

[2] resetLook(): `craneArrivedAt = nil` -> `craneSince = nil`.

[3] Replace lookCursor() with:
	-- (motion v2) The look target, -1..1 each way, y down: the DevBridge cursor; on touch the stage drag (V2: the drag
	-- past the slop over Look.TouchRange x the screen height; V1: the finger's place); else the map cursor; zero
	-- without one (the look springs back to the middle).
	local function lookTargetNow(viewport: Vector2): Vector2
		if devCursor ~= nil then
			return MapCamera.lookTarget(devCursor, viewport)
		end
		if isTouch() then
			local drag = touchLook
			if drag == nil then
				return Vector2.zero
			end
			local range = MapCamera.Look.TouchRange
			if range <= 0 then
				return MapCamera.lookTarget(drag.Position, viewport)
			end
			local slop = TOUCH_DRAG_SLOP * MapCursor.pixelScale(viewport.Y)
			return MapCamera.dragTarget(drag.Start, drag.Position, slop, range * viewport.Y)
		end
		return MapCamera.lookTarget(cursor, viewport)
	end

[4] stepCamera():
	cameraK = MapCursor.stepOpen(cameraK, openFactor > 0 and mapHeld() and not travelling, math.min(dt, MapCamera.Crane.MaxDt))
	...
	if fit == nil or key ~= cameraFitKey then
		fit = MapCamera.fit(stage, projection.Down, aspect)
		cameraFit, cameraFitKey = fit, key
		cameraRoom = MapCamera.lookRoom(fit :: MapCamera.Fit, stage)
	end
	... LookTo branch:
		if pending == nil and localJump == nil then
			cameraGoal = MapCamera.lookGoal(fit :: MapCamera.Fit, lookTargetNow(viewport), cameraRoom)
		end
		cameraLook = MapCamera.stepLook(cameraLook, cameraGoal, dt)
		cameraAtRest = false
		if craneSince ~= nil then
			craneSince = (craneSince :: number) + math.min(dt, 0.1)
		elseif cameraK >= 1 then
			craneSince = 0
		end
		local orbit = MapCamera.craneOrbit(cameraK, craneSince)
		pose, look = MapCamera.lookPose(fit :: MapCamera.Fit, cameraLook.Pose, orbit)

[5] onRenderStep(): move `updateCursor(dt, isOpen and not wasOpen)` from after the `if isOpen ~= wasOpen then ... end`
    block to the line just before `stepCamera(dt, Workspace.CurrentCamera, diorama)`.

[6] DevBridge State.Look:
	Style = MapCamera.Look.Style,
	Tuning = MapCamera.Look.Tuning,
	Yaw = math.deg(cameraLook.Pose.Yaw),
	Bank = math.deg(cameraLook.Pose.Bank),
	Pitch = math.deg(cameraLook.Pose.Pitch),
	Pan = cameraLook.Pose.Pan,
	Scale = cameraLook.Pose.Scale,
	GoalYaw = math.deg(cameraGoal.Yaw),
	GoalBank = math.deg(cameraGoal.Bank),
	GoalPitch = math.deg(cameraGoal.Pitch),
	Room = { Turn = cameraRoom.Turn, Pan = cameraRoom.Pan },
	CraneOrbit = math.deg(MapCamera.craneOrbit(cameraK, craneSince)),
	TouchDragging = touchLook ~= nil,
]]
