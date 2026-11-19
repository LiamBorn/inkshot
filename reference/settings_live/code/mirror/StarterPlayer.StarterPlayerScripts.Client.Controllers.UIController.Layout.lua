--!strict
--[[
	Layout — pure viewport maths for the scaled HUD canvas (phone -> 4K).

	The HUD is authored on a 1920x1080 design canvas. Each ScreenGui holds a "Canvas" frame sized
	viewport / scale with a UIScale of `scale`, so offsets are design pixels everywhere and anchors
	(Scale components) follow the real aspect ratio.

	* Desktop / console: scale = min(W / 1920, H / 1080) (the INKWAVE unit u = min(W/100, 1.7778 H/100)).
	* Touch: the HUD packs into a smaller 1600x760 design canvas so text and badges stay readable on
	  phones (a 844x390 point phone gets 0.51 instead of 0.36).
	* Clamped to [MinScale, MaxScale] for tiny windows and 8K.
]]

local Layout = {}

Layout.DesignSize = Vector2.new(1920, 1080)
Layout.TouchDesignSize = Vector2.new(1600, 760)
Layout.MinScale = 0.35
Layout.MaxScale = 4

function Layout.computeScale(viewport: Vector2, touch: boolean?): number
	local width, height = viewport.X, viewport.Y
	if not (width > 0 and height > 0) or width ~= width or height ~= height then
		return 1
	end
	local scale = math.min(width / Layout.DesignSize.X, height / Layout.DesignSize.Y)
	if touch then
		local touchScale = math.min(width / Layout.TouchDesignSize.X, height / Layout.TouchDesignSize.Y)
		scale = math.max(scale, touchScale)
	end
	return math.clamp(scale, Layout.MinScale, Layout.MaxScale)
end

-- Size of the design canvas (in design pixels) that fills `viewport` at `scale`.
function Layout.canvasSize(viewport: Vector2, scale: number): Vector2
	return Vector2.new(viewport.X / scale, viewport.Y / scale)
end

--[[
	Screen-space radius (design px) of a weapon spread cone, INKWAVE rule
	min(90, tan(cone) / tan(vFov / 2) * H / 2) with H the canvas height in design px.
]]
function Layout.spreadRadius(coneDegrees: number, verticalFovDegrees: number, canvasHeight: number): number
	if coneDegrees <= 0 or verticalFovDegrees <= 0 then
		return 0
	end
	local halfFov = math.rad(math.clamp(verticalFovDegrees, 1, 179) / 2)
	local cone = math.rad(math.min(coneDegrees, 89))
	return math.min(90, math.tan(cone) / math.tan(halfFov) * canvasHeight / 2)
end

-- Compact layout (minimap moves to the top-left, results table tightens) for short canvases.
function Layout.isCompact(canvas: Vector2, touch: boolean?): boolean
	return touch == true or canvas.Y < 900
end

return Layout
