--!strict
--[[
	PROPOSAL SKETCH, NOT PUSHED (feel-first, 2026-10-16). These are the additions to MapController.MapCamera for the
	"Tilt" look style. Everything that exists today (fit, place, project, toScreen, pose, lean, LookTo's lookTarget /
	groundUnder / lookGoal / stepLook / lookPose, craneOrbit, blend, heightRange) stays unchanged as the rollback
	path.

	Style switch (module attribute LookStyle, read at load):
	  * unset   -> "Tilt" (this sketch);
	  * "LookTo" -> the 2026-10-16 look;
	  * "Lean"   -> the look before that.

	Python model with the same maths: tilt.py (geometry.py, timing.py, chase_time.py check it).
]]

local LOOK_STYLE = script:GetAttribute("LookStyle")
local STYLE = if LOOK_STYLE == "Lean" then "Lean" elseif LOOK_STYLE == "LookTo" then "LookTo" else "Tilt"
local PITCH = if STYLE == "Lean" then 1.1 else math.rad(55) -- unchanged for Tilt / LookTo

local TILT = table.freeze({
	Bank = math.rad(14), -- tray tilt at full reach about the flat forward axis (cursor right: right side sinks)
	Pitch = math.rad(10), -- at full reach: cursor low -> steeper, high -> flatter
	Reach = 1.5, -- stage half-extents from the stage's middle (on screen) where the tilt is full
	Anchor = 1, -- 1: pivot = floor point under the look cursor (nothing under the cursor drifts); 0: centre pivot
	Inset = 1, -- the pivot stays inside the stage's rest box (x this)
	Tau = 0.045, -- s: input low-pass on the cursor target
	OmegaX = 9, -- rad/s: critically damped follow, left / right
	OmegaY = 8, -- rad/s: up / down (the vertical stretch reads calmer a touch slower)
	Limit = 0.97, -- NDC: every stage-box corner stays inside +-Limit at any look (sets the per-fit Scale)
})
local TILT_STEP = 1 / 240
local TILT_MAX_DT = 0.25

export type TiltFrame = { MidX: number, MidY: number, HalfX: number, HalfY: number, Scale: number }
export type TiltState = { Smooth: Vector2, Cursor: Vector2, Velocity: Vector2 }

-- (sat) C1 saturation: slope 1.5 at 0, exactly 1 with zero slope at r = 1, flat beyond.
local function sat(r: number): number
	if r >= 1 then
		return 1
	end
	return r * (1.5 - 0.5 * r * r)
end

-- (tiltShape) bank / pitch (radians) for a look cursor c (lookTarget units: -1..1, y down). The radial
-- saturation keeps the tilt's direction and eases its size into the maximum.
function MapCamera.tiltShape(frame: TiltFrame, c: Vector2): (number, number)
	local vx = (c.X - frame.MidX) / frame.HalfX / TILT.Reach
	local vy = (c.Y - frame.MidY) / frame.HalfY / TILT.Reach
	local r = math.sqrt(vx * vx + vy * vy)
	local s = if r > 1e-9 then sat(r) / r else 1.5
	return frame.Scale * TILT.Bank * vx * s, frame.Scale * TILT.Pitch * vy * s
end

-- (tiltPose) The rest rig (orbited `orbit` by the crane's settle) rotated about the pivot. The pivot is the floor
-- point under the look cursor, cast through the REST pose and clamped to the stage's rest box. Because the
-- rotation's axes pass through the pivot, the pivot keeps its screen spot at any angle, and so does a marker under
-- the cursor. Returns the CFrame and the rotated look point (for blend).
function MapCamera.tiltPose(fit: Fit, frame: TiltFrame, c: Vector2, orbit: number?): (CFrame, Vector3)
	local bank, pitch = MapCamera.tiltShape(frame, c)
	local ax = frame.MidX
		+ math.clamp(c.X - frame.MidX, -TILT.Inset * frame.HalfX, TILT.Inset * frame.HalfX) * TILT.Anchor
	local ay = frame.MidY
		+ math.clamp(c.Y - frame.MidY, -TILT.Inset * frame.HalfY, TILT.Inset * frame.HalfY) * TILT.Anchor
	local rest, look = MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, orbit or 0, PITCH)
	local pivot = MapCamera.groundUnder(fit, ax, ay) or look
	local forward = -fit.Down -- flat (fit.Down is a flat unit)
	local right = forward:Cross(Vector3.yAxis) -- MapProjection's screen right for this Down
	local spin = CFrame.fromAxisAngle(forward, -bank) * CFrame.fromAxisAngle(right, -pitch)
	local about = CFrame.new(pivot) * spin * CFrame.new(-pivot)
	return about * rest, about * look
end

