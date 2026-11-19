--!strict
--[[
	Starter4v4 — "Starter Arena 4v4", the Duels 4v4 map (MaxPlayers 8), the largest starter arena: the StarterArena
	kit on a 160 x 224 baseplate (2026-10-20, matchmaking build; reference/matchmaking/build/maps).

	Three lanes: tall divider walls (11.2, climbable) split the west flank, the middle and the east flank, with wide
	gaps around the centre. The pads are 200 studs apart. On the axis: the middle platform (28 x 28, 8 up) with a
	pillar on top. Alpha's half (Bravo's is the 180-degree turn): the middle platform's ramp east of the axis, two
	gate crates in front of the deck; the west flank: a raised side platform against the wall (6 up, its ramp
	facing the base) and a crate near the base; the east flank: a container with a box stacked on it near the base,
	a crate and a low wall; the middle lane: a low wall on each side, a crate and a box.

	Usage (Edit mode): FreshRequire.new():Require(ServerStorage.DevTools.MapBuilders.Starter4v4).Build()
	Owner: mm-maps (matchmaking build, 2026-10-20).
]]

local StarterArena = require(script.Parent.StarterArena)

type Piece = StarterArena.Piece

local K = StarterArena
local C = StarterArena.Colors
local H = StarterArena.Heights

local Starter4v4 = {}

Starter4v4.MapId = "Starter4v4"
Starter4v4.Metadata = table.freeze({
	DisplayName = "Starter Arena 4v4",
	SupportedModes = StarterArena.SupportedModes,
	MaxPlayers = 8,
	IsTestMap = false,
})
-- Layout facts (studs), for specs and tools.
Starter4v4.Layout = table.freeze({ Width = 160, Length = 224, DeckWidth = 40, MidTop = 8 })

local MID = Starter4v4.Layout.MidTop

-- Pieces on the symmetry axis.
local function singles(): { Piece }
	return {
		K.platform("MidPlatform", -14, 14, -14, 14, MID),
		K.box("MidPillar", -3, 3, MID, MID + H.Crate, -3, 3, { Color = C.cream, Pattern = "concrete" }),
	}
end

-- Alpha's cover (the kit adds the boundary and the spawn base).
local function half(): { Piece }
	return {
		-- the middle platform's ramp (Bravo's comes up the other side)
		K.ramp("MidRamp", 2, 14, -34, -14, MID, "+Z"),
		-- cover in front of the deck
		K.crate("GateCrateWest", -32, -26, -82, -76),
		K.crate("GateCrateEast", 26, 32, -82, -76),
		-- the lane dividers (Bravo's halves close the other ends of the lanes)
		K.tallWall("DividerWest", -38, -36, -68, -40),
		K.tallWall("DividerEast", 36, 38, -56, -28),
		-- west flank: a raised side platform against the wall (its ramp facing the base), a crate near the base
		K.platform("SidePlatform", -78, -56, -44, -20, 6, C.lav),
		K.ramp("SidePlatformRamp", -74, -62, -60, -44, 6, "+Z"),
		K.crate("WestCrate", -54, -48, -90, -84),
		-- east flank: a container with a box on it near the base, a crate, a low wall
		K.container("Container", 58, 68, -92, -76),
		K.container("ContainerStack", 60, 66, -89, -81, H.Crate, C.rust),
		K.crate("FlankCrate", 50, 56, -46, -40),
		K.lowWall("FlankLowWall", 60, 72, -26, -24.8),
		-- the middle lane
		K.lowWall("LowWallWest", -28, -14, -30, -28.8),
		K.lowWall("LowWallEast", 16, 30, -48, -46.8),
		K.crate("MidCrate", -22, -16, -60, -54),
		K.container("MidBox", 24, 30, -16, -10, nil, C.rust),
	}
end

-- Bot hints on walkable tops (studs; the kit adds the deck's and mirrors them all).
local BOT_NODES: { { any } } = {
	{ "GateWest", Vector3.new(-29, 0, -85) },
	{ "GateEast", Vector3.new(29, 0, -85) },
	{ "WestCrateFront", Vector3.new(-51, 0, -81) },
	{ "ContainerWest", Vector3.new(54, 0, -84) },
	{ "ContainerStackTop", Vector3.new(63, 2 * H.Crate, -85) },
	{ "SideRampFoot", Vector3.new(-68, 0, -63) },
	{ "SidePlatformTop", Vector3.new(-67, 6, -30) },
	{ "DividerWestEast", Vector3.new(-33, 0, -54) },
	{ "DividerEastWest", Vector3.new(33, 0, -42) },
	{ "MidRampFoot", Vector3.new(8, 0, -37) },
	{ "MidTop", Vector3.new(-8, MID, -8) },
	{ "FlankCrateSouth", Vector3.new(53, 0, -49) },
	{ "FlankLowWallSouth", Vector3.new(66, 0, -29) },
	{ "LowWallWestSouth", Vector3.new(-21, 0, -33) },
	{ "LowWallEastSouth", Vector3.new(23, 0, -51) },
	{ "MidCrateFront", Vector3.new(-19, 0, -51) },
	{ "MidBoxSouth", Vector3.new(27, 0, -19) },
	{ "WestLane", Vector3.new(-46, 0, -8) },
	{ "EastLane", Vector3.new(46, 0, -10) },
}

function Starter4v4.Spec(): StarterArena.Spec
	local layout = Starter4v4.Layout
	return {
		MapId = Starter4v4.MapId,
		Metadata = Starter4v4.Metadata,
		Width = layout.Width,
		Length = layout.Length,
		DeckWidth = layout.DeckWidth,
		Singles = singles(),
		Half = half(),
		BotNodes = BOT_NODES,
	}
end

-- The map model, unparented.
function Starter4v4.Create(): Model
	return StarterArena.Create(Starter4v4.Spec())
end

-- Creates, validates and installs ServerStorage.Maps.Starter4v4 (see StarterArena.Build).
function Starter4v4.Build(options: StarterArena.BuildOptions?): string
	return StarterArena.Build(Starter4v4.Spec(), options)
end

return Starter4v4
