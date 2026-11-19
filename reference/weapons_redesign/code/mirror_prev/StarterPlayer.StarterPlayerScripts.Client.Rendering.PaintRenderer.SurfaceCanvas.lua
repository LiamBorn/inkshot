--!strict
--[[
	SurfaceCanvas — the EditableImage pages that hold every face's paint, plus their CPU mirrors.

	Per page: one EditableImage (<= 1024 x 1024), an RGBA mirror buffer (what the image shows; compositing
	happens here) and a stamp buffer (u8 per texel: which fresh splat last wrote it, 0 = dry). Composited
	regions are recorded as dirty rects and uploaded with WritePixelsBuffer in Flush, under a texel budget.

	Compositing rules (INKWAVE atlas semantics, straight alpha):
	  * colour "over": the newest splat wins where it covers (newest ink on top at seams),
	  * alpha MAX: coverage is the union of all splats,
	  * halo (contact shadow) texels only land on bare surface (alpha below the halo's),
	  * owner 0 erases (alpha is reduced).
	Drying multiplies the RGB of texels still tagged with a splat's stamp byte by DryFactor, once.

	Faces show their page through one Texture each (StudsPerTile = page size / density, OffsetStuds = rect
	origin), created lazily the first time the face receives paint. Nothing is created per splat.

	Owner: Chat 05 (private helper of PaintRenderer).
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaintVisualConfig = require(ReplicatedStorage.Shared.Config.PaintVisualConfig)
local AtlasLayout = require(script.Parent.AtlasLayout)

local ALPHA_SHIFT = 1048576
local INDEX_MASK = 0xFFFFF
local HALO_BIT = 0x10000000

local readu8 = buffer.readu8
local writeu8 = buffer.writeu8
local readu32 = buffer.readu32
local writeu32 = buffer.writeu32
local band = bit32.band
local extract = bit32.extract
local btest = bit32.btest
local floor = math.floor

export type Page = {
	Index: number,
	Width: number,
	Height: number,
	Image: EditableImage?,
	Content: Content?,
	Mirror: buffer,
	Stamps: buffer,
	Dirty: { { number } }, -- { x0, y0, x1, y1 } inclusive-exclusive
}

export type InkColor = {
	R: number, -- 0..255 (fresh colour)
	G: number,
	B: number,
	HaloR: number,
	HaloG: number,
	HaloB: number,
}

export type SurfaceCanvas = {
	Pages: { Page },
	UsesImages: boolean,
	TexelsFlushed: number,
	FlushCalls: number,
	Failed: string?, -- set when an upload failed (the images can no longer be written)
	CreateTexture: (self: SurfaceCanvas, key: number, part: BasePart, face: Enum.NormalId, placement: AtlasLayout.Placement, padding: number) -> Texture?,
	HasTexture: (self: SurfaceCanvas, key: number) -> boolean,
	TextureCount: (self: SurfaceCanvas) -> number,
	Composite: (self: SurfaceCanvas, pageIndex: number, entries: buffer, from: number, to: number, color: InkColor, stampByte: number, erase: boolean) -> (),
	Dry: (self: SurfaceCanvas, pageIndex: number, entries: buffer, from: number, to: number, stampByte: number, factor: number) -> number,
	MarkDirty: (self: SurfaceCanvas, pageIndex: number, x0: number, y0: number, x1: number, y1: number) -> (),
	Flush: (self: SurfaceCanvas, maxTexels: number, deadline: number?, perUpload: number?) -> number,
	HasDirty: (self: SurfaceCanvas) -> boolean,
	Clear: (self: SurfaceCanvas) -> (),
	DestroyTextures: (self: SurfaceCanvas) -> (),
	ImageBytes: (self: SurfaceCanvas) -> number,
	CpuBytes: (self: SurfaceCanvas) -> number,
	Destroy: (self: SurfaceCanvas) -> (),
	_textures: { [number]: Texture },
	_buffers: { [number]: buffer },
	_bufferCount: number,
}

local SurfaceCanvas = {}
SurfaceCanvas.__index = SurfaceCanvas

local PROBE = buffer.create(4) -- one transparent texel
-- Set once EditableImage writes were refused (a permission, not a transient budget): later layouts in this
-- session skip the attempt, so the engine logs its "not accessible" error once, not per map load.
local refusedReason: string? = nil

local function createImage(width: number, height: number): (EditableImage?, string?)
	if refusedReason then
		return nil, refusedReason
	end
	local ok, result = pcall(function()
		return (AssetService :: any):CreateEditableImage({ Size = Vector2.new(width, height) })
	end)
	if not ok then
		return nil, tostring(result)
	end
	if result == nil then
		return nil, "editable memory budget exhausted"
	end
	local image = result :: EditableImage
	-- Creating can succeed where writing is still refused (playtests and live servers of an experience without
	-- Game Settings > Security > "Allow Mesh / Image APIs"): probe one texel (page padding) before trusting it.
	local written, writeError = pcall(function()
		image:WritePixelsBuffer(Vector2.zero, Vector2.one, PROBE)
	end)
	if not written then
		image:Destroy()
		refusedReason = tostring(writeError)
		return nil, refusedReason
	end
	return image, nil
end

--[[
	Creates the pages. With useImages = false the canvas is CPU-only (unit tests). Returns nil and the number of
	pages that could be created when an EditableImage cannot be created (caller retries with fewer pages or
	falls back to decals).
]]
function SurfaceCanvas.new(specs: { AtlasLayout.PageSpec }, useImages: boolean): (SurfaceCanvas?, number, string?)
	local pages: { Page } = {}
	for index, spec in specs do
		local image: EditableImage? = nil
		local content: Content? = nil
		if useImages then
			local created, reason = createImage(spec.Width, spec.Height)
			if created == nil then
				for _, page in pages do
					if page.Image then
						page.Image:Destroy()
					end
				end
				return nil, index - 1, reason
			end
			image = created
			content = Content.fromObject(created)
		end
		table.insert(pages, {
			Index = index,
			Width = spec.Width,
			Height = spec.Height,
			Image = image,
			Content = content,
			Mirror = buffer.create(spec.Width * spec.Height * 4),
			Stamps = buffer.create(spec.Width * spec.Height),
			Dirty = {},
		})
	end
	local self = setmetatable({
		Pages = pages,
		UsesImages = useImages,
		TexelsFlushed = 0,
		FlushCalls = 0,
		Failed = nil,
		_textures = {},
		_buffers = {},
		_bufferCount = 0,
	}, SurfaceCanvas)
	return (self :: any) :: SurfaceCanvas, #pages, nil
end

-- Lazily creates the Texture that shows `placement` on `face` of `part`.
function SurfaceCanvas.CreateTexture(
	self: SurfaceCanvas,
	key: number,
	part: BasePart,
	face: Enum.NormalId,
	placement: AtlasLayout.Placement,
	padding: number
): Texture?
	local existing = self._textures[key]
	if existing and existing.Parent == part then
		return existing
	end
	local page = self.Pages[placement.Page]
	if page == nil or page.Content == nil or part.Parent == nil then
		return nil
	end
	local tileU, tileV, offsetU, offsetV = AtlasLayout.textureTiling(placement, page.Width, page.Height, padding)
	local texture = Instance.new("Texture")
	texture.Name = "InkPaint"
	texture.Face = face
	texture.StudsPerTileU = tileU
	texture.StudsPerTileV = tileV
	texture.OffsetStudsU = offsetU
	texture.OffsetStudsV = offsetV
	texture.ColorMapContent = page.Content :: Content
	texture.Parent = part
	self._textures[key] = texture
	return texture
end

function SurfaceCanvas.HasTexture(self: SurfaceCanvas, key: number): boolean
	local texture: Texture? = self._textures[key]
	return texture ~= nil and texture.Parent ~= nil
end

function SurfaceCanvas.TextureCount(self: SurfaceCanvas): number
	local count = 0
	for _, texture in self._textures do
		if texture.Parent ~= nil then
			count += 1
		end
	end
	return count
end

--[[
	Composites entries [from, to) of a sorted entry buffer (see SplatGenerator) into page `pageIndex`.
	The caller marks the dirty rect.
]]
function SurfaceCanvas.Composite(
	self: SurfaceCanvas,
	pageIndex: number,
	entries: buffer,
	from: number,
	to: number,
	color: InkColor,
	stampByte: number,
	erase: boolean
)
	local page = self.Pages[pageIndex]
	local mirror, stamps = page.Mirror, page.Stamps
	local r, g, b = color.R, color.G, color.B
	local rgb = r + g * 256 + b * 65536
	local full = rgb + 255 * 16777216
	local haloRgb = color.HaloR + color.HaloG * 256 + color.HaloB * 65536
	for i = from, to - 1 do
		local value = readu32(entries, i * 4)
		local index = band(value, INDEX_MASK)
		local alpha = extract(value, 20, 8)
		local offset = index * 4
		if btest(value, HALO_BIT) then
			if erase then
				continue
			end
			local oldAlpha = readu8(mirror, offset + 3)
			if oldAlpha < alpha then
				writeu32(mirror, offset, haloRgb + alpha * 16777216)
			end
		elseif erase then
			local oldAlpha = readu8(mirror, offset + 3)
			if oldAlpha > 0 then
				writeu8(mirror, offset + 3, floor(oldAlpha * (255 - alpha) / 255))
			end
		elseif alpha >= 255 then
			writeu32(mirror, offset, full)
			writeu8(stamps, index, stampByte)
		else
			local oldAlpha = readu8(mirror, offset + 3)
			if oldAlpha == 0 then
				writeu32(mirror, offset, rgb + alpha * 16777216)
			else
				-- straight-alpha "over" for colour, MAX for coverage
				local a = alpha / 255
				local w = a / (a + (oldAlpha / 255) * (1 - a))
				local r0 = readu8(mirror, offset)
				local g0 = readu8(mirror, offset + 1)
				local b0 = readu8(mirror, offset + 2)
				writeu8(mirror, offset, floor(r0 + (r - r0) * w + 0.5))
				writeu8(mirror, offset + 1, floor(g0 + (g - g0) * w + 0.5))
				writeu8(mirror, offset + 2, floor(b0 + (b - b0) * w + 0.5))
				if alpha > oldAlpha then
					writeu8(mirror, offset + 3, alpha)
				end
			end
			writeu8(stamps, index, stampByte)
		end
	end
end

--[[
	Dries the texels of entries [from, to) that are still tagged with `stampByte`: RGB x factor, tag cleared.
	Returns how many texels changed.
]]
function SurfaceCanvas.Dry(
	self: SurfaceCanvas,
	pageIndex: number,
	entries: buffer,
	from: number,
	to: number,
	stampByte: number,
	factor: number
): number
	local page = self.Pages[pageIndex]
	local mirror, stamps = page.Mirror, page.Stamps
	local changed = 0
	for i = from, to - 1 do
		local value = readu32(entries, i * 4)
		if btest(value, HALO_BIT) then
			continue
		end
		local index = band(value, INDEX_MASK)
		if readu8(stamps, index) ~= stampByte then
			continue
		end
		writeu8(stamps, index, 0)
		local offset = index * 4
		writeu8(mirror, offset, floor(readu8(mirror, offset) * factor + 0.5))
		writeu8(mirror, offset + 1, floor(readu8(mirror, offset + 1) * factor + 0.5))
		writeu8(mirror, offset + 2, floor(readu8(mirror, offset + 2) * factor + 0.5))
		changed += 1
	end
	return changed
end

local function overlapsOrTouches(a: { number }, x0: number, y0: number, x1: number, y1: number, margin: number): boolean
	return x0 <= a[3] + margin and a[1] <= x1 + margin and y0 <= a[4] + margin and a[2] <= y1 + margin
end

-- Records [x0, x1) x [y0, y1) of a page as needing upload. Nearby rects merge; too many collapse into one.
function SurfaceCanvas.MarkDirty(self: SurfaceCanvas, pageIndex: number, x0: number, y0: number, x1: number, y1: number)
	local page = self.Pages[pageIndex]
	if page == nil then
		return
	end
	x0 = math.max(0, x0)
	y0 = math.max(0, y0)
	x1 = math.min(page.Width, x1)
	y1 = math.min(page.Height, y1)
	if x1 <= x0 or y1 <= y0 then
		return
	end
	local dirty = page.Dirty
	for _, rect in dirty do
		if overlapsOrTouches(rect, x0, y0, x1, y1, 8) then
			local ux0, uy0 = math.min(rect[1], x0), math.min(rect[2], y0)
			local ux1, uy1 = math.max(rect[3], x1), math.max(rect[4], y1)
			local unionArea = (ux1 - ux0) * (uy1 - uy0)
			local sumArea = (rect[3] - rect[1]) * (rect[4] - rect[2]) + (x1 - x0) * (y1 - y0)
			if unionArea <= sumArea * 1.5 + 256 then
				rect[1], rect[2], rect[3], rect[4] = ux0, uy0, ux1, uy1
				return
			end
		end
	end
	table.insert(dirty, { x0, y0, x1, y1 })
	if #dirty > PaintVisualConfig.Flush.MaxRectsPerPage then
		-- merge the pair whose union adds the least area
		local bestA, bestB, bestCost = 1, 2, math.huge
		for a = 1, #dirty - 1 do
			local ra = dirty[a]
			local areaA = (ra[3] - ra[1]) * (ra[4] - ra[2])
			for b = a + 1, #dirty do
				local rb = dirty[b]
				local union = (math.max(ra[3], rb[3]) - math.min(ra[1], rb[1])) * (math.max(ra[4], rb[4]) - math.min(ra[2], rb[2]))
				local cost = union - areaA - (rb[3] - rb[1]) * (rb[4] - rb[2])
				if cost < bestCost then
					bestA, bestB, bestCost = a, b, cost
				end
			end
		end
		local ra, rb = dirty[bestA], dirty[bestB]
		ra[1], ra[2] = math.min(ra[1], rb[1]), math.min(ra[2], rb[2])
		ra[3], ra[4] = math.max(ra[3], rb[3]), math.max(ra[4], rb[4])
		table.remove(dirty, bestB)
	end
end

function SurfaceCanvas.HasDirty(self: SurfaceCanvas): boolean
	for _, page in self.Pages do
		if #page.Dirty > 0 then
			return true
		end
	end
	return false
end

--[[
	Uploads dirty rects with WritePixelsBuffer, at most ~maxTexels in all and ~perUpload per call (a rect that does
	not fit is split by rows and the rest stays dirty) and, when a deadline is given, stopping once it has passed
	(after at least one upload, so changes always reach the screen). CPU-only canvases just clear their dirty
	lists. Returns texels uploaded.
]]
function SurfaceCanvas.Flush(self: SurfaceCanvas, maxTexels: number, deadline: number?, perUpload: number?): number
	local uploaded = 0
	local chunk = perUpload or maxTexels
	for _, page in self.Pages do
		local dirty = page.Dirty
		while #dirty > 0 and uploaded < maxTexels do
			if deadline and uploaded > 0 and os.clock() >= deadline then
				break
			end
			local rect = dirty[#dirty]
			local x0, y0, x1, y1 = rect[1], rect[2], rect[3], rect[4]
			local width = x1 - x0
			local rows = y1 - y0
			local allowedRows = math.max(1, math.floor(math.min(maxTexels - uploaded, chunk) / width))
			if allowedRows < rows then
				rect[2] = y0 + allowedRows
				rows = allowedRows
			else
				table.remove(dirty)
			end
			local image = page.Image
			if image then
				-- WritePixelsBuffer needs a buffer of exactly width * rows * 4 bytes. Round the upload up to
				-- multiples of 16 x 8 texels (still inside the page; extra texels are current data) so sizes
				-- repeat and the scratch buffers can be reused instead of allocated per upload.
				local quantW = math.min(page.Width, math.ceil(width / 16) * 16)
				local quantH = math.min(page.Height, math.ceil(rows / 8) * 8)
				x0 = math.max(0, math.min(x0, page.Width - quantW))
				y0 = math.max(0, math.min(y0, page.Height - quantH))
				width, rows = quantW, quantH
				local bytes = width * rows * 4
				local scratch = self._buffers[bytes]
				if scratch == nil then
					if self._bufferCount >= 48 then
						table.clear(self._buffers)
						self._bufferCount = 0
					end
					scratch = buffer.create(bytes)
					self._buffers[bytes] = scratch
					self._bufferCount += 1
				end
				local mirror = page.Mirror
				local rowBytes = width * 4
				if x0 == 0 and width == page.Width then
					buffer.copy(scratch, 0, mirror, y0 * page.Width * 4, bytes)
				else
					for row = 0, rows - 1 do
						buffer.copy(scratch, row * rowBytes, mirror, ((y0 + row) * page.Width + x0) * 4, rowBytes)
					end
				end
				local written, writeError =
					pcall(image.WritePixelsBuffer, image, Vector2.new(x0, y0), Vector2.new(width, rows), scratch)
				if not written then
					-- the images became unusable (permission, device memory): the renderer switches to decals
					self.Failed = tostring(writeError)
					refusedReason = self.Failed
					table.clear(dirty)
					return uploaded
				end
			end
			uploaded += width * rows
			self.FlushCalls += 1
		end
	end
	self.TexelsFlushed += uploaded
	return uploaded
end

-- Clears every texel (mirror + stamps) and marks whole pages dirty so the images get cleared too.
function SurfaceCanvas.Clear(self: SurfaceCanvas)
	for _, page in self.Pages do
		buffer.fill(page.Mirror, 0, 0)
		buffer.fill(page.Stamps, 0, 0)
		table.clear(page.Dirty)
		table.insert(page.Dirty, { 0, 0, page.Width, page.Height })
	end
end

function SurfaceCanvas.DestroyTextures(self: SurfaceCanvas)
	for _, texture in self._textures do
		texture:Destroy()
	end
	table.clear(self._textures)
end

function SurfaceCanvas.ImageBytes(self: SurfaceCanvas): number
	local bytes = 0
	for _, page in self.Pages do
		if page.Image then
			bytes += page.Width * page.Height * 4
		end
	end
	return bytes
end

function SurfaceCanvas.CpuBytes(self: SurfaceCanvas): number
	local bytes = 0
	for _, scratch in self._buffers do
		bytes += buffer.len(scratch)
	end
	for _, page in self.Pages do
		bytes += buffer.len(page.Mirror) + buffer.len(page.Stamps)
	end
	return bytes
end

function SurfaceCanvas.Destroy(self: SurfaceCanvas)
	self:DestroyTextures()
	for _, page in self.Pages do
		if page.Image then
			page.Image:Destroy()
			page.Image = nil
		end
		page.Content = nil
	end
	table.clear(self.Pages)
end

-- Decodes an entry (tests / debugging).
function SurfaceCanvas.decodeEntry(value: number): (number, number, boolean)
	return band(value, INDEX_MASK), extract(value, 20, 8), btest(value, HALO_BIT)
end

SurfaceCanvas.ALPHA_SHIFT = ALPHA_SHIFT

return SurfaceCanvas
