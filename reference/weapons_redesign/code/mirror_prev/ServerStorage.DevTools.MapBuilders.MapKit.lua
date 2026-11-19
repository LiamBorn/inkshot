--!strict
--[[
	MapKit — the map-building kit behind every production map builder (DevTools only).

	Layouts are written like INKWAVE's stage data (53b9aa3 src/world/mapkit.js, MIT (c) 2026 Jayden
	Davis): pieces in METRES, Y up, Alpha (Team 1) at -Z, and a `half` list that is duplicated by a
	180-degree rotation about Y. MapKit converts to studs (WorldConfig.StudsPerMeter), creates
	anchored parts that follow Documentation/MAP_AUTHORING.md, and works out PaintFaces from the
	geometry (bottoms and fully buried faces are never registered, INKWAVE's _faceHidden rule).

		local B, R = MapKit.box, MapKit.ramp
		local model = MapKit.newMap("MyMap", { DisplayName = "My Map", SupportedModes = "*", MaxPlayers = 8, IsTestMap = false })
		MapKit.buildGeometry(model, { B("Floor", -20, 20, -1.2, 0, -40, 40, { Color = "#d8d2c4", Pattern = "deck" }) }, halfPieces)
		MapKit.addSpawnPad(model, 1, Vector3.new(0, 2.2, -36), Vector3.zAxis) ...
		MapKit.install(model)  -- replaces ServerStorage.Maps.MyMap only

	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions)
local MapGeometry = require(ReplicatedStorage.Shared.Maps.MapGeometry)
local MapInfo = require(ReplicatedStorage.Shared.Maps.MapInfo)
local MapPaint = require(ReplicatedStorage.Shared.Maps.MapPaint)
local MapSpatialIndex = require(ReplicatedStorage.Shared.Maps.MapSpatialIndex)

local TAGS = Keys.Tags
local PAINT = Keys.PaintAttributes
local MARKER = Keys.MarkerAttributes
local FOLDERS = MapConventions.Folders

local SCALE = WorldConfig.StudsPerMeter
local RAMP_THICKNESS = 0.6 -- metres, INKWAVE default slab thickness
local RAMP_EXTENSION = 0.6 -- metres under the floor at the low end
local RAMP_UNDER_REACH = 0.35 -- metres, so the underside reaches the floor
local FACE_ORDER = { "Top", "Front", "Back", "Left", "Right", "Bottom" }

local MapKit = {}

MapKit.StudsPerMeter = SCALE

-- INKWAVE surface patterns (texture slots) mapped to Roblox materials: readable "greybox-plus".
MapKit.PatternMaterials = {
	plain = Enum.Material.SmoothPlastic,
	deck = Enum.Material.Concrete,
	tiles = Enum.Material.CeramicTiles,
	concrete = Enum.Material.Plaster,
	hazard = Enum.Material.Concrete, -- ramps (INKWAVE: grip grooves + yellow safety edges)
	container = Enum.Material.Metal,
	wood = Enum.Material.WoodPlanks,
	metal = Enum.Material.Metal,
	spawn = Enum.Material.SmoothPlastic,
	planter = Enum.Material.Brick,
	asphalt = Enum.Material.Asphalt,
	metalpanel = Enum.Material.DiamondPlate,
	brick = Enum.Material.Brick,
	rubber = Enum.Material.Rubber,
	pavers = Enum.Material.Pavement,
	planks = Enum.Material.WoodPlanks,
} :: { [string]: Enum.Material }

export type PieceOptions = {
	Color: string?, -- "#rrggbb"
	Pattern: string?, -- key of MapKit.PatternMaterials
	Material: Enum.Material?, -- overrides Pattern
	Paint: boolean?, -- default true (PaintSurface); false tags NoPaint
	PaintFaces: string?, -- explicit list; default = every visible face except the bottom
	NoPaintNormals: { Vector3 }?, -- INKWAVE `noPaint`: faces whose world normal matches are never inked
	Collide: boolean?, -- default true; false = decor (CanCollide/CanQuery/CanTouch off, NoPaint)
	Scoreable: boolean?,
	WallSwimmable: boolean?,
	Transparency: number?,
	Reflectance: number?,
	CastShadow: boolean?,
	Thin: boolean?, -- ramps: free-spanning plank (keeps its own thickness)
	Thickness: number?, -- ramps, metres
}

export type Piece = {
	Name: string,
	Class: "Part" | "WedgePart",
	CFrame: CFrame, -- studs
	Size: Vector3, -- studs
	Options: PieceOptions,
	SkipFaces: { [string]: boolean }?, -- faces never registered by construction (a ramp's buried low end)
	Decorate: ((part: BasePart) -> ())?, -- cosmetic details added after the part is created
}

export type MapMetadata = {
	DisplayName: string,
	SupportedModes: string,
	MaxPlayers: number,
	IsTestMap: boolean,
}

local function m(value: number): number
	return value * SCALE
end

local function vectorFromList(values: { number }, label: string): Vector3
	if #values ~= 3 then
		error("MapKit: " .. label .. " must be {x, y, z}", 3)
	end
	return Vector3.new(values[1], values[2], values[3])
end

--[[
	Axis-aligned box from INKWAVE's B(x0, x1, y0, y1, z0, z1) in metres.
]]
function MapKit.box(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, options: PieceOptions?): Piece
	if x1 <= x0 or y1 <= y0 or z1 <= z0 then
		error(string.format("MapKit.box %s: max must exceed min on every axis", name), 2)
	end
	local center = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) * SCALE
	return {
		Name = name,
		Class = "Part",
		CFrame = CFrame.new(center),
		Size = Vector3.new(x1 - x0, y1 - y0, z1 - z0) * SCALE,
		Options = options or {},
	}
end

--[[
	Box turned about Y from INKWAVE's O(cx, cz, w, d, y0, y1, deg) in metres (w along its local X,
	d along its local Z).
]]
function MapKit.obox(name: string, cx: number, cz: number, w: number, d: number, y0: number, y1: number, degrees: number, options: PieceOptions?): Piece
	if w <= 0 or d <= 0 or y1 <= y0 then
		error(string.format("MapKit.obox %s: sizes must be positive", name), 2)
	end
	local center = Vector3.new(cx, (y0 + y1) / 2, cz) * SCALE
	return {
		Name = name,
		Class = "Part",
		CFrame = CFrame.new(center) * CFrame.Angles(0, math.rad(degrees), 0),
		Size = Vector3.new(w, y1 - y0, d) * SCALE,
		Options = options or {},
	}
