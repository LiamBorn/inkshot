--!strict
--[[
	AtlasLayout — where every painted face lives on the EditableImage pages, and how face space maps to texels.

	Pure maths (no Instances created). Three parts:
	  1. textureAxes: how Roblox lays a Texture/Decal image onto a part face. Measured in Studio (2026-09-29)
	     with a quadrant test image on every NormalId of a block and on a WedgePart slope: the image is upright and
	     non-mirrored for a viewer facing the face; image +x = `Right`, image up (-y) = `Up`:
	         Front -X/+Y   Back +X/+Y   Right -Z/+Y   Left +Z/+Y   Top -X/+Z   Bottom +X/+Z   (part-local)
	     WedgePart Top = the slope: Right -X, Up = up the slope toward +Z. The wedge's Left/Right triangles map like
	     the block's Left/Right faces (measured 2026-09-30: the triangle shows the image over its bounding
	     rectangle, the part outside the triangle is simply not drawn). Tiling starts at the face's top-left
	     corner (as seen from outside) and Texture.OffsetStudsU/V shift the image by +offset studs:
	         image x = (s + OffsetStudsU) / StudsPerTileU * width   (s = studs from the left edge along Right)
	  2. faceTransform: the affine map from a PaintSurface's face frame (u, v studs) to page texels (x, y). Face
	     frames use the part's own axes (PAINT_API.md §2), so the map is a 90-degree rotation/reflection + scale.
	  3. pack: shelf packing of face rectangles into at most MaxPages pages, shrinking the density by
	     DensityShrink until everything fits (INKWAVE). A face larger than one page gets its own lower density.

	Owner: Chat 05 (private helper of PaintRenderer).
]]

local AtlasLayout = {}

export type TextureAxes = {
	Right: Vector3, -- world direction of image +x
	Up: Vector3, -- world direction of image up (-y)
	Normal: Vector3, -- Right x Up (outward)
	Width: number, -- studs along Right
	Height: number, -- studs along Up
	Center: Vector3, -- world centre of the face
}

export type FaceInput = {
	Id: number,
	TexWidth: number, -- studs along image x
	TexHeight: number, -- studs along image y
	Density: number, -- wanted texels per stud before the global shrink
}

export type Placement = {
	Id: number,
	Page: number,
	X: number, -- rect top-left in the page (the rect includes the padding)
	Y: number,
	Width: number,
	Height: number,
	Density: number, -- texels per stud used for this face
}

export type PageSpec = {
	Width: number,
	Height: number,
}

export type PackOptions = {
	PageMaxSize: number,
	MaxPages: number,
	Padding: number,
	Shrink: number,
	MaxAttempts: number,
	MinDensity: number,
}

export type PackResult = {
	Placements: { [number]: Placement },
	Unplaced: { number }, -- faces too large for a page even at MinDensity
	Pages: { PageSpec },
	Scale: number, -- global density factor that fitted
	Texels: number, -- total page texels
}

export type FaceTransform = {
	-- face (u, v) studs -> page texel (x, y): x = X0 + Xu u + Xv v, y = Y0 + Yu u + Yv v
	X0: number,
	Xu: number,
	Xv: number,
	Y0: number,
	Yu: number,
	Yv: number,
	-- inverse: u = (x - X0) * IXx + (y - Y0) * IXy ... (per texel, in studs)
	IUx: number,
	IUy: number,
	IVx: number,
	IVy: number,
	-- orthonormal linear part without scale: face direction (du, dv) -> texel direction (Lxu du + Lxv dv, ...)
	Lxu: number,
	Lxv: number,
	Lyu: number,
	Lyv: number,
	Density: number,
}

type LocalAxes = { Right: Vector3, Up: Vector3 }

