--!strict
--[[
	MatchHud.Models.Lineup — the round-end show's 3D stage maths (match end build, helper C, 2026-10-09;
	reference/match_end/CONTRACT.md §8, PLAN.md §5 and §7). Pure: no services, no Instances, nothing yields.

	Two pixel spaces:
	  * viewport pixels: the camera's whole window, top-left origin (Camera:ViewportPointToRay, WorldToViewportPoint,
	    Camera.ViewportSize);
	  * GUI pixels: GuiObject.AbsolutePosition space (what Top5PlayersScreen:GetCardPoints returns).
	  viewport = gui + origin, where `origin` is the viewport pixel of the GUI space's (0, 0): Vector2.zero when the GUI
	  space starts at the window's corner, (0, top bar) when it starts below Roblox's top bar. MatchEndShow measures it
	  (MatchEndShow.guiOrigin); the maths here only takes it.
	FieldOfView is vertical, in degrees (Roblox's Camera.FieldOfView).

	  Lineup.rayDirection(camera, fov, viewport, point) -> Vector3
	      the unit world direction through viewport pixel `point` (the same ray as Camera:ViewportPointToRay)
	  Lineup.project(camera, fov, viewport, world) -> (Vector2, number)
	      the viewport pixel of a world point and its depth in front of the camera (<= 0: behind it)
	  Lineup.aimAt(position, target, point, fov, viewport) -> CFrame
	      the level (roll-free) camera at `position` that shows world point `target` at viewport pixel `point` (a target
	      steeper above / below than a level camera can show at that pixel gets the nearest level aim)
	  Lineup.turnIn(facing, toCentre, degrees) -> Vector3
	      `facing` (horizontal) turned `degrees` toward `toCentre` (the turn-in of the line-up's outer players)
	  Lineup.place(options: PlaceOptions) -> { CFrame? }
	      the line-up: every card point (GUI pixels) turned into a ray from the line-up camera's final pose and dropped
	      on the stage's floor plane; each player faces the camera, turned in by TurnIn[rank]. nil for a ray that never
	      reaches the floor (a card above the horizon)
	  Lineup.fitMvp(options: FitOptions) -> Fit
	      the MVP shot: a camera EyeHeight studs above the feet, on the side `Toward` points to, that frames the
	      standing character (feet .. Height studs above them) into `Area` (viewport fractions): the feet on the area's
	      bottom, the top on its top, the body centred across it
	  Lineup.defaultCards(viewport) -> { Vector2 }
	      the five feet points of the Top5Players design (1920 x 1080, viewport pixels) scaled to `viewport`: the
	      fallback when the screen gives none
]]

local Lineup = {}

-- Top5PlayersScreen's design (reference/top5players_export): the top centre of each PlaceN's name block minus
-- MatchEndConfig.Top5.FeetGap, at 1920 x 1080 (rank order). Only the fallback; the live screen gives its own.
Lineup.DesignCards = table.freeze({
	Vector2.new(960.5, 800),
	Vector2.new(681.5, 751),
	Vector2.new(1239.5, 751),
	Vector2.new(402.5, 702),
	Vector2.new(1518.5, 702),
})
Lineup.DesignSize = Vector2.new(1920, 1080)

export type Area = { X0: number, X1: number, Y0: number, Y1: number }

export type PlaceOptions = {
	Camera: CFrame, -- the line-up camera's FINAL pose
	Fov: number, -- its vertical field of view (degrees)
	Viewport: Vector2, -- viewport size (pixels)
	Origin: Vector2?, -- the viewport pixel of the GUI space's (0, 0) (default zero)
	Points: { Vector2 }, -- per rank 1..n: where that player's feet go (GUI pixels)
	FloorY: number, -- the stage floor plane (world Y of the feet)
	TurnIn: { number }?, -- degrees per rank (rank 1 faces the camera)
	Centre: Vector3?, -- the line's centre the outer players turn toward (default: rank 1's feet)
}

export type FitOptions = {
	Feet: Vector3, -- where the character stands
	Toward: Vector3, -- from the character toward the camera (horizontal; normalised here)
	Height: number, -- studs above the feet the frame must hold (the head and a little air)
	EyeHeight: number, -- the camera's height above the feet
	Fov: number,
	Viewport: Vector2,
	Area: Area?, -- viewport fractions (default the whole view)
}