-- (tiltFrame) The stage box's rest on-screen box (lookTarget units) and the safety Scale. Scale is the largest
-- uniform scale of Bank / Pitch (bisection, 10 steps) that keeps all 8 corners in front of the lens and inside
-- +-Limit NDC for look cursors on a 9 x 9 grid of the whole screen square. The smoothed cursor never leaves the hull
-- of its targets (see stepTilt), so this covers every frame, not just settled looks. Cache it with the fit (same
-- key).
function MapCamera.tiltFrame(fit: Fit, stage: Stage): TiltFrame
	local rest = MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, 0, PITCH)
	local points = MapCamera.corners(stage)
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in points do
		local x, y = MapCamera.project(rest, fit.Fov, fit.Aspect, p)
		x0, x1, y0, y1 = math.min(x0, x), math.max(x1, x), math.min(y0, -y), math.max(y1, -y)
	end
	local frame = {
		MidX = (x0 + x1) / 2,
		MidY = (y0 + y1) / 2,
		HalfX = math.max((x1 - x0) / 2, 0.05),
		HalfY = math.max((y1 - y0) / 2, 0.05),
		Scale = 1,
	}
	local function safe(scale: number): boolean
		frame.Scale = scale
		for i = -4, 4 do
			for j = -4, 4 do
				local pose = MapCamera.tiltPose(fit, frame, Vector2.new(i / 4, j / 4))
				for _, p in points do
					local x, y, inFront = MapCamera.project(pose, fit.Fov, fit.Aspect, p)
					if not inFront or math.abs(x) > TILT.Limit or math.abs(y) > TILT.Limit then
						return false
					end
				end
			end
		end
		return true
	end
	local scale = 1
	if not safe(1) then
		local lo, hi = 0, 1
		for _ = 1, 10 do
			local mid = (lo + hi) / 2
			if safe(mid) then
				lo = mid
			else
				hi = mid
			end
		end
		scale = lo
	end
	frame.Scale = scale
	return table.freeze(frame)
end

function MapCamera.newTilt(at: Vector2?): TiltState
	local start = at or Vector2.zero
	return { Smooth = start, Cursor = start, Velocity = Vector2.zero }
end

-- (stepTilt) The look cursor follows `target`: a 1st-order low-pass (Tau), then a critically damped follow per axis
-- (OmegaX / OmegaY). Exact updates in fixed 1/240 s sub-steps, so 30 and 144 fps agree. dt is capped at 0.25 s.
-- Both stages have non-negative impulse responses, so the look cursor is always a weighted average of past
-- targets: it never overshoots and never leaves the screen square.
local function follow(p: number, v: number, goal: number, w: number, h: number): (number, number)
	local x0 = p - goal
	local b = v + w * x0
	local e = math.exp(-w * h)
	return goal + (x0 + b * h) * e, (v - w * b * h) * e
end

function MapCamera.stepTilt(state: TiltState, target: Vector2, dt: number): TiltState
	local lx, ly = state.Smooth.X, state.Smooth.Y
	local px, py = state.Cursor.X, state.Cursor.Y
	local vx, vy = state.Velocity.X, state.Velocity.Y
	local remaining = math.clamp(if dt == dt then dt else 0, 0, TILT_MAX_DT)
	while remaining > 1e-7 do
		local h = math.min(remaining, TILT_STEP)
		local a = 1 - math.exp(-h / TILT.Tau)
		lx += (target.X - lx) * a
		ly += (target.Y - ly) * a
		px, vx = follow(px, vx, lx, TILT.OmegaX, h)
		py, vy = follow(py, vy, ly, TILT.OmegaY, h)
		remaining -= h
	end
	return { Smooth = Vector2.new(lx, ly), Cursor = Vector2.new(px, py), Velocity = Vector2.new(vx, vy) }
end

--[[
	MapController.stepCamera, Tilt branch (replaces the LookTo branch only when MapCamera.Look.Style == "Tilt"; the
	LookTo and Lean branches stay as they are):

	-- cached with the fit (same key): cameraFrame = MapCamera.tiltFrame(fit, stage)
	if pending == nil and localJump == nil then
		local point = lookCursor()
		tiltTarget = if point ~= nil
			then MapCamera.lookTarget(point, viewport)
			else Vector2.new(cameraFrame.MidX, cameraFrame.MidY) -- no cursor / finger lifted: back to rest exactly
	end -- otherwise the target holds (a pick waits or charges), as today
	cameraTilt = MapCamera.stepTilt(cameraTilt, tiltTarget, dt)
	cameraAtRest = false
	if cameraK >= 1 and craneArrivedAt == nil then
		craneArrivedAt = os.clock()
	end
	local arrived = craneArrivedAt
	local orbit = MapCamera.craneOrbit(cameraK, if arrived ~= nil then os.clock() - arrived else nil)
	pose, look = MapCamera.tiltPose(fit, cameraFrame, cameraTilt.Cursor, orbit)

	resetLook(): cameraTilt = MapCamera.newTilt(); tiltTarget = Vector2.zero (with the existing resets).
	The crane: cameraK = MapCursor.stepOpen(cameraK, ..., math.min(dt, 1 / 20)), so a hitch delays the crane
	instead of jumping it.
	DevBridge State.Look (Tilt): { Style, Bank = deg, Pitch = deg, Cursor = cameraTilt.Cursor, Target = tiltTarget,
	Scale = cameraFrame.Scale, CraneOrbit = deg, TouchDragging }.
]]