-- Measured Texture/Decal image axes per block face (part-local). See the header.
local BLOCK_AXES: { [Enum.NormalId]: LocalAxes } = {
	[Enum.NormalId.Front] = { Right = Vector3.new(-1, 0, 0), Up = Vector3.new(0, 1, 0) },
	[Enum.NormalId.Back] = { Right = Vector3.new(1, 0, 0), Up = Vector3.new(0, 1, 0) },
	[Enum.NormalId.Right] = { Right = Vector3.new(0, 0, -1), Up = Vector3.new(0, 1, 0) },
	[Enum.NormalId.Left] = { Right = Vector3.new(0, 0, 1), Up = Vector3.new(0, 1, 0) },
	[Enum.NormalId.Top] = { Right = Vector3.new(-1, 0, 0), Up = Vector3.new(0, 0, 1) },
	[Enum.NormalId.Bottom] = { Right = Vector3.new(1, 0, 0), Up = Vector3.new(0, 0, 1) },
}
AtlasLayout.BLOCK_AXES = BLOCK_AXES

local function absDot(a: Vector3, b: Vector3): number
	return math.abs(a.X * b.X + a.Y * b.Y + a.Z * b.Z)
end

--[[
	Image axes of a Texture on `face` of `part`, in world space. Supports block Parts and WedgeParts (Top = slope,
	Back, Bottom, and the Left/Right triangles over their bounding rectangle). Returns nil for a wedge's Front
	(it has none) and unsupported shapes.
]]
function AtlasLayout.textureAxes(part: BasePart, face: Enum.NormalId): TextureAxes?
	local size = part.Size
	local cf = part.CFrame
	if part:IsA("WedgePart") then
		if face == Enum.NormalId.Top then
			local slope = Vector3.new(0, size.Y, size.Z)
			local up = slope.Unit
			local right = cf:VectorToWorldSpace(Vector3.new(-1, 0, 0))
			local upWorld = cf:VectorToWorldSpace(up)
			return {
				Right = right,
				Up = upWorld,
				Normal = right:Cross(upWorld),
				Width = size.X,
				Height = slope.Magnitude,
				Center = cf.Position,
			}
		elseif face == Enum.NormalId.Front then
			return nil -- the slope replaces a wedge's front face
		end
	elseif part:IsA("Part") then
		if (part :: Part).Shape ~= Enum.PartType.Block then
			return nil
		end
	else
		return nil
	end
	local axes = BLOCK_AXES[face]
	local normalLocal = Vector3.fromNormalId(face)
	local right = cf:VectorToWorldSpace(axes.Right)
	local up = cf:VectorToWorldSpace(axes.Up)
	return {
		Right = right,
		Up = up,
		Normal = right:Cross(up),
		Width = absDot(axes.Right, size),
		Height = absDot(axes.Up, size),
		Center = cf:PointToWorldSpace(normalLocal * (absDot(normalLocal, size) / 2)),
	}
end

local function snapUnit(value: number): number?
	local rounded = math.floor(value + 0.5)
	if math.abs(value - rounded) > 0.02 then
		return nil
	end
	return rounded
end

--[[
	Affine map from face space (u, v studs; frame RightVector = +U, UpVector = +V) to page texels for a face
	placed at `placement`. Returns nil (with a reason) when the face frame is not aligned with the part's face
	axes or the sizes disagree.
]]
function AtlasLayout.faceTransform(
	frame: CFrame,
	sizeU: number,
	sizeV: number,
	axes: TextureAxes,
	placement: Placement,
	padding: number
): (FaceTransform?, string?)
	local U, V = frame.RightVector, frame.UpVector
	local a = snapUnit(U:Dot(axes.Right))
	local b = snapUnit(V:Dot(axes.Right))
	local c = snapUnit(U:Dot(axes.Up))
	local e = snapUnit(V:Dot(axes.Up))
	if a == nil or b == nil or c == nil or e == nil then
		return nil, "face frame is not aligned with the part's face axes"
	end
	if a * a + c * c ~= 1 or b * b + e * e ~= 1 then
		return nil, "face frame axes do not lie in the face plane"
	end
	local expectedWidth = math.abs(a) * sizeU + math.abs(b) * sizeV
	local expectedHeight = math.abs(c) * sizeU + math.abs(e) * sizeV
	if math.abs(expectedWidth - axes.Width) > 0.02 or math.abs(expectedHeight - axes.Height) > 0.02 then
		return nil, "face size does not match the part face"
	end
	local d = placement.Density
	local s0 = axes.Width / 2 - (a * sizeU + b * sizeV) / 2
	local t0 = axes.Height / 2 + (c * sizeU + e * sizeV) / 2
	local X0 = placement.X + padding + d * s0
	local Y0 = placement.Y + padding + d * t0
	local Xu, Xv, Yu, Yv = d * a, d * b, -d * c, -d * e
	local det = Xu * Yv - Xv * Yu
	return {
		X0 = X0,
		Xu = Xu,
		Xv = Xv,
		Y0 = Y0,
		Yu = Yu,
		Yv = Yv,
		IUx = Yv / det,
		IUy = -Xv / det,
		IVx = -Yu / det,
		IVy = Xu / det,
		Lxu = a,
		Lxv = b,
		Lyu = -c,
		Lyv = -e,
		Density = d,
	},
		nil