export type Fit = {
	CFrame: CFrame, -- the camera's final pose
	Distance: number, -- horizontal studs from the feet to the camera
	Pivot: Vector3, -- the character's mid point (what the camera keeps on Point while it moves)
	Point: Vector2, -- where Pivot sits on screen (viewport pixels)
}

local function safeViewport(viewport: Vector2): Vector2
	return Vector2.new(math.max(viewport.X, 1), math.max(viewport.Y, 1))
end

local function tangents(fov: number, viewport: Vector2): (number, number)
	local size = safeViewport(viewport)
	local tanV = math.tan(math.rad(math.clamp(fov, 1, 120)) / 2)
	return tanV * size.X / size.Y, tanV
end

-- Camera-space direction (unnormalised, -Z forward) through a viewport pixel.
local function cameraSpace(fov: number, viewport: Vector2, point: Vector2): Vector3
	local size = safeViewport(viewport)
	local tanH, tanV = tangents(fov, size)
	local ndcX = point.X / size.X * 2 - 1
	local ndcY = 1 - point.Y / size.Y * 2
	return Vector3.new(ndcX * tanH, ndcY * tanV, -1)
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

function Lineup.rayDirection(camera: CFrame, fov: number, viewport: Vector2, point: Vector2): Vector3
	return camera:VectorToWorldSpace(cameraSpace(fov, viewport, point)).Unit
end

function Lineup.project(camera: CFrame, fov: number, viewport: Vector2, world: Vector3): (Vector2, number)
	local size = safeViewport(viewport)
	local tanH, tanV = tangents(fov, size)
	local p = camera:PointToObjectSpace(world)
	local depth = -p.Z
	if depth <= 1e-6 then
		return Vector2.new(size.X / 2, size.Y / 2), depth
	end
	local ndcX = (p.X / depth) / tanH
	local ndcY = (p.Y / depth) / tanV
	return Vector2.new((ndcX + 1) / 2 * size.X, (1 - ndcY) / 2 * size.Y), depth
end

--[[
	A roll-free camera at `position` showing `target` at viewport pixel `point`. Exact: with the camera-space ray of the
	pixel d = (a, b, -1), the pitch θ solves b·cos θ + sin θ = w.Y·|d| (w = the unit direction to the target), then the
	yaw turns the pitched ray's heading onto w's.
]]
function Lineup.aimAt(position: Vector3, target: Vector3, point: Vector2, fov: number, viewport: Vector2): CFrame
	local offset = target - position
	if offset.Magnitude < 1e-6 then
		return CFrame.new(position)
	end
	local w = offset.Unit
	local d = cameraSpace(fov, viewport, point)
	local a, b = d.X, d.Y
	local length = d.Magnitude
	local r = math.sqrt(1 + b * b)
	local gamma = math.atan2(b, 1)
	local pitch = math.asin(math.clamp(w.Y * length / r, -1, 1)) - gamma
	local hx, hz = a, b * math.sin(pitch) - math.cos(pitch)
	local yaw = math.atan2(-w.X, -w.Z) - math.atan2(-hx, -hz)
	return CFrame.new(position) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
end

function Lineup.turnIn(facing: Vector3, toCentre: Vector3, degrees: number): Vector3
	local f = flat(facing)
	if f.Magnitude < 1e-6 then
		return facing
	end
	f = f.Unit
	local c = flat(toCentre)
	if degrees == 0 or c.Magnitude < 0.05 then
		return f
	end
	local side = f:Cross(c.Unit).Y
	if math.abs(side) < 1e-6 then
		return f -- straight ahead or behind: no side to turn to
	end
	local angle = math.rad(math.abs(degrees)) * (if side > 0 then 1 else -1)
	return CFrame.Angles(0, angle, 0):VectorToWorldSpace(f)
end