end

local SAFETY_YELLOW = Color3.new(0.93, 0.72, 0.12) -- INKWAVE levelMaterial ramp safety edge
local SAFETY_EDGE_WIDTH = 0.18 -- metres
local SAFETY_PIXELS_PER_STUD = 8

-- Yellow safety edges along both sides of a ramp's walking surface (INKWAVE draws them in its
-- level shader), so ramps read at a glance. Drawn with a SurfaceGui: no extra parts.
local function addSafetyEdges(part: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SafetyEdges"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SAFETY_PIXELS_PER_STUD
	gui.LightInfluence = 1
	-- On a Top-face SurfaceGui the canvas X axis runs along the part's Z (the slope) and canvas Y
	-- across it, so the side edges of the ramp are the canvas's top and bottom rows.
	local width = math.max(2, math.round(SAFETY_EDGE_WIDTH * SCALE * SAFETY_PIXELS_PER_STUD))
	for _, side in { 0, 1 } do
		local strip = Instance.new("Frame")
		strip.Name = if side == 0 then "EdgeLeft" else "EdgeRight"
		strip.AnchorPoint = Vector2.new(0, side)
		strip.Position = UDim2.fromScale(0, side)
		strip.Size = UDim2.new(1, 0, 0, width)
		strip.BackgroundColor3 = SAFETY_YELLOW
		strip.BorderSizePixel = 0
		strip.Parent = gui
	end
	gui.Parent = part
end

--[[
	INKWAVE ramp R(low, high, width): a thick tilted slab whose top runs from the low edge centre to
	the high edge centre (metres). Its Top face is the walking surface.
]]
function MapKit.ramp(name: string, low: { number }, high: { number }, width: number, options: PieceOptions?): Piece
	local opts: PieceOptions = options or {}
	local lowPoint = vectorFromList(low, "ramp low") * SCALE
	local highPoint = vectorFromList(high, "ramp high") * SCALE
	local cframe, size = MapGeometry.rampSlab(
		lowPoint,
		highPoint,
		m(width),
		m(opts.Thickness or RAMP_THICKNESS),
		m(RAMP_EXTENSION),
		m(RAMP_UNDER_REACH),
		opts.Thin
	)
	-- The slab's low end (Front) lies entirely under the ramp's foot: under the floor or in the air
	-- beneath the deck. It is never visible nor reachable, so it never takes paint.
	return {
		Name = name,
		Class = "Part",
		CFrame = cframe,
		Size = size,
		Options = opts,
		SkipFaces = { Front = true },
		Decorate = if opts.Thin then nil else addSafetyEdges,
	}
end

--[[
	A piece in studs (for decor and details that are not INKWAVE layout data).
]]
function MapKit.piece(name: string, cframe: CFrame, size: Vector3, options: PieceOptions?, class: ("Part" | "WedgePart")?): Piece
	return { Name = name, Class = class or "Part", CFrame = cframe, Size = size, Options = options or {} }
end

--[[
	The piece rotated 180 degrees about the world Y axis (INKWAVE mirrorDef): (x, z) -> (-x, -z).
	The rotation carries the part's local frame, so PaintFaces strings stay valid.
]]
function MapKit.rotate180(piece: Piece, name: string?): Piece
	return {
		Name = name or piece.Name,
		Class = piece.Class,
		CFrame = CFrame.Angles(0, math.pi, 0) * piece.CFrame,
		Size = piece.Size,
		Options = piece.Options,
		SkipFaces = piece.SkipFaces,
		Decorate = piece.Decorate,
	}
end

--[[
	A new, unparented map model with its metadata attributes and the convention folders.
]]
function MapKit.newMap(mapId: string, metadata: MapMetadata): Model
	if string.match(mapId, MapConventions.MapIdPattern) == nil then
		error("MapKit.newMap: invalid map id " .. mapId, 2)
	end
	local model = Instance.new("Model")
	model.Name = mapId
	MapInfo.write(model, metadata)
	for _, list in { MapConventions.RequiredFolders, MapConventions.OptionalFolders } do
		for _, folderName in list do
			local folder = Instance.new("Folder")
			folder.Name = folderName
			folder.Parent = model
		end
	end
	return model
end

local function folder(model: Model, name: string): Instance
	local found = model:FindFirstChild(name)
	if found == nil then
		error("MapKit: map model has no " .. name .. " folder (use MapKit.newMap)", 3)
	end
	return found
end

local function applyLook(part: BasePart, options: PieceOptions)
	part.Anchored = true
	part.Color = if options.Color then Color3.fromHex(options.Color) else Color3.fromRGB(200, 200, 200)
	part.Material = options.Material
		or (if options.Pattern then MapKit.PatternMaterials[options.Pattern] else nil)
		or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Transparency = options.Transparency or 0
	part.Reflectance = options.Reflectance or 0
	if options.CastShadow ~= nil then
		part.CastShadow = options.CastShadow
	end
end

local function makePart(piece: Piece): BasePart
	local part: BasePart = if piece.Class == "WedgePart" then Instance.new("WedgePart") else Instance.new("Part")
	part.Name = piece.Name
	part.Size = piece.Size
	part.CFrame = piece.CFrame
	applyLook(part, piece.Options)
	return part
end

--[[
	Works out PaintFaces for one piece: every face except bottoms/ceilings, INKWAVE `noPaint`
	normals and faces fully buried by the other solids.
]]
local function computePaintFaces(shape: MapGeometry.Shape, piece: Piece, isSolidAt: (Vector3) -> boolean): string
	local options = piece.Options
	local skip: { [string]: boolean } = piece.SkipFaces or {}
	local keep: { [string]: boolean } = {}
	for _, face in MapGeometry.getFaces(shape) do
		if MapPaint.classify(face.Normal) == "Ceiling" or face.Name == "Bottom" or skip[face.Name] then
			continue
		end
		local excluded = false
		local noPaintNormals: { Vector3 } = options.NoPaintNormals or {}
		for _, normal in noPaintNormals do
			if face.Normal:Dot(normal.Unit) > 0.9 then
				excluded = true
			end
		end
		if not excluded and not MapPaint.isFaceBuried(shape, face, isSolidAt) then
			keep[face.Name] = true
		end
	end
	local names: { string } = {}
	for _, name in FACE_ORDER do
		if keep[name] then
			table.insert(names, name)
		end
	end
	return table.concat(names, ",")
end

local function tagPaint(part: BasePart, options: PieceOptions, paintFaces: string)
	if options.Paint == false or paintFaces == "" then
		part:AddTag(TAGS.NoPaint)
		return
	end
	part:AddTag(TAGS.PaintSurface)
	part:SetAttribute(PAINT.PaintFaces, paintFaces)
	if options.Scoreable ~= nil then
		part:SetAttribute(PAINT.Scoreable, options.Scoreable)
	end
	if options.WallSwimmable ~= nil then
		part:SetAttribute(PAINT.WallSwimmable, options.WallSwimmable)
	end
end

--[[
	Builds the level geometry into model.Geometry: `singles` once, `half` twice (as authored with
	`suffixA`, and rotated 180 degrees with `suffixB`). PaintFaces are computed against every solid
	piece; a rotated copy reuses its original's result so both halves always match. Returns the
	created parts.
]]
function MapKit.buildGeometry(model: Model, singles: { Piece }, half: { Piece }, suffixA: string?, suffixB: string?): { BasePart }
	local geometry = folder(model, FOLDERS.Geometry)
	local a, b = suffixA or "_Alpha", suffixB or "_Bravo"
	type Entry = { Piece: Piece, Shape: MapGeometry.Shape, Source: number? }
	local entries: { Entry } = {}
	for _, piece in singles do
		table.insert(entries, { Piece = piece, Shape = MapGeometry.fromBox(piece.CFrame, piece.Size), Source = nil })
	end
	local firstHalf = #entries + 1
	for _, piece in half do
		local renamed: Piece = {
			Name = piece.Name .. a,
			Class = piece.Class,
			CFrame = piece.CFrame,
			Size = piece.Size,
			Options = piece.Options,
			SkipFaces = piece.SkipFaces,
			Decorate = piece.Decorate,
		}
		table.insert(entries, { Piece = renamed, Shape = MapGeometry.fromBox(piece.CFrame, piece.Size), Source = nil })
	end
	for index, piece in half do
		local rotated = MapKit.rotate180(piece, piece.Name .. b)
		table.insert(entries, { Piece = rotated, Shape = MapGeometry.fromBox(rotated.CFrame, rotated.Size), Source = firstHalf + index - 1 })
	end
	for _, entry in entries do
		if entry.Piece.Class == "WedgePart" then
			entry.Shape = MapGeometry.fromWedge(entry.Piece.CFrame, entry.Piece.Size)
		end
	end

	local solidShapes: { MapGeometry.Shape } = {}
	local solidOf: { [number]: number } = {}
	for index, entry in entries do
		if entry.Piece.Options.Collide ~= false then
			table.insert(solidShapes, entry.Shape)
			solidOf[index] = #solidShapes
		end
	end
	local solidIndex = MapSpatialIndex.new(solidShapes)

	local faceLists: { [number]: string } = {}
	local parts: { BasePart } = {}
	for index, entry in entries do
		local piece = entry.Piece
		local part = makePart(piece)
		if piece.Options.Collide == false then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part:AddTag(TAGS.NoPaint)
		else
			local paintFaces = piece.Options.PaintFaces
			if paintFaces == nil then
				if entry.Source then
					paintFaces = faceLists[entry.Source]
				else
					local own = solidOf[index]
					paintFaces = computePaintFaces(entry.Shape, piece, function(point: Vector3): boolean
						return MapSpatialIndex.findContaining(solidIndex, point, -0.001, own) ~= 0
					end)
				end
			end
			faceLists[index] = paintFaces or ""
			tagPaint(part, piece.Options, paintFaces or "")
		end
		if piece.Decorate then
			piece.Decorate(part)
		end
		part.Parent = geometry
		table.insert(parts, part)
	end
	return parts
end

--[[
	Non-colliding decoration (water, lamps, plants) into model.Decor: CanCollide / CanQuery /
	CanTouch off and tagged NoPaint, so it never blocks, never takes ink and never buries paint.
]]
function MapKit.buildDecor(model: Model, pieces: { Piece }): { BasePart }
	local decor = folder(model, FOLDERS.Decor)
	local parts: { BasePart } = {}
	for _, piece in pieces do
		local part = makePart(piece)
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part:AddTag(TAGS.NoPaint)
		part.Parent = decor
		table.insert(parts, part)
	end
	return parts
end

local function marker(name: string, cframe: CFrame, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

--[[
	A team spawn pad resting on a deck top. `position` is the INKWAVE pad point (metres, on the deck
	top); `look` is the horizontal direction fresh spawns face.
]]
function MapKit.addSpawnPad(model: Model, teamId: number, position: Vector3, look: Vector3): Part
	local size = MapConventions.SpawnPad.Size
	local base = position * SCALE
	local center = base + Vector3.new(0, size.Y / 2, 0)
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-6 then
		error("MapKit.addSpawnPad: look must have a horizontal component", 2)
	end
	local pad = Instance.new("Part")
	pad.Name = "SpawnPad_Team" .. teamId
	pad.Size = size
	pad.CFrame = CFrame.lookAt(center, center + flat.Unit)
	pad.Anchored = true
	pad.Material = Enum.Material.SmoothPlastic
	pad.Color = Color3.fromHex("#2b2f3a") -- INKWAVE pad base colour
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.BottomSurface = Enum.SurfaceType.Smooth
	pad:SetAttribute(MARKER.TeamId, teamId)
	pad:AddTag(TAGS.SpawnPoint)
	pad:AddTag(TAGS.NoPaint)

	-- Round pad face drawn on the square plate (INKWAVE: metal lip ring around a dark disc).
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PadFace"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 16
	gui.LightInfluence = 1
	gui.Parent = pad
	local ring = Instance.new("Frame")
	ring.Name = "Lip"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.96, 0.96)
	ring.BackgroundColor3 = Color3.fromHex("#9aa3ad")
	ring.BorderSizePixel = 0
	ring.Parent = gui
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.5, 0)
	ringCorner.Parent = ring
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(0.88, 0.88)
	disc.BackgroundColor3 = Color3.fromHex("#3a4150")
	disc.BorderSizePixel = 0
	disc.Parent = ring
	local discCorner = Instance.new("UICorner")
	discCorner.CornerRadius = UDim.new(0.5, 0)
	discCorner.Parent = disc
	local emblem = Instance.new("Frame")
	emblem.Name = "Emblem"
	emblem.AnchorPoint = Vector2.new(0.5, 0.5)
	emblem.Position = UDim2.fromScale(0.5, 0.5)
	emblem.Size = UDim2.fromScale(0.42, 0.42)
	emblem.BackgroundTransparency = 1
	emblem.Parent = disc
	local emblemCorner = Instance.new("UICorner")
	emblemCorner.CornerRadius = UDim.new(0.5, 0)
	emblemCorner.Parent = emblem
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("#f3f1ec")
	stroke.Thickness = 10
	stroke.Transparency = 0.15
	stroke.Parent = emblem

	pad.Parent = folder(model, FOLDERS.Spawns)
	return pad
