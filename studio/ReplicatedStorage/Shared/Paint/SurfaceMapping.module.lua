--!strict
--[[
	SurfaceMapping — turns a map's PaintSurface-tagged parts into paintable faces with deterministic
	frames and cell layouts (Documentation/PAINT_API.md §2). Pure geometry: it reads parts (CFrame,
	Size, tags, attributes) and never needs the map to be in Workspace, so the server, the client
	replica and Edit-mode tests all build bit-identical layouts from the same map.

	Rules:
	* Supported shapes: Part blocks (any rotation) and wedges (WedgePart or Part.Shape = Wedge; the
	  "Top" face is the slope, "Left"/"Right" are triangles whose outside cells are void, there is no
	  "Front"). Other shapes are skipped with a warning. Tag NoPaint or attribute Paintable = false
	  skips a part; attribute PaintFaces limits its faces; Scoreable / WallSwimmable override defaults.
	* Frame: origin at the face's (0,0) corner, +U = Frame.RightVector, +V = Frame.UpVector, outward
	  normal = -Frame.LookVector. Walls (|ny| < 0.5) orient +V toward world up (U = V x N); floors and
	  slopes orient +U along the in-plane axis closest to world +X (V = N x U).
	* Kind from ny: Floor >= 0.96 > Slope >= 0.5 > Wall > -0.5 >= Ceiling (never registered).
	* Cells: CellsU = max(1, round(SizeU / CellSize)); cell edge SizeU / CellsU (cells tile the face).
	* Dead cells: the cell centre pushed DeadCellProbeOffset out along the normal lies inside another
	  solid (CanCollide) part of the map. A face whose every cell is dead or void is dropped (buried).
	* Grates and rails (tags Grate / Rail, Chat 06B): never registered (never inked) and never solid
	  for dead cells (ink passes through them, so a floor under a grate stays paintable).
	* Order: parts are sorted by (path below the map root, geometry signature, class), faces by
	  Top, Bottom, Front, Back, Left, Right. Surface ids are assigned in that order by TurfGrid.

	Owner: Chat 04.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PaintTypes = require(ReplicatedStorage.Shared.Types.Paint)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SpatialHash = require(script.Parent.SpatialHash)
local Grates = require(ReplicatedStorage.Shared.Movement.Grates)

type SurfaceKind = PaintTypes.SurfaceKind

local abs = math.abs
local sqrt = math.sqrt
local floor = math.floor
local ceil = math.ceil
local max = math.max
local min = math.min

local TAGS = Keys.Tags
local ATTR = Keys.PaintAttributes

local FLAG_DEAD = 1
local FLAG_VOID = 2

export type ShapeKind = "Block" | "Wedge"
export type SolidShape = "Block" | "Wedge" | "Ball" | "Cylinder" | "Box"

-- A part's canonical frame (doubles): centre, snapped unit axes, full size.
export type PartFrame = {
	PX: number,
	PY: number,
	PZ: number,
	XX: number,
	XY: number,
	XZ: number,
	YX: number,
	YY: number,
	YZ: number,
	ZX: number,
	ZY: number,
	ZZ: number,
	SX: number,
	SY: number,
	SZ: number,
}

-- Internal description of one registered face (TurfGrid adds Id and Base).
export type SurfaceDef = {
	Id: number,
	Base: number,
	Part: BasePart,
	PartIndex: number,
	PartPath: string, -- path below the map root ("Geometry/Floor"), used by the layout hash
	Face: Enum.NormalId,
	FaceName: string,
	Kind: SurfaceKind,
	Scoreable: boolean,
	WallSwimmable: boolean,
	Triangle: boolean,
	OX: number,
	OY: number,
	OZ: number,
	UX: number,
	UY: number,
	UZ: number,
	VX: number,
	VY: number,
	VZ: number,
	NX: number,
	NY: number,
	NZ: number,
	SizeU: number,
	SizeV: number,
	CellsU: number,
	CellsV: number,
	CellU: number,
	CellV: number,
	InvCellU: number,
	InvCellV: number,
	MinX: number,
	MinY: number,
	MinZ: number,
	MaxX: number,
	MaxY: number,
	MaxZ: number,
	Flags: buffer, -- per-cell FLAG_DEAD / FLAG_VOID, index j * CellsU + i
	DeadCells: number,
	VoidCells: number,
}

export type BuildResult = {
	Surfaces: { SurfaceDef },
	Warnings: { string },
	PartCount: number,
	SolidCount: number,
}

type Solid = {
	Part: BasePart,
	Shape: SolidShape,
	Frame: PartFrame,
	HX: number,
	HY: number,
	HZ: number,
}

type FaceSpec = {
	Name: string,
	Face: Enum.NormalId,
}

local SurfaceMapping = {}

SurfaceMapping.FLAG_DEAD = FLAG_DEAD
SurfaceMapping.FLAG_VOID = FLAG_VOID

local FACE_ORDER: { FaceSpec } = {
	{ Name = "Top", Face = Enum.NormalId.Top },
	{ Name = "Bottom", Face = Enum.NormalId.Bottom },
	{ Name = "Front", Face = Enum.NormalId.Front },
	{ Name = "Back", Face = Enum.NormalId.Back },
	{ Name = "Left", Face = Enum.NormalId.Left },
	{ Name = "Right", Face = Enum.NormalId.Right },
}

local FACE_BY_LOWER: { [string]: string } = {
	top = "Top",
	bottom = "Bottom",
	front = "Front",
	back = "Back",
	left = "Left",
	right = "Right",
}

------------------------------------------------------------------------------------------------
-- Part frames and shapes
------------------------------------------------------------------------------------------------

local SNAP = PaintConfig.AxisSnapEpsilon
-- (Chat 28, QA-03) how far a replicated CFrame may be from its canonical stamp (else the stamp is stale)
local CANONICAL_POSITION_TOLERANCE = 0.05
local CANONICAL_AXIS_TOLERANCE = 0.002

local function snap(value: number): number
	if abs(value) < SNAP then
		return 0
	elseif abs(value - 1) < SNAP then
		return 1
	elseif abs(value + 1) < SNAP then
		return -1
	end
	return value
end

--[[
	(Chat 28, QA-03) A part's exact CFrame as text: position, then the X, Y and Z axis vectors (12
	numbers, %.17g round-trips every double exactly). The server writes it on every part of a map
	before the map replicates (Keys.PaintAttributes.CanonicalFrame), because Roblox replicates
	off-axis part rotations lossily (up to ~5e-5 per entry on TidewaterPlaza's ramps), which made the
	client's paint grid claim different cells than the server's near cell edges.
]]
function SurfaceMapping.EncodeFrame(cf: CFrame): string
	local p, x, y, z = cf.Position, cf.XVector, cf.YVector, cf.ZVector
	return string.format(
		"%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g,%.17g",
		p.X,
		p.Y,
		p.Z,
		x.X,
		x.Y,
		x.Z,
		y.X,
		y.Y,
		y.Z,
		z.X,
		z.Y,
		z.Z
	)
end

-- The 12 numbers of an EncodeFrame string, or nil when malformed.
local function decodeFrame(text: string): { number }?
	local values: { number } = {}
	for piece in string.gmatch(text, "[^,]+") do
		local value = tonumber(piece)
		if value == nil or value ~= value or value == math.huge or value == -math.huge then
			return nil
		end
		table.insert(values, value)
	end
	return if #values == 12 then values else nil
end

--[[
	Writes the canonical frame attribute on every BasePart below `root` (the server, on a fresh map
	clone before it is parented into Workspace, so the attributes replicate with the parts).
]]
function SurfaceMapping.StampCanonicalFrames(root: Instance): number
	local count = 0
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant:SetAttribute(ATTR.CanonicalFrame, SurfaceMapping.EncodeFrame(descendant.CFrame))
			count += 1
		end
	end
	return count
end

--[[
	The canonical frame used for every computation on `part` (rotation noise near 0/+-1 snapped). A
	server-written CanonicalFrame attribute wins over the (possibly lossily replicated) CFrame.
]]
function SurfaceMapping.PartFrame(part: BasePart): PartFrame
	local size = part.Size
	local encoded = part:GetAttribute(ATTR.CanonicalFrame)
	local values = if type(encoded) == "string" then decodeFrame(encoded) else nil
	if values ~= nil then
		-- a stale stamp (the part moved after it was written) is ignored: replication noise is
		-- ~1e-4 at most, a moved part is far beyond these bounds
		local cf = part.CFrame
		local p, x, y = cf.Position, cf.XVector, cf.YVector
		if
			abs(values[1] - p.X) > CANONICAL_POSITION_TOLERANCE
			or abs(values[2] - p.Y) > CANONICAL_POSITION_TOLERANCE
			or abs(values[3] - p.Z) > CANONICAL_POSITION_TOLERANCE
			or abs(values[4] - x.X) > CANONICAL_AXIS_TOLERANCE
			or abs(values[5] - x.Y) > CANONICAL_AXIS_TOLERANCE
			or abs(values[6] - x.Z) > CANONICAL_AXIS_TOLERANCE
			or abs(values[7] - y.X) > CANONICAL_AXIS_TOLERANCE
			or abs(values[8] - y.Y) > CANONICAL_AXIS_TOLERANCE
			or abs(values[9] - y.Z) > CANONICAL_AXIS_TOLERANCE
		then
			values = nil
		end
	end
	if values ~= nil then
		return {
			PX = values[1],
			PY = values[2],
			PZ = values[3],
			XX = snap(values[4]),
			XY = snap(values[5]),
			XZ = snap(values[6]),
			YX = snap(values[7]),
			YY = snap(values[8]),
			YZ = snap(values[9]),
			ZX = snap(values[10]),
			ZY = snap(values[11]),
			ZZ = snap(values[12]),
			SX = size.X,
			SY = size.Y,
			SZ = size.Z,
		}
	end
	local cf = part.CFrame
	local position = cf.Position
	local xv, yv, zv = cf.XVector, cf.YVector, cf.ZVector
	return {
		PX = position.X,
		PY = position.Y,
		PZ = position.Z,
		XX = snap(xv.X),
		XY = snap(xv.Y),
		XZ = snap(xv.Z),
		YX = snap(yv.X),
		YY = snap(yv.Y),
		YZ = snap(yv.Z),
		ZX = snap(zv.X),
		ZY = snap(zv.Y),
		ZZ = snap(zv.Z),
		SX = size.X,
		SY = size.Y,
		SZ = size.Z,
	}
end

-- Paintable shape of a part, or nil when unsupported.
function SurfaceMapping.ShapeOf(part: BasePart): ShapeKind?
	if part:IsA("WedgePart") then
		return "Wedge"
	elseif part:IsA("Part") then
		local shape = (part :: Part).Shape
		if shape == Enum.PartType.Block then
			return "Block"
		elseif shape == Enum.PartType.Wedge then
			return "Wedge"
		end
	end
	return nil
end

local function solidShapeOf(part: BasePart): SolidShape
	if part:IsA("WedgePart") then
		return "Wedge"
	elseif part:IsA("Part") then
		local shape = (part :: Part).Shape
		if shape == Enum.PartType.Wedge then
			return "Wedge"
		elseif shape == Enum.PartType.Ball then
			return "Ball"
		elseif shape == Enum.PartType.Cylinder then
			return "Cylinder"
		elseif shape == Enum.PartType.Block then
			return "Block"
		end
	end
	-- meshes, unions, corner wedges, trusses: approximated by their oriented box
	return "Box"
end

local function makeSolid(part: BasePart): Solid
	local frame = SurfaceMapping.PartFrame(part)
	return {
		Part = part,
		Shape = solidShapeOf(part),
		Frame = frame,
		HX = frame.SX * 0.5,
		HY = frame.SY * 0.5,
		HZ = frame.SZ * 0.5,
	}
end

-- Strict interior test (points on the boundary are outside), like INKWAVE's pointInBlock.
local function solidContains(solid: Solid, x: number, y: number, z: number): boolean
	local f = solid.Frame
	local dx, dy, dz = x - f.PX, y - f.PY, z - f.PZ
	local lx = dx * f.XX + dy * f.XY + dz * f.XZ
	local ly = dx * f.YX + dy * f.YY + dz * f.YZ
	local lz = dx * f.ZX + dy * f.ZY + dz * f.ZZ
	local hx, hy, hz = solid.HX, solid.HY, solid.HZ
	local shape = solid.Shape
	if shape == "Ball" then
		local r = min(hx, hy, hz)
		return lx * lx + ly * ly + lz * lz < r * r
	elseif shape == "Cylinder" then
		local r = min(hy, hz)
		return abs(lx) < hx and ly * ly + lz * lz < r * r
	end
	if abs(lx) >= hx or abs(ly) >= hy or abs(lz) >= hz then
		return false
	end
	if shape == "Wedge" then
		-- below the slope that rises from the bottom front edge to the top back edge
		return (ly + hy) * f.SZ < (lz + hz) * f.SY
	end
	return true
end

SurfaceMapping.SolidContains = function(part: BasePart, position: Vector3): boolean
	return solidContains(makeSolid(part), position.X, position.Y, position.Z)
end

------------------------------------------------------------------------------------------------
-- Faces
------------------------------------------------------------------------------------------------

type RawFace = {
	Name: string,
	Face: Enum.NormalId,
	CX: number,
	CY: number,
	CZ: number,
	NX: number,
	NY: number,
	NZ: number,
	AX: number,
	AY: number,
	AZ: number,
	SizeA: number,
	BX: number,
	BY: number,
	BZ: number,
	SizeB: number,
	Triangle: boolean,
}

-- Geometry of one face of `shape`, or nil when that face does not exist (a wedge has no Front).
local function rawFace(frame: PartFrame, shape: ShapeKind, spec: FaceSpec): RawFace?
	local f = frame
	local hx, hy, hz = f.SX * 0.5, f.SY * 0.5, f.SZ * 0.5
	local name: string = spec.Name
	local function make(
		sign: number,
		axis: "X" | "Y" | "Z",
		a: "X" | "Y" | "Z",
		sizeA: number,
		b: "X" | "Y" | "Z",
		sizeB: number,
		half: number,
		triangle: boolean
	): RawFace
		local nx, ny, nz
		if axis == "X" then
			nx, ny, nz = f.XX * sign, f.XY * sign, f.XZ * sign
		elseif axis == "Y" then
			nx, ny, nz = f.YX * sign, f.YY * sign, f.YZ * sign
		else
			nx, ny, nz = f.ZX * sign, f.ZY * sign, f.ZZ * sign
		end
		local function vec(which: "X" | "Y" | "Z"): (number, number, number)
			if which == "X" then
				return f.XX, f.XY, f.XZ
			elseif which == "Y" then
				return f.YX, f.YY, f.YZ
			end
			return f.ZX, f.ZY, f.ZZ
		end
		local ax, ay, az = vec(a)
		local bx, by, bz = vec(b)
		return {
			Name = name,
			Face = spec.Face,
			CX = f.PX + nx * half,
			CY = f.PY + ny * half,
			CZ = f.PZ + nz * half,
			NX = nx,
			NY = ny,
			NZ = nz,
			AX = ax,
			AY = ay,
			AZ = az,
			SizeA = sizeA,
			BX = bx,
			BY = by,
			BZ = bz,
			SizeB = sizeB,
			Triangle = triangle,
		}
	end

	if shape == "Wedge" and name == "Top" then
		-- The slope: from the bottom front edge (y = -hy, z = -hz) to the top back edge (y = hy, z = hz).
		local length = sqrt(f.SY * f.SY + f.SZ * f.SZ)
		local sy, sz = f.SY / length, f.SZ / length
		-- outward normal (0, SZ, -SY) / L in part space; slope direction (0, SY, SZ) / L
		local nx = f.YX * sz - f.ZX * sy
		local ny = f.YY * sz - f.ZY * sy
		local nz = f.YZ * sz - f.ZZ * sy
		return {
			Name = spec.Name,
			Face = spec.Face,
			CX = f.PX,
			CY = f.PY,
			CZ = f.PZ,
			NX = nx,
			NY = ny,
			NZ = nz,
			AX = f.XX,
			AY = f.XY,
			AZ = f.XZ,
			SizeA = f.SX,
			BX = f.YX * sy + f.ZX * sz,
			BY = f.YY * sy + f.ZY * sz,
			BZ = f.YZ * sy + f.ZZ * sz,
			SizeB = length,
			Triangle = false,
		}
	elseif shape == "Wedge" and name == "Front" then
		return nil
	end

	local triangle = shape == "Wedge" and (name == "Left" or name == "Right")
	if name == "Top" then
		return make(1, "Y", "X", f.SX, "Z", f.SZ, hy, false)
	elseif name == "Bottom" then
		return make(-1, "Y", "X", f.SX, "Z", f.SZ, hy, false)
	elseif name == "Front" then
		return make(-1, "Z", "X", f.SX, "Y", f.SY, hz, false)
	elseif name == "Back" then
		return make(1, "Z", "X", f.SX, "Y", f.SY, hz, false)
	elseif name == "Left" then
		return make(-1, "X", "Y", f.SY, "Z", f.SZ, hx, triangle)
	end
	return make(1, "X", "Y", f.SY, "Z", f.SZ, hx, triangle)
end

-- Kind of a face from its world normal's Y.
function SurfaceMapping.Classify(normalY: number): SurfaceKind
	if normalY >= PaintConfig.FloorMinNormalY then
		return "Floor"
	elseif normalY >= PaintConfig.SlopeMinNormalY then
		return "Slope"
	elseif normalY > PaintConfig.CeilingMaxNormalY then
		return "Wall"
	end
	return "Ceiling"
end

type Frame = {
	UX: number,
	UY: number,
	UZ: number,
	VX: number,
	VY: number,
	VZ: number,
	SizeU: number,
	SizeV: number,
}

local TIE = PaintConfig.AxisTieEpsilon

-- Chooses +U/+V for a face (PAINT_API §2 frame rules). N = U x V.
local function chooseFrame(raw: RawFace): Frame
	local nx, ny, nz = raw.NX, raw.NY, raw.NZ
	if abs(ny) < PaintConfig.WallFrameMaxAbsNormalY then
		-- wall: +V = the in-plane axis most aligned with world up, oriented upward; U = V x N
		local vx, vy, vz, sizeV, sizeU
		if abs(raw.BY) > abs(raw.AY) + TIE then
			vx, vy, vz, sizeV, sizeU = raw.BX, raw.BY, raw.BZ, raw.SizeB, raw.SizeA
		else
			vx, vy, vz, sizeV, sizeU = raw.AX, raw.AY, raw.AZ, raw.SizeA, raw.SizeB
		end
		if vy < 0 then
			vx, vy, vz = -vx, -vy, -vz
		end
		return {
			UX = vy * nz - vz * ny,
			UY = vz * nx - vx * nz,
			UZ = vx * ny - vy * nx,
			VX = vx,
			VY = vy,
			VZ = vz,
			SizeU = sizeU,
			SizeV = sizeV,
		}
	end
	-- floor / slope: +U = the in-plane axis most aligned with world X, oriented toward +X; V = N x U
	local ux, uy, uz, sizeU, sizeV
	if abs(raw.BX) > abs(raw.AX) + TIE then
		ux, uy, uz, sizeU, sizeV = raw.BX, raw.BY, raw.BZ, raw.SizeB, raw.SizeA
	else
		ux, uy, uz, sizeU, sizeV = raw.AX, raw.AY, raw.AZ, raw.SizeA, raw.SizeB
	end
	if ux < 0 or (ux == 0 and uz < 0) then
		ux, uy, uz = -ux, -uy, -uz
	end
	return {
		UX = ux,
		UY = uy,
		UZ = uz,
		VX = ny * uz - nz * uy,
		VY = nz * ux - nx * uz,
		VZ = nx * uy - ny * ux,
		SizeU = sizeU,
		SizeV = sizeV,
	}
end

------------------------------------------------------------------------------------------------
-- Attributes
------------------------------------------------------------------------------------------------

local function readBoolean(part: BasePart, name: string, warnings: { string }): boolean?
	local value = part:GetAttribute(name)
	if value == nil then
		return nil
	elseif type(value) == "boolean" then
		return value
	end
	table.insert(warnings, string.format("%s: attribute %s must be a boolean (ignored)", part:GetFullName(), name))
	return nil
end

-- Set of face names allowed by the PaintFaces attribute (nil = every face).
local function readPaintFaces(part: BasePart, warnings: { string }): { [string]: boolean }?
	local value = part:GetAttribute(ATTR.PaintFaces)
	if value == nil then
		return nil
	elseif type(value) ~= "string" then
		table.insert(warnings, string.format("%s: attribute PaintFaces must be a string (ignored)", part:GetFullName()))
		return nil
	end
	local allowed: { [string]: boolean } = {}
	for _, token in string.split(value, ",") do
		local trimmed = string.lower((string.gsub(token, "^%s*(.-)%s*$", "%1")))
		if trimmed ~= "" then
			local name = FACE_BY_LOWER[trimmed]
			if name then
				allowed[name] = true
			else
				table.insert(warnings, string.format("%s: unknown face %q in PaintFaces", part:GetFullName(), token))
			end
		end
	end
	return allowed
end

------------------------------------------------------------------------------------------------
-- Build
------------------------------------------------------------------------------------------------

local function relativePath(part: Instance, root: Instance): string
	local names = {}
	local node: Instance? = part
	while node ~= nil and node ~= root do
		table.insert(names, 1, node.Name)
		node = node.Parent
	end
	return table.concat(names, "/")
end

local function sortKey(path: string, part: BasePart, frame: PartFrame): string
	return string.format(
		"%s|%s|%.4f,%.4f,%.4f|%.4f,%.4f,%.4f|%.5f,%.5f,%.5f,%.5f,%.5f,%.5f",
		path,
		part.ClassName,
		frame.PX,
		frame.PY,
		frame.PZ,
		frame.SX,
		frame.SY,
		frame.SZ,
		frame.XX,
		frame.XY,
		frame.XZ,
		frame.YX,
		frame.YY,
		frame.YZ
	)
end

-- World-space AABB half extents of a part's oriented box.
local function boxExtents(frame: PartFrame): (number, number, number)
	local hx, hy, hz = frame.SX * 0.5, frame.SY * 0.5, frame.SZ * 0.5
	return abs(frame.XX) * hx + abs(frame.YX) * hy + abs(frame.ZX) * hz,
		abs(frame.XY) * hx + abs(frame.YY) * hy + abs(frame.ZY) * hz,
		abs(frame.XZ) * hx + abs(frame.YZ) * hy + abs(frame.ZZ) * hz
end

-- Projection interval of a solid's oriented box onto the axis (ax, ay, az) relative to point o.
local function projectSolid(
	solid: Solid,
	ox: number,
	oy: number,
	oz: number,
	ax: number,
	ay: number,
	az: number
): (number, number)
	local f = solid.Frame
	local center = (f.PX - ox) * ax + (f.PY - oy) * ay + (f.PZ - oz) * az
	local radius = abs(f.XX * ax + f.XY * ay + f.XZ * az) * solid.HX
		+ abs(f.YX * ax + f.YY * ay + f.YZ * az) * solid.HY
		+ abs(f.ZX * ax + f.ZY * ay + f.ZZ * az) * solid.HZ
	return center - radius, center + radius
end

local function markVoidCells(def: SurfaceDef, frame: PartFrame)
	-- Wedge side triangle: inside where (y + hy) / SY <= (z + hz) / SZ in part space.
	local hy, hz = frame.SY * 0.5, frame.SZ * 0.5
	local flags = def.Flags
	local voidCells = 0
	for j = 0, def.CellsV - 1 do
		local cv = (j + 0.5) * def.CellV
		for i = 0, def.CellsU - 1 do
			local cu = (i + 0.5) * def.CellU
			local x = def.OX + def.UX * cu + def.VX * cv
			local y = def.OY + def.UY * cu + def.VY * cv
			local z = def.OZ + def.UZ * cu + def.VZ * cv
			local dx, dy, dz = x - frame.PX, y - frame.PY, z - frame.PZ
			local ly = dx * frame.YX + dy * frame.YY + dz * frame.YZ
			local lz = dx * frame.ZX + dy * frame.ZY + dz * frame.ZZ
			if (ly + hy) * frame.SZ > (lz + hz) * frame.SY then
				buffer.writeu8(flags, j * def.CellsU + i, FLAG_VOID)
				voidCells += 1
			end
		end
	end
	def.VoidCells = voidCells
end

local function markDeadCells(def: SurfaceDef, solids: { Solid }, candidates: { number }, count: number)
	local offset = PaintConfig.DeadCellProbeOffset
	local flags = def.Flags
	local deadCells = 0
	for index = 1, count do
		local solid = solids[candidates[index]]
		if solid.Part == def.Part then
			continue
		end
		local n0, n1 = projectSolid(solid, def.OX, def.OY, def.OZ, def.NX, def.NY, def.NZ)
		if offset <= n0 or offset >= n1 then
			continue
		end
		local u0, u1 = projectSolid(solid, def.OX, def.OY, def.OZ, def.UX, def.UY, def.UZ)
		local v0, v1 = projectSolid(solid, def.OX, def.OY, def.OZ, def.VX, def.VY, def.VZ)
		local i0 = max(0, floor(u0 * def.InvCellU - 0.5))
		local i1 = min(def.CellsU - 1, ceil(u1 * def.InvCellU - 0.5))
		local j0 = max(0, floor(v0 * def.InvCellV - 0.5))
		local j1 = min(def.CellsV - 1, ceil(v1 * def.InvCellV - 0.5))
		for j = j0, j1 do
			local cv = (j + 0.5) * def.CellV
			for i = i0, i1 do
				local k = j * def.CellsU + i
				if buffer.readu8(flags, k) ~= 0 then
					continue -- already dead or void
				end
				local cu = (i + 0.5) * def.CellU
				local x = def.OX + def.UX * cu + def.VX * cv + def.NX * offset
				local y = def.OY + def.UY * cu + def.VY * cv + def.NY * offset
				local z = def.OZ + def.UZ * cu + def.VZ * cv + def.NZ * offset
				if solidContains(solid, x, y, z) then
					buffer.writeu8(flags, k, FLAG_DEAD)
					deadCells += 1
				end
			end
		end
	end
	def.DeadCells = deadCells
end

--[[
	Registers every PaintSurface-tagged part below `root` (root itself excluded). Returns the ordered,
	filtered face list (without ids), warnings, and counts. Pure: never modifies the parts.
]]
function SurfaceMapping.Build(root: Instance): BuildResult
	local warnings: { string } = {}
	local cellSize = PaintConfig.CellSize

	type Entry = { Part: BasePart, Frame: PartFrame, Key: string, Path: string, Shape: ShapeKind }
	local entries: { Entry } = {}
	local solids: { Solid } = {}
	local solidHash = SpatialHash.new(PaintConfig.BroadphaseCellSize)

	for _, descendant in root:GetDescendants() do
		if not descendant:IsA("BasePart") then
			continue
		end
		local part = descendant :: BasePart
		-- Grates and rails: ink passes through (never solid for paint, never registered).
		if Grates.IsGrate(part) then
			continue
		end
		if part.CanCollide then
			local solid = makeSolid(part)
			table.insert(solids, solid)
			local ex, _, ez = boxExtents(solid.Frame)
			local f = solid.Frame
			SpatialHash.Insert(solidHash, #solids, f.PX - ex, f.PZ - ez, f.PX + ex, f.PZ + ez)
		end
		if not part:HasTag(TAGS.PaintSurface) or part:HasTag(TAGS.NoPaint) then
			continue
		end
		if readBoolean(part, ATTR.Paintable, warnings) == false then
			continue
		end
		local shape = SurfaceMapping.ShapeOf(part)
		if shape == nil then
			table.insert(
				warnings,
				string.format("%s: unsupported PaintSurface shape %s (skipped)", part:GetFullName(), part.ClassName)
			)
			continue
		end
		local frame = SurfaceMapping.PartFrame(part)
		local path = relativePath(part, root)
		table.insert(
			entries,
			{ Part = part, Frame = frame, Key = sortKey(path, part, frame), Path = path, Shape = shape :: ShapeKind }
		)
	end

	table.sort(entries, function(a, b)
		return a.Key < b.Key
	end)

	local surfaces: { SurfaceDef } = {}
	local candidates: { number } = {}
	local probe = PaintConfig.DeadCellProbeOffset

	for partIndex, entry in entries do
		local part = entry.Part
		local allowed = readPaintFaces(part, warnings)
		local scoreableOverride = readBoolean(part, ATTR.Scoreable, warnings)
		local swimOverride = readBoolean(part, ATTR.WallSwimmable, warnings)
		for _, spec in FACE_ORDER do
			if allowed ~= nil and not allowed[spec.Name] then
				continue
			end
			local raw = rawFace(entry.Frame, entry.Shape, spec)
			if raw == nil then
				continue
			end
			local kind = SurfaceMapping.Classify(raw.NY)
			if kind == "Ceiling" then
				continue
			end
			local frame = chooseFrame(raw)
			local cellsU = max(1, math.round(frame.SizeU / cellSize))
			local cellsV = max(1, math.round(frame.SizeV / cellSize))
			local ox = raw.CX - frame.UX * frame.SizeU * 0.5 - frame.VX * frame.SizeV * 0.5
			local oy = raw.CY - frame.UY * frame.SizeU * 0.5 - frame.VY * frame.SizeV * 0.5
			local oz = raw.CZ - frame.UZ * frame.SizeU * 0.5 - frame.VZ * frame.SizeV * 0.5
			-- AABB of the face rectangle
			local eu, ev = frame.SizeU, frame.SizeV
			local minX = ox + min(0, frame.UX * eu) + min(0, frame.VX * ev)
			local maxX = ox + max(0, frame.UX * eu) + max(0, frame.VX * ev)
			local minY = oy + min(0, frame.UY * eu) + min(0, frame.VY * ev)
			local maxY = oy + max(0, frame.UY * eu) + max(0, frame.VY * ev)
			local minZ = oz + min(0, frame.UZ * eu) + min(0, frame.VZ * ev)
			local maxZ = oz + max(0, frame.UZ * eu) + max(0, frame.VZ * ev)
			local def: SurfaceDef = {
				Id = 0,
				Base = 0,
				Part = part,
				PartIndex = partIndex,
				PartPath = entry.Path,
				Face = raw.Face,
				FaceName = raw.Name,
				Kind = kind :: SurfaceKind,
				Scoreable = if scoreableOverride ~= nil
					then scoreableOverride
					else raw.NY > PaintConfig.ScoreableMinNormalY,
				WallSwimmable = if swimOverride ~= nil then swimOverride else kind == "Wall",
				Triangle = raw.Triangle,
				OX = ox,
				OY = oy,
				OZ = oz,
				UX = frame.UX,
				UY = frame.UY,
				UZ = frame.UZ,
				VX = frame.VX,
				VY = frame.VY,
				VZ = frame.VZ,
				NX = raw.NX,
				NY = raw.NY,
				NZ = raw.NZ,
				SizeU = frame.SizeU,
				SizeV = frame.SizeV,
				CellsU = cellsU,
				CellsV = cellsV,
				CellU = frame.SizeU / cellsU,
				CellV = frame.SizeV / cellsV,
				InvCellU = cellsU / frame.SizeU,
				InvCellV = cellsV / frame.SizeV,
				MinX = minX,
				MinY = minY,
				MinZ = minZ,
				MaxX = maxX,
				MaxY = maxY,
				MaxZ = maxZ,
				Flags = buffer.create(cellsU * cellsV),
				DeadCells = 0,
				VoidCells = 0,
			}
			if def.Triangle then
				markVoidCells(def, entry.Frame)
			end
			local count = SpatialHash.Query(
				solidHash,
				minX - probe,
				minZ - probe,
				maxX + probe,
				maxZ + probe,
				candidates
			)
			markDeadCells(def, solids, candidates, count)
			if def.DeadCells + def.VoidCells >= cellsU * cellsV then
				continue -- fully buried under other geometry (INKWAVE drops hidden faces)
			end
			table.insert(surfaces, def)
		end
	end

	return {
		Surfaces = surfaces,
		Warnings = warnings,
		PartCount = #entries,
		SolidCount = #solids,
	}
end

------------------------------------------------------------------------------------------------
-- World <-> face <-> cell (on a SurfaceDef)
------------------------------------------------------------------------------------------------

-- Face-space coordinates of a world point: (u, v) along the frame axes, n = signed plane distance.
function SurfaceMapping.WorldToFace(def: SurfaceDef, position: Vector3): (number, number, number)
	local dx, dy, dz = position.X - def.OX, position.Y - def.OY, position.Z - def.OZ
	return dx * def.UX + dy * def.UY + dz * def.UZ,
		dx * def.VX + dy * def.VY + dz * def.VZ,
		dx * def.NX + dy * def.NY + dz * def.NZ
end

-- Cell containing face coordinates (u, v), clamped to the grid (INKWAVE sample semantics).
-- (audit 2026-11-13, Round 5, shared#27) NaN clamps to 0 like any other out-of-range value (`not (x >= 0)`).
function SurfaceMapping.FaceToCell(def: SurfaceDef, u: number, v: number): (number, number)
	local i = floor(u * def.InvCellU)
	local j = floor(v * def.InvCellV)
	if not (i >= 0) then
		i = 0
	elseif i >= def.CellsU then
		i = def.CellsU - 1
	end
	if not (j >= 0) then
		j = 0
	elseif j >= def.CellsV then
		j = def.CellsV - 1
	end
	return i, j
end

-- World position of a cell centre (optionally lifted along the normal).
function SurfaceMapping.CellCenter(def: SurfaceDef, i: number, j: number, lift: number?): Vector3
	local cu = (i + 0.5) * def.CellU
	local cv = (j + 0.5) * def.CellV
	local n = lift or 0
	return Vector3.new(
		def.OX + def.UX * cu + def.VX * cv + def.NX * n,
		def.OY + def.UY * cu + def.VY * cv + def.NY * n,
		def.OZ + def.UZ * cu + def.VZ * cv + def.NZ * n
	)
end

-- The public Frame of a surface: RightVector = +U, UpVector = +V, -LookVector = normal.
function SurfaceMapping.FrameOf(def: SurfaceDef): CFrame
	return CFrame.fromMatrix(
		Vector3.new(def.OX, def.OY, def.OZ),
		Vector3.new(def.UX, def.UY, def.UZ),
		Vector3.new(def.VX, def.VY, def.VZ),
		Vector3.new(def.NX, def.NY, def.NZ)
	)
end

return SurfaceMapping
