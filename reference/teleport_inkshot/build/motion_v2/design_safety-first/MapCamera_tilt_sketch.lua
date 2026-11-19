--!strict
-- Safety-first Look v2 ("Tilt") for MapController.MapCamera: the code the proposal adds (sketch for multi_edit).
-- The CFrame maths was cross-checked in Studio (Edit mode, read-only) against design_safety-first/geom.py: identical
-- camera positions, RightVector.Y, LookVector.Y and corner extents to 4 decimals (Tidewater 16:9, 5 cursors).
-- Everything below is pure; MapController owns the state (see the bottom block).

-- LookStyle attribute: unset -> "Tilt" (v2), "LookTo" -> the 2026-10-16 v1 look (yaw 11 / pan 0.17 / zoom 0.04 springs),
-- "Lean" -> the camera before 2026-10-16 (pitch 63). Read at load, like today.
local STYLE_ATTR = script:GetAttribute("LookStyle")
local LEAN_STYLE = STYLE_ATTR == "Lean"
local V1_STYLE = STYLE_ATTR == "LookTo"

local LOOK = table.freeze({
	Style = if LEAN_STYLE then "Lean" elseif V1_STYLE then "LookTo" else "Tilt",
	-- v2 Tilt: rotation only, about the rest look point (no pan, no zoom)
	Bank = math.rad(15), -- tray tilt about the flat forward axis at x = +-1 (18 deg/x near the middle, clip 17.4-18.2)
	PitchDown = math.rad(10), -- steeper at y = +1 (cursor at the bottom): 55 -> 65
	PitchUp = math.rad(8), -- flatter at y = -1 (cursor at the top): 55 -> 47
	Soft = 0.2, -- curve(u) = u (1 + Soft - Soft u^2): bank = 18x - 3x^3 deg (the clip's own fit: 18.2x - 2.5x^3)
	Omega = table.freeze({ KeyboardMouse = 10, Gamepad = 18, Touch = 10 }), -- rad/s, critically damped cursor filter
	HoldOmega = 18, -- brake while a hover holds the look
	HoldSpeed = 0.6, -- look units (half-screens) per s: a hover holds the look only below this cursor speed
	HoldIn = 0.08, -- s, smoothstep weight 0 -> 1 when the hold engages
	HoldOut = 0.20, -- s, 1 -> 0 when the hover ends (the goal never jumps)
	SpeedTau = 0.05, -- s, the cursor-speed estimate's smoothing
	Safe = 0.96, -- headroom: every stage-box corner inside +-0.96 NDC at every cursor (crane settle included)
	Chase = 0.12, -- headroom: the floor spot under an on-stage cursor moves at most 0.12 NDC (65 px at 1080p)
	TouchRange = 0.4, -- a drag of 0.4 x the screen height (after the slop) is a full look
	-- v1 LookTo numbers, kept for the "LookTo" rollback (MapDiorama v1 tests run when Style == "LookTo")
	Yaw = math.rad(11),
	Pitch = math.rad(5),
	Pan = 0.17,
	Zoom = 0.04,
	SpringK = 42,
	SpringC = 12,
})

export type TiltState = { P: Vector2, V: Vector2 }

-- (Tilt) the response curve on -1..1: odd, monotone, curve(1) = 1, slope 1 + Soft at 0 and 1 - 2 Soft at 1.
function MapCamera.lookCurve(u: number): number
	local x = math.clamp(u, -1, 1)
	return x * (1 + LOOK.Soft - LOOK.Soft * x * x)
end

-- (Tilt) bank and pitch (radians) for a filtered look target `c` (-1..1, y down) at headroom factor `scale`.
function MapCamera.tiltAngles(c: Vector2, scale: number): (number, number)
	local gy = MapCamera.lookCurve(c.Y)
	local bank = LOOK.Bank * MapCamera.lookCurve(c.X) * scale
	local pitch = (if gy >= 0 then LOOK.PitchDown else LOOK.PitchUp) * gy * scale
	return bank, pitch
end

--[[
	(Tilt) The fitted pose turned like a tray about the rest look point: pitch about the flat screen-right axis (+ =
	steeper), then bank about the flat forward axis (x > 0 tips RightVector up: the cursor's side sinks, the walls lean
	toward it, the camera looks toward it). `settle` (the crane's settle, radians) is added to the pitch. The look point
	stays exactly mid-screen; no pan, no zoom. Returns the CFrame and the look point.
]]
function MapCamera.tiltPose(fit: Fit, c: Vector2, scale: number, settle: number?): (CFrame, Vector3)
	local cframe, target = MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, 0, PITCH)
	local bank, pitch = MapCamera.tiltAngles(c, scale)
	pitch += (settle or 0) * scale
	local d = flatUnit(fit.Down)
	local forward = -d
	local right = Vector3.new(d.Z, 0, -d.X)
	local pivot = CFrame.new(target)
	local turn = CFrame.fromAxisAngle(forward, -bank) * CFrame.fromAxisAngle(right, -pitch)
	return pivot * turn * pivot:Inverse() * cframe, target
end

function MapCamera.newTilt(): TiltState
	return { P = Vector2.zero, V = Vector2.zero }
end

-- (Tilt) the critically damped 2-D filter on the look target (k = w^2, c = 2w; fixed 1/240 s sub-steps; dt capped
-- at 0.25 s). From rest it never passes its goal; the result is clamped to the unit square.
function MapCamera.stepTilt(state: TiltState, goal: Vector2, dt: number, omega: number): TiltState
	local k, c = omega * omega, 2 * omega
	local p, v = state.P, state.V
	local remaining = math.clamp(if dt == dt then dt else 0, 0, SPRING_MAX_DT)
	while remaining > 1e-7 do
		local h = math.min(remaining, SPRING_STEP)
		v += (k * (goal - p) - c * v) * h
		p += v * h
		remaining -= h
	end
	return { P = Vector2.new(math.clamp(p.X, -1, 1), math.clamp(p.Y, -1, 1)), V = v }
end

-- (Tilt) where the look stops if it brakes now at `omega` with no overshoot: p + v / omega (monotone).
function MapCamera.holdPoint(state: TiltState, omega: number): Vector2
	local p = state.P + state.V / omega
	return Vector2.new(math.clamp(p.X, -1, 1), math.clamp(p.Y, -1, 1))
end

-- (Tilt) a touch drag's look target: its offset from where it went down, less the slop, over `range` px.
-- 0 the moment the slop is passed (no jump), +-1 after `range` px more.
function MapCamera.dragTarget(start: Vector2, position: Vector2, slop: number, range: number): Vector2
	local d = position - start
	local m = d.Magnitude
	if m <= slop or range <= 0 then
		return Vector2.zero
	end
	local e = d * ((m - slop) / m) / range
	return Vector2.new(math.clamp(e.X, -1, 1), math.clamp(e.Y, -1, 1))
end

--[[
	(Tilt) The headroom factor (0..1) for a fit: the largest scale of every look angle such that, for the 32 cursors
	on the screen border (9 per side) with and without the crane settle, all 8 stage-box corners stay inside +-Safe NDC,
	and the floor spot under each of 9 x 9 footprint points (MapBounds X/Z at FloorY) moves at most Chase NDC. 12-step
	bisection, about 9k projections: compute it once with the fit (MapController caches it under the fit's key).
	1.0 on Tidewater / TestArena / TestingMap at 16:9, 16:10, 19.5:9, 21:9 and 4:3 (both teams).
]]
function MapCamera.tiltHeadroom(fit: Fit, stage: Stage): number
	local ring: { Vector2 } = {}
	for i = 0, 8 do
		local u = -1 + i / 4
		table.insert(ring, Vector2.new(u, -1))
		table.insert(ring, Vector2.new(u, 1))
		if i > 0 and i < 8 then
			table.insert(ring, Vector2.new(-1, u))
			table.insert(ring, Vector2.new(1, u))
		end
	end
	local points = MapCamera.corners(stage)
	local rest = MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, 0, PITCH)
	local floor: { { World: Vector3, Look: Vector2 } } = {}
	for i = 0, 8 do
		for j = 0, 8 do
			local world = Vector3.new(stage.MinX + (stage.MaxX - stage.MinX) * i / 8, stage.FloorY, stage.MinZ + (stage.MaxZ - stage.MinZ) * j / 8)
			local x, y, inFront = MapCamera.project(rest, fit.Fov, fit.Aspect, world)
			if inFront and math.abs(x) <= 1 and math.abs(y) <= 1 then
				table.insert(floor, { World = world, Look = Vector2.new(x, -y) })
			end
		end
	end
	local settle = CRANE.Overshoot
	local function ok(scale: number): boolean
		for _, c in ring do
			for _, extra in { 0, settle } do
				local cframe = MapCamera.tiltPose(fit, c, scale, extra)
				for _, point in points do
					local x, y, inFront = MapCamera.project(cframe, fit.Fov, fit.Aspect, point)
					if not inFront or math.abs(x) > LOOK.Safe or math.abs(y) > LOOK.Safe then
						return false
					end
				end
			end
		end
		for _, spot in floor do
			local cframe = MapCamera.tiltPose(fit, spot.Look, scale)
			local x, y = MapCamera.project(cframe, fit.Fov, fit.Aspect, spot.World)
			if math.sqrt(((x - spot.Look.X) * fit.Aspect) ^ 2 + (-y - spot.Look.Y) ^ 2) > LOOK.Chase then
				return false
			end
		end
		return true
	end
	if ok(1) then
		return 1
	end
	local lo, hi = 0, 1
	for _ = 1, 12 do
		local mid = (lo + hi) / 2
		if ok(mid) then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

--[[ MapController (Tilt branch of stepCamera), state next to cameraLook:
	local tilt = MapCamera.newTilt(); local tiltHoldPoint: Vector2? = nil; local tiltHoldClock = 0 -- 0..1
	local lookSpeed = 0; local lastLookTarget: Vector2? = nil; local cameraHeadroom = 1; local craneSince: number? = nil
	resetLook(): all of the above back to rest (tilt = newTilt(), hold nil, clock 0, speed 0, last nil, craneSince nil).
	Fit cache (when the key changes): cameraHeadroom = MapCamera.tiltHeadroom(fit, stage)

	elseif MapCamera.Look.Style == "Tilt" then
		local cfg = MapCamera.Look
		local device = InputController:GetDevice()
		local target: Vector2
		if devCursor ~= nil then
			target = MapCamera.lookTarget(devCursor, viewport)
		elseif isTouch() then
			local drag = touchLook
			target = if drag ~= nil then MapCamera.dragTarget(drag.Start, drag.Position,
				TOUCH_DRAG_SLOP * MapCursor.pixelScale(viewport.Y), cfg.TouchRange * viewport.Y) else Vector2.zero
		else
			target = MapCamera.lookTarget(cursor, viewport) -- this frame's cursor (updateCursor now runs first)
		end
		if lastLookTarget ~= nil and dt > 0 then
			lookSpeed += ((target - lastLookTarget).Magnitude / dt - lookSpeed) * (1 - math.exp(-dt / cfg.SpeedTau))
		end
		lastLookTarget = target
		local hovering = hover ~= nil and devHover == nil and device ~= "Touch"
		if hovering and tiltHoldPoint == nil and lookSpeed < cfg.HoldSpeed then
			tiltHoldPoint = MapCamera.holdPoint(tilt, cfg.HoldOmega)
		end
		local engaged = hovering and tiltHoldPoint ~= nil
		tiltHoldClock = if engaged then math.min(1, tiltHoldClock + dt / cfg.HoldIn) else math.max(0, tiltHoldClock - dt / cfg.HoldOut)
		if tiltHoldClock <= 0 and not engaged then
			tiltHoldPoint = nil
		end
		local w = tiltHoldClock * tiltHoldClock * (3 - 2 * tiltHoldClock)
		if pending == nil and localJump == nil then -- the pick / charge / flight freeze, as today
			tiltGoal = if tiltHoldPoint ~= nil then target:Lerp(tiltHoldPoint, w) else target
		end
		local base = cfg.Omega[device] or cfg.Omega.KeyboardMouse
		tilt = MapCamera.stepTilt(tilt, tiltGoal, dt, base + (cfg.HoldOmega - base) * w)
		cameraAtRest = false
		if cameraK >= 1 then
			craneSince = (craneSince or 0) + math.min(dt, 0.1) -- dt clock, not os.clock
		end
		pose, look = MapCamera.tiltPose(fit, tilt.P, cameraHeadroom, MapCamera.craneOrbit(cameraK, craneSince))
]]