end

--[[
	A kill volume whose top face is the death plane (studs), centred on the map.
]]
function MapKit.addKillVolume(model: Model, name: string, topY: number, sizeXZ: number, depth: number): Part
	local volume = marker(
		name,
		CFrame.new(0, topY - depth / 2, 0),
		Vector3.new(sizeXZ, depth, sizeXZ),
		folder(model, FOLDERS.Volumes)
	)
	volume:AddTag(TAGS.KillVolume)
	return volume
end

--[[
	The MapBounds volume from INKWAVE layout bounds (metres) and a vertical range (studs).
]]
function MapKit.addMapBounds(model: Model, bounds: { MinX: number, MaxX: number, MinZ: number, MaxZ: number }, minY: number, maxY: number): Part
	local size = Vector3.new(m(bounds.MaxX - bounds.MinX), maxY - minY, m(bounds.MaxZ - bounds.MinZ))
	local center = Vector3.new(m(bounds.MinX + bounds.MaxX) / 2, (minY + maxY) / 2, m(bounds.MinZ + bounds.MaxZ) / 2)
	local volume = marker("MapBounds", CFrame.new(center), size, folder(model, FOLDERS.Volumes))
	volume:AddTag(TAGS.MapBounds)
	return volume
end

--[[
	A bot navigation hint standing on the ground at `position` (metres). TeamId: 0 = neutral, N =
	inside team N's spawn zone.
]]
function MapKit.addBotNode(model: Model, name: string, position: Vector3, teamId: number): Part
	local node = marker(name, CFrame.new(position * SCALE + Vector3.new(0, 0.5, 0)), Vector3.one, folder(model, FOLDERS.BotNodes))
	node:SetAttribute(MARKER.TeamId, teamId)
	node:AddTag(TAGS.BotNode)
	return node
