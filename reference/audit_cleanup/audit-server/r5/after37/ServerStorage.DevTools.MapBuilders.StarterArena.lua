--!strict
--[[
	StarterArena — the shared kit of the Duels starter arenas (DevTools only): MapBuilders/Starter1v1, Starter2v2,
	Starter3v3 and Starter4v4 each hold one layout and call StarterArena.Create / Build.

	(2026-10-20, matchmaking build; the user, for the 1v1-4v4 Duels queues: "Create base plates for these modes for
	right now" and "Make some starter maps for 1v1, 2v2, 3v3, and 4v4"; reference/matchmaking/build/maps.) The
	playlists Duels1v1 .. Duels4v4 point their MapPool at these ids (QueueConfig). The maps list SupportedModes
	"Duel" only, so the quick-play pools of the other modes never pick them, and they are not rotation maps.

	Every arena is the same kit on a footprint that grows with the team size:
	  * the floor: one baseplate slab (top y = 0) with the look of Roblox's grey grid Baseplate (its colour and its
	    8-stud "Grid" texture, drawn under the ink: ZIndex 0, below the renderer's InkPaint textures); only its top
	    takes ink;
	  * the boundary: a 16-stud wall all round under a steep coping (63 degrees, so it has no walkable top), NoPaint,
	    so it is never inked, climbed or crossed; a KillVolume under the floor at the sea-death height still catches
	    anything that falls (MapConventions: every map has one);
	  * per team a spawn deck 4 studs up (a kid jumps it) against its end wall: the pad on it facing the centre, a
	    ramp down each side, a parapet on each front corner;
	  * the layout's cover in the INKWAVE palette (TidewaterPlaza's colours): crates 5.6 (kid cover), low walls 3.2,
	    tall walls 11.2 (sight blockers), raised platforms reached by WedgePart ramps (at most 24 degrees, yellow
	    safety edges) and a raised middle with a pillar. Their sides take ink and squids climb them.
	Layouts are in studs, Alpha's half at -Z; Bravo's half is its 180-degree turn about the origin, the MapBounds
	centre (MapKit.buildGeometry). There are no base forcefields: a Duel round is one life with no respawns, and a
	protected base zone would let a fighter wait out the round.

	Usage (Edit mode, via execute_luau):
		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
		return FreshRequire.new():Require(DevTools.MapBuilders.Starter2v2).Build()       -- one map
		return FreshRequire.new():Require(DevTools.MapBuilders.StarterArena).BuildAll()  -- all four
	Build() validates first and refuses to install a map with errors unless { Force = true }; it replaces only its
	own model in ServerStorage.Maps. Create() returns the unparented model.
	Owner: mm-maps (matchmaking build, 2026-10-20).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions)
local MapValidator = require(game:GetService("ServerStorage").DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
local MapKit = require(script.Parent.MapKit)
local Top3SpotsBuilder = require(script.Parent.Top3Spots)

export type Piece = MapKit.Piece
export type PieceOptions = MapKit.PieceOptions
export type Rise = "+X" | "-X" | "+Z" | "-Z" -- the side a wedge's slope rises toward

-- One arena: its metadata, footprint (studs) and Alpha's cover; the kit adds the floor, boundary and spawn bases.
export type Spec = {
	MapId: string,
	Metadata: MapKit.MapMetadata,
	Width: number, -- X, studs (a multiple of 16 keeps the 8-stud grid lines on the walls)
	Length: number, -- Z, studs
	DeckWidth: number,
	Singles: { Piece }, -- pieces on the symmetry axis (their own 180-degree image)
	Half: { Piece }, -- Alpha's cover (-Z half); Bravo's is the turn
	BotNodes: { { any } }, -- { name, Vector3 studs on a walkable top } on Alpha's half
}

export type BuildOptions = {
	Parent: Instance?, -- default ServerStorage.Maps
	Force: boolean?, -- install even when validation reports errors
}

local SCALE = MapKit.StudsPerMeter
local MAX_RAMP_ANGLE = MapConventions.Limits.MaxRampAngle

local StarterArena = {}

StarterArena.Ids = table.freeze({ "Starter1v1", "Starter2v2", "Starter3v3", "Starter4v4" })
StarterArena.SupportedModes = "Duel"

-- Heights and fixed sizes (studs).
StarterArena.Heights = table.freeze({
	Floor = 4, -- the slab under y = 0
	Wall = 16, -- boundary wall
	Coping = 4, -- the boundary's sloped top: 4 up over the 2-stud wall (63.4 degrees: a wall, never a floor)
	WallThickness = 2,
	Deck = 4, -- spawn deck top (a kid jumps 5.6: on and off without the ramps)
	DeckDepth = 20, -- the 17.6 pad plus a lip, centred on the deck
	DeckRampRun = 12, -- side ramps: 4 up over 12 (18.4 degrees)
	DeckRampWidth = 8,
	Parapet = 3.2,
	ParapetWidth = 6,
	ParapetDepth = 1.2,
	Crate = 5.6, -- INKWAVE kid cover (1.4 m): squids climb it once inked
	LowWall = 3.2, -- shoot over it, a kid jumps it
	TallWall = 11.2, -- sight blocker (2.8 m), climbable when inked
})

-- The INKWAVE palette (TidewaterPlaza's colours) plus the Roblox Baseplate template's grey.
StarterArena.Colors = table.freeze({
	baseplate = "#5b5d69", -- the Baseplate template's Color (91, 93, 105)
	boundary = "#a9b4bc", -- slate
	coping = "#c9c1b0", -- deck edge
	spawn = "#eae6de",
	stone = "#c7c2b8",
	cream = "#ece4d4",
	tile = "#d9dfe0",
	lav = "#b3abd0",
	teal = "#8fb3b1",
	rust = "#cf9c88",
	sand = "#e6d3b3",
	wood = "#c9a27c",
})

-- The Baseplate template's grid: the "Grid" image on the top face, one tile every 8 studs.
StarterArena.Grid = table.freeze({
	Texture = "rbxassetid://6372755229",
	StudsPerTile = 8,
	Transparency = 0.8,
	Color = Color3.new(1, 1, 1),
	ZIndex = 0, -- under the paint renderer's InkPaint textures (ZIndex 1): ink covers the grid
})

local H = StarterArena.Heights
local C = StarterArena.Colors

local KILL_SIZE = 512 -- covers the largest footprint (160 x 224) with room to spare
local KILL_DEPTH = 64
local BOUNDS_MIN_Y = -16 -- below the slab (MapPreview reads the floor 16 above MinY)
local BOUNDS_MAX_Y = 64
local SPAWN_ZONE = PlayerConfig.SpawnBarrierRadius + 0.6 * SCALE -- bot nodes this close to a pad are that team's

------------------------------------------------------------------------------------------------
-- Pieces (studs)
------------------------------------------------------------------------------------------------

-- Axis-aligned box x0..x1, y0..y1, z0..z1.
function StarterArena.box(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, options: PieceOptions?): Piece
	if x1 <= x0 or y1 <= y0 or z1 <= z0 then
		error(string.format("StarterArena.box %s: max must exceed min on every axis", name), 2)
	end
	local center = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	return MapKit.piece(name, CFrame.new(center), Vector3.new(x1 - x0, y1 - y0, z1 - z0), options or {})
end

local YAW: { [string]: number } = { ["+Z"] = 0, ["-Z"] = math.pi, ["+X"] = math.pi / 2, ["-X"] = -math.pi / 2 }

-- A WedgePart filling the box whose slope rises toward `rise` (its vertical Back face is on that side). A
-- WedgePart's slope is its Top face for paint and SurfaceGuis; it has no Front face.
function StarterArena.wedge(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, rise: Rise, options: PieceOptions?): Piece
	if x1 <= x0 or y1 <= y0 or z1 <= z0 then
		error(string.format("StarterArena.wedge %s: max must exceed min on every axis", name), 2)
	end
	local yaw = YAW[rise]
	if yaw == nil then
		error(string.format("StarterArena.wedge %s: rise must be +X, -X, +Z or -Z", name), 2)
	end
	local alongZ = rise == "+Z" or rise == "-Z"
	local along = if alongZ then z1 - z0 else x1 - x0
	local across = if alongZ then x1 - x0 else z1 - z0
	local center = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	return MapKit.piece(name, CFrame.new(center) * CFrame.Angles(0, yaw, 0), Vector3.new(across, y1 - y0, along), options or {}, "WedgePart")
end

local SAFETY_YELLOW = Color3.new(0.93, 0.72, 0.12) -- MapKit's ramp safety edge (INKWAVE levelMaterial)
local SAFETY_EDGE_WIDTH = 0.72 -- studs (MapKit: 0.18 m)
local SAFETY_PIXELS_PER_STUD = 8

-- Yellow strips along both sides of a ramp's slope (a SurfaceGui on the wedge's Top face: no extra parts). The
-- canvas X axis runs along the slope, so the sides are its top and bottom rows (as on MapKit's ramps).
local function safetyEdges(part: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SafetyEdges"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = SAFETY_PIXELS_PER_STUD
	gui.LightInfluence = 1
	local width = math.max(2, math.round(SAFETY_EDGE_WIDTH * SAFETY_PIXELS_PER_STUD))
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

-- The slope of a ramp from baseY (default the floor) to topY over its run, in degrees.
function StarterArena.rampAngle(rise: Rise, x0: number, x1: number, z0: number, z1: number, topY: number, baseY: number?): number
	local run = if rise == "+Z" or rise == "-Z" then z1 - z0 else x1 - x0
	return math.deg(math.atan((topY - (baseY or 0)) / run))
end

--[[
	A walkable WedgePart ramp over x0..x1, z0..z1 from baseY (default 0) up to topY, rising toward `rise` (put its
	high side against the deck or platform it climbs to). Refuses a slope above MapConventions' 24 degrees.
]]
function StarterArena.ramp(name: string, x0: number, x1: number, z0: number, z1: number, topY: number, rise: Rise, options: PieceOptions?, baseY: number?): Piece
	local angle = StarterArena.rampAngle(rise, x0, x1, z0, z1, topY, baseY)
	if angle > MAX_RAMP_ANGLE + 1e-6 then
		error(string.format("StarterArena.ramp %s: %.1f degrees is steeper than %d", name, angle, MAX_RAMP_ANGLE), 2)
	end
	local piece = StarterArena.wedge(name, x0, x1, baseY or 0, topY, z0, z1, rise, options or { Color = C.stone, Pattern = "hazard" })
	piece.Decorate = safetyEdges
	return piece
end

-- Kid cover: a 5.6-stud crate (on the floor, or stacked on baseY).
function StarterArena.crate(name: string, x0: number, x1: number, z0: number, z1: number, baseY: number?, color: string?): Piece
	local y0 = baseY or 0
	return StarterArena.box(name, x0, x1, y0, y0 + H.Crate, z0, z1, { Color = color or C.wood, Pattern = "wood" })
end

-- A shipping container: crate height, metal look.
function StarterArena.container(name: string, x0: number, x1: number, z0: number, z1: number, baseY: number?, color: string?): Piece
	local y0 = baseY or 0
	return StarterArena.box(name, x0, x1, y0, y0 + H.Crate, z0, z1, { Color = color or C.teal, Pattern = "container" })
end

-- A low wall (3.2): shoot over it, jump it.
function StarterArena.lowWall(name: string, x0: number, x1: number, z0: number, z1: number): Piece
	return StarterArena.box(name, x0, x1, 0, H.LowWall, z0, z1, { Color = C.stone, Pattern = "plain" })
end

-- A tall wall (11.2): blocks sight lines; squids climb it once inked.
function StarterArena.tallWall(name: string, x0: number, x1: number, z0: number, z1: number): Piece
	return StarterArena.box(name, x0, x1, 0, H.TallWall, z0, z1, { Color = C.cream, Pattern = "concrete" })
end

-- A raised platform (tiled top) from the floor up to topY.
function StarterArena.platform(name: string, x0: number, x1: number, z0: number, z1: number, topY: number, color: string?): Piece
	return StarterArena.box(name, x0, x1, 0, topY, z0, z1, { Color = color or C.tile, Pattern = "tiles" })
end

------------------------------------------------------------------------------------------------
-- The kit's own pieces
------------------------------------------------------------------------------------------------

local box, wedge, ramp = StarterArena.box, StarterArena.wedge, StarterArena.ramp

-- The baseplate floor (a single, centred piece): grey, the 8-stud grid, ink on its top only.
local function floorPiece(width: number, length: number): Piece
	local piece = box("Floor", -width / 2, width / 2, -H.Floor, 0, -length / 2, length / 2, {
		Color = C.baseplate,
		Material = Enum.Material.Plastic,
		PaintFaces = "Top",
	})
	piece.Decorate = function(part: BasePart)
		local grid = Instance.new("Texture")
		grid.Name = "BaseplateGrid"
		grid.Face = Enum.NormalId.Top
		grid.Texture = StarterArena.Grid.Texture
		grid.StudsPerTileU = StarterArena.Grid.StudsPerTile
		grid.StudsPerTileV = StarterArena.Grid.StudsPerTile
		grid.Transparency = StarterArena.Grid.Transparency
		grid.Color3 = StarterArena.Grid.Color
		grid.ZIndex = StarterArena.Grid.ZIndex
		grid.Parent = part
	end
	return piece
end

-- Alpha's half of the boundary: the -Z end wall across the full width and both side walls up to z = 0, each under
-- its coping (the slope faces the arena). NoPaint: no ink, no climbing, no walkable top.
local function boundary(width: number, length: number): { Piece }
	local hx, hz, t = width / 2, length / 2, H.WallThickness
	local top = H.Wall + H.Coping
	local wall: PieceOptions = { Color = C.boundary, Pattern = "plain", Paint = false }
	local coping: PieceOptions = { Color = C.coping, Pattern = "plain", Paint = false }
	return {
		box("EndWall", -hx, hx, 0, H.Wall, -hz, -hz + t, wall),
		wedge("EndCoping", -hx, hx, H.Wall, top, -hz, -hz + t, "-Z", coping),
		box("SideWallWest", -hx, -hx + t, 0, H.Wall, -hz + t, 0, wall),
		wedge("SideCopingWest", -hx, -hx + t, H.Wall, top, -hz + t, 0, "-X", coping),
		box("SideWallEast", hx - t, hx, 0, H.Wall, -hz + t, 0, wall),
		wedge("SideCopingEast", hx - t, hx, H.Wall, top, -hz + t, 0, "+X", coping),
	}
end

-- The deck's back edge, front edge and the pad point (on the deck top) of Alpha's base.
function StarterArena.deckFrame(length: number): (number, number, Vector3)
	local back = -length / 2 + H.WallThickness
	return back, back + H.DeckDepth, Vector3.new(0, H.Deck, back + H.DeckDepth / 2)
end

-- Alpha's spawn base: the deck against the end wall, a ramp down each side (their feet face the side walls) and a
-- parapet on each front corner (cover while leaving; clear of the pad's respawn ring).
local function spawnBase(length: number, deckWidth: number): { Piece }
	local back, front = StarterArena.deckFrame(length)
	local hw = deckWidth / 2
	local run, rampWidth = H.DeckRampRun, H.DeckRampWidth
	local rampZ0 = back + (H.DeckDepth - rampWidth) / 2
	local parapet: PieceOptions = { Color = C.cream, Pattern = "plain" }
	local top = H.Deck + H.Parapet
	return {
		box("SpawnDeck", -hw, hw, 0, H.Deck, back, front, { Color = C.spawn, Pattern = "spawn" }),
		ramp("SpawnRampWest", -hw - run, -hw, rampZ0, rampZ0 + rampWidth, H.Deck, "+X"),
		ramp("SpawnRampEast", hw, hw + run, rampZ0, rampZ0 + rampWidth, H.Deck, "-X"),
		box("ParapetWest", -hw, -hw + H.ParapetWidth, H.Deck, top, front - H.ParapetDepth, front, parapet),
		box("ParapetEast", hw - H.ParapetWidth, hw, H.Deck, top, front - H.ParapetDepth, front, parapet),
	}
end

-- Bot hints every arena has: in front of the pad (inside Alpha's spawn zone) and at both deck ramp feet.
local function baseNodes(length: number, deckWidth: number): { { any } }
	local back, front = StarterArena.deckFrame(length)
	local hw = deckWidth / 2
	local footZ = back + H.DeckDepth / 2
	return {
		{ "SpawnFront", Vector3.new(0, H.Deck, front - 2.4) },
		{ "SpawnRampWestFoot", Vector3.new(-hw - H.DeckRampRun - 2, 0, footZ) },
		{ "SpawnRampEastFoot", Vector3.new(hw + H.DeckRampRun + 2, 0, footZ) },
	}
end

------------------------------------------------------------------------------------------------
-- Building
------------------------------------------------------------------------------------------------

local function append(list: { any }, extra: { any })
	for _, item in extra do
		table.insert(list, item)
	end
end

--[[
	Builds the arena model (unparented): metadata, geometry (floor + spec singles; boundary + spawn base + spec
	half, mirrored), both pads, the kill volume, MapBounds and the mirrored bot nodes; (2026-10-21, Top 3 show) the
	announce spots AlphaDeck / BravoDeck on the pads (MapBuilders/Top3Spots), so a rebuild keeps them.
]]
function StarterArena.Create(spec: Spec): Model
	local model = MapKit.newMap(spec.MapId, spec.Metadata)
	local singles: { Piece } = { floorPiece(spec.Width, spec.Length) }
	append(singles, spec.Singles)
	local half: { Piece } = boundary(spec.Width, spec.Length)
	append(half, spawnBase(spec.Length, spec.DeckWidth))
	append(half, spec.Half)
	local geometry = MapKit.buildGeometry(model, singles, half, "_Alpha", "_Bravo")

	local _, _, pad = StarterArena.deckFrame(spec.Length)
	MapKit.addSpawnPad(model, 1, pad / SCALE, Vector3.zAxis)
	MapKit.addSpawnPad(model, 2, Vector3.new(-pad.X, pad.Y, -pad.Z) / SCALE, -Vector3.zAxis)

	MapKit.addKillVolume(model, "FallKillVolume", PlayerConfig.SeaDeath.Height, KILL_SIZE, KILL_DEPTH)
	local hx, hz = spec.Width / 2 / SCALE, spec.Length / 2 / SCALE
	MapKit.addMapBounds(model, { MinX = -hx, MaxX = hx, MinZ = -hz, MaxZ = hz }, BOUNDS_MIN_Y, BOUNDS_MAX_Y)

	local nodes = baseNodes(spec.Length, spec.DeckWidth)
	append(nodes, spec.BotNodes)
	for _, node in nodes do
		local name, position = node[1] :: string, node[2] :: Vector3
		local flat = Vector3.new(position.X - pad.X, 0, position.Z - pad.Z)
		local teamId = if flat.Magnitude < SPAWN_ZONE then 1 else 0
		MapKit.addBotNode(model, name .. "_Alpha", position / SCALE, teamId)
		local mirrored = Vector3.new(-position.X, position.Y, -position.Z)
		MapKit.addBotNode(model, name .. "_Bravo", mirrored / SCALE, if teamId == 1 then 2 else 0)
	end

	Top3SpotsBuilder.Install(model, Top3SpotsBuilder.padPlan(model))

	for _, part in geometry do
		if part.Name == "Floor" then
			model.PrimaryPart = part
		end
	end
	return model
end

--[[
	Creates, validates and installs the arena. Returns a summary (part counts, footprint, validator summary) or the
	validation report when it refuses to install.
]]
function StarterArena.Build(spec: Spec, options: BuildOptions?): string
	local opts: BuildOptions = options or {}
	local model = StarterArena.Create(spec)
	local report = MapValidator.Validate(model)
	if not report.Ok and not opts.Force then
		model:Destroy()
		return "NOT INSTALLED (validation failed)\n" .. MapValidator.Format(report)
	end
	MapKit.install(model, opts.Parent)
	local counts = MapKit.countParts(model)
	return string.format(
		"Built %s: %d parts (Geometry %d, Spawns %d, Volumes %d, BotNodes %d); playable %d x %d studs\n%s",
		model:GetFullName(),
		counts.Total,
		counts.Geometry or 0,
		counts.Spawns or 0,
		counts.Volumes or 0,
		counts.BotNodes or 0,
		spec.Width,
		spec.Length,
		MapValidator.Format(report)
	)
end

-- Builds the four starter arenas (Starter1v1 .. Starter4v4, their own builders) and returns their summaries.
function StarterArena.BuildAll(options: BuildOptions?): string
	local lines: { string } = {}
	for _, mapId in StarterArena.Ids do
		local module = script.Parent:FindFirstChild(mapId)
		if module == nil or not module:IsA("ModuleScript") then
			table.insert(lines, mapId .. ": no builder MapBuilders." .. mapId)
			continue
		end
		local builder = (require :: any)(module)
		table.insert(lines, builder.Build(options))
	end
	return table.concat(lines, "\n")
end

return StarterArena
