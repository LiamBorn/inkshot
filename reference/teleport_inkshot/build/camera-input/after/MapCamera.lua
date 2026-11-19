--!strict
--[[
	MapCamera — the stage map's overhead camera (pure; INKWAVE 53b9aa3 src/game/cameraRig.js:17, 213-292).
	(2026-10-06, Figma "Teleporting") While the map is held with the designer's Teleporting StageMapScreen
	(MapController's diorama mode), the RENDERED view swoops up from the gameplay camera into a steep telephoto shot
	of the whole stage from behind the viewer's own base (own base at the bottom of the screen) and back down on
	release. The gameplay camera keeps running underneath (CameraController): MapController only overrides the
	rendered Camera.CFrame / FieldOfView after it, each frame the map is open.

	  * fit: the distance and look shift that fit the stage box (bounds x FloorY..RoofY) into the free screen area
	    (x within ±FitX, y within FitBottom..FitTop, normalised device coordinates -1..1, y up): INKWAVE's
	    _fitDiorama, a 28-step bisection on the distance, then the look point slides along the stage so the box
	    sits centred in the band; 4 passes.
	  * pose: Pitch below the horizon looking along -Down (Down = the world direction toward the own base, as
	    MapProjection.chooseDown picks it), leaned a touch toward the map cursor (lean x, y in -1..1).
	  * blend(e): the crane from the gameplay pose at eased open factor e: it rises a little ahead of the travel,
	    the look point slides from LookAhead studs in front of the gameplay view to the stage, the orientation is
	    exact at both ends and the vertical field of view goes to Fov.
	  * toScreen: the perspective projection the engine draws with (vertical field of view, viewport aspect), so
	    pins land on the rendered stage without a Camera instance (Edit-mode specs).
	  * (2026-10-16, InkShot Teleporting; reference/teleport_inkshot/PLAN.md §4 D3 / D4 / D5, M1) Look (Style "LookTo",
	    like the user's clip): the shot looks toward the map cursor. With x, y the cursor's offset from the screen
	    centre (-1..1, y down; lookTarget) it orbits -Look.Yaw x, tilts +Look.Pitch y (cursor low: steeper), its look
	    point slides Look.Pan of the way toward the ground point under the cursor (the ray through the rest pose,
	    groundUnder) and it comes Look.Zoom x |c| closer (lookGoal), every value on a spring (SpringK / SpringC, fixed
	    1/240 s sub-steps; stepLook), applied by lookPose. The crane settles with a small orbit (craneOrbit: Crane
	    .Overshoot riding in with the crane's last part, back to 0 in Crane.Settle s). Pitch 55 degrees (63 before).
	    Rollback: this module's LookStyle attribute "Lean" = the camera before 2026-10-16 (Pitch 63 degrees, no settle,
	    Look.Style "Lean": MapController uses leanTarget / stepLean / pose, today's lean).
	Owner: (2026-10-06, Teleporting stage map) private helper of MapController.
]]

-- (2026-10-16, Teleporting D3 / D5) the LookStyle attribute "Lean" brings back the camera before (rollback)
local LEAN_STYLE = script:GetAttribute("LookStyle") == "Lean"
-- radians below the horizon: (2026-10-16, D5) 55 degrees so the walls read (INKWAVE DIO_PITCH 1.1 = 63 before)
local PITCH = if LEAN_STYLE then 1.1 else math.rad(55)
local FOV = 30 -- vertical degrees (INKWAVE DIO_FOV: a telephoto look down the stage)
local FIT_X = 0.92
local FIT_BOTTOM = -0.72
local FIT_TOP = 0.74
local DISTANCE_MIN = 20
local DISTANCE_MAX = 8000
local BISECT_STEPS = 28
local CENTRE_PASSES = 4
local LOOK_AHEAD = 48 -- studs (INKWAVE 12 m x 4 studs per metre)
local LEAN_YAW = 0.09 -- radians at a full lean
local LEAN_PITCH = 0.05
local LEAN_RATE = 4 -- 1/s
local RISE = 0.35 -- the lens climbs ahead of its travel by up to RISE x e(1-e)
-- (2026-10-16, Teleporting D3 / D4: PLAN.md §4 ★ A) the look toward the map cursor; Style "Lean" = the lean above
local LOOK = table.freeze({
	Style = if LEAN_STYLE then "Lean" else "LookTo",
	Yaw = math.rad(11), -- orbit at a full sideways look (the stage turns toward the cursor)
	Pitch = math.rad(5), -- tilt at a full look down (steeper) / up (flatter)
	Pan = 0.17, -- of the way toward the ground point under the cursor
	Zoom = 0.04, -- closer at a full look
	SpringK = 42, -- 1/s^2 (about 0.35 s, a hint of overshoot)
	SpringC = 12, -- 1/s
})
local SPRING_STEP = 1 / 240 -- the look springs' fixed sub-step (frame-rate independent)
local SPRING_MAX_DT = 0.25 -- a hitch springs at most this far in one frame
-- (2026-10-16, Teleporting M1) the crane's settle: a small orbit that rides in over the crane's last part and eases
-- back once it arrived
local CRANE = table.freeze({
	Overshoot = if LEAN_STYLE then 0 else math.rad(3),
	From = 0.55, -- open factor the orbit starts riding in from
	Settle = 0.25, -- seconds back to the pose after the crane arrived
})

export type Stage = {
	MinX: number,
	MaxX: number,
	MinZ: number,
	MaxZ: number,
	FloorY: number, -- the low end of the stage box (its lowest floors)
	RoofY: number, -- the high end (its rooftops)
}

export type Fit = {
	Center: Vector3, -- the stage's XZ centre at FloorY
	Down: Vector3, -- unit cardinal: the world direction toward the bottom of the screen
	Distance: number,
	Shift: number, -- studs the look point sits beyond the centre (along -Down)
	Aspect: number,
	Fov: number,
}

-- (2026-10-16, Teleporting D3) The look's offsets from the fitted pose: orbit and tilt (radians, added to the pose's
-- yaw / pitch), the look point's flat slide (studs) and the distance factor.
export type LookPose = { Yaw: number, Pitch: number, Pan: Vector3, Scale: number }
export type LookState = { Pose: LookPose, Velocity: LookPose }

local MapCamera = {}

MapCamera.Pitch = PITCH
MapCamera.Fov = FOV
MapCamera.FitX = FIT_X
MapCamera.FitBottom = FIT_BOTTOM
MapCamera.FitTop = FIT_TOP
MapCamera.LookAhead = LOOK_AHEAD
MapCamera.Look = LOOK -- (2026-10-16)
MapCamera.Crane = CRANE

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function flatUnit(direction: Vector3): Vector3
	local flat = Vector3.new(direction.X, 0, direction.Z)
	return if flat.Magnitude > 1e-6 then flat.Unit else Vector3.zAxis
end

--[[
	Normalised device coordinates (x right, y up, -1..1 across the view) of `point` seen through `cframe` with a
	vertical field of view `fov` (degrees) on a view `aspect` (width / height) wide; false behind the lens.
]]
function MapCamera.project(cframe: CFrame, fov: number, aspect: number, point: Vector3): (number, number, boolean)
	local local_ = cframe:PointToObjectSpace(point)
	local depth = -local_.Z
	if depth <= 1e-3 then
		return 0, 0, false
	end
	local t = math.tan(math.rad(fov) / 2)
	return local_.X / depth / (t * aspect), local_.Y / depth / t, true
end

-- Screen pixels (y down) of `point` on a `viewport`, as the engine draws it; false behind the lens.
function MapCamera.toScreen(cframe: CFrame, fov: number, viewport: Vector2, point: Vector3): (number, number, boolean)
	local aspect = viewport.X / math.max(1, viewport.Y)
	local x, y, inFront = MapCamera.project(cframe, fov, aspect, point)
	return (x + 1) / 2 * viewport.X, (1 - y) / 2 * viewport.Y, inFront
end

-- The eight corners of the stage box.
function MapCamera.corners(stage: Stage): { Vector3 }
	local points: { Vector3 } = {}
	for _, x in { stage.MinX, stage.MaxX } do
		for _, z in { stage.MinZ, stage.MaxZ } do
			for _, y in { stage.FloorY, stage.RoofY } do
				table.insert(points, Vector3.new(x, y, z))
			end
		end
	end
	return points
end

--[[
	The camera at `distance` from its look point, `pitch` below the horizon, orbited `yaw` radians toward the
	screen's right, the look point `shift` studs beyond `center` along -down. Returns the CFrame and the look point.
]]
function MapCamera.place(center: Vector3, down: Vector3, distance: number, shift: number, yaw: number, pitch: number): (CFrame, Vector3)
	local d = flatUnit(down)
	local forward = -d
	local right = Vector3.new(d.Z, 0, -d.X) -- MapProjection's screen right for this Down
	local target = center + forward * shift
	local back = d * math.cos(yaw) + right * math.sin(yaw)
	local eye = target + back * (math.cos(pitch) * distance) + Vector3.yAxis * (math.sin(pitch) * distance)
	return CFrame.lookAt(eye, target), target
end

local function fits(cframe: CFrame, fov: number, aspect: number, points: { Vector3 }): boolean
	for _, point in points do
		local x, y, inFront = MapCamera.project(cframe, fov, aspect, point)
		if not inFront or x < -FIT_X or x > FIT_X or y < FIT_BOTTOM or y > FIT_TOP then
			return false
		end
	end
	return true
end

--[[
	The distance and look shift that fit the whole stage box into the free screen area on a view `aspect` wide
	(INKWAVE _fitDiorama). `down` is the world direction toward the own base. Pure.
]]
function MapCamera.fit(stage: Stage, down: Vector3, aspect: number, fov: number?): Fit
	local lens = fov or FOV
	local ratio = if aspect == aspect and aspect > 0.05 then aspect else 16 / 9
	local d = flatUnit(down)
	local center = Vector3.new((stage.MinX + stage.MaxX) / 2, stage.FloorY, (stage.MinZ + stage.MaxZ) / 2)
	local points = MapCamera.corners(stage)
	local shift, distance = 0, DISTANCE_MAX
	for _ = 1, CENTRE_PASSES do
		local lo, hi = DISTANCE_MIN, DISTANCE_MAX
		for _ = 1, BISECT_STEPS do
			local mid = (lo + hi) / 2
			local cframe = MapCamera.place(center, d, mid, shift, 0, PITCH)
			if fits(cframe, lens, ratio, points) then
				hi = mid
			else
				lo = mid
			end
		end
		distance = hi
		local cframe = MapCamera.place(center, d, distance, shift, 0, PITCH)
		local yMin, yMax = math.huge, -math.huge
		for _, point in points do
			local _, y = MapCamera.project(cframe, lens, ratio, point)
			yMin, yMax = math.min(yMin, y), math.max(yMax, y)
		end
		-- + : the stage should sit higher on screen, so the look point comes toward the camera
		local off = (FIT_BOTTOM + FIT_TOP) / 2 - (yMin + yMax) / 2
		shift -= off * distance * math.tan(math.rad(lens) / 2) / math.sin(PITCH)
	end
	return {
		Center = center,
		Down = d,
		Distance = distance,
		Shift = shift,
		Aspect = ratio,
		Fov = lens,
	}
end

-- The fitted pose leaned toward the map cursor (`leanX`, `leanY` in -1..1; y down the screen). Returns the
-- CFrame and its look point.
function MapCamera.pose(fit: Fit, leanX: number, leanY: number): (CFrame, Vector3)
	local x = math.clamp(leanX, -1, 1)
	local y = math.clamp(leanY, -1, 1)
	return MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, x * LEAN_YAW, PITCH - y * LEAN_PITCH)
end

-- The lean toward the cursor: (x - 0.5, y - 0.55) x 2 of the screen (INKWAVE dioLook); none without a cursor.
function MapCamera.leanTarget(cursor: Vector2?, viewport: Vector2): Vector2
	if cursor == nil or viewport.X <= 0 or viewport.Y <= 0 then
		return Vector2.zero
	end
	return Vector2.new(
		math.clamp((cursor.X / viewport.X - 0.5) * 2, -1, 1),
		math.clamp((cursor.Y / viewport.Y - 0.55) * 2, -1, 1)
	)
end

-- Eases the lean toward `target` (exponential, LEAN_RATE per second; frame-rate independent).
function MapCamera.stepLean(current: Vector2, target: Vector2, dt: number): Vector2
	local k = 1 - math.exp(-LEAN_RATE * math.max(0, dt))
	return current:Lerp(target, k)
end

-- (2026-10-16, Teleporting D3) Look-to: the cursor's offset from the screen centre, -1..1 each way (x right, y down);
-- zero without a cursor (touch with no drag: the look springs back to the middle).
function MapCamera.lookTarget(cursor: Vector2?, viewport: Vector2): Vector2
	if cursor == nil or viewport.X <= 0 or viewport.Y <= 0 then
		return Vector2.zero
	end
	return Vector2.new(
		math.clamp((cursor.X / viewport.X - 0.5) * 2, -1, 1),
		math.clamp((cursor.Y / viewport.Y - 0.5) * 2, -1, 1)
	)
end

-- (2026-10-16) The rest look (the fitted pose itself) and a look state resting there.
function MapCamera.restLook(): LookPose
	return { Yaw = 0, Pitch = 0, Pan = Vector3.zero, Scale = 1 }
end

function MapCamera.newLook(): LookState
	return { Pose = MapCamera.restLook(), Velocity = { Yaw = 0, Pitch = 0, Pan = Vector3.zero, Scale = 0 } }
end

--[[
	(2026-10-16) Where the ray through screen point (x, y) (-1..1, y down) of the fitted REST pose meets the stage's
	floor plane (fit.Center.Y); nil when it points at or above the horizon.
]]
function MapCamera.groundUnder(fit: Fit, x: number, y: number): Vector3?
	local cframe = MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, 0, PITCH)
	local t = math.tan(math.rad(fit.Fov) / 2)
	local direction = cframe:VectorToWorldSpace(Vector3.new(x * t * fit.Aspect, -y * t, -1))
	if direction.Y > -1e-4 then
		return nil
	end
	local origin = cframe.Position
	return origin + direction * ((fit.Center.Y - origin.Y) / direction.Y)
