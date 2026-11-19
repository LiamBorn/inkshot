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
	  * (2026-10-16, motion v2; reference/teleport_inkshot/build/motion_v2/DESIGN.md) the user asked for more turn left /
	    right / up / down, like the Splatoon 3 clip, and smoother motion. Look.Tuning "V2" (the default): left / right is
	    the clip's tray tilt (Look.Bank 17.4 degrees per unit x about the flat look axis through the look point: the side
	    under the cursor sinks and its walls lean toward it; no yaw), up / down Look.Pitch 13 degrees per unit y, both
	    through lookCurve (linear to Look.Knee 0.7, eased to 0.85 at the edge); the look point slides Look.Pan 0.09 of the
	    half-width toward the cursor's side (PanMode "Screen": the stage slides a little the other way); no zoom.
	    stepLook runs a one-pole (Look.Smooth 0.04 s) into critically damped springs (k 256, c 32: 90 % in 0.3 s, never
	    past the goal) on six channels. lookRoom (cached with the fit) scales the slide, then the turn, so every
	    stage-box corner stays within +-Look.RoomEdge at the border cursors (RoomCursors) and a parked cursor's floor spot
	    moves at most Look.RoomChase px. A touch look follows the drag past the slop (dragTarget, Look.TouchRange).
	    Crane.MaxDt caps a hitch's crane step while it opens (craneDt; fix round 1: the close takes the whole frame, so
	    the crane never trails the map's open factor).
	    (motion v2 polish; motion_v2/CHANGES.md "Polish", "Polish fix round 1", "Polish 2") blend's crane (Crane.Path
	    "Framed") keeps the look-at crane's framing: the lens climbs ahead of its travel and the look point slides from
	    LookAhead studs in front of the gameplay view to the stage's, so the stage comes into view as the lens rises. Its
	    heading is continuous instead of world-up lookAt's: it follows the look point's flat direction from the lens (the
	    lead capped at Crane.LeadMax), from the gameplay camera's heading to the stage pose's, the short way round or,
	    mid-crane, the way it started (the turn blend returns, fed back by MapController); from Crane.BigTurn to
	    Crane.FullTurn it blends to craneWeight's even turn with the look point taken round the lens, so facing the own
	    base no longer flips the view; a gameplay view looking up (Crane.UpFrom..UpTo) tips toward the stage early
	    (Crane.TipBy) and hands back to the look-at pitch (Crane.TipBackFrom..TipBackTo), so it neither whips nor loses
	    the stage (polish 2 fix round 1). The roll goes from
	    the gameplay camera's to the stage pose's once, by craneWeight, and there are no joins (no twist at the end, no
	    speed step at e 0.85). closeTurn / flightTurn seed the way round for the Super Jump's launch, whose flight
	    camera swings toward the landing while the crane closes (it spun the long way). The mouse / stick target moves
	    at most Look.Slew per second (aimFor / slewAim: a flick glides at about the clip's stick speed; a touch drag and
	    the DevBridge cursor go straight through); the mouse and the pad drive stiffer springs than a touch drag
	    (lookFilter: Look.Mouse / Look.Pad, about 60 ms behind the cursor); lookGoal / stepLook / slewAim / craneDt /
	    blend read NaN and inf as rest values.
	    (polish fix round 2) seedTurn takes a Super Jump launch's seed only where the switch barely shows (SeedSpeed:
	    the crane at the top, just off it or nearly down); a launch mid-crane keeps the crane's own way round (no flip).
	    Rollback: this module's LookTuning attribute "V1" = the first 2026-10-16 Look-to exactly (yaw 11, pitch 5,
	    ground pan 0.17, zoom 0.04, k 42 / c 12, no bank / knee / smoothing / slew, absolute touch, the look-at crane).
	    LookStyle "Lean" still gives the camera before 2026-10-16 (with the look-at crane). Both are read at load (the
	    next join / play).
	Owner: (2026-10-06, Teleporting stage map) private helper of MapController.
]]