function Lineup.place(options: PlaceOptions): { CFrame? }
	local camera = options.Camera
	local origin = options.Origin or Vector2.zero
	local eye = camera.Position
	local turns = options.TurnIn or {}
	local feet: { Vector3? } = {}
	for rank, point in options.Points do
		local direction = Lineup.rayDirection(camera, options.Fov, options.Viewport, point + origin)
		local hit: Vector3? = nil
		if direction.Y < -1e-4 then
			local along = (options.FloorY - eye.Y) / direction.Y
			if along > 0 then
				hit = eye + direction * along
			end
		end
		feet[rank] = hit
	end
	local centre = options.Centre or feet[1]
	local placed: { CFrame? } = {}
	for rank = 1, #options.Points do
		local at = feet[rank]
		if at == nil then
			placed[rank] = nil
			continue
		end
		local position = at :: Vector3
		local toCamera = flat(eye - position)
		if toCamera.Magnitude < 1e-6 then
			toCamera = flat(-camera.LookVector)
		end
		local facing = toCamera.Unit
		local degrees = turns[rank] or 0
		if rank > 1 and degrees ~= 0 and centre ~= nil then
			facing = Lineup.turnIn(facing, (centre :: Vector3) - position, degrees)
		end
		placed[rank] = CFrame.lookAt(position, position + facing)
	end
	return placed
end

--[[
	The MVP framing. In the vertical plane through the camera and the character, with the character `z` studs ahead
	along the optical axis, the feet (EyeHeight below the eye) and the top (Height - EyeHeight above it) must span the
	area's angular height Ω = atan(v_top) - atan(v_feet): atan(h / z) + atan((H - h) / z) = Ω, a quadratic in z. The
	character sits δ = atan(u_centre) off the axis (the area's centre across), so it stands z / cos δ away. The camera is
	then aimed (Lineup.aimAt) so the character's mid point lands where the area wants it.
]]
function Lineup.fitMvp(options: FitOptions): Fit
	local size = safeViewport(options.Viewport)
	local tanH, tanV = tangents(options.Fov, size)
	local area = options.Area or { X0 = 0, X1 = 1, Y0 = 0, Y1 = 1 }
	local x0, x1 = math.clamp(math.min(area.X0, area.X1), 0, 1), math.clamp(math.max(area.X0, area.X1), 0, 1)
	local y0, y1 = math.clamp(math.min(area.Y0, area.Y1), 0, 1), math.clamp(math.max(area.Y0, area.Y1), 0, 1)
	if x1 - x0 < 0.05 then
		x0, x1 = 0, 1
	end
	if y1 - y0 < 0.05 then
		y0, y1 = 0, 1
	end
	local height = math.max(options.Height, 0.5)
	local eye = options.EyeHeight
	local vTop = (1 - 2 * y0) * tanV
	local vFeet = (1 - 2 * y1) * tanV
	local omega = math.clamp(math.atan(vTop) - math.atan(vFeet), 0.02, math.pi * 0.9)
	local k = math.tan(omega)
	local product = eye * (height - eye)
	local z = (height + math.sqrt(math.max(height * height + 4 * k * k * product, 0))) / (2 * k)
	z = math.max(z, 0.5)
	local cx = (x0 + x1) / 2
	local uCentre = (2 * cx - 1) * tanH
	local delta = math.atan(uCentre)
	local distance = z / math.max(math.cos(delta), 0.2)
	local toward = flat(options.Toward)
	toward = if toward.Magnitude > 1e-6 then toward.Unit else Vector3.new(0, 0, 1)
	local position = options.Feet + toward * distance + Vector3.new(0, eye, 0)
	-- the mid point's screen height: where the solved pitch puts it
	local pitch = math.atan((height - eye) / z) - math.atan(vTop)
	local middle = height / 2
	local vMiddle = math.tan(math.atan((middle - eye) / z) - pitch)
	local point = Vector2.new(cx * size.X, (1 - vMiddle / tanV) / 2 * size.Y)
	local pivot = options.Feet + Vector3.new(0, middle, 0)
	return {
		CFrame = Lineup.aimAt(position, pivot, point, options.Fov, size),
		Distance = distance,
		Pivot = pivot,
		Point = point,
	}
end

function Lineup.defaultCards(viewport: Vector2): { Vector2 }
	local size = safeViewport(viewport)
	local scale = Vector2.new(size.X / Lineup.DesignSize.X, size.Y / Lineup.DesignSize.Y)
	local cards: { Vector2 } = {}
	for rank, point in Lineup.DesignCards do
		cards[rank] = point * scale
	end
	return cards
end

return Lineup