end

--[[
	(2026-10-16, Teleporting D3 / D4) The look the shot springs toward for a cursor offset `look` (lookTarget): orbit
	-Look.Yaw x and tilt +Look.Pitch y (it turns toward the cursor), the look point Look.Pan of the way to the ground
	point under the cursor (that spot comes toward the middle), Look.Zoom x |look| closer.
]]
function MapCamera.lookGoal(fit: Fit, look: Vector2): LookPose
	local x, y = math.clamp(look.X, -1, 1), math.clamp(look.Y, -1, 1)
	local pan = Vector3.zero
	local ground = if x ~= 0 or y ~= 0 then MapCamera.groundUnder(fit, x, y) else nil
	if ground ~= nil then
		local _, target = MapCamera.place(fit.Center, fit.Down, fit.Distance, fit.Shift, 0, PITCH)
		local slide = (ground - target) * LOOK.Pan
		pan = Vector3.new(slide.X, 0, slide.Z)
	end
	return {
		Yaw = -LOOK.Yaw * x,
		Pitch = LOOK.Pitch * y,
		Pan = pan,
		Scale = 1 - LOOK.Zoom * math.min(1, math.sqrt(x * x + y * y)),
	}
end

-- (2026-10-16) Springs `state` toward `goal` over dt (Look.SpringK / SpringC in fixed 1/240 s sub-steps, so any frame
-- rate moves it the same). Returns the new state.
function MapCamera.stepLook(state: LookState, goal: LookPose, dt: number): LookState
	local k, c = LOOK.SpringK, LOOK.SpringC
	local p, v = state.Pose, state.Velocity
	local yaw, pitch, panX, panZ, scale = p.Yaw, p.Pitch, p.Pan.X, p.Pan.Z, p.Scale
	local vYaw, vPitch, vX, vZ, vScale = v.Yaw, v.Pitch, v.Pan.X, v.Pan.Z, v.Scale
	local remaining = math.clamp(if dt == dt then dt else 0, 0, SPRING_MAX_DT)
	while remaining > 1e-7 do
		local h = math.min(remaining, SPRING_STEP)
		vYaw += (k * (goal.Yaw - yaw) - c * vYaw) * h
		vPitch += (k * (goal.Pitch - pitch) - c * vPitch) * h
		vX += (k * (goal.Pan.X - panX) - c * vX) * h
		vZ += (k * (goal.Pan.Z - panZ) - c * vZ) * h
		vScale += (k * (goal.Scale - scale) - c * vScale) * h
		yaw += vYaw * h
		pitch += vPitch * h
		panX += vX * h
		panZ += vZ * h
		scale += vScale * h
		remaining -= h
	end
	return {
		Pose = { Yaw = yaw, Pitch = pitch, Pan = Vector3.new(panX, 0, panZ), Scale = scale },
		Velocity = { Yaw = vYaw, Pitch = vPitch, Pan = Vector3.new(vX, 0, vZ), Scale = vScale },
	}