-- (2026-10-16, Teleporting D3 / D5) the LookStyle attribute "Lean" brings back the camera before (rollback)
local LEAN_STYLE = script:GetAttribute("LookStyle") == "Lean"
-- (2026-10-16, motion v2) the LookTuning attribute "V1" brings back the first Look-to numbers (rollback; read at load)
local V1_TUNING = script:GetAttribute("LookTuning") == "V1"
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
-- (2026-10-16, Teleporting D3 / D4: PLAN.md §4 ★ A) the look toward the map cursor; Style "Lean" = the lean above.
-- (2026-10-16, motion v2: motion_v2/DESIGN.md §2) Tuning "V2" = the clip's tray tilt; "V1" (LookTuning attribute) =
-- the first Look-to numbers, exactly
local LOOK = table.freeze({
	Style = if LEAN_STYLE then "Lean" else "LookTo",
	Tuning = if V1_TUNING then "V1" else "V2",
	Yaw = if V1_TUNING then math.rad(11) else 0, -- orbit about the vertical per unit x (the clip has none)
	Bank = if V1_TUNING then 0 else math.rad(17.4), -- tray tilt about the flat look axis per unit x (clip 17.36 +- 0.20)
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
	-- (motion v2 polish) the look target's top speed, lookTarget units per second (slewAim): a mouse flick glides at
	-- about the clip's stick cursor (2.1 half-widths/s) instead of whipping the tray; slower moves pass through. V1: none
	Slew = if V1_TUNING then math.huge else 2.4,
	-- (motion v2 polish) the pad's springs (stepLook's filter): its stick cursor is already smooth, so no one-pole and a
	-- stiffer critically damped spring (omega 32) keep the map on the ring and stop it with the ring. V1: the mouse's
	Pad = if V1_TUNING then nil else table.freeze({ SpringK = 1024, SpringC = 64, Smooth = 0 }),
	-- (motion v2 polish 2) the mouse's springs (and the DevBridge cursor's): Look.Slew already glides a flick, so the
	-- tray follows the cursor about 60 ms behind (2 / omega) instead of 165 ms, and a +-3 px jitter stays far under
	-- 0.01 degrees. A touch drag keeps Look's own springs (lookFilter). V1: nil (Look's own)
	Mouse = if V1_TUNING then nil else table.freeze({ SpringK = 1024, SpringC = 64, Smooth = 0 }),
})
local SPRING_STEP = 1 / 240 -- the look springs' fixed sub-step (frame-rate independent)
local SPRING_MAX_DT = 0.25 -- a hitch springs at most this far in one frame
-- (2026-10-16, Teleporting M1) the crane's settle: a small orbit that rides in over the crane's last part and eases
-- back once it arrived
local CRANE = table.freeze({
	Overshoot = if LEAN_STYLE then 0 else math.rad(3),
	From = 0.55, -- open factor the orbit starts riding in from
	Settle = 0.25, -- seconds back to the pose after the crane arrived
	-- (motion v2) s of crane per frame at most while it OPENS (a hitch can't jump it); it closes on the whole frame
	-- (craneDt, fix round 1), so it never trails the map's open factor (MapController's closed-map throttle relies on that)
	MaxDt = if LEAN_STYLE or V1_TUNING then math.huge else 1 / 20,
	-- (motion v2 polish 2) blend's path: "Framed" = the look-at crane's framing (the look point sliding from LookAhead
	-- in front of the gameplay view to the stage's) with a continuous heading and the roll applied once; "LookAt" (V1 /
	-- Lean) = the look-at crane, as before. (The polish build's "Turn" lost the stage mid-crane; fix round 1's "Arc"
	-- framed less of it.)
	Path = if LEAN_STYLE or V1_TUNING then "LookAt" else "Framed",
	-- ("Framed" only) the heading's lead, the stage look's flat length over the look-ahead's (the look-at crane's own is
	-- about 9 on Tidewater), at most LeadMax: a sideways start turns at most about 1100 degrees per second
	LeadMax = 4,
	-- a turn from BigTurn to FullTurn radians blends the heading to craneWeight's even turn and takes the look point
	-- round the lens (facing the own base it passed over the lens: the flip)
	BigTurn = math.rad(90),
	FullTurn = math.rad(135),
	-- a gameplay view pitched from UpFrom to UpTo radians (looking up) blends the pitch to the tip below (the lens passing
	-- the look point's height swung it over 100 degrees in a few frames)
	UpFrom = math.rad(-15),
	UpTo = math.rad(30),
	-- (polish 2 fix round 1) that tip: from the gameplay camera's pitch to the stage pose's by TipBy of open factor
	-- (smoothstep; a swing past TipSpan radians takes proportionally longer), handed back to the look-at pitch from
	-- TipBackFrom to TipBackTo x that open factor. The stage comes into view as the lens rises, as from a level view (polish
	-- 2's even tip over the whole crane lost it below the bottom edge from about 0 degrees up)
	TipBy = 0.45,
	TipSpan = math.rad(90),
	TipBackFrom = 0.7,
	TipBackTo = 1.2,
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
-- yaw / pitch), (motion v2) the tray tilt (Bank, radians about the flat look axis), the look point's flat slide (studs)
-- and the distance factor. LookState.Aim (motion v2): the one-pole-smoothed goal the springs head for.
export type LookPose = { Yaw: number, Bank: number, Pitch: number, Pan: Vector3, Scale: number }
export type LookState = { Pose: LookPose, Velocity: LookPose, Aim: LookPose }
-- (motion v2) how much of the look a fit can take (lookRoom), 0..1: Turn scales the turn and tilt, Pan the slide
export type LookRoom = { Turn: number, Pan: number }
-- (motion v2 polish) a stepLook filter in place of Look's own springs (Look.Pad)
export type LookFilter = { SpringK: number, SpringC: number, Smooth: number }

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

-- (motion v2 polish) `x` when it is a finite number, else `default` (NaN / inf never reach the look or the crane)
local function finite(x: number, default: number): number
	return if x == x and x > -math.huge and x < math.huge then x else default
end

local TAU = 2 * math.pi

-- (motion v2 polish) an angle in -pi..pi
local function wrapAngle(a: number): number
	return a - TAU * math.floor((a + math.pi) / TAU)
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
	screen's right, the look point `shift` studs beyond `center` along -down. (motion v2) `bank` (radians, optional)
	tips the whole rig about the flat look axis through the look point, after the lookAt. Returns the CFrame and the
	look point.
]]
function MapCamera.place(center: Vector3, down: Vector3, distance: number, shift: number, yaw: number, pitch: number, bank: number?): (CFrame, Vector3)
	local d = flatUnit(down)
	local forward = -d
	local right = Vector3.new(d.Z, 0, -d.X) -- MapProjection's screen right for this Down
	local target = center + forward * shift
	local back = d * math.cos(yaw) + right * math.sin(yaw)
	local eye = target + back * (math.cos(pitch) * distance) + Vector3.yAxis * (math.sin(pitch) * distance)
	local cframe = CFrame.lookAt(eye, target)
	if bank ~= nil and bank ~= 0 then
		-- (motion v2) bank > 0 (cursor right): RightVector gains +Y, the right half of the stage sinks and its walls lean
		-- toward the cursor (the clip's tray tilt)
		cframe = CFrame.new(target) * CFrame.fromAxisAngle(flatUnit(target - eye), -bank) * CFrame.new(-target) * cframe
	end
	return cframe, target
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

-- (2026-10-16, motion v2) The response curve on each look axis: linear to Look.Knee (the clip's cursor reach), then a
-- quadratic ease to (1 + Knee) / 2 at |v| = 1 (slope 1 at the knee, flat at the edge). Knee 1 (V1) = the identity.
function MapCamera.lookCurve(v: number): number
	local a = math.min(math.abs(v), 1)
	local knee = LOOK.Knee
	if knee < 1 and a > knee then
		local u = (a - knee) / (1 - knee)
		a = knee + (1 - knee) / 2 * (1 - (1 - u) * (1 - u))
	end
	return if v < 0 then -a else a
end

-- (2026-10-16) The rest look (the fitted pose itself) and a look state resting there.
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
	(motion v2) Turn and tilt go through lookCurve; Bank tips the tray toward the cursor (Look.Bank x s(x)); PanMode
	"Screen" slides the look point Look.Pan of the half-width per unit x toward the cursor's side (no vertical slide);
	`room` (lookRoom: nil = all of it) scales the turn and tilt (Turn) and the slide (Pan).
	(polish) A NaN / inf target reads as the middle (0), a NaN room as all of it, and a degenerate fit never slides it.
]]
function MapCamera.lookGoal(fit: Fit, look: Vector2, room: LookRoom?): LookPose
	local x, y = math.clamp(finite(look.X, 0), -1, 1), math.clamp(finite(look.Y, 0), -1, 1)
	local turn = if room ~= nil then finite(room.Turn, 1) else 1
	local slide = if room ~= nil then finite(room.Pan, 1) else 1
	local sx, sy = MapCamera.lookCurve(x), MapCamera.lookCurve(y)
	local pan = Vector3.zero
	if LOOK.PanMode == "Screen" then
		-- (V2) the stage slides a little the other way (clip: 4.6 % of the width per unit x); no perspective blow-up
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
	if finite(pan.X, math.huge) == math.huge or finite(pan.Z, math.huge) == math.huge then
		pan = Vector3.zero -- (polish) a degenerate fit
	end
	return {
		Yaw = -LOOK.Yaw * sx * turn,
		Bank = LOOK.Bank * sx * turn,
		Pitch = LOOK.Pitch * sy * turn,
		Pan = pan,
		Scale = 1 - LOOK.Zoom * math.min(1, math.sqrt(x * x + y * y)),
	}
