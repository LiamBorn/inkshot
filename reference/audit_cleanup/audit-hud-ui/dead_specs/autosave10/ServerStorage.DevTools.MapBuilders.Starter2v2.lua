--!strict
--[[
	Starter2v2 — "Starter Arena 2v2", the Duels 2v2 map (MaxPlayers 4): the StarterArena kit on a 112 x 160
	baseplate (2026-10-20, matchmaking build; reference/matchmaking/build/maps).

	The pads are 136 studs apart. On the axis: the middle platform (20 x 20, 6 up) with a pillar on top. Alpha's
	half (Bravo's is the 180-degree turn): the middle platform's ramp east of the axis, two gate crates in front of
	the deck and a crate by its west ramp, a raised side platform on the west flank (6 up, its ramp facing the
	base), a tall wall and a container on the east flank, a low wall on each side of the middle and a box near it.

	Usage (Edit mode): FreshRequire.new():Require(ServerStorage.DevTools.MapBuilders.Starter2v2).Build()
	Owner: mm-maps (matchmaking build, 2026-10-20).
]]

local StarterArena = require(script.Parent.StarterArena)

type Piece = StarterArena.Piece

local K = StarterArena
local C = StarterArena.Colors
local H = StarterArena.Heights

local Starter2v2 = {}

Starter2v2.MapId = "Starter2v2"
Starter2v2.Metadata = table.freeze({
	DisplayName = "Starter Arena 2v2",
	SupportedModes = StarterArena.SupportedModes,
	MaxPlayers = 4,
	IsTestMap = false,
})
-- Layout facts (studs), for specs and tools.
Starter2v2.Layout = table.freeze({ Width = 112, Length = 160, DeckWidth = 28, MidTop = 6 })

local MID = Starter2v2.Layout.MidTop

-- Pieces on the symmetry axis.
local function singles(): { Piece }
	return {
		K.platform("MidPlatform", -10, 10, -10, 10, MID),
		K.box("MidPillar", -2, 2, MID, MID + H.Crate, -2, 2, { Color = C.cream, Pattern = "concrete" }),
	}
end

-- Alpha's cover (the kit adds the boundary and the spawn base).
local function half(): { Piece }
	return {
		-- the middle platform's ramp (Bravo's comes up the other side)
		K.ramp("MidRamp", 2, 10, -26, -10, MID, "+Z"),
		-- cover in front of the deck
		K.crate("GateCrateWest", -26, -20, -50, -44),
		K.crate("GateCrateEast", 20, 26, -50, -44),
		K.crate("BaseCrate", -38, -32, -64, -58),
		-- west flank: a raised side platform against the wall, its ramp facing the base
		K.platform("SidePlatform", -54, -38, -30, -12, 6, C.lav),
		K.ramp("SidePlatformRamp", -50, -42, -46, -30, 6, "+Z"),
		-- east flank: a tall wall across the flank sight line, a container near the base
		K.tallWall("FlankWall", 34, 36, -38, -20),
		K.container("Container", 40, 48, -66, -54),
		-- around the middle
		K.lowWall("LowWallWest", -24, -10, -20, -18.8),
		K.lowWall("LowWallEast", 14, 26, -34, -32.8),
		K.container("MidBox", 22, 28, -12, -6, nil, C.rust),
	}
end

-- Bot hints on walkable tops (studs; the kit adds the deck's and mirrors them all).
local BOT_NODES: { { any } } = {
	{ "GateWest", Vector3.new(-23, 0, -53) },
	{ "GateEast", Vector3.new(23, 0, -53) },
	{ "BaseCrateFront", Vector3.new(-35, 0, -55) },
	{ "ContainerWest", Vector3.new(36, 0, -60) },
	{ "SideRampFoot", Vector3.new(-46, 0, -49) },
	{ "SidePlatformTop", Vector3.new(-46, 6, -20) },
	{ "MidRampFoot", Vector3.new(6, 0, -29) },
	{ "MidTop", Vector3.new(-6, MID, -6) },
	{ "FlankWallEast", Vector3.new(44, 0, -28) },
	{ "LowWallWestSouth", Vector3.new(-17, 0, -23) },
	{ "LowWallEastSouth", Vector3.new(20, 0, -37) },
	{ "MidBoxSouth", Vector3.new(25, 0, -15) },
	{ "WestLane", Vector3.new(-31, 0, -4) },
}

function Starter2v2.Spec(): StarterArena.Spec
	local layout = Starter2v2.Layout
	return {
		MapId = Starter2v2.MapId,
		Metadata = Starter2v2.Metadata,
		Width = layout.Width,
		Length = layout.Length,
		DeckWidth = layout.DeckWidth,
		Singles = singles(),
		Half = half(),
		BotNodes = BOT_NODES,
	}
end

-- The map model, unparented.
function Starter2v2.Create(): Model
	return StarterArena.Create(Starter2v2.Spec())
end

-- Creates, validates and installs ServerStorage.Maps.Starter2v2 (see StarterArena.Build).
function Starter2v2.Build(options: StarterArena.BuildOptions?): string
	return StarterArena.Build(Starter2v2.Spec(), options)
end

return Starter2v2
