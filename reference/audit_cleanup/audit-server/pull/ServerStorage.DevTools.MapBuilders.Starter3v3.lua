--!strict
--[[
	Starter3v3 — "Starter Arena 3v3", the Duels 3v3 map (MaxPlayers 6): the StarterArena kit on a 128 x 192
	baseplate (2026-10-20, matchmaking build; reference/matchmaking/build/maps).

	The pads are 168 studs apart. On the axis: the middle platform (24 x 24, 8 up) with a pillar on top. Alpha's
	half (Bravo's is the 180-degree turn): the middle platform's ramp east of the axis (8 up over 20), two gate
	crates in front of the deck and a crate by its west ramp; the west flank: a raised side platform (6 up, its ramp
	facing the base) and a tall lane wall between it and the middle; the east flank: a container with a box stacked
	on it near the base, a tall wall and a crate; a low wall on each side of the middle and a box near it.

	Usage (Edit mode): FreshRequire.new():Require(ServerStorage.DevTools.MapBuilders.Starter3v3).Build()
	Owner: mm-maps (matchmaking build, 2026-10-20).
]]

local StarterArena = require(script.Parent.StarterArena)

type Piece = StarterArena.Piece

local K = StarterArena
local C = StarterArena.Colors
local H = StarterArena.Heights

local Starter3v3 = {}

Starter3v3.MapId = "Starter3v3"
Starter3v3.Metadata = table.freeze({
	DisplayName = "Starter Arena 3v3",
	SupportedModes = StarterArena.SupportedModes,
	MaxPlayers = 6,
	IsTestMap = false,
})
-- Layout facts (studs), for specs and tools.
Starter3v3.Layout = table.freeze({ Width = 128, Length = 192, DeckWidth = 32, MidTop = 8 })

local MID = Starter3v3.Layout.MidTop

-- Pieces on the symmetry axis.
local function singles(): { Piece }
	return {
		K.platform("MidPlatform", -12, 12, -12, 12, MID),
		K.box("MidPillar", -2, 2, MID, MID + H.Crate, -2, 2, { Color = C.cream, Pattern = "concrete" }),
	}
end

-- Alpha's cover (the kit adds the boundary and the spawn base).
local function half(): { Piece }
	return {
		-- the middle platform's ramp (Bravo's comes up the other side)
		K.ramp("MidRamp", 2, 12, -32, -12, MID, "+Z"),
		-- cover in front of the deck
		K.crate("GateCrateWest", -28, -22, -66, -60),
		K.crate("GateCrateEast", 22, 28, -66, -60),
		K.crate("BaseCrate", -42, -36, -80, -74),
		-- west flank: a raised side platform against the wall (its ramp facing the base), a lane wall beside it
		K.platform("SidePlatform", -62, -44, -36, -16, 6, C.lav),
		K.ramp("SidePlatformRamp", -58, -48, -52, -36, 6, "+Z"),
		K.tallWall("LaneWall", -34, -32, -60, -42),
		-- east flank: a container with a box on it near the base, a tall wall, a crate
		K.container("Container", 46, 56, -80, -66),
		K.container("ContainerStack", 48, 54, -77, -69, H.Crate, C.rust),
		K.tallWall("FlankWall", 40, 42, -46, -26),
		K.crate("FlankCrate", 50, 56, -44, -38),
		-- around the middle
		K.lowWall("LowWallWest", -26, -12, -24, -22.8),
		K.lowWall("LowWallEast", 16, 28, -42, -40.8),
		K.container("MidBox", 24, 30, -14, -8, nil, C.rust),
	}
end

-- Bot hints on walkable tops (studs; the kit adds the deck's and mirrors them all).
local BOT_NODES: { { any } } = {
	{ "GateWest", Vector3.new(-25, 0, -69) },
	{ "GateEast", Vector3.new(25, 0, -69) },
	{ "BaseCrateFront", Vector3.new(-39, 0, -71) },
	{ "ContainerWest", Vector3.new(42, 0, -73) },
	{ "ContainerStackTop", Vector3.new(51, 2 * H.Crate, -73) },
	{ "SideRampFoot", Vector3.new(-53, 0, -55) },
	{ "SidePlatformTop", Vector3.new(-53, 6, -26) },
	{ "LaneWallEast", Vector3.new(-29, 0, -51) },
	{ "MidRampFoot", Vector3.new(7, 0, -35) },
	{ "MidTop", Vector3.new(-7, MID, -7) },
	{ "FlankWallEast", Vector3.new(48, 0, -32) },
	{ "LowWallWestSouth", Vector3.new(-19, 0, -27) },
	{ "LowWallEastSouth", Vector3.new(22, 0, -45) },
	{ "MidBoxSouth", Vector3.new(27, 0, -17) },
	{ "WestLane", Vector3.new(-36, 0, -6) },
}

function Starter3v3.Spec(): StarterArena.Spec
	local layout = Starter3v3.Layout
	return {
		MapId = Starter3v3.MapId,
		Metadata = Starter3v3.Metadata,
		Width = layout.Width,
		Length = layout.Length,
		DeckWidth = layout.DeckWidth,
		Singles = singles(),
		Half = half(),
		BotNodes = BOT_NODES,
	}
end

-- The map model, unparented.
function Starter3v3.Create(): Model
	return StarterArena.Create(Starter3v3.Spec())
end

-- Creates, validates and installs ServerStorage.Maps.Starter3v3 (see StarterArena.Build).
function Starter3v3.Build(options: StarterArena.BuildOptions?): string
	return StarterArena.Build(Starter3v3.Spec(), options)
end

return Starter3v3