end

-- (2026-10-16) Springs `state` toward `goal` over dt (Look.SpringK / SpringC in fixed 1/240 s sub-steps, so any frame
-- rate moves it the same). Returns the new state. (motion v2) Each sub-step first moves Aim toward the goal (a one-pole,
-- Look.Smooth s: a soft start), then springs toward Aim on six channels; Smooth 0 (V1) sets Aim = goal exactly, the
-- first Look-to step bit for bit. (motion v2 polish) `filter` (Look.Pad for the pad's stick cursor) replaces Look's
-- SpringK / SpringC / Smooth; NaN / inf never get in or out: the pose and goal read as rest, the velocity as 0, the aim
-- as the pose and dt as 0.
function MapCamera.stepLook(state: LookState, goal: LookPose, dt: number, filter: LookFilter?): LookState
	local k, c, tau = LOOK.SpringK, LOOK.SpringC, LOOK.Smooth
	if filter ~= nil then
		k, c, tau = filter.SpringK, filter.SpringC, filter.Smooth
	end
	local p, v, a = state.Pose, state.Velocity, state.Aim or state.Pose
	local yaw, bank, pitch = finite(p.Yaw, 0), finite(p.Bank or 0, 0), finite(p.Pitch, 0)
	local panX, panZ, scale = finite(p.Pan.X, 0), finite(p.Pan.Z, 0), finite(p.Scale, 1)
	local vYaw, vBank, vPitch = finite(v.Yaw, 0), finite(v.Bank or 0, 0), finite(v.Pitch, 0)
	local vX, vZ, vScale = finite(v.Pan.X, 0), finite(v.Pan.Z, 0), finite(v.Scale, 0)
	local aYaw, aBank, aPitch = finite(a.Yaw, yaw), finite(a.Bank or 0, bank), finite(a.Pitch, pitch)
	local aX, aZ, aScale = finite(a.Pan.X, panX), finite(a.Pan.Z, panZ), finite(a.Scale, scale)
	local goalYaw, goalBank, goalPitch = finite(goal.Yaw, 0), finite(goal.Bank or 0, 0), finite(goal.Pitch, 0)
	local goalX, goalZ, goalScale = finite(goal.Pan.X, 0), finite(goal.Pan.Z, 0), finite(goal.Scale, 1)
	local remaining = math.clamp(finite(dt, 0), 0, SPRING_MAX_DT)
	while remaining > 1e-7 do
		local h = math.min(remaining, SPRING_STEP)
		if tau > 0 then
			local f = 1 - math.exp(-h / tau)
			aYaw += (goalYaw - aYaw) * f
			aBank += (goalBank - aBank) * f
			aPitch += (goalPitch - aPitch) * f
			aX += (goalX - aX) * f
			aZ += (goalZ - aZ) * f
			aScale += (goalScale - aScale) * f
		else
			aYaw, aBank, aPitch, aX, aZ, aScale = goalYaw, goalBank, goalPitch, goalX, goalZ, goalScale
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

--[[
	(motion v2 polish) The look target the goal follows (lookTarget units, -1..1 each way, y down), moved from `aim`
	toward `target` by at most Look.Slew x dt (the length of the move, so a diagonal is no faster): a mouse flick glides
	at about the clip's stick speed instead of whipping the tray, a slower move passes straight through. Frame-rate
	independent (a constant speed). V1 (Slew math.huge) returns `target` itself. A NaN / inf target or aim reads as 0,
	a NaN / inf / negative dt as 0.
]]
function MapCamera.slewAim(aim: Vector2, target: Vector2, dt: number): Vector2
	local rate = LOOK.Slew
	if rate == math.huge then
		return target
	end
	local to = Vector2.new(finite(target.X, 0), finite(target.Y, 0))
	local from = Vector2.new(finite(aim.X, 0), finite(aim.Y, 0))
	local move = to - from
	local distance = move.Magnitude
	local reach = rate * math.max(0, finite(dt, 0))
	if distance <= reach then
		return to
	end
	return from + move * (reach / distance)
end

--[[
	(motion v2 polish 2) This frame's look target for a look `source` (MapController's lookTargetNow: "Mouse", "Pad",
	"Touch", "Dev"): the mouse and the stick slew (slewAim); a touch drag and the DevBridge cursor (Studio captures) go
	straight through.
]]
function MapCamera.aimFor(source: string, aim: Vector2, target: Vector2, dt: number): Vector2
	if source == "Touch" or source == "Dev" then
		return target
	end
	return MapCamera.slewAim(aim, target, dt)
