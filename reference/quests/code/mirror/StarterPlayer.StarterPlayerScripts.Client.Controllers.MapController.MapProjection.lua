--!strict
--[[
	MapProjection — the top-down map transform (pure): world XZ <-> map pixels, rotated in 90-degree
	steps so the viewer's own base sits at the bottom (INKWAVE 53b9aa3 src/game/minimap.js:60-76: own
	base at the bottom, Bravo viewers get a 180-degree flip). Always a proper rotation of the view from
	above, never a mirror image.

	With `Down` the world direction toward the bottom of the map, `Right = (Down.Z, 0, -Down.X)`
	(looking down with up = -Down). Pixel (0, 0) is the top-left corner; x grows to the right, y down.
	Owner: Chat 13 (private helper of MapController).
]]

export type Bounds = {
	MinX: number,
	MaxX: number,
	MinZ: number,
	MaxZ: number,
}

export type Projection = {
	Width: number, -- pixels
	Height: number,
	PixelsPerStud: number,
	Center: Vector3, -- XZ centre (Y = 0)
	Down: Vector3, -- unit world XZ direction toward the bottom
	Right: Vector3, -- unit world XZ direction toward the right
}

local MapProjection = {}

local function finite(n: number): boolean
	return n == n and n > -math.huge and n < math.huge
end

--[[
	The cardinal world direction (+X, -X, +Z or -Z) from the map centre toward `ownPad`; +Z when there
	is no pad (Roblox's usual top view: -Z up).
]]
function MapProjection.chooseDown(bounds: Bounds, ownPad: Vector3?): Vector3
	if ownPad == nil then
		return Vector3.zAxis
	end
	local cx, cz = (bounds.MinX + bounds.MaxX) / 2, (bounds.MinZ + bounds.MaxZ) / 2
	local dx, dz = ownPad.X - cx, ownPad.Z - cz
	if math.abs(dx) < 1e-6 and math.abs(dz) < 1e-6 then
		return Vector3.zAxis
	end
	if math.abs(dz) >= math.abs(dx) then
		return if dz >= 0 then Vector3.zAxis else -Vector3.zAxis
	end
	return if dx >= 0 then Vector3.xAxis else -Vector3.xAxis
end

function MapProjection.new(bounds: Bounds, down: Vector3, pixelsPerStud: number): Projection
	if not (finite(bounds.MinX) and finite(bounds.MaxX) and finite(bounds.MinZ) and finite(bounds.MaxZ)) then
		error("MapProjection.new: bounds must be finite", 2)
	end
	if bounds.MaxX <= bounds.MinX or bounds.MaxZ <= bounds.MinZ then
		error("MapProjection.new: bounds must have a positive area", 2)
	end
	if not (pixelsPerStud > 0 and finite(pixelsPerStud)) then
		error("MapProjection.new: pixelsPerStud must be > 0", 2)
	end
	local flat = Vector3.new(down.X, 0, down.Z)
	if flat.Magnitude < 1e-6 then
		error("MapProjection.new: down must have an XZ component", 2)
	end
	local d = flat.Unit
	-- snap to the nearest cardinal so the map box stays axis aligned
	if math.abs(d.Z) >= math.abs(d.X) then
		d = if d.Z >= 0 then Vector3.zAxis else -Vector3.zAxis
	else
		d = if d.X >= 0 then Vector3.xAxis else -Vector3.xAxis
	end
	local right = Vector3.new(d.Z, 0, -d.X)
	local sizeX, sizeZ = bounds.MaxX - bounds.MinX, bounds.MaxZ - bounds.MinZ
	local alongZ = math.abs(d.Z) > 0.5
	local extentRight = if alongZ then sizeX else sizeZ
	local extentDown = if alongZ then sizeZ else sizeX
	return table.freeze({
		Width = math.max(1, math.ceil(extentRight * pixelsPerStud - 1e-6)),
		Height = math.max(1, math.ceil(extentDown * pixelsPerStud - 1e-6)),
		PixelsPerStud = pixelsPerStud,
		Center = Vector3.new((bounds.MinX + bounds.MaxX) / 2, 0, (bounds.MinZ + bounds.MaxZ) / 2),
		Down = d,
		Right = right,
	})
end

-- Continuous pixel coordinates of a world point (x right, y down; pixel centres at +0.5).
function MapProjection.worldToPixel(projection: Projection, position: Vector3): (number, number)
	local rx, rz = position.X - projection.Center.X, position.Z - projection.Center.Z
	local pps = projection.PixelsPerStud
	local right, down = projection.Right, projection.Down
	local px = projection.Width / 2 + (rx * right.X + rz * right.Z) * pps
	local py = projection.Height / 2 + (rx * down.X + rz * down.Z) * pps
	return px, py
end

-- 0..1 map coordinates of a world point (may fall outside for points beyond the bounds).
function MapProjection.worldToUv(projection: Projection, position: Vector3): (number, number)
	local px, py = MapProjection.worldToPixel(projection, position)
	return px / projection.Width, py / projection.Height
end

-- World X, Z of continuous pixel coordinates (use px + 0.5 for a pixel centre).
function MapProjection.pixelToWorld(projection: Projection, px: number, py: number): (number, number)
	local pps = projection.PixelsPerStud
	local u = (px - projection.Width / 2) / pps
	local v = (py - projection.Height / 2) / pps
	local right, down = projection.Right, projection.Down
	return projection.Center.X + right.X * u + down.X * v, projection.Center.Z + right.Z * u + down.Z * v
end

--[[
	Screen rotation (radians, clockwise, 0 = pointing up) of a world XZ direction on the map, for
	facing arrows drawn with GuiObject.Rotation (degrees, clockwise).
]]
function MapProjection.directionAngle(projection: Projection, direction: Vector3): number
	local sx = direction.X * projection.Right.X + direction.Z * projection.Right.Z
	local sy = direction.X * projection.Down.X + direction.Z * projection.Down.Z
	return math.atan2(sx, -sy)
end

return table.freeze(MapProjection)