end

-- (2026-10-16) The fitted pose with `look` applied, orbited `orbit` more radians (the crane's settle). Returns the
-- CFrame and its look point.
function MapCamera.lookPose(fit: Fit, look: LookPose, orbit: number?): (CFrame, Vector3)
	return MapCamera.place(
		fit.Center + look.Pan,
		fit.Down,
		fit.Distance * look.Scale,
		fit.Shift,
		look.Yaw + (orbit or 0),
		PITCH + look.Pitch
	)
end

--[[
	(2026-10-16, Teleporting M1) The crane's settle orbit (radians) at open factor `k`: it rides in over the crane's last
	part (k from Crane.From to 1) up to Crane.Overshoot, then eases back to 0 over Crane.Settle seconds once the crane
	arrived (`since` = seconds since k reached 1; nil before). Zero slope at both joins.
]]
function MapCamera.craneOrbit(k: number, since: number?): number
	local amount = CRANE.Overshoot
	if amount == 0 then
		return 0
	end
	if since == nil then
		return amount * smooth(CRANE.From, 1, k)
	end
	return amount * (1 - smooth(0, CRANE.Settle, since))
end

--[[
	The rendered pose at eased open factor `e` (0 = the gameplay camera, 1 = the stage pose): the crane from the
	gameplay pose (INKWAVE CameraRig): position lerped (height ahead of the travel), the look point sliding from
	LookAhead studs in front of the gameplay view to the stage's, the orientation exact at both ends.
]]
function MapCamera.blend(gameplay: CFrame, gameplayFov: number, stagePose: CFrame, stageLook: Vector3, e: number, fov: number?): (CFrame, number)
	local t = math.clamp(e, 0, 1)
	local lens = fov or FOV
	if t <= 0 then
		return gameplay, gameplayFov
	end
	if t >= 0.999 then
		return stagePose, lens
	end
	local up = t + RISE * t * (1 - t)
	local from, to = gameplay.Position, stagePose.Position
	local position = Vector3.new(lerp(from.X, to.X, t), lerp(from.Y, to.Y, up), lerp(from.Z, to.Z, t))
	local ahead = from + gameplay.LookVector * LOOK_AHEAD
	local look = ahead:Lerp(stageLook, t)
	local toLook = look - position
	local rotation: CFrame
	if Vector3.new(toLook.X, 0, toLook.Z).Magnitude > 1e-3 then
		rotation = CFrame.lookAt(position, look).Rotation
	else
		rotation = gameplay.Rotation:Lerp(stagePose.Rotation, t)
	end
	if t < 0.15 then
		rotation = gameplay.Rotation:Lerp(rotation, t / 0.15)
	end
	if t > 0.85 then
		rotation = rotation:Lerp(stagePose.Rotation, (t - 0.85) / 0.15)
	end
	return CFrame.new(position) * rotation, lerp(gameplayFov, lens, t)
end

--[[
	The stage box's height range from the map geometry's top faces: FloorY = the `low` quantile, RoofY = the
	`high` quantile (a few stray very low or very tall parts don't stretch the shot). Nil without geometry.
]]
function MapCamera.heightRange(tops: { number }, low: number?, high: number?): (number?, number?)
	if #tops == 0 then
		return nil, nil
	end
	local sorted = table.clone(tops)
	table.sort(sorted)
	local function quantile(q: number): number
		local index = math.clamp(math.floor(q * (#sorted - 1) + 0.5) + 1, 1, #sorted)
		return sorted[index]
	end
	local floor = quantile(low or 0.05)
	local roof = math.max(quantile(high or 0.98), floor + 4)
	return floor, roof
end

return table.freeze(MapCamera)