end

--[[
	(motion v2 polish 2) stepLook's filter for a look `source`: the stick cursor's Look.Pad, the mouse's and the
	DevBridge cursor's Look.Mouse; nil (Look's own springs) for a touch drag, and for every source in V1.
]]
function MapCamera.lookFilter(source: string): LookFilter?
	if source == "Pad" then
		return LOOK.Pad
	elseif source == "Mouse" or source == "Dev" then
		return LOOK.Mouse
	end
	return nil
end

-- (2026-10-16) The fitted pose with `look` applied, orbited `orbit` more radians (the crane's settle), (motion v2)
-- tipped look.Bank. Returns the CFrame and its look point.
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

--[[
	(2026-10-16, motion v2) How much of the look this fit can take: {Turn, Pan}, each 0..1 (V1: {1, 1}). At every
	RoomCursors border cursor all 8 stage-box corners stay in front and within +-Look.RoomEdge, and for a 5 x 5 floor
	grid a cursor parked on a point's rest spot leaves that point within Look.RoomChase px (at 1080p). One pass when
	everything fits; else 10-step bisections: the slide gives way first (Pan), then the turn (Turn, with Pan 0).
	MapController caches it with the fit (same key).
]]
local ROOM_CURSORS = table.freeze({
	Vector2.new(-1, -1),
	Vector2.new(0, -1),
	Vector2.new(1, -1),
	Vector2.new(-1, 0),
	Vector2.new(1, 0),
	Vector2.new(-1, 1),
	Vector2.new(0, 1),
	Vector2.new(1, 1),
	Vector2.new(-0.5, -1),
	Vector2.new(0.5, -1),
	Vector2.new(-0.5, 1),
	Vector2.new(0.5, 1),
	Vector2.new(-1, -0.5),
	Vector2.new(-1, 0.5),
	Vector2.new(1, -0.5),
	Vector2.new(1, 0.5),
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
	local function fitsRoom(turn: number, pan: number): boolean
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
	if fitsRoom(1, 1) then
		return { Turn = 1, Pan = 1 }
	end
	if not fitsRoom(1, 0) then
		return {
			Turn = bisect(function(r: number): boolean
				return fitsRoom(r, 0)
			end),
			Pan = 0,
		}
	end
	return {
		Turn = 1,
		Pan = bisect(function(r: number): boolean
			return fitsRoom(1, r)
		end),
	}
end

-- (2026-10-16, motion v2) A touch drag as a look target: the drag past `slop` px over `range` px for a full look, each
-- way -1..1 (y down). Zero inside the slop, so nothing jumps when the drag starts.
function MapCamera.dragTarget(start: Vector2, position: Vector2, slop: number, range: number): Vector2
	local d = position - start
	local m = d.Magnitude
	if m <= slop or range <= 0 then
		return Vector2.zero
	end
	local e = d * ((m - slop) / m) / range
	return Vector2.new(math.clamp(e.X, -1, 1), math.clamp(e.Y, -1, 1))
end

-- (2026-10-16, motion v2) The roll (radians) of `cframe` about its own look axis, measured from the world-up framing of
-- the same look (+ = RightVector tipped up). 0 for every pose without a bank.
function MapCamera.rollOf(cframe: CFrame): number
	local look = cframe.LookVector
	if math.abs(look.Y) > 0.9999 then
		return 0
	end
	local relative = CFrame.lookAt(Vector3.zero, look):ToObjectSpace(cframe.Rotation)
	return math.atan2(relative.RightVector.Y, relative.RightVector.X)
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
	(2026-10-16, motion v2, fix round 1) The seconds of crane to step this frame. An opening crane takes at most
	Crane.MaxDt (a hitch delays it instead of jumping it); a closing one takes the whole frame, like the map's own open
	factor, so the crane is never further open than the map (MapController's closed-map throttle skips frames once the
	map's factor is 0, and a crane still raised then would strobe between it and the gameplay view).
	(polish) A NaN / inf frame time steps nothing.
]]
function MapCamera.craneDt(dt: number, opening: boolean): number
	local frame = finite(dt, 0)
	if opening then
		return math.min(frame, CRANE.MaxDt)
	end
	return frame
end

--[[
	(motion v2 polish) Smoothstep of the open factor behind MapCursor.ease's cubic (its inverse) at eased open factor `e`
	(0..1): it starts and stops with the map but peaks at half the cubic's rate (1.5 instead of 3 per unit of open
	factor). (polish 2) The "Framed" crane's roll, and its heading / pitch for a big turn or a gameplay view looking up
	(a half-turn swings round evenly). 0 at 0, 1 at 1; NaN reads as 0.
]]
-- (polish 2 fix round 1) the open factor behind MapCursor.ease's cubic (its inverse) at eased open factor `t` (0..1)
local function openOf(t: number): number
	return if t < 0.5 then (t / 4) ^ (1 / 3) else 1 - (2 * (1 - t)) ^ (1 / 3) / 2
end

function MapCamera.craneWeight(e: number): number
	local k = openOf(math.clamp(finite(e, 0), 0, 1))
	return k * k * (3 - 2 * k)
end

--[[
	(polish fix round 1) blend's `turn` for a crane that closes while the gameplay camera itself turns `gameplayTurn`
	radians (yaw sense) by the time the crane is down (the Super Jump's launch: the flight camera swings toward the
	landing): the way round from the stage pose's heading that ends where the gameplay camera will be, so the close
	never spins the long way. A non-finite turn reads as 0 (the short way).
]]
function MapCamera.closeTurn(gameplay: CFrame, stagePose: CFrame, gameplayTurn: number): number
	local _, fromYaw = gameplay:ToEulerAnglesYXZ()
	local _, toYaw = stagePose:ToEulerAnglesYXZ()
	local short = wrapAngle(toYaw - fromYaw)
	return short + TAU * math.round((finite(gameplayTurn, 0) - short) / TAU)
end

--[[
	(polish fix round 1) How far (radians, yaw sense) CameraController's flight camera turns in `seconds`: it damps its
	yaw toward the landing's heading from `from` at `rate` per second, the short way, once the landing is more than
	`minDistance` studs away on the flat (CameraConfig.Flight). 0 otherwise or for non-finite input.
]]
function MapCamera.flightTurn(gameplay: CFrame, from: Vector3, to: Vector3, rate: number, minDistance: number, seconds: number): number
	local dx, dz = to.X - from.X, to.Z - from.Z
	if not (dx * dx + dz * dz > minDistance * minDistance) then
		return 0
	end
	local _, yaw = gameplay:ToEulerAnglesYXZ()
	local share = 1 - math.exp(-math.max(0, finite(rate, 0)) * math.max(0, finite(seconds, 0)))
	return finite(wrapAngle(math.atan2(-dx, -dz) - yaw) * share, 0)
end

-- (polish fix round 2) the angle (radians, 0..pi) between two rotations
local function turnAngle(a: CFrame, b: CFrame): number
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = a.Rotation:ToObjectSpace(b.Rotation):GetComponents()
	return math.atan2(Vector3.new(r21 - r12, r02 - r20, r10 - r01).Magnitude / 2, (r00 + r11 + r22 - 1) / 2)
end

-- (polish fix round 2) how fast a launch's seed may move the view the player already sees, over the frame it lands
-- on (seedTurn; radians per second, the frame capped at 1/20 s): well under the crane's own top speed (about 1060
-- degrees/s): 10 degrees at 60 fps, 4.2 at 144, 20 at 30. A launch a frame after the map was let go still takes the
-- seed (2.6 degrees at 60 fps); mid-crane, where the other way round is tens of degrees off, the crane keeps its way
MapCamera.SeedSpeed = math.rad(600)

