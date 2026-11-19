--!strict
--[[
	MapCursor — the tactical map's cursor, pin snapping, open/close easing and preview arc (pure;
	INKWAVE 53b9aa3 src/ui/diorama.js:119-165, src/game/cameraRig.js:221).
	  * The cursor starts at (0.5, 0.62) of the screen when the map opens. Keyboard/mouse: the map
	    context frees the mouse (InputController), so the pointer itself is the cursor and the mouse
	    deltas move it instead of the camera. Gamepad: the right stick moves it at 0.75 screens/s
	    (dead zone 0.15). Touch: no cursor, pins are tapped.
	  * Snap: the nearest pin whose grab point (PinAnchorLift px above its ground point) is within
	    SnapRadius px (both scaled with the screen height, 1080p reference).
	  * Open factor k: += dt / OpenTime while held, -= dt / CloseTime otherwise; eased cubic.
	  * Preview arc: a quadratic curve from you to the hovered pin, its control point lifted
	    min(ArcLiftMax, ArcLiftPerLength * length + ArcLiftBase) px above the higher end.
	Owner: Chat 13 (private helper of MapController).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)

local MAP = PlayerConfig.SuperJump.Map
local REFERENCE_HEIGHT = 1080

export type PinPoint = {
	Index: number,
	X: number, -- screen px of the pin's ground point
	Y: number,
	Visible: boolean,
}

local MapCursor = {}

local function clamp(x: number, lo: number, hi: number): number
	if x < lo then
		return lo
	elseif x > hi then
		return hi
	end
	return x
end

-- Pixel scale for INKWAVE's CSS-pixel constants on a screen `height` px tall.
function MapCursor.pixelScale(height: number): number
	return clamp(height / REFERENCE_HEIGHT, 0.6, 2)
end

function MapCursor.startPosition(width: number, height: number): (number, number)
	return width * MAP.CursorStartX, height * MAP.CursorStartY
end

--[[
	Moves a cursor by a right-stick deflection (x right, y up as Roblox reports thumbsticks) over dt;
	returns the new position clamped to the screen margins INKWAVE uses (2 % / 4 %).
]]
function MapCursor.stepStick(x: number, y: number, stick: Vector2, dt: number, width: number, height: number): (number, number)
	local sx, sy = stick.X, -stick.Y
	if math.sqrt(sx * sx + sy * sy) < MAP.CursorStickDeadZone then
		sx, sy = 0, 0
	end
	local nx = x / width + sx * dt * MAP.CursorStickSpeed
	local ny = y / height + sy * dt * MAP.CursorStickSpeed
	return clamp(nx, 0.02, 0.98) * width, clamp(ny, 0.04, 0.96) * height
end

-- Index of the pin the cursor snaps to, or nil (nearest grab point within the snap radius). (2026-10-06) `lift`
-- (px) overrides the grab point's height above the ground point (the stage map's designer markers are taller).
function MapCursor.snap(pins: { PinPoint }, x: number, y: number, scale: number, lift: number?): number?
	local best: number? = nil
	local bestDistance = MAP.SnapRadius * scale
	local grabLift = if lift ~= nil then lift else MAP.PinAnchorLift * scale
	for _, pin in pins do
		if pin.Visible then
			local dx, dy = pin.X - x, pin.Y - grabLift - y
			local distance = math.sqrt(dx * dx + dy * dy)
			if distance < bestDistance then
				bestDistance = distance
				best = pin.Index
			end
		end
	end
	return best
end

-- Advances the open factor (0..1) toward held/released.
function MapCursor.stepOpen(k: number, held: boolean, dt: number): number
	if held then
		return math.min(1, k + dt / MAP.OpenTime)
	end
	return math.max(0, k - dt / MAP.CloseTime)
end

--[[
	(Chat 28, PERFORMANCE.md §7.1) Whether MapController may skip this frame's pins / raster /
	minimap work: only with the map fully closed and not held, less than `interval` seconds after the
	last full step, and once the turf raster finished building (its build is sliced per frame).
]]
function MapCursor.skipClosedFrame(k: number, held: boolean, sinceFull: number, interval: number, rasterBuilt: boolean): boolean
	return k <= 0 and not held and sinceFull < interval and rasterBuilt
end

-- Cubic ease-in-out of the open factor.
function MapCursor.ease(k: number): number
	local x = clamp(k, 0, 1)
	if x < 0.5 then
		return 4 * x * x * x
	end
	local u = -2 * x + 2
	return 1 - u * u * u / 2
end

function MapCursor.smooth(a: number, b: number, x: number): number
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Overlay opacity and pin visibility for an open factor k (INKWAVE smooth(0.3, 0.95, k), smooth(0.62, 1, k)).
function MapCursor.fades(k: number): (number, number)
	return MapCursor.smooth(MAP.OverlayFadeStart, MAP.OverlayFadeEnd, k), MapCursor.smooth(MAP.PinsFadeStart, 1, k)
end

-- Control point of the preview arc from (x0, y0) to (x1, y1).
function MapCursor.arcControl(x0: number, y0: number, x1: number, y1: number, scale: number): (number, number)
	local dx, dy = x1 - x0, y1 - y0
	local length = math.sqrt(dx * dx + dy * dy)
	local lift = math.min(MAP.ArcLiftMax * scale, length * MAP.ArcLiftPerLength + MAP.ArcLiftBase * scale)
	return (x0 + x1) / 2, math.min(y0, y1) - lift
end

-- Point of the quadratic Bezier (p0, c, p1) at t.
function MapCursor.bezier(x0: number, y0: number, cx: number, cy: number, x1: number, y1: number, t: number): (number, number)
	local u = 1 - t
	return u * u * x0 + 2 * u * t * cx + t * t * x1, u * u * y0 + 2 * u * t * cy + t * t * y1
end

return table.freeze(MapCursor)
