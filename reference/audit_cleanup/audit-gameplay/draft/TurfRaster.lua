--!strict
--[[
	TurfRaster — the top-down turf image of the tactical map and the corner minimap, rendered from
	the client's gameplay-paint replica (PaintController:GetGrid(), handoffs/04) and the map geometry
	(INKWAVE 53b9aa3 src/game/minimap.js; Reference/INKWAVE_Systems.md §8.1):

	  layout (once per map layout / viewer side, time-sliced over frames)
	    * geometry tops: every collidable map part whose top is not a registered paint surface
	      (walls, pads, props) is rasterised as a block top at its bounding-box height;
	    * floor cells: every upward-facing PaintSurface (floors, slopes) is sampled per pixel; the
	      highest surface wins, so a pixel remembers the owner-buffer index of the cell it shows;
	    * base colour: the part colour blended toward paper, height tint 0.9 + clamp(0.035 h_m,
	      -0.14, 0.16), a dark rim where the surface drops (the map outline), a faint 20-stud grid
	      (image views only); no geometry = translucent "sea".
	  ink (when the grid version changed, at most every InkRefreshInterval, spread over
	    InkRefreshBands frames): owner 0 shows the base, other owners their PaintOwners colour with
	    the same shade.

	Output: one RGBA pixel buffer (1 px per stud by default) shown by every view:
	  * "EditableImage": an EditableImage per view (AssetService:CreateEditableImage), exact pixels;
	  * "Runs": when EditableImage is not accessible (the experience's Security setting), each view
	    is a pooled set of Frames, one per horizontal run of equal colour on a coarse sampling grid
	    (2-3 studs); only changed runs are touched. (audit 2026-11-12) This place's playtests log the
	    "EditableImage" mode on both maps (MapController's mode line at each match start), so Runs is
	    the fallback only; a phone has not been checked.
	Views can be paused (SetViewActive) so a hidden big map costs nothing. Visual only: nothing here
	decides gameplay.
	Owner: Chat 13 (private helper of MapController).
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapProjection = require(script.Parent.MapProjection)

type Projection = MapProjection.Projection

local MAP = PlayerConfig.SuperJump.Map

local LEVELS = 32 -- shade levels in the ink colour table
local SHADE_MIN = 0.4
local SHADE_MAX = 1.12
local EMPTY_HEIGHT = -1e9
local RIM_DROP = 1.5 -- studs: a neighbour this much lower (or empty) makes a rim pixel
local RIM_SHADE = 0.62
local GRID_STEP = 20 -- studs between faint grid lines
local GRID_SHADE = 0.93
local PAPER = Color3.fromRGB(240, 236, 226)
local PAPER_BLEND = 0.55
local VOID_R, VOID_G, VOID_B, VOID_A = 22, 28, 46, 150
local SLICE_SECONDS = 0.003 -- layout build work per frame
local MAX_RUN_COLUMNS = 90 -- run views sample at most this many columns ...
local MAX_RUN_ROWS = 130 -- ... and rows
local MAX_RUNS = 3000 -- per view

export type Mode = "EditableImage" | "Runs" | "None"

export type GridLike = {
	GetSurfaces: (self: any) -> { any },
	GetOwnersBuffer: (self: any) -> buffer,
	GetTotalCells: (self: any) -> number,
	GetPartSurfaces: (self: any, part: BasePart) -> { number }?,
	GetSurfaceCellCounts: (self: any, surfaceId: number) -> (number, number, number),
	GetCellState: (self: any, surfaceId: number, i: number, j: number) -> (number, boolean, boolean),
}

export type Stats = {
	Mode: Mode,
	Width: number,
	Height: number,
	Built: boolean,
	FloorPixels: number,
	GeometryPixels: number,
	Refreshes: number,
	PaintedPixels: number,
	BuildMs: number,
	Runs: { [string]: number }, -- run count per run view
	RunStep: number, -- pixels per run-grid sample
}

type RunCache = { Color: number, Column: number, Row: number, Length: number }

type View = {
	Name: string,
	Root: GuiObject,
	Image: EditableImage?,
	Pool: { Frame },
	Cache: { RunCache },
	Used: number,
	Active: boolean,
	Dirty: boolean,
}

export type Raster = {
	Projection: Projection,
	Mode: Mode,
	Stats: Stats,
	Step: (self: Raster) -> (),
	RequestRefresh: (self: Raster) -> (),
	InvalidateColors: (self: Raster) -> (),
	IsBuilt: (self: Raster) -> boolean,
	CreateView: (self: Raster, name: string) -> GuiObject,
	SetViewActive: (self: Raster, name: string, active: boolean) -> (),
	GetPixel: (self: Raster, px: number, py: number) -> number, -- packed RGBA (tests / debugging)
	GetCellIndex: (self: Raster, px: number, py: number) -> number, -- -1 = no floor cell
	Destroy: (self: Raster) -> (),
}

export type Options = {
	Grid: GridLike,
	Projection: Projection,
	GeometryParts: { BasePart },
	OwnerColor: (ownerId: number) -> Color3?,
	UseEditableImage: boolean?, -- default true; false forces run views (specs, tests)
}

local TurfRaster = {}

--[[
	EditableImage availability, probed once per session: CreateEditableImage can succeed while every
	write fails ("EditableImage is not accessible", the experience's Security setting), so the probe
	also writes one pixel. nil = not probed yet.
]]
local editableAvailable: boolean? = nil

local function createEditableImage(width: number, height: number): EditableImage?
	if editableAvailable == false then
		return nil
	end
	local ok, created = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(width, height) })
	end)
	if not ok or created == nil then
		editableAvailable = false
		return nil
	end
	local image = created :: EditableImage
	if editableAvailable == nil then
		local writable = pcall(function()
			image:WritePixelsBuffer(Vector2.zero, Vector2.one, buffer.create(4))
		end)
		if not writable then
			editableAvailable = false
			image:Destroy()
			return nil
		end
		editableAvailable = true
	end
	return image
end

local function pack(r: number, g: number, b: number, a: number): number
	return r + g * 256 + b * 65536 + a * 16777216
end

local function clampByte(x: number): number
	if x <= 0 then
		return 0
	elseif x >= 255 then
		return 255
	end
	return math.floor(x + 0.5)
end

local function shadeColor(color: Color3, shade: number): number
	return pack(clampByte(color.R * 255 * shade), clampByte(color.G * 255 * shade), clampByte(color.B * 255 * shade), 255)
end

local function levelOf(shade: number): number
	local t = (shade - SHADE_MIN) / (SHADE_MAX - SHADE_MIN)
	return math.clamp(math.floor(t * (LEVELS - 1) + 0.5), 0, LEVELS - 1)
end

local function shadeOfLevel(level: number): number
	return SHADE_MIN + (SHADE_MAX - SHADE_MIN) * level / (LEVELS - 1)
end

-- (Color3, alpha 0..255) of a packed RGBA value.
function TurfRaster.unpack(value: number): (Color3, number)
	local r = value % 256
	local g = math.floor(value / 256) % 256
	local b = math.floor(value / 65536) % 256
	local a = math.floor(value / 16777216) % 256
	return Color3.fromRGB(r, g, b), a
end

TurfRaster.pack = pack

-- Height of the top of a part's bounding box.
local function partTop(part: BasePart): number
	local cf, size = part.CFrame, part.Size
	local halfY = math.abs(cf.RightVector.Y) * size.X / 2 + math.abs(cf.UpVector.Y) * size.Y / 2 + math.abs(cf.LookVector.Y) * size.Z / 2
	return cf.Position.Y + halfY
end

function TurfRaster.new(options: Options): Raster
	local grid = options.Grid
	local projection = options.Projection
	local width, height = projection.Width, projection.Height
	local count = width * height
	local pps = projection.PixelsPerStud

	local function createImage(): EditableImage?
		return createEditableImage(width, height)
	end
	-- The first image is kept for the first view.
	local probe: EditableImage? = if options.UseEditableImage ~= false then createImage() else nil
	local mode: Mode = if probe ~= nil then "EditableImage" else "Runs"
	local runStep = math.max(1, math.ceil(math.max(width / MAX_RUN_COLUMNS, height / MAX_RUN_ROWS)))
	local runColumns, runRows = math.ceil(width / runStep), math.ceil(height / runStep)

	local cellIndex = buffer.create(count * 4) -- i32 owner-buffer index, -1 = none
	local levels = buffer.create(count) -- u8 shade level
	local base = buffer.create(count * 4) -- u32 packed base colour
	local pixels = buffer.create(count * 4) -- u32 packed output (RGBA bytes, little endian)
	buffer.fill(cellIndex, 0, 255) -- -1 as i32
	local voidColor = pack(VOID_R, VOID_G, VOID_B, VOID_A)
	for p = 0, count - 1 do
		buffer.writeu32(base, p * 4, voidColor)
		buffer.writeu32(pixels, p * 4, voidColor)
	end

	local stats: Stats = {
		Mode = mode,
		Width = width,
		Height = height,
		Built = false,
		FloorPixels = 0,
		GeometryPixels = 0,
		Refreshes = 0,
		PaintedPixels = 0,
		BuildMs = 0,
		Runs = {},
		RunStep = runStep,
	}

	local views: { View } = {}
	local built = false
	local destroyed = false
	local deadline = 0
	local job: thread? = nil
	local refreshPending = false
	local refreshBand = 0 -- 0 = idle; 1..bands = next band
	local lastRefresh = -math.huge
	local paintedAccumulator = 0
	local inkTable: { [number]: number } = {} -- owner * LEVELS + level -> packed colour
	local inkKnown: { [number]: boolean } = {}

	-- Colours of one owner at every shade level (cached until InvalidateColors).
	local function inkFor(owner: number, level: number): number?
		if not inkKnown[owner] then
			inkKnown[owner] = true
			local color = options.OwnerColor(owner)
			if color ~= nil then
				for l = 0, LEVELS - 1 do
					inkTable[owner * LEVELS + l] = shadeColor(color, shadeOfLevel(l))
				end
			end
		end
		return inkTable[owner * LEVELS + level]
	end

	------------------------------------------------------------------------------------------
	-- Views
	------------------------------------------------------------------------------------------

	local function setRun(view: View, slot: number, column: number, row: number, length: number, color: number)
		local existing: Frame? = view.Pool[slot]
		local frame: Frame
		if existing ~= nil then
			frame = existing
		else
			local created = Instance.new("Frame")
			created.Name = "Run"
			created.BorderSizePixel = 0
			created.ZIndex = view.Root.ZIndex
			created.Parent = view.Root
			view.Pool[slot] = created
			view.Cache[slot] = { Color = -1, Column = -1, Row = -1, Length = -1 }
			frame = created
		end
		local cache = view.Cache[slot]
		if cache.Column ~= column or cache.Row ~= row or cache.Length ~= length then
			cache.Column, cache.Row, cache.Length = column, row, length
			frame.Position = UDim2.fromScale(column / runColumns, row / runRows)
			frame.Size = UDim2.new(length / runColumns, 1, 1 / runRows, 1)
		end
		if cache.Color ~= color then
			cache.Color = color
			local rgb, alpha = TurfRaster.unpack(color)
			frame.BackgroundColor3 = rgb
			frame.BackgroundTransparency = 1 - alpha / 255
		end
		if not frame.Visible then
			frame.Visible = true
		end
	end

	local function drawRuns(view: View)
		local used = 0
		for row = 0, runRows - 1 do
			local py = math.min(height - 1, row * runStep + runStep // 2)
			local rowBase = py * width
			local column = 0
			while column < runColumns do
				local px = math.min(width - 1, column * runStep + runStep // 2)
				local color = buffer.readu32(pixels, (rowBase + px) * 4)
				local next = column + 1
				while next < runColumns do
					local qx = math.min(width - 1, next * runStep + runStep // 2)
					if buffer.readu32(pixels, (rowBase + qx) * 4) ~= color then
						break
					end
					next += 1
				end
				if used < MAX_RUNS then
					used += 1
					setRun(view, used, column, row, next - column, color)
				end
				column = next
			end
		end
		for slot = used + 1, view.Used do
			local frame: Frame? = view.Pool[slot]
			if frame ~= nil and frame.Visible then
				frame.Visible = false
			end
		end
		view.Used = used
		stats.Runs[view.Name] = used
	end

	local function drawView(view: View)
		view.Dirty = false
		local target = view.Image
		if target ~= nil then
			local ok, err = pcall(function()
				target:WritePixelsBuffer(Vector2.zero, Vector2.new(width, height), pixels)
			end)
			if not ok then
				warn("[MapController] TurfRaster write failed: " .. tostring(err))
			end
			return
		end
		drawRuns(view)
	end

	local function flush()
		for _, view in views do
			if view.Active then
				drawView(view)
			else
				view.Dirty = true
			end
		end
	end

	------------------------------------------------------------------------------------------
	-- Layout
	------------------------------------------------------------------------------------------

	local function yieldIfDue()
		if os.clock() > deadline then
			coroutine.yield()
		end
	end

	-- Pass 1: block tops of collidable parts whose top is not a registered floor/slope surface.
	local function rasterGeometry(heights: buffer, colors: buffer)
		local surfaces = grid:GetSurfaces()
		for _, part in options.GeometryParts do
			if part.Parent == nil or not part.CanCollide then
				continue
			end
			local surfaceIds = grid:GetPartSurfaces(part)
			local hasTop = false
			if surfaceIds ~= nil then
				for _, id in surfaceIds do
					local surface = surfaces[id]
					if surface ~= nil and surface.Normal.Y > 0.5 then
						hasTop = true
						break
					end
				end
			end
			if hasTop then
				continue
			end
			local cf, size = part.CFrame, part.Size
			local top = partTop(part)
			local color = shadeColor(part.Color, 1)
			local minPx, minPy, maxPx, maxPy = math.huge, math.huge, -math.huge, -math.huge
			for _, sx in { -0.5, 0.5 } do
				for _, sz in { -0.5, 0.5 } do
					for _, sy in { -0.5, 0.5 } do
						local corner = cf:PointToWorldSpace(Vector3.new(size.X * sx, size.Y * sy, size.Z * sz))
						local px, py = MapProjection.worldToPixel(projection, corner)
						minPx, maxPx = math.min(minPx, px), math.max(maxPx, px)
						minPy, maxPy = math.min(minPy, py), math.max(maxPy, py)
					end
				end
			end
			local x0, x1 = math.max(0, math.floor(minPx)), math.min(width - 1, math.ceil(maxPx) - 1)
			local y0, y1 = math.max(0, math.floor(minPy)), math.min(height - 1, math.ceil(maxPy) - 1)
			local hx, hz = size.X / 2, size.Z / 2
			local cy = cf.Position.Y
			for py = y0, y1 do
				for px = x0, x1 do
					local wx, wz = MapProjection.pixelToWorld(projection, px + 0.5, py + 0.5)
					local localPoint = cf:PointToObjectSpace(Vector3.new(wx, cy, wz))
					if math.abs(localPoint.X) <= hx and math.abs(localPoint.Z) <= hz then
						local p = py * width + px
						if top > buffer.readf32(heights, p * 4) then
							buffer.writef32(heights, p * 4, top)
							buffer.writei32(cellIndex, p * 4, -1)
							buffer.writeu32(colors, p * 4, color)
						end
					end
				end
			end
			yieldIfDue()
		end
	end

	-- Pass 2: floor and slope cells (the highest surface at a pixel wins; ties go to cells).
	local function rasterSurfaces(heights: buffer, colors: buffer)
		local surfaces = grid:GetSurfaces()
		local cellBase = 0
		local bases: { number } = table.create(#surfaces)
		for id, surface in surfaces do
			bases[id] = cellBase
			cellBase += surface.CellsU * surface.CellsV
		end
		for id, surface in surfaces do
			if surface.Normal.Y <= 0.5 then
				continue
			end
			local frame: CFrame = surface.Frame
			local origin, u, v = frame.Position, frame.RightVector, frame.UpVector
			local det = u.X * v.Z - v.X * u.Z
			if math.abs(det) < 1e-6 then
				continue
			end
			local sizeU, sizeV = surface.SizeU, surface.SizeV
			local cellsU, cellsV = surface.CellsU, surface.CellsV
			local du, dv = sizeU / cellsU, sizeV / cellsV
			local _, _, voids = grid:GetSurfaceCellCounts(id)
			local color = shadeColor(surface.Part.Color, 1)
			local minPx, minPy, maxPx, maxPy = math.huge, math.huge, -math.huge, -math.huge
			for _, cu in { 0, sizeU } do
				for _, cv in { 0, sizeV } do
					local px, py = MapProjection.worldToPixel(projection, origin + u * cu + v * cv)
					minPx, maxPx = math.min(minPx, px), math.max(maxPx, px)
					minPy, maxPy = math.min(minPy, py), math.max(maxPy, py)
				end
			end
			local x0, x1 = math.max(0, math.floor(minPx)), math.min(width - 1, math.ceil(maxPx) - 1)
			local y0, y1 = math.max(0, math.floor(minPy)), math.min(height - 1, math.ceil(maxPy) - 1)
			local surfaceBase = bases[id]
			for py = y0, y1 do
				for px = x0, x1 do
					local wx, wz = MapProjection.pixelToWorld(projection, px + 0.5, py + 0.5)
					local ax, az = wx - origin.X, wz - origin.Z
					local su = (ax * v.Z - v.X * az) / det
					local sv = (u.X * az - ax * u.Z) / det
					if su >= 0 and su < sizeU and sv >= 0 and sv < sizeV then
						local i = math.min(cellsU - 1, math.floor(su / du))
						local j = math.min(cellsV - 1, math.floor(sv / dv))
						local skip = false
						if voids > 0 then
							local _, _, void = grid:GetCellState(id, i, j)
							skip = void
						end
						if not skip then
							local y = origin.Y + u.Y * su + v.Y * sv
							local p = py * width + px
							if y >= buffer.readf32(heights, p * 4) - 0.05 then
								buffer.writef32(heights, p * 4, y)
								buffer.writei32(cellIndex, p * 4, surfaceBase + j * cellsU + i)
								buffer.writeu32(colors, p * 4, color)
							end
						end
					end
				end
				yieldIfDue()
			end
		end
	end

	-- Pass 3: base colours and shade levels (height tint, rims, grid).
	local function shade(heights: buffer, colors: buffer)
		local reference = math.huge
		for p = 0, count - 1 do
			if buffer.readi32(cellIndex, p * 4) >= 0 then
				reference = math.min(reference, buffer.readf32(heights, p * 4))
			end
		end
		if reference == math.huge then
			reference = 0
		end
		local gridWidth = 1 / pps
		local drawGrid = mode == "EditableImage"
		local floorPixels, geometryPixels = 0, 0
		for py = 0, height - 1 do
			for px = 0, width - 1 do
				local p = py * width + px
				local h = buffer.readf32(heights, p * 4)
				if h <= EMPTY_HEIGHT / 2 then
					continue
				end
				if buffer.readi32(cellIndex, p * 4) >= 0 then
					floorPixels += 1
				else
					geometryPixels += 1
				end
				local tint = 0.9 + math.clamp(0.035 * (h - reference) / 4, -0.14, 0.16)
				local rim = px == 0 or py == 0 or px == width - 1 or py == height - 1
				if not rim then
					for _, q in { p - 1, p + 1, p - width, p + width } do
						local hq = buffer.readf32(heights, q * 4)
						if hq <= EMPTY_HEIGHT / 2 or h - hq > RIM_DROP then
							rim = true
							break
						end
					end
				end
				if rim then
					tint *= RIM_SHADE
				end
				if drawGrid then
					local wx, wz = MapProjection.pixelToWorld(projection, px + 0.5, py + 0.5)
					if wx % GRID_STEP < gridWidth or wz % GRID_STEP < gridWidth then
						tint *= GRID_SHADE
					end
				end
				local partColor = TurfRaster.unpack(buffer.readu32(colors, p * 4))
				local color = shadeColor(partColor:Lerp(PAPER, PAPER_BLEND), tint)
				buffer.writeu8(levels, p, levelOf(tint))
				buffer.writeu32(base, p * 4, color)
				buffer.writeu32(pixels, p * 4, color)
			end
			yieldIfDue()
		end
		stats.FloorPixels = floorPixels
		stats.GeometryPixels = geometryPixels
	end

	local function buildLayout()
		local started = os.clock()
		local heights = buffer.create(count * 4)
		for p = 0, count - 1 do
			buffer.writef32(heights, p * 4, EMPTY_HEIGHT)
		end
		local colors = buffer.create(count * 4)
		rasterGeometry(heights, colors)
		rasterSurfaces(heights, colors)
		shade(heights, colors)
		stats.BuildMs = (os.clock() - started) * 1000
		built = true
		stats.Built = true
		refreshPending = true
		lastRefresh = -math.huge
	end

	-- One band of the ink refresh (rows [first, last)).
	local function refreshRows(first: number, last: number): number
		local owners = grid:GetOwnersBuffer()
		local total = grid:GetTotalCells()
		local painted = 0
		for p = first * width, last * width - 1 do
			local k = buffer.readi32(cellIndex, p * 4)
			local out: number
			if k < 0 or k >= total then
				out = buffer.readu32(base, p * 4)
			else
				local owner = buffer.readu8(owners, k)
				if owner == 0 then
					out = buffer.readu32(base, p * 4)
				else
					out = inkFor(owner, buffer.readu8(levels, p)) or buffer.readu32(base, p * 4)
					painted += 1
				end
			end
			buffer.writeu32(pixels, p * 4, out)
		end
		return painted
	end

	local raster: Raster
	raster = {
		Projection = projection,
		Mode = mode,
		Stats = stats,

		Step = function(_self: Raster)
			if destroyed then
				return
			end
			if not built then
				if job == nil then
					job = coroutine.create(buildLayout)
				end
				local thread = job :: thread
				deadline = os.clock() + SLICE_SECONDS
				local ok, err = coroutine.resume(thread)
				if not ok then
					warn("[MapController] TurfRaster layout failed: " .. tostring(err))
					built = true
					stats.Built = true
				end
				if not built then
					return
				end
				flush()
			end
			local now = os.clock()
			if refreshBand == 0 then
				if not refreshPending or now - lastRefresh < MAP.InkRefreshInterval then
					return
				end
				refreshPending = false
				lastRefresh = now
				refreshBand = 1
				paintedAccumulator = 0
			end
			local bands = math.max(1, MAP.InkRefreshBands)
			local band = refreshBand
			local rowsPerBand = math.ceil(height / bands)
			local first = (band - 1) * rowsPerBand
			local last = math.min(height, first + rowsPerBand)
			if first < last then
				paintedAccumulator += refreshRows(first, last)
			end
			if band >= bands then
				refreshBand = 0
				stats.Refreshes += 1
				stats.PaintedPixels = paintedAccumulator
				flush()
			else
				refreshBand = band + 1
			end
		end,

		RequestRefresh = function(_self: Raster)
			refreshPending = true
		end,

		InvalidateColors = function(_self: Raster)
			table.clear(inkTable)
			table.clear(inkKnown)
			refreshPending = true
		end,

		IsBuilt = function(_self: Raster): boolean
			return built
		end,

		CreateView = function(_self: Raster, name: string): GuiObject
			local root: GuiObject
			local image: EditableImage? = nil
			if mode == "EditableImage" then
				image = probe or createImage()
				probe = nil -- the probe image goes to the first view; later views get their own
			end
			if image ~= nil then
				local label = Instance.new("ImageLabel")
				label.Name = name
				label.BackgroundTransparency = 1
				label.Size = UDim2.fromScale(1, 1)
				label.ScaleType = Enum.ScaleType.Stretch
				label.ImageContent = Content.fromObject(image)
				root = label
			else
				local frame = Instance.new("Frame")
				frame.Name = name
				frame.BackgroundTransparency = 1
				frame.Size = UDim2.fromScale(1, 1)
				root = frame
			end
			local view: View = {
				Name = name,
				Root = root,
				Image = image,
				Pool = {},
				Cache = {},
				Used = 0,
				Active = true,
				Dirty = true,
			}
			table.insert(views, view)
			if built then
				drawView(view)
			end
			return root
		end,

		SetViewActive = function(_self: Raster, name: string, active: boolean)
			for _, view in views do
				if view.Name == name then
					view.Active = active
					if active and view.Dirty and built then
						drawView(view)
					end
				end
			end
		end,

		GetPixel = function(_self: Raster, px: number, py: number): number
			if px < 0 or py < 0 or px >= width or py >= height then
				return 0
			end
			return buffer.readu32(pixels, (py * width + px) * 4)
		end,

		GetCellIndex = function(_self: Raster, px: number, py: number): number
			if px < 0 or py < 0 or px >= width or py >= height then
				return -1
			end
			return buffer.readi32(cellIndex, (py * width + px) * 4)
		end,

		Destroy = function(_self: Raster)
			destroyed = true
			for _, view in views do
				view.Root:Destroy()
				local image = view.Image
				if image ~= nil then
					image:Destroy()
				end
			end
			table.clear(views)
			local leftover = probe
			probe = nil
			if leftover ~= nil then
				leftover:Destroy()
			end
		end,
	}
	return raster
end

-- Builds the layout and one full ink refresh synchronously (specs; never inside a frame budget).
function TurfRaster.buildNow(raster: Raster)
	local guard = 0
	while not raster:IsBuilt() and guard < 1000000 do
		raster:Step()
		guard += 1
	end
	raster:RequestRefresh()
	local bands = math.max(1, MAP.InkRefreshBands)
	local before = raster.Stats.Refreshes
	guard = 0
	while raster.Stats.Refreshes == before and guard < bands * 4 + 4 do
		raster:Step()
		guard += 1
	end
end

return TurfRaster