--[[
	(polish fix round 2) The way round a Super Jump launch's close takes: closeTurn's `seed` where the switch barely
	shows, else the crane's own (`current`, the turn blend returned last frame). Switching the way round moves the view
	by 2 pi x the share of the turn the crane has taken, so the seed is taken only when the view the player saw last
	frame (blend at that frame's eased open factor `e`, with this frame's gameplay camera and stage pose) moves by at
	most SeedSpeed x `dt` (this frame's seconds, at most 1/20): the crane at the top (either way lands on the stage
	pose), just off it (a launch a frame or two after the map was let go) or nearly down. A launch mid-crane (a peek let
	go during the charge, damage closing the map, a launch while it still opens) keeps the crane's way, so the view never
	flips (fix round 1's seed swung it up to 180 degrees in one frame); that close may then swing round with the flight
	camera (the longer way) instead. Path-agnostic (it asks blend); on the look-at crane blend ignores the turn, so the
	seed is always "taken". A missing or non-finite `current` takes the seed; a non-finite seed keeps `current`; a
	non-finite `dt` allows no move (the seed only where both ways show the same view).
]]
function MapCamera.seedTurn(gameplay: CFrame, gameplayFov: number, stagePose: CFrame, stageLook: Vector3, e: number, current: number?, seed: number, dt: number): number?
	if seed ~= seed or math.abs(seed) == math.huge then
		return current
	end
	if current == nil or current ~= current or math.abs(current :: number) == math.huge then
		return seed
	end
	local kept = MapCamera.blend(gameplay, gameplayFov, stagePose, stageLook, finite(e, 0), nil, current)
	local seeded = MapCamera.blend(gameplay, gameplayFov, stagePose, stageLook, finite(e, 0), nil, seed)
	if turnAngle(kept, seeded) <= MapCamera.SeedSpeed * math.clamp(finite(dt, 0), 0, 1 / 20) then
		return seed
	end
	return current
end

--[[
	(motion v2 polish 2) Crane.Path "Framed" (V2): the look-at crane's framing with a continuous heading and the roll
	applied once. The lens climbs ahead of its travel and the look point slides from LookAhead studs in front of the
	gameplay view to the stage's look point (both lerped by e), so the stage comes into view as the lens rises, as the
	look-at crane does; but the view is built from a heading, a pitch and a roll (fromEulerAnglesYXZ), not world-up
	lookAt:
	  * the heading follows the look point's flat direction from the lens (the chord between the look-ahead's flat
	    offset and the stage look's: the look-at crane's own heading), from the gameplay camera's heading to the stage
	    pose's, the short way round or, while the crane moves, the way `turn` (the heading turn the last frame took)
	    says, so a stage heading that wobbles across the half-turn never flips it; the ends reset it to the short way.
	    Its lead (the stage look's flat length over the look-ahead's) is capped at Crane.LeadMax. From Crane.BigTurn to
	    Crane.FullTurn it blends to craneWeight's even turn and the look point goes round the lens instead of over it
	    (facing the own base, world-up lookAt flipped up to 155 degrees in one frame);
	  * the pitch is the look direction's elevation; a gameplay view looking up (Crane.UpFrom..UpTo) blends it to a tip
	    from the gameplay camera's pitch to the stage pose's by Crane.TipBy of open factor, handed back to the elevation
	    from Crane.TipBackFrom to TipBackTo x that (polish 2 fix round 1: the even tip over the whole crane looked out
	    over the stage and tipped down late);
	  * the roll goes from the gameplay camera's to the stage pose's by craneWeight, once: no slerp joins (the look-at
	    crane's e 0.15 / 0.85 lerps; its late one closed the roll a second time, a twist kick).
	Exact at both ends. Returns the pose, the field of view (lerped by e) and the heading turn it took.
]]
local function framedBlend(gameplay: CFrame, gameplayFov: number, stagePose: CFrame, stageLook: Vector3, t: number, lens: number, turn: number?): (CFrame, number, number?)
	local fromPitch, fromYaw, fromRoll = gameplay:ToEulerAnglesYXZ()
	local toPitch, toYaw, toRoll = stagePose:ToEulerAnglesYXZ()
	local heading = wrapAngle(toYaw - fromYaw)
	if t <= 0 then
		return gameplay, gameplayFov, heading
	end
	if t >= 1 then
		return stagePose, lens, heading
	end
	if turn ~= nil and turn == turn and math.abs(turn) < math.huge then
		heading += TAU * math.round((turn - heading) / TAU) -- the same way round as the last frame
	end
	local from, to = gameplay.Position, stagePose.Position
	local ahead = gameplay.LookVector * LOOK_AHEAD -- the look point's start, from the lens
	local far = stageLook - to -- and its end
	local near = math.sqrt(ahead.X * ahead.X + ahead.Z * ahead.Z)
	local wide = math.sqrt(far.X * far.X + far.Z * far.Z)
	local size = math.min(math.abs(heading), math.pi)
	local w = MapCamera.craneWeight(t)
	local big = smooth(CRANE.BigTurn, CRANE.FullTurn, math.abs(heading))
	-- the chord's heading progress (the look-at crane's, its lead capped), then craneWeight's even turn for a big turn
	local lead = math.max(near, wide / CRANE.LeadMax)
	local along: number
	if size > 1e-6 then
		along = math.min(1, math.atan2(t * wide * math.sin(size), (1 - t) * lead + t * wide * math.cos(size)) / size)
	else
		along = t * wide / math.max((1 - t) * lead + t * wide, 1e-9)
	end
	along = lerp(along, w, big)
	-- the look point's flat distance from the lens (the chord's, or round the lens for a big turn) and its height (the
	-- lens climbs RISE ahead of its travel)
	local chord = math.sqrt(math.max(0, ((1 - t) * near) ^ 2 + (t * wide) ^ 2 + 2 * (1 - t) * t * near * wide * math.cos(size)))
	local flat = lerp(chord, (1 - t) * near + t * wide, big)
	local rise = lerp(ahead.Y, far.Y, t) - (to.Y - from.Y) * RISE * t * (1 - t)
	local pitch = if flat > 1e-6 or math.abs(rise) > 1e-6 then math.atan2(rise, flat) else lerp(fromPitch, toPitch, w)
	local up = smooth(CRANE.UpFrom, CRANE.UpTo, fromPitch)
	if up > 0 then
		-- a gameplay view looking up tips toward the stage early, then hands back to the elevation (polish 2 fix round 1)
		local open = openOf(t)
		local by = CRANE.TipBy * math.max(1, math.abs(toPitch - fromPitch) / CRANE.TipSpan)
		local tip = lerp(fromPitch, toPitch, smooth(0, by, open))
		pitch = lerp(pitch, tip, up * (1 - smooth(CRANE.TipBackFrom * by, CRANE.TipBackTo * by, open)))
	end
	local climb = t + RISE * t * (1 - t)
	local position = Vector3.new(lerp(from.X, to.X, t), lerp(from.Y, to.Y, climb), lerp(from.Z, to.Z, t))
	local rotation = CFrame.fromEulerAnglesYXZ(pitch, fromYaw + heading * along, fromRoll + wrapAngle(toRoll - fromRoll) * w)
	return CFrame.new(position) * rotation, lerp(gameplayFov, lens, t), heading
