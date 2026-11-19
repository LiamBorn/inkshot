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
	Owner: (2026-10-06, Teleporting stage map) private helper of MapController.
]]

local PITCH = 1.1 -- radians below the horizon (INKWAVE DIO_PITCH)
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

local MapCamera = {}

MapCamera.Pitch = PITCH
MapCamera.Fov = FOV
MapCamera.FitX = FIT_X
MapCamera.FitBottom = FIT_BOTTOM
MapCamera.FitTop = FIT_TOP
MapCamera.LookAhead = LOOK_AHEAD

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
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
