--!strict
--[[
	Starter1v1 — "Starter Arena 1v1", the Duels 1v1 map (MaxPlayers 2): the StarterArena kit on a 96 x 128
	baseplate (2026-10-20, matchmaking build; reference/matchmaking/build/maps).

	Small, so the two fighters meet in seconds: the pads are 104 studs apart, about 2 s of running to the middle.
	On the axis: the middle platform (16 x 16, 6 up) with a pillar on top that breaks the deck-to-deck sight line.
	Alpha's half (Bravo's is the 180-degree turn): the middle platform's ramp east of the axis, two gate crates in
	front of the deck, a raised side platform on the west flank (6 up, its ramp facing the base), a tall wall on
	the east flank, a low wall and a box near the middle.

	Usage (Edit mode): FreshRequire.new():Require(ServerStorage.DevTools.MapBuilders.Starter1v1).Build()
	Owner: mm-maps (matchmaking build, 2026-10-20).
]]

local StarterArena = require(script.Parent.StarterArena)

type Piece = StarterArena.Piece

local K = StarterArena
local C = StarterArena.Colors
local H = StarterArena.Heights

local Starter1v1 = {}

Starter1v1.MapId = "Starter1v1"
Starter1v1.Metadata = table.freeze({
	DisplayName = "Starter Arena 1v1",
	SupportedModes = StarterArena.SupportedModes,
	MaxPlayers = 2,
	IsTestMap = false,
})
-- Layout facts (studs), for specs and tools.
Starter1v1.Layout = table.freeze({ Width = 96, Length = 128, DeckWidth = 24, MidTop = 6 })

local MID = Starter1v1.Layout.MidTop

-- Pieces on the symmetry axis.
local function singles(): { Piece }
	return {
		K.platform("MidPlatform", -8, 8, -8, 8, MID),
		K.box("MidPillar", -2, 2, MID, MID + H.Crate, -2, 2, { Color = C.cream, Pattern = "concrete" }),
	}
end

-- Alpha's cover (the kit adds the boundary and the spawn base).
local function half(): { Piece }
	return {
		-- the middle platform's ramp (Bravo's comes up the other side)
		K.ramp("MidRamp", 0, 8, -24, -8, MID, "+Z"),
		-- cover in front of the deck
		K.crate("GateCrateWest", -22, -16, -36, -30),
		K.crate("GateCrateEast", 16, 22, -36, -30),
		-- west flank: a raised side platform against the wall, its ramp facing the base
		K.platform("SidePlatform", -46, -32, -24, -8, 6, C.lav),
		K.ramp("SidePlatformRamp", -44, -36, -40, -24, 6, "+Z"),
		-- east flank: a tall wall across the long flank sight line
		K.tallWall("FlankWall", 30, 32, -30, -14),
		-- near the middle
		K.lowWall("LowWall", -18, -6, -16, -14.8),
		K.container("MidBox", 18, 24, -10, -4, nil, C.rust),
	}
end

-- Bot hints on walkable tops (studs; the kit adds the deck's and mirrors them all).
local BOT_NODES: { { any } } = {
	{ "GateWest", Vector3.new(-19, 0, -39) },
	{ "GateEast", Vector3.new(19, 0, -39) },
	{ "SideRampFoot", Vector3.new(-40, 0, -43) },
	{ "SidePlatformTop", Vector3.new(-39, 6, -16) },
	{ "MidRampFoot", Vector3.new(4, 0, -27) },
	{ "MidTop", Vector3.new(-5, MID, -5) },
	{ "FlankWallEast", Vector3.new(38, 0, -22) },
	{ "LowWallSouth", Vector3.new(-12, 0, -19) },
	{ "MidBoxSouth", Vector3.new(21, 0, -13) },
	{ "WestLane", Vector3.new(-27, 0, -4) },
}

function Starter1v1.Spec(): StarterArena.Spec
	local layout = Starter1v1.Layout
	return {
		MapId = Starter1v1.MapId,
		Metadata = Starter1v1.Metadata,
		Width = layout.Width,
		Length = layout.Length,
		DeckWidth = layout.DeckWidth,
		Singles = singles(),
		Half = half(),
		BotNodes = BOT_NODES,
	}
end

-- The map model, unparented.
function Starter1v1.Create(): Model
	return StarterArena.Create(Starter1v1.Spec())
end

-- Creates, validates and installs ServerStorage.Maps.Starter1v1 (see StarterArena.Build).
function Starter1v1.Build(options: StarterArena.BuildOptions?): string
	return StarterArena.Build(Starter1v1.Spec(), options)
end

return Starter1v1
