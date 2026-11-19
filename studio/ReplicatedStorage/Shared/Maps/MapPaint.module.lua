--!strict
--[[
	MapPaint — which faces of a map part the gameplay paint grid will register, as specified by
	Documentation/PAINT_API.md §2 and §8 (tags PaintSurface / NoPaint, attributes Paintable,
	Scoreable, WallSwimmable, PaintFaces). Map tools use it to count turf, spot buried or
	mis-tagged faces and compare the two halves of a symmetric map. It never registers anything:
	TurfGridService (Chat 04) is the authority at runtime; this mirrors its documented rules.
	(audit 2026-11-12, shared#15) PaintFaces is read like Paint.SurfaceMapping reads it: names in any case, an unknown
	name (or a value that is not a string) skipped and reported, the other faces kept.
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapConventions = require(script.Parent.MapConventions)
local MapGeometry = require(script.Parent.MapGeometry)

type Shape = MapGeometry.Shape
type Face = MapGeometry.Face

local TAGS = Keys.Tags
local PAINT = Keys.PaintAttributes
local LIMITS = MapConventions.Limits

local MapPaint = {}

export type FaceKind = "Floor" | "Slope" | "Wall" | "Ceiling"

export type PaintFace = {
	Face: Face,
	Kind: FaceKind,
	Scoreable: boolean,
	WallSwimmable: boolean,
	CellsU: number,
	CellsV: number,
}

local FACE_BY_LOWER: { [string]: string } = {} -- (audit 2026-11-12) "top" -> "Top", as SurfaceMapping reads it
for _, name in MapConventions.Paint.FaceNames do
	FACE_BY_LOWER[string.lower(name)] = name
end

--[[
	Parses a PaintFaces attribute ("Top,Front,Back"). Returns the set of face names and the first unknown token, if
	any (skipped, as the runtime skips it). Names in any case; whitespace around names is ignored; an empty string
	means "no faces".
]]
function MapPaint.parseFaceList(value: string): ({ [string]: boolean }?, string?)
	local set: { [string]: boolean } = {}
	local bad: string? = nil
	for _, token in string.split(value, ",") do
		local name = string.match(token, "^%s*(.-)%s*$") or ""
		if name ~= "" then
			local canonical = FACE_BY_LOWER[string.lower(name)]
			if canonical == nil then
				bad = bad or name
			else
				set[canonical] = true
			end
		end
	end
	return set, bad
end

--[[
	Face kind from the world normal's Y (PAINT_API §2).
]]
function MapPaint.classify(normal: Vector3): FaceKind
	local ny = normal.Y
	if ny >= LIMITS.FloorMinNormalY then
		return "Floor"
	elseif ny >= LIMITS.WallMaxNormalY then
		return "Slope"
	elseif ny > -LIMITS.WallMaxNormalY then
		return "Wall"
	end
	return "Ceiling"
end

--[[
	True when the part is meant to carry gameplay paint: tagged PaintSurface, not NoPaint, not
	Paintable = false, not a grate or rail (Chat 06B: never inked).
]]
function MapPaint.isPaintable(part: BasePart): boolean
	if not part:HasTag(TAGS.PaintSurface) or part:HasTag(TAGS.NoPaint) then
		return false
	end
	if part:HasTag(TAGS.Grate) or part:HasTag(TAGS.Rail) then
		return false
	end
	return part:GetAttribute(PAINT.Paintable) ~= false
end

--[[
	The faces the paint grid registers for `part` (ceilings never, unsupported shapes never).
	Returns the list and, when the PaintFaces attribute is malformed, the offending token. (audit 2026-11-12) The list
	is what the runtime registers then: a non-string PaintFaces is ignored (every face), an unknown name is skipped.
]]
function MapPaint.getPaintFaces(part: BasePart, shape: Shape?): ({ PaintFace }, string?)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then
		error("MapPaint.getPaintFaces: part must be a BasePart", 2)
	end
	local result: { PaintFace } = {}
	if not MapPaint.isPaintable(part) then
		return result, nil
	end
	local kind = MapGeometry.getKind(part)
	if kind ~= "Block" and kind ~= "Wedge" then
		return result, nil
	end
	local allowed: { [string]: boolean }? = nil
	local badToken: string? = nil
	local attribute = part:GetAttribute(PAINT.PaintFaces)
	if attribute ~= nil then
		if type(attribute) ~= "string" then
			badToken = tostring(attribute)
		else
			allowed, badToken = MapPaint.parseFaceList(attribute)
		end
	end
	local scoreableOverride = part:GetAttribute(PAINT.Scoreable)
	local wallSwimOverride = part:GetAttribute(PAINT.WallSwimmable)
	local cellSize = MapConventions.Paint.CellSize
	for _, face in MapGeometry.getFaces(shape or MapGeometry.fromPart(part)) do
		if allowed and not allowed[face.Name] then
			continue
		end
		local faceKind: FaceKind = MapPaint.classify(face.Normal)
		if faceKind == "Ceiling" then
			continue
		end
		local scoreable = if type(scoreableOverride) == "boolean"
			then scoreableOverride
			else face.Normal.Y > LIMITS.TurfMinNormalY
		local wallSwimmable = if type(wallSwimOverride) == "boolean" then wallSwimOverride else faceKind == "Wall"
		table.insert(result, {
			Face = face,
			Kind = faceKind,
			Scoreable = scoreable,
			WallSwimmable = wallSwimmable,
			CellsU = math.max(1, math.round(face.SizeU / cellSize)),
			CellsV = math.max(1, math.round(face.SizeV / cellSize)),
		})
	end
	return result, badToken
end

--[[
	Calls `visit(point)` for every cell centre of a paint face (cells tile the face exactly, as in
	PAINT_API §2). Triangle faces only visit the centres that lie on the real triangle.
]]
function MapPaint.forEachCell(shape: Shape, paintFace: PaintFace, visit: (Vector3) -> ())
	local face = paintFace.Face
	local cu, cv = face.SizeU / paintFace.CellsU, face.SizeV / paintFace.CellsV
	local origin = face.Center - face.AxisU * (face.SizeU / 2) - face.AxisV * (face.SizeV / 2)
	for i = 0, paintFace.CellsU - 1 do
		local rowStart = origin + face.AxisU * ((i + 0.5) * cu)
		for j = 0, paintFace.CellsV - 1 do
			local point = rowStart + face.AxisV * ((j + 0.5) * cv)
			if face.Triangle and not MapGeometry.faceContains(shape, face, point) then
				continue
			end
			visit(point)
		end
	end
end

--[[
	INKWAVE's buried-face rule (53b9aa3 src/world/level.js _faceHidden): a face is buried when every
	sample point just outside it (grid of <= BuriedSampleSpacing, inset from the edges) lies inside
	one of `isSolidAt`'s solids. Buried faces never show paint, so builders leave them out of
	PaintFaces.
]]
function MapPaint.isFaceBuried(shape: Shape, face: Face, isSolidAt: (Vector3) -> boolean): boolean
	local spacing, inset, offset = LIMITS.BuriedSampleSpacing, LIMITS.BuriedSampleInset, LIMITS.BuriedSampleOffset
	local nu = math.max(2, math.ceil(face.SizeU / spacing))
	local nv = math.max(2, math.ceil(face.SizeV / spacing))
	local origin = face.Center - face.AxisU * (face.SizeU / 2) - face.AxisV * (face.SizeV / 2)
	local sampled = 0
	for j = 0, nv do
		for i = 0, nu do
			local u = math.clamp(i / nu * face.SizeU, math.min(inset, face.SizeU / 2), math.max(face.SizeU - inset, face.SizeU / 2))
			local v = math.clamp(j / nv * face.SizeV, math.min(inset, face.SizeV / 2), math.max(face.SizeV - inset, face.SizeV / 2))
			local onFace = origin + face.AxisU * u + face.AxisV * v
			if face.Triangle and not MapGeometry.faceContains(shape, face, onFace) then
				continue
			end
			sampled += 1
			if not isSolidAt(onFace + face.Normal * offset) then
				return false
			end
		end
	end
	return sampled > 0
end

return MapPaint
