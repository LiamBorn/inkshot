--!strict
--[[
	TouchMath — pure maths of the touch controls: the dynamic move stick (radial dead zone, base that
	follows the thumb), look-drag scaling and hit tests. Screen space is touch-layer pixels with y
	pointing DOWN; move vectors use InputController's convention (x right, y forward). Also the
	buttons' live accent source (newAccentSource, Chat 28).
	Unit-tested by Tests/CrossPlatform/TouchMath.spec.
	Owner: Chat 23 (private helper of MobileController).
]]

local TouchMath = {}

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

function TouchMath.isFiniteVector2(value: any): boolean
	return typeof(value) == "Vector2" and finite(value.X) and finite(value.Y)
end

--[[
	Move vector for a thumb `offset` pixels from the stick base (y down). The offset is normalised by
	the stick travel `radius`; a radial dead zone keeps the direction (no axis snapping): lengths up
	to `deadZone` give zero, deadZone..outerDeadZone rescale to 0..1, beyond is full deflection.
	Screen up (negative y) is forward.
]]
function TouchMath.stickVector(offset: Vector2, radius: number, deadZone: number, outerDeadZone: number): Vector2
	if not (radius > 0) or not TouchMath.isFiniteVector2(offset) then
		return Vector2.zero
	end
	local normalised = Vector2.new(offset.X, -offset.Y) / radius
	local magnitude = normalised.Magnitude
	if magnitude <= deadZone then
		return Vector2.zero
	end
	local span = math.max(outerDeadZone - deadZone, 1e-6)
	local scaled = math.min(1, (magnitude - deadZone) / span)
	return normalised * (scaled / magnitude)
end

-- The base after the thumb moved to `finger`: dragged along so the thumb is at most `radius` away.
function TouchMath.followBase(base: Vector2, finger: Vector2, radius: number): Vector2
	local offset = finger - base
	local distance = offset.Magnitude
	if distance <= radius or distance == 0 then
		return base
	end
	return finger - offset * (radius / distance)
end

-- Where the knob is drawn: the thumb, clamped to the stick travel around the base.
function TouchMath.knobPosition(base: Vector2, finger: Vector2, radius: number): Vector2
	local offset = finger - base
	local distance = offset.Magnitude
	if distance <= radius or distance == 0 then
		return finger
	end
	return base + offset * (radius / distance)
end

--[[
	Touch drag (pixels, x right / y down) pre-scaled so that InputController:AddVirtualLook, which
	turns `inputDegreesPerPixel` per pixel, turns `degreesPerPixel` horizontally and
	`degreesPerPixel * pitchScale` vertically. TouchSensitivity / InvertY are applied later by
	InputController.
]]
function TouchMath.lookPixels(
	delta: Vector2,
	degreesPerPixel: number,
	pitchScale: number,
	inputDegreesPerPixel: number
): Vector2
	if not TouchMath.isFiniteVector2(delta) then
		return Vector2.zero
	end
	if not (inputDegreesPerPixel > 0) or not finite(inputDegreesPerPixel) then
		return delta
	end
	local gain = degreesPerPixel / inputDegreesPerPixel
	return Vector2.new(delta.X * gain, delta.Y * gain * pitchScale)
end

-- True once the thumb moved at least `slop` pixels from where it went down.
function TouchMath.pastSlop(origin: Vector2, point: Vector2, slop: number): boolean
	return (point - origin).Magnitude >= slop
end

function TouchMath.inCircle(point: Vector2, center: Vector2, radius: number): boolean
	return (point - center).Magnitude <= radius
end

function TouchMath.inRect(point: Vector2, rect: Rect): boolean
	return point.X >= rect.Min.X and point.X <= rect.Max.X and point.Y >= rect.Min.Y and point.Y <= rect.Max.Y
end

-- Distance from a point to a rectangle (0 inside).
function TouchMath.pointRectDistance(point: Vector2, rect: Rect): number
	local x = math.clamp(point.X, rect.Min.X, rect.Max.X)
	local y = math.clamp(point.Y, rect.Min.Y, rect.Max.Y)
	return (point - Vector2.new(x, y)).Magnitude
end

-- True when a circle and a rectangle overlap by more than `margin` pixels (margin may be negative
-- to demand a gap).
function TouchMath.circleOverlapsRect(center: Vector2, radius: number, rect: Rect, margin: number?): boolean
	return TouchMath.pointRectDistance(center, rect) < radius + (margin or 0)
end

function TouchMath.rectsOverlap(a: Rect, b: Rect, margin: number?): boolean
	local gap = margin or 0
	return a.Min.X < b.Max.X + gap and b.Min.X < a.Max.X + gap and a.Min.Y < b.Max.Y + gap and b.Min.Y < a.Max.Y + gap
end

export type AccentSource = {
	Resolve: (self: AccentSource, folder: Instance?, ownerId: any) -> Color3,
}

--[[
	(Chat 28) The buttons' accent: the local owner's ink colour, a Color3Value `<ownerId>` in the
	replicated PaintOwners `folder`. The value INSTANCE is cached per owner but its colour is read on
	every call, so a live palette change (the colour-blind remap rewrites the values on this client)
	shows at once. No owner (0 / nil) or no value -> `fallback`.
]]
function TouchMath.newAccentSource(fallback: Color3): AccentSource
	local cachedOwner: number? = nil
	local cachedValue: Color3Value? = nil
	local source = {}
	function source.Resolve(_self: AccentSource, folder: Instance?, ownerId: any): Color3
		if type(ownerId) ~= "number" or ownerId == 0 then
			cachedOwner, cachedValue = nil, nil
			return fallback
		end
		local value = cachedValue
		if ownerId ~= cachedOwner or value == nil or value.Parent ~= folder or folder == nil then
			cachedOwner = ownerId
			local found = if folder ~= nil then folder:FindFirstChild(tostring(ownerId)) else nil
			value = if found ~= nil and found:IsA("Color3Value") then found else nil
			cachedValue = value
		end
		return if value ~= nil then value.Value else fallback
	end
	return (source :: any) :: AccentSource
end

return TouchMath