end

--[[
	The rendered pose at eased open factor `e` (0 = the gameplay camera, 1 = the stage pose): the crane from the
	gameplay pose (INKWAVE CameraRig): position lerped (height ahead of the travel), the look point sliding from
	LookAhead studs in front of the gameplay view to the stage's, the orientation exact at both ends.
	(motion v2 polish 2) Crane.Path "Framed" (V2) builds that framing with a continuous heading and the roll once
	(framedBlend; `turn` = the heading turn the last frame returned, nil to start the short way; the third return is
	this frame's); "LookAt" (V1 / Lean) is the look-point crane above, unchanged (no third return).
]]
function MapCamera.blend(gameplay: CFrame, gameplayFov: number, stagePose: CFrame, stageLook: Vector3, e: number, fov: number?, turn: number?): (CFrame, number, number?)
	local t = math.clamp(e, 0, 1)
	local lens = fov or FOV
	if CRANE.Path == "Framed" then
		return framedBlend(gameplay, gameplayFov, stagePose, stageLook, finite(t, 0), lens, turn)
	end
	if t <= 0 then
		return gameplay, gameplayFov, nil
	end
	if t >= 0.999 then
		return stagePose, lens, nil
	end
	-- (2026-10-16, motion v2) the stage pose's own roll (its bank) rides in with the crane instead of twisting at the end
	-- (polish: V2 takes the "Framed" path; V1 / Lean have no bank, so no roll to carry here)
	local roll = MapCamera.rollOf(stagePose)
	local up = t + RISE * t * (1 - t)
	local from, to = gameplay.Position, stagePose.Position
	local position = Vector3.new(lerp(from.X, to.X, t), lerp(from.Y, to.Y, up), lerp(from.Z, to.Z, t))
	local ahead = from + gameplay.LookVector * LOOK_AHEAD
	local look = ahead:Lerp(stageLook, t)
	local toLook = look - position
	local rotation: CFrame
	if Vector3.new(toLook.X, 0, toLook.Z).Magnitude > 1e-3 then
		rotation = CFrame.lookAt(position, look).Rotation
		if math.abs(roll) > 1e-6 then
			rotation *= CFrame.Angles(0, 0, roll * t)
		end
	else
		rotation = gameplay.Rotation:Lerp(stagePose.Rotation, t)
	end
	if t < 0.15 then
		rotation = gameplay.Rotation:Lerp(rotation, t / 0.15)
	end
	if t > 0.85 then
		rotation = rotation:Lerp(stagePose.Rotation, (t - 0.85) / 0.15)
	end
	return CFrame.new(position) * rotation, lerp(gameplayFov, lens, t), nil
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