end

--[[
	An objective marker (flag base, zone centre...) standing on the ground at `position` (metres).
]]
function MapKit.addObjectiveMarker(model: Model, objectiveId: string, kind: string, position: Vector3, teamId: number, size: Vector3?): Part
	local markerSize = size or Vector3.new(4, 1, 4)
	local part = marker(
		objectiveId,
		CFrame.new(position * SCALE + Vector3.new(0, markerSize.Y / 2, 0)),
		markerSize,
		folder(model, FOLDERS.Objectives)
	)
	part:SetAttribute(MARKER.ObjectiveId, objectiveId)
	part:SetAttribute(MARKER.ObjectiveKind, kind)
	part:SetAttribute(MARKER.TeamId, teamId)
	part:AddTag(TAGS.ObjectiveMarker)
	return part
end

--[[
	A flat sea surface (decor) whose top is at `surfaceY` studs.
]]
function MapKit.waterSurface(surfaceY: number, size: number, color: string): Piece
	local thickness = 0.5
	return MapKit.piece(
		"SeaSurface",
		CFrame.new(0, surfaceY - thickness / 2, 0),
		Vector3.new(size, thickness, size),
		{ Color = color, Material = Enum.Material.Glass, Transparency = 0.2, Reflectance = 0.05, CastShadow = false, Collide = false }
	)