end

-- Texture tiling properties that show `placement` of a page of size pageWidth x pageHeight on its face.
function AtlasLayout.textureTiling(
	placement: Placement,
	pageWidth: number,
	pageHeight: number,
	padding: number
): (number, number, number, number)
	local d = placement.Density
	return pageWidth / d, pageHeight / d, (placement.X + padding) / d, (placement.Y + padding) / d
end

local function tryPack(
	faces: { FaceInput },
	scale: number,
	options: PackOptions
): (boolean, { [number]: Placement }, { number }, { PageSpec })
	local pad = options.Padding
	local maxSize = options.PageMaxSize
	local interior = maxSize - 2 * pad
	type Rect = { Id: number, W: number, H: number, D: number }
	local rects: { Rect } = {}
	local unplaced: { number } = {}
	for _, face in faces do
		local density = face.Density * scale
		local longest = math.max(face.TexWidth, face.TexHeight)
		if longest * density > interior then
			density = interior / longest
		end
		if density < options.MinDensity then
			table.insert(unplaced, face.Id)
			continue
		end
		table.insert(rects, {
			Id = face.Id,
			W = math.ceil(face.TexWidth * density) + 2 * pad,
			H = math.ceil(face.TexHeight * density) + 2 * pad,
			D = density,
		})
	end
	table.sort(rects, function(p: Rect, q: Rect)
		if p.H ~= q.H then
			return p.H > q.H
		end
		if p.W ~= q.W then
			return p.W > q.W
		end
		return p.Id < q.Id
	end)

	local placements: { [number]: Placement } = {}
	local pages: { PageSpec } = {}
	local page, x, y, rowHeight, usedWidth = 1, 0, 0, 0, 0
	for _, rect in rects do
		if x + rect.W > maxSize then
			x = 0
			y += rowHeight
			rowHeight = 0
		end
		if y + rect.H > maxSize then
			pages[page] = { Width = usedWidth, Height = y }
			page += 1
			if page > options.MaxPages then
				return false, placements, unplaced, pages
			end
			x, y, rowHeight, usedWidth = 0, 0, 0, 0
		end
		placements[rect.Id] = { Id = rect.Id, Page = page, X = x, Y = y, Width = rect.W, Height = rect.H, Density = rect.D }
		x += rect.W
		rowHeight = math.max(rowHeight, rect.H)
		usedWidth = math.max(usedWidth, x)
	end
	if #rects > 0 then
		pages[page] = { Width = usedWidth, Height = y + rowHeight }
	end
	-- Round page sizes up to a multiple of 4 texels (never above the limit).
	for _, spec in pages do
		spec.Width = math.min(maxSize, math.max(4, math.ceil(spec.Width / 4) * 4))
		spec.Height = math.min(maxSize, math.max(4, math.ceil(spec.Height / 4) * 4))
	end
	return true, placements, unplaced, pages
end

--[[
	Shelf-packs `faces` into at most options.MaxPages pages of up to PageMaxSize^2 texels. Starts at the faces'
	own densities and shrinks all of them by options.Shrink per failed attempt. Returns nil if nothing fits.
]]
function AtlasLayout.pack(faces: { FaceInput }, options: PackOptions): PackResult?
	local scale = 1
	for _ = 1, options.MaxAttempts do
		local ok, placements, unplaced, pages = tryPack(faces, scale, options)
		if ok then
			local texels = 0
			for _, spec in pages do
				texels += spec.Width * spec.Height
			end
			return { Placements = placements, Unplaced = unplaced, Pages = pages, Scale = scale, Texels = texels }
		end
		scale *= options.Shrink
	end
	return nil
end

return AtlasLayout
