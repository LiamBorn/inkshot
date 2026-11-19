--!strict
--[[
	MapGeometry — exact convex-shape maths for map parts (blocks and wedges), used by the map
	validator, the map builders and the reachability check. Pure functions: nothing here touches
	Workspace or yields, so it works on unparented map models (spec fixtures) as well as on
	ServerStorage.Maps templates.

	A Shape is a part's world-space convex polyhedron: vertices, outward face planes and edge
	directions. Blocks (Part with Shape = Block) and wedges (WedgePart, or Part with Shape = Wedge)
	are exact; every other BasePart (balls, cylinders, corner wedges, meshes, unions) is
	approximated by its oriented bounding box and flagged `Exact = false`.

	Roblox local frame reminders: Top = +Y, Bottom = -Y, Right = +X, Left = -X, Back = +Z,
	Front = -Z (LookVector = -Z). A wedge's slope ("Top" for paint) rises from the front-bottom edge
	to the back-top edge; its back is a vertical rectangle and its sides are right triangles.
	Owner: Chat 16.
]]

local MapGeometry = {}

export type ShapeKind = "Block" | "Wedge" | "CornerWedge" | "Ball" | "Cylinder" | "Other"

export type Plane = {
	Normal: Vector3, -- outward unit normal (world)
	Offset: number, -- Normal:Dot(pointOnPlane)
	Face: string, -- NormalId name of the face this plane bounds
}

export type Face = {
	Name: string, -- "Top" | "Bottom" | "Front" | "Back" | "Left" | "Right"
	Normal: Vector3, -- outward unit normal (world)
	Center: Vector3, -- centre of the face rectangle (for triangles: of their bounding rectangle)
	AxisU: Vector3, -- unit in-plane axis
	AxisV: Vector3, -- unit in-plane axis
	SizeU: number,
	SizeV: number,
	Triangle: boolean, -- wedge sides: only the part of the rectangle inside the triangle is real
	Vertices: { Vector3 }, -- world polygon (4 corners, or 3 for triangles)
}

export type Shape = {
	Kind: ShapeKind,
	Exact: boolean,
	CFrame: CFrame,
	Size: Vector3,
	Vertices: { Vector3 },
	Planes: { Plane },
	EdgeDirections: { Vector3 },
	Min: Vector3, -- world AABB
	Max: Vector3,
	Center: Vector3, -- mean of the vertices
}

local EPSILON = 1e-9