end

--[[
	A harbour lamp post (INKWAVE decor lamp: iron post, swan-neck arm reaching toward the arena
	centre line, warm lantern). Position in metres on the ground; returns decor pieces (studs).
]]
function MapKit.lamp(name: string, x: number, z: number, groundY: number, armDirection: number): { Piece }
	local base = Vector3.new(m(x), groundY, m(z))
	local height = m(5.05)
	local iron: PieceOptions = { Color = "#2f3947", Material = Enum.Material.Metal, Collide = false }
	local armLength = m(0.9)
	return {
		MapKit.piece(name .. "Post", CFrame.new(base + Vector3.new(0, height / 2, 0)), Vector3.new(0.5, height, 0.5), iron),
		MapKit.piece(
			name .. "Arm",
			CFrame.new(base + Vector3.new(armDirection * armLength / 2, height - 0.2, 0)),
			Vector3.new(armLength + 0.4, 0.3, 0.3),
			iron
		),
		MapKit.piece(
			name .. "Lantern",
			CFrame.new(base + Vector3.new(armDirection * armLength, height - 1.1, 0)),
			Vector3.new(1.1, 1.4, 1.1),
			{ Color = "#fff1cf", Material = Enum.Material.Neon, Collide = false, CastShadow = false }
		),
	}
