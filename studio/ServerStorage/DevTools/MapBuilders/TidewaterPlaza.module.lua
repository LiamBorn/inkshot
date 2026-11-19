--!strict
--[[
	TidewaterPlaza — the first production arena, built from code into ServerStorage.Maps.TidewaterPlaza.

	Layout credit: INKWAVE @ 53b9aa3, src/world/maps.js `TIDEWATER` ("a sun-bleached harbor plaza on
	the edge of the sea"), MIT License, (c) 2026 Jayden Davis. Every piece below is that stage data
	transcribed verbatim in metres (INKWAVE's B / R helpers); MapKit converts it at 4 studs per metre.
	One half plus its 180-degree rotation, so Alpha (Team 1, -Z) and Bravo (Team 2, +Z) get identical
	fields. Colours are INKWAVE's palette; materials are "greybox-plus" (MapKit.PatternMaterials).

	What it contains (studs): a 200 x 352 harbour deck (floor top y = 0, sea at -6.4, death plane
	-5.8), elevated spawn decks (8.8) with a front drop, two side ramps and parapets, a back wall,
	container stacks and a kiosk on the flanks, a raised base platform, crates, a dividing wall,
	planter and bench wall mid-base, a lavender side-lane platform, a central tiled tower reached by
	a mid ramp, wooden side boardwalks with sea railings and a water notch on each long side.
	Decor (non-colliding): the sea surface, INKWAVE's harbour lamps and a palm in each planter.
	Objectives (Chat 09B): a FlagBase marker per team on its raised base platform (Capture the Flag).

	Usage (Edit mode, via execute_luau):
		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
		return FreshRequire.new():Require(DevTools.MapBuilders.TidewaterPlaza).Build()
	Build() validates first and refuses to install a map with errors unless { Force = true }.
	It replaces only ServerStorage.Maps.TidewaterPlaza. Create() returns the unparented model.
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local FlagConfig = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local MapConventions = require(ReplicatedStorage.Shared.Maps.MapConventions)
local MapValidator = require(game:GetService("ServerStorage").DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only
local MapKit = require(script.Parent.MapKit)

type Piece = MapKit.Piece

local B, R = MapKit.box, MapKit.ramp

-- INKWAVE palette (53b9aa3 src/world/maps.js `C`).
local C = {
	deck = "#d8d2c4",
	deckEdge = "#c9c1b0",
	tile = "#d9dfe0",
	cream = "#ece4d4",
	sand = "#e6d3b3",
	slate = "#a9b4bc",
	stone = "#c7c2b8",
	teal = "#8fb3b1",
	rust = "#cf9c88",
	lav = "#b3abd0",
	spawn = "#eae6de",
	wood = "#c9a27c",
	planter = "#b9ad9a",
}

local TidewaterPlaza = {}

TidewaterPlaza.MapId = "TidewaterPlaza"

-- Layout facts in metres (INKWAVE TIDEWATER), exposed for specs and tools.
TidewaterPlaza.Layout = {
	Bounds = { MinX = -25, MaxX = 25, MinZ = -44, MaxZ = 44 },
	SpawnPads = { Vector3.new(0, 2.2, -39.2), Vector3.new(0, 2.2, 39.2) },
	SpawnBarrier = 4.2,
	-- Capture the Flag bases (Chat 09B; our addition, INKWAVE has no flags): the centre of each
	-- team's raised base platform (Alpha's right flank), Bravo's the 180-degree image.
	FlagBases = { Vector3.new(17.5, 1.3, -26), Vector3.new(-17.5, 1.3, 26) },
}

TidewaterPlaza.Metadata = {
	DisplayName = "Tidewater Plaza",
	-- (2026-11-07, user request: FFA on Testing Map only) every mode but FreeForAll (was MapConventions.AllModes)
	SupportedModes = "TurfWar,TeamDeathmatch,CaptureTheFlag,GunGame,Duel,Dummy",
	MaxPlayers = 8,
	IsTestMap = false,
}

-- Pieces that are their own mirror image (centred on the origin).
local function singles(): { Piece }
	return {
		-- Main deck slab
		B("MainDeck", -21, 21, -1.2, 0, -44, 44, { Color = C.deck, Pattern = "deck" }),
		-- Central tower
		B("Tower", -5, 5, 0, 2.8, -5, 5, { Color = C.tile, Pattern = "tiles" }),
		B("TowerCap", -1.6, 1.6, 2.8, 3.8, -0.45, 0.45, { Color = C.cream, Pattern = "plain" }),
	}
end

-- Alpha's half (INKWAVE `half`); the Bravo half is its 180-degree rotation.
local function half(): { Piece }
	return {
		-- ---- side deck strips (water notch between them)
		B("SideDeckLong", -25, -21, -1.2, 0, -44, 6, { Color = C.deckEdge, Pattern = "wood" }),
		B("SideDeckShort", -25, -21, -1.2, 0, 14, 44, { Color = C.deckEdge, Pattern = "wood" }),
		-- sea railings along the long edges (low, jumpable)
		B("SeaRailingLong", -25, -24.4, 0, 1.05, -43.4, 6, { Color = C.slate, Pattern = "metal" }),
		B("SeaRailingShort", -25, -24.4, 0, 1.05, 14, 43.4, { Color = C.slate, Pattern = "metal" }),
		-- back wall behind the spawn
		B("BackWall", -25, 25, 0, 3.6, -44, -43.4, { Color = C.cream, Pattern = "concrete" }),

		-- ---- spawn deck
		B("SpawnDeck", -9, 9, 0, 2.2, -43.4, -35, { Color = C.spawn, Pattern = "spawn" }),
		R("SpawnRampWest", { -16, 0, -39.2 }, { -9, 2.2, -39.2 }, 4.2, { Color = C.stone, Pattern = "hazard" }),
		R("SpawnRampEast", { 16, 0, -39.2 }, { 9, 2.2, -39.2 }, 4.2, { Color = C.stone, Pattern = "hazard" }),
		-- low parapets on the deck front corners (cover while leaving spawn)
		B("ParapetWest", -9, -6.2, 2.2, 3.0, -35.6, -35, { Color = C.cream, Pattern = "plain" }),
		B("ParapetEast", 6.2, 9, 2.2, 3.0, -35.6, -35, { Color = C.cream, Pattern = "plain" }),

		-- ---- base flanks
		-- container stack (left)
		B("Container", -22.2, -19.8, 0, 2.5, -33, -27, { Color = C.teal, Pattern = "container" }),
		B("ContainerStacked", -22.2, -16.2, 2.5, 5.0, -30.6, -28.2, { Color = C.rust, Pattern = "container" }),
		-- kiosk (right back)
		B("Kiosk", 17.5, 22, 0, 3.2, -40, -35, { Color = C.sand, Pattern = "concrete" }),
		-- right base platform with ramp
		B("BasePlatform", 14, 21, 0, 1.3, -30, -22, { Color = C.stone, Pattern = "tiles" }),
		R("BasePlatformRamp", { 17.5, 0, -16.5 }, { 17.5, 1.3, -22 }, 3.6, { Color = C.stone, Pattern = "hazard" }),
		-- crates
		B("Crate", -7.2, -5.8, 0, 1.4, -27.8, -26.4, { Color = C.wood, Pattern = "wood" }),
		B("CratePairWest", 4.4, 5.8, 0, 1.4, -25.2, -23.8, { Color = C.wood, Pattern = "wood" }),
		B("CratePairEast", 5.8, 7.2, 0, 1.4, -25.2, -23.8, { Color = C.wood, Pattern = "wood" }),
		B("CratePairTop", 5.1, 6.5, 1.4, 2.8, -25.2, -23.8, { Color = C.wood, Pattern = "wood" }),

		-- ---- mid-base
		-- tall dividing wall (left-centre)
		B("DividingWall", -10.2, -9.2, 0, 3.0, -23, -13, { Color = C.cream, Pattern = "concrete" }),
		-- planter (right-centre)
		B("Planter", 8, 12.5, 0, 0.9, -18.5, -15, { Color = C.planter, Pattern = "planter" }),
		-- low bench wall
		B("BenchWall", -17, -12.5, 0, 0.85, -20.2, -19.4, { Color = C.stone, Pattern = "plain" }),

		-- ---- side-lane platform (left, ramp faces Alpha)
		B("LanePlatform", -21, -14, 0, 1.6, -8, 8, { Color = C.lav, Pattern = "tiles" }),
		R("LanePlatformRamp", { -17.5, 0, -13.5 }, { -17.5, 1.6, -8 }, 4.0, { Color = C.stone, Pattern = "hazard" }),
		B("LaneCrate", -18.4, -17, 1.6, 2.8, 1, 2.4, { Color = C.wood, Pattern = "wood" }),

		-- ---- mid cover
		R("MidRamp", { 2.2, 0, -12 }, { 2.2, 2.8, -5 }, 3.6, { Color = C.stone, Pattern = "hazard" }),
		B("MidCrateLow", -10.4, -9, 0, 1.4, 3, 4.4, { Color = C.wood, Pattern = "wood" }),
		B("MidCrateTop", -10.4, -9, 1.4, 2.8, 3, 4.4, { Color = C.wood, Pattern = "wood" }),
		B("MidCrateSide", -10.4, -9, 0, 1.4, 4.4, 5.8, { Color = C.wood, Pattern = "wood" }),
		B("MidWall", 9.5, 13, 0, 2.4, -2.2, -1.2, { Color = C.cream, Pattern = "concrete" }),
	}
end

-- INKWAVE decor anchors (metres): lamps [x, z] and palms [x, z] on Alpha's half.
local LAMPS = { { -23.5, -42 }, { -23.5, -20 }, { -23.5, 22 }, { 23.5, 2 }, { -12, -42 }, { 12, -42 } }
local PALMS = { { 10.25, -16.75, 0.9 } } -- x, z, ground height (planter top)

-- Bot navigation hints on Alpha's half (metres, on walkable tops). TeamId 1 = inside Alpha's spawn
-- zone (within spawnBarrier + 0.6 m of the pad, INKWAVE nav), else 0.
local BOT_NODES: { { any } } = {
	{ "SpawnFront", Vector3.new(0, 2.2, -36.5), 1 },
	{ "SpawnRampWestFoot", Vector3.new(-17, 0, -39.2), 0 },
	{ "KioskCorner", Vector3.new(16.75, 0, -34), 0 },
	{ "SpawnDropFront", Vector3.new(0, 0, -33), 0 },
	{ "ContainerFlank", Vector3.new(-18, 0, -24), 0 },
	{ "BasePlatformTop", Vector3.new(17.5, 1.3, -26), 0 },
	{ "BaseRampFoot", Vector3.new(17.5, 0, -15.5), 0 },
	{ "DividingWallWest", Vector3.new(-12.5, 0, -17), 0 },
	{ "MidLaneWest", Vector3.new(-6, 0, -10), 0 },
	{ "LaneRampFoot", Vector3.new(-17.5, 0, -14.5), 0 },
	{ "LanePlatformTop", Vector3.new(-17.5, 1.6, -3), 0 },
	{ "MidRampFoot", Vector3.new(2.2, 0, -13), 0 },
	{ "TowerTop", Vector3.new(0, 2.8, -3), 0 },
	{ "MidLaneEast", Vector3.new(11, 0, -8), 0 },
	{ "PlanterFront", Vector3.new(10.25, 0, -13), 0 },
	{ "Boardwalk", Vector3.new(-23, 0, -2), 0 },
}

local SEA_COLOR = "#1f8fb4" -- between INKWAVE's day seaShallow #12a7b8 and seaDeep #0a4f8a
local SEA_SIZE = 2048
local KILL_SIZE = 1024
local KILL_DEPTH = 64
local BOUNDS_MIN_Y = -16 -- below the sea and the buried undersides of the ramp slabs
local BOUNDS_MAX_Y = 96 -- head room for jumps and Super Jump arcs

local function decorPieces(): { Piece }
	local alpha: { Piece } = {}
	for index, lamp in LAMPS do
		local x, z = lamp[1], lamp[2]
		for _, piece in MapKit.lamp(string.format("Lamp%d", index), x, z, 0, if x > 0 then -1 else 1) do
			table.insert(alpha, piece)
		end
	end
	for index, palm in PALMS do
		for _, piece in MapKit.palm(string.format("Palm%d", index), palm[1], palm[2], palm[3] * MapKit.StudsPerMeter, 7 + index) do
			table.insert(alpha, piece)
		end
	end
	local pieces: { Piece } = { MapKit.waterSurface(MapConventions.World.WaterSurfaceY, SEA_SIZE, SEA_COLOR) }
	for _, piece in alpha do
		table.insert(pieces, MapKit.piece(piece.Name .. "_Alpha", piece.CFrame, piece.Size, piece.Options, piece.Class))
		table.insert(pieces, MapKit.rotate180(piece, piece.Name .. "_Bravo"))
	end
	return pieces
end

--[[
	Builds the map model (unparented).
]]
function TidewaterPlaza.Create(): Model
	local model = MapKit.newMap(TidewaterPlaza.MapId, TidewaterPlaza.Metadata)
	local geometry = MapKit.buildGeometry(model, singles(), half(), "_Alpha", "_Bravo")

	local pads = TidewaterPlaza.Layout.SpawnPads
	MapKit.addSpawnPad(model, 1, pads[1], Vector3.zAxis)
	MapKit.addSpawnPad(model, 2, pads[2], -Vector3.zAxis)

	MapKit.addKillVolume(model, "SeaKillVolume", PlayerConfig.SeaDeath.Height, KILL_SIZE, KILL_DEPTH)
	MapKit.addMapBounds(model, TidewaterPlaza.Layout.Bounds, BOUNDS_MIN_Y, BOUNDS_MAX_Y)

	for _, node in BOT_NODES do
		local name, position, teamId = node[1] :: string, node[2] :: Vector3, node[3] :: number
		MapKit.addBotNode(model, name .. "_Alpha", position, teamId)
		local mirrored = Vector3.new(-position.X, position.Y, -position.Z)
		MapKit.addBotNode(model, name .. "_Bravo", mirrored, if teamId == 1 then 2 else teamId)
	end

	-- FlagBase ObjectiveMarkers (MAP_AUTHORING §10), one per team, mirrored (Chat 09B).
	for teamId, base in TidewaterPlaza.Layout.FlagBases do
		MapKit.addObjectiveMarker(model, "Flag" .. tostring(teamId), FlagConfig.MarkerKind, base, teamId)
	end

	MapKit.buildDecor(model, decorPieces())

	for _, part in geometry do
		if part.Name == "MainDeck" then
			model.PrimaryPart = part
		end
	end
	return model
end

export type BuildOptions = {
	Parent: Instance?, -- default ServerStorage.Maps
	Force: boolean?, -- install even when validation reports errors
}

--[[
	Creates, validates and installs the map. Returns a summary (part counts, dimensions, validator
	summary) or the validation report when it refuses to install.
]]
function TidewaterPlaza.Build(options: BuildOptions?): string
	local opts: BuildOptions = options or {}
	local model = TidewaterPlaza.Create()
	local report = MapValidator.Validate(model)
	if not report.Ok and not opts.Force then
		model:Destroy()
		return "NOT INSTALLED (validation failed)\n" .. MapValidator.Format(report)
	end
	MapKit.install(model, opts.Parent)
	local counts = MapKit.countParts(model)
	local bounds = TidewaterPlaza.Layout.Bounds
	return string.format(
		"Built %s: %d parts (Geometry %d, Spawns %d, Volumes %d, BotNodes %d, Decor %d); playable %d x %d studs\n%s",
		model:GetFullName(),
		counts.Total,
		counts.Geometry or 0,
		counts.Spawns or 0,
		counts.Volumes or 0,
		counts.BotNodes or 0,
		counts.Decor or 0,
		(bounds.MaxX - bounds.MinX) * MapKit.StudsPerMeter,
		(bounds.MaxZ - bounds.MinZ) * MapKit.StudsPerMeter,
		MapValidator.Format(report)
	)
end

return TidewaterPlaza