local function aabb(vertices: { Vector3 }): (Vector3, Vector3, Vector3)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local sum = Vector3.zero
	for _, v in vertices do
		minX = math.min(minX, v.X)
		minY = math.min(minY, v.Y)
		minZ = math.min(minZ, v.Z)
		maxX = math.max(maxX, v.X)
		maxY = math.max(maxY, v.Y)
		maxZ = math.max(maxZ, v.Z)
		sum += v
	end
	return Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ), sum / math.max(1, #vertices)
end

local function plane(normal: Vector3, pointOnPlane: Vector3, face: string): Plane
	return { Normal = normal, Offset = normal:Dot(pointOnPlane), Face = face }
end

--[[
	Classifies a part's geometry. Parts with a Wedge PartType behave like WedgeParts.
]]
function MapGeometry.getKind(part: BasePart): ShapeKind
	if part:IsA("WedgePart") then
		return "Wedge"
	elseif part:IsA("CornerWedgePart") then
		return "CornerWedge"
	elseif part:IsA("Part") then
		local partType = (part :: Part).Shape
		if partType == Enum.PartType.Block then
			return "Block"
		elseif partType == Enum.PartType.Wedge then
			return "Wedge"
		elseif partType == Enum.PartType.CornerWedge then
			return "CornerWedge"
		elseif partType == Enum.PartType.Ball then
			return "Ball"
		elseif partType == Enum.PartType.Cylinder then
			return "Cylinder"
		end
	end
	return "Other"
end

--[[
	Oriented box (exact for blocks; the approximation used for unsupported shapes).
]]
function MapGeometry.fromBox(cframe: CFrame, size: Vector3, kind: ShapeKind?, exact: boolean?): Shape
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local vertices = table.create(8)
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(vertices, cframe:PointToWorldSpace(Vector3.new(sx * hx, sy * hy, sz * hz)))
			end
		end
	end
	local x, y, z = cframe.XVector, cframe.YVector, cframe.ZVector
	local p = cframe.Position
	local planes = {
		plane(y, p + y * hy, "Top"),
		plane(-y, p - y * hy, "Bottom"),
		plane(x, p + x * hx, "Right"),
		plane(-x, p - x * hx, "Left"),
		plane(z, p + z * hz, "Back"),
		plane(-z, p - z * hz, "Front"),
	}
	local minV, maxV, center = aabb(vertices)
	return {
		Kind = kind or "Block",
		Exact = if exact == nil then true else exact,
		CFrame = cframe,
		Size = size,
		Vertices = vertices,
		Planes = planes,
		EdgeDirections = { x, y, z },
		Min = minV,
		Max = maxV,
		Center = center,
	}
end

--[[
	WedgePart geometry: triangle cross-section in the local YZ plane with vertices
	(y=-h, z=-d) front-bottom, (y=-h, z=+d) back-bottom, (y=+h, z=+d) back-top.
]]
function MapGeometry.fromWedge(cframe: CFrame, size: Vector3): Shape
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local locals = {
		Vector3.new(-hx, -hy, -hz),
		Vector3.new(hx, -hy, -hz),
		Vector3.new(-hx, -hy, hz),
		Vector3.new(hx, -hy, hz),
		Vector3.new(-hx, hy, hz),
		Vector3.new(hx, hy, hz),
	}
	local vertices = table.create(6)
	for _, v in locals do
		table.insert(vertices, cframe:PointToWorldSpace(v))
	end
	local x, y, z = cframe.XVector, cframe.YVector, cframe.ZVector
	local p = cframe.Position
	local slopeNormal = cframe:VectorToWorldSpace(Vector3.new(0, size.Z, -size.Y).Unit)
	local slopeDirection = cframe:VectorToWorldSpace(Vector3.new(0, size.Y, size.Z).Unit)
	local planes = {
		plane(slopeNormal, p, "Top"),
		plane(-y, p - y * hy, "Bottom"),
		plane(z, p + z * hz, "Back"),
		plane(x, p + x * hx, "Right"),
		plane(-x, p - x * hx, "Left"),
	}
	local minV, maxV, center = aabb(vertices)
	return {
		Kind = "Wedge",
		Exact = true,
		CFrame = cframe,
		Size = size,
		Vertices = vertices,
		Planes = planes,
		EdgeDirections = { x, y, z, slopeDirection },
		Min = minV,
		Max = maxV,
		Center = center,
	}
end

--[[
	The part's convex shape in world space (see the module header for approximations).
]]
function MapGeometry.fromPart(part: BasePart): Shape
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then
		error("MapGeometry.fromPart: part must be a BasePart", 2)
	end
	local kind: ShapeKind = MapGeometry.getKind(part)
	if kind == "Wedge" then
		return MapGeometry.fromWedge(part.CFrame, part.Size)
	elseif kind == "Block" then
		return MapGeometry.fromBox(part.CFrame, part.Size, "Block", true)
	end
	return MapGeometry.fromBox(part.CFrame, part.Size, kind, false)
end

--[[
	True when `point` lies inside the shape. `pad` > 0 grows the shape, < 0 shrinks it (use a small
	negative pad for "strictly inside" tests such as dead cells and buried faces).
]]
function MapGeometry.contains(shape: Shape, point: Vector3, pad: number?): boolean
	local margin = pad or 0
	local minV, maxV = shape.Min, shape.Max
	if
		point.X < minV.X - margin
		or point.X > maxV.X + margin
		or point.Y < minV.Y - margin
		or point.Y > maxV.Y + margin
		or point.Z < minV.Z - margin
		or point.Z > maxV.Z + margin
	then
		return false
	end
	for _, bound in shape.Planes do
		if bound.Normal:Dot(point) - bound.Offset > margin then
			return false
		end
	end
	return true
end

--[[
	Ray against the convex shape. Returns the entry distance, the entry face normal and name, or nil.
	A ray starting inside the shape returns 0 with no normal.
]]
function MapGeometry.raycast(
	shape: Shape,
	origin: Vector3,
	direction: Vector3,
	maxDistance: number
): (number?, Vector3?, string?)
	local tEnter, tExit = -math.huge, math.huge
	local enterPlane: Plane? = nil
	for _, bound in shape.Planes do
		local denom = bound.Normal:Dot(direction)
		local distance = bound.Normal:Dot(origin) - bound.Offset
		if math.abs(denom) < EPSILON then
			if distance > 0 then
				return nil, nil, nil
			end
		else
			local t = -distance / denom
			if denom < 0 then
				if t > tEnter then
					tEnter = t
					enterPlane = bound
				end
			elseif t < tExit then
				tExit = t
			end
		end
	end
	if tEnter > tExit or tExit < 0 then
		return nil, nil, nil
	end
	if tEnter < 0 or enterPlane == nil then
		return 0, nil, nil
	end
	if tEnter > maxDistance then
		return nil, nil, nil
	end
	return tEnter, enterPlane.Normal, enterPlane.Face
end

local function project(vertices: { Vector3 }, axis: Vector3): (number, number)
	local lo, hi = math.huge, -math.huge
	for _, v in vertices do
		local d = v:Dot(axis)
		if d < lo then
			lo = d
		end
		if d > hi then
			hi = d
		end
	end
	return lo, hi
end

--[[
	Separating-axis penetration depth between two convex shapes: > 0 overlapping by that much,
	0 touching, < 0 separated by at least that gap along some axis.
]]
function MapGeometry.overlapDepth(a: Shape, b: Shape): number
	-- Cheap AABB rejection first (the SAT answer is at most the AABB gap).
	local gap = math.min(
		math.min(a.Max.X, b.Max.X) - math.max(a.Min.X, b.Min.X),
		math.min(a.Max.Y, b.Max.Y) - math.max(a.Min.Y, b.Min.Y),
		math.min(a.Max.Z, b.Max.Z) - math.max(a.Min.Z, b.Min.Z)
	)
	if gap < -0.5 then
		return gap
	end
	local best = math.huge
	local function test(axis: Vector3)
		local length = axis.Magnitude
		if length < 1e-6 then
			return
		end
		local unit = axis / length
		local aLo, aHi = project(a.Vertices, unit)
		local bLo, bHi = project(b.Vertices, unit)
		local overlap = math.min(aHi, bHi) - math.max(aLo, bLo)
		if overlap < best then
			best = overlap
		end
	end
	for _, bound in a.Planes do
		test(bound.Normal)
	end
	for _, bound in b.Planes do
		test(bound.Normal)
	end
	for _, ea in a.EdgeDirections do
		for _, eb in b.EdgeDirections do
			test(ea:Cross(eb))
		end
	end
	return best
end

--[[
	Faces of a shape with right-handed in-plane frames (AxisU x AxisV = Normal). Blocks give six
	rectangles; wedges give the slope ("Top"), Bottom and Back rectangles and two triangular sides
	(described by their bounding rectangle, Triangle = true). Unsupported shapes return the faces
	of their bounding box.
]]
function MapGeometry.getFaces(shape: Shape): { Face }
	local cf, size = shape.CFrame, shape.Size
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local x, y, z = cf.XVector, cf.YVector, cf.ZVector
	local p = cf.Position
	local faces: { Face } = {}
	local function add(name: string, normal: Vector3, center: Vector3, u: Vector3, su: number, v: Vector3, sv: number, triangle: { Vector3 }?)
		local hu, hv = u * (su / 2), v * (sv / 2)
		table.insert(faces, {
			Name = name,
			Normal = normal,
			Center = center,
			AxisU = u,
			AxisV = v,
			SizeU = su,
			SizeV = sv,
			Triangle = triangle ~= nil,
			Vertices = triangle or { center - hu - hv, center + hu - hv, center + hu + hv, center - hu + hv },
		})
	end
	if shape.Kind == "Wedge" and shape.Exact then
		local slopeNormal = cf:VectorToWorldSpace(Vector3.new(0, size.Z, -size.Y).Unit)
		local slopeDirection = cf:VectorToWorldSpace(Vector3.new(0, size.Y, size.Z).Unit)
		add("Top", slopeNormal, p, -x, size.X, slopeDirection, math.sqrt(size.Y * size.Y + size.Z * size.Z))
		add("Bottom", -y, p - y * hy, x, size.X, z, size.Z)
		add("Back", z, p + z * hz, x, size.X, y, size.Y)
		for _, side in { 1, -1 } do
			local triangle = {
				cf:PointToWorldSpace(Vector3.new(side * hx, -hy, -hz)),
				cf:PointToWorldSpace(Vector3.new(side * hx, -hy, hz)),
				cf:PointToWorldSpace(Vector3.new(side * hx, hy, hz)),
			}
			add(if side > 0 then "Right" else "Left", x * side, p + x * (side * hx), z * -side, size.Z, y, size.Y, triangle)
		end
		return faces
	end
	add("Top", y, p + y * hy, x, size.X, -z, size.Z)
	add("Bottom", -y, p - y * hy, x, size.X, z, size.Z)
	add("Right", x, p + x * hx, -z, size.Z, y, size.Y)
	add("Left", -x, p - x * hx, z, size.Z, y, size.Y)
	add("Back", z, p + z * hz, x, size.X, y, size.Y)
	add("Front", -z, p - z * hz, -x, size.X, y, size.Y)
	return faces
end

--[[
	True when the world point (assumed to lie in or near the face plane) is on the real face: inside
	the rectangle, and for a wedge side also inside its triangle (the solid side is D*y <= H*z in
	the wedge's local frame).
]]
function MapGeometry.faceContains(shape: Shape, face: Face, point: Vector3): boolean
	local offset = point - face.Center
	if math.abs(offset:Dot(face.AxisU)) > face.SizeU / 2 + EPSILON then
		return false
	end
	if math.abs(offset:Dot(face.AxisV)) > face.SizeV / 2 + EPSILON then
		return false
	end
	if not face.Triangle then
		return true
	end
	local localPoint = shape.CFrame:PointToObjectSpace(point)
	return shape.Size.Z * localPoint.Y <= shape.Size.Y * localPoint.Z + EPSILON
end

--[[
	Degrees between the normal and world up (0 = flat floor, 90 = vertical wall).
]]
function MapGeometry.slopeAngle(normal: Vector3): number
	return math.deg(math.acos(math.clamp(normal.Y, -1, 1)))
end

--[[
	True when the shape is a block with one local axis vertical (a flat top, turned only about Y).
]]
function MapGeometry.isUpright(shape: Shape): boolean
	if shape.Kind ~= "Block" or not shape.Exact then
		return false
	end
	local cf = shape.CFrame
	for _, axis in { cf.XVector, cf.YVector, cf.ZVector } do
		if math.abs(axis.Y) > 0.9999 then
			return true
		end
	end
	return false
end

--[[
	True when the shape is an upright block whose horizontal axes are aligned with world X/Z.
]]
function MapGeometry.isAxisAligned(shape: Shape): boolean
	if not MapGeometry.isUpright(shape) then
		return false
	end
	local cf = shape.CFrame
	for _, axis in { cf.XVector, cf.YVector, cf.ZVector } do
		local ax, ay, az = math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)
		if math.max(ax, ay, az) < 0.9999 then
			return false
		end
	end
	return true
end

--[[
	Rotates a point 180 degrees about the vertical axis through `center`: (x, z) -> (2cx - x, 2cz - z).
]]
function MapGeometry.rotate180(point: Vector3, center: Vector3): Vector3
	return Vector3.new(2 * center.X - point.X, point.Y, 2 * center.Z - point.Z)
end

--[[
	Rotates a direction 180 degrees about world Y.
]]
function MapGeometry.rotateDirection180(direction: Vector3): Vector3
	return Vector3.new(-direction.X, direction.Y, -direction.Z)
end

--[[
	True when both vertex lists describe the same point set (order-independent, within tolerance).
]]
function MapGeometry.sameVertices(a: { Vector3 }, b: { Vector3 }, tolerance: number): boolean
	if #a ~= #b then
		return false
	end
	local used: { [number]: boolean } = {}
	for _, va in a do
		local found = false
		for index, vb in b do
			if not used[index] and (va - vb).Magnitude <= tolerance then
				used[index] = true
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	return true
end

--[[
	Height of the shape's upward-facing surface above the vertical line through (x, z), found by a
	downward ray from `fromY`. Returns the surface height and normal, or nil if the line misses.
]]
function MapGeometry.topAt(shape: Shape, x: number, z: number, fromY: number): (number?, Vector3?)
	if x < shape.Min.X or x > shape.Max.X or z < shape.Min.Z or z > shape.Max.Z or fromY < shape.Min.Y then
		return nil, nil
	end
	local origin = Vector3.new(x, fromY, z)
	local distance, normal = MapGeometry.raycast(shape, origin, Vector3.new(0, -1, 0), math.huge)
	if distance == nil or normal == nil then
		return nil, nil
	end
	return fromY - distance, normal
end

--[[
	Builds the INKWAVE ramp slab (53b9aa3 src/world/level.js): a thick tilted box whose top surface
	runs from the `low` edge centre to the `high` edge centre, extended `extension` under the floor
	at the low end, with thickness max(thickness, rise * cos(theta) + underReach) so its underside
	reaches the floor (unless `thin`). All values in one unit system; returns (CFrame, Size) with
	X = across the ramp, Y = the slab normal (Top = the walking surface), Z = up the slope.
]]
function MapGeometry.rampSlab(
	low: Vector3,
	high: Vector3,
	width: number,
	thickness: number,
	extension: number,
	underReach: number,
	thin: boolean?
): (CFrame, Vector3)
	local run = high - low
	local length = run.Magnitude
	if length < EPSILON then
		error("MapGeometry.rampSlab: low and high must differ", 2)
	end
	local slope = run / length
	local flat = Vector3.new(slope.X, 0, slope.Z)
	if flat.Magnitude < EPSILON then
		error("MapGeometry.rampSlab: a ramp cannot be vertical", 2)
	end
	flat = flat.Unit
	local side = Vector3.yAxis:Cross(flat).Unit
	local normal = slope:Cross(side).Unit
	if normal.Y < 0 then
		normal = -normal
		side = -side
	end
	local rise = high.Y - low.Y
	local thick = if thin then thickness else math.max(thickness, rise * normal.Y + underReach)
	local startPoint = low - slope * extension
	local topMid = (startPoint + high) / 2
	local center = topMid - normal * (thick / 2)
	if side:Cross(normal):Dot(slope) < 0 then
		side = -side
	end
	return CFrame.fromMatrix(center, side, normal, slope), Vector3.new(width, thick, length + extension)
end

return MapGeometry