end

--[[
	A palm tree (INKWAVE decor palm: ~5 m ringed trunk leaning in a seeded direction, drooping
	fronds). Position in metres; `groundY` in studs; returns decor pieces (studs).
]]
function MapKit.palm(name: string, x: number, z: number, groundY: number, seed: number): { Piece }
	local rng = Random.new(seed)
	local pieces: { Piece } = {}
	local lean = rng:NextNumber(0, math.pi * 2)
	local leanDirection = Vector3.new(math.cos(lean), 0, math.sin(lean))
	local height = m(4.7 + rng:NextNumber(0, 0.5))
	local segments = 3
	local bottom = Vector3.new(m(x), groundY, m(z))
	local previous = bottom
	for index = 1, segments do
		local t = index / segments
		local top = bottom + Vector3.new(0, height * t, 0) + leanDirection * (m(1.0) * t * t)
		local mid = (previous + top) / 2
		local length = (top - previous).Magnitude
		table.insert(
			pieces,
			MapKit.piece(
				string.format("%sTrunk%d", name, index),
				CFrame.lookAt(mid, top) * CFrame.Angles(math.pi / 2, 0, 0),
				Vector3.new(1.0 - 0.15 * index, length + 0.3, 1.0 - 0.15 * index),
				{ Color = if index % 2 == 0 then "#7d5c3d" else "#9a7650", Material = Enum.Material.Wood, Collide = false }
			)
		)
		previous = top
	end
	local crown = previous
	local frondColors = { "#356f35", "#4f9a45", "#86c55e" }
	local fronds = 8
	for index = 1, fronds do
		local angle = (index / fronds) * math.pi * 2 + rng:NextNumber(0, 0.35)
		local length = m(2.2 + rng:NextNumber(0, 0.5))
		local droop = math.rad(18 + rng:NextNumber(0, 18))
		local frame = CFrame.new(crown) * CFrame.Angles(0, angle, 0) * CFrame.Angles(-droop, 0, 0)
		table.insert(
			pieces,
			MapKit.piece(
				string.format("%sFrond%d", name, index),
				frame * CFrame.new(0, 0, -length / 2),
				Vector3.new(1.8, 0.2, length),
				{ Color = frondColors[(index % #frondColors) + 1], Material = Enum.Material.Grass, Collide = false }
			)
		)
	end
	return pieces
end

--[[
	ServerStorage.Maps (created when missing).
]]
function MapKit.getMapsFolder(): Instance
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	if maps == nil then
		local created = Instance.new("Folder")
		created.Name = Keys.Instances.MapsFolder
		created.Parent = ServerStorage
		maps = created
	end
	return maps :: Instance
end

--[[
	Parents the model into `parent` (default ServerStorage.Maps), replacing only the child with the
	same name. Returns the model.
]]
function MapKit.install(model: Model, parent: Instance?): Model
	local target = parent or MapKit.getMapsFolder()
	local existing = target:FindFirstChild(model.Name)
	if existing and existing ~= model then
		existing:Destroy()
	end
	model.Parent = target
	return model
end

--[[
	Counts the BaseParts under an instance by folder name (for builder summaries).
]]
function MapKit.countParts(model: Instance): { [string]: number }
	local counts: { [string]: number } = { Total = 0 }
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			counts.Total += 1
			local top: Instance = descendant
			while top.Parent and top.Parent ~= model do
				top = top.Parent
			end
			counts[top.Name] = (counts[top.Name] or 0) + 1
		end
	end
	return counts
end

return MapKit
