--!strict
--[[
	TeamConfig — team identities, ink palettes and free-for-all owner colours.

	Team ids are fixed (Documentation/ARCHITECTURE.md §7): 0 = none/neutral, 1 = Alpha, 2 = Bravo.
	A match picks one palette; its two inks colour team 1 and team 2 and its ink names are the team
	display names (INKWAVE shows "Tangerine vs Cobalt"). Free-for-all combatants get their own paint
	owner slot (1..N) coloured from FreeForAllColors (cycled when there are more owners than colours).
	The colourblind palette is applied client-side as a visual remap only; the server always
	replicates the match palette.

	Values: INKWAVE @ 53b9aa3 src/config.js (TEAM_PALETTES, COLORBLIND_PALETTE, TEAM_NAMES).
	Owner: Chat 09.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type Palette = {
	Id: string,
	Colors: { Color3 }, -- [1] = team 1 (Alpha) ink, [2] = team 2 (Bravo) ink
	Names: { string }, -- ink names shown as team names ("Tangerine", "Cobalt")
}

export type TeamInfo = {
	Id: number,
	Name: string, -- fixed identifier used by logs and tools ("Alpha", "Bravo")
}

export type TeamConfig = {
	NeutralTeamId: number,
	MaxTeams: number,
	Teams: { TeamInfo },
	DefaultTeamType: "Teams" | "FreeForAll",
	DefaultTeamCount: number,
	DefaultPaletteId: string,
	Palettes: { Palette },
	ColorblindPalette: Palette,
	NeutralColor: Color3,
	UnknownOwnerColor: Color3,
	FreeForAllColors: { Color3 },
	MaxPaintOwnerId: number,
}

local function palette(id: string, colorA: string, colorB: string, nameA: string, nameB: string): Palette
	return {
		Id = id,
		Colors = { Color3.fromHex(colorA), Color3.fromHex(colorB) },
		Names = { nameA, nameB },
	}
end

local config: TeamConfig = {
	NeutralTeamId = 0,
	-- Palettes carry two inks, so team modes support exactly two teams for now.
	MaxTeams = 2,
	Teams = {
		{ Id = 1, Name = "Alpha" },
		{ Id = 2, Name = "Bravo" },
	},

	-- The setup TeamService runs until a match configures it (bare playtests, lobby).
	DefaultTeamType = "Teams",
	DefaultTeamCount = 2,
	DefaultPaletteId = "TangerineCobalt",

	Palettes = {
		palette("TangerineCobalt", "#ff8a14", "#2f5bff", "Tangerine", "Cobalt"),
		palette("BubblegumMint", "#ff3f9e", "#18d48c", "Bubblegum", "Mint"),
		palette("LemonGrape", "#f2e312", "#8a3cff", "Lemon", "Grape"),
		palette("AquaCherry", "#10d2e6", "#ff4150", "Aqua", "Cherry"),
		palette("LimeMagenta", "#a6f01a", "#e02cd8", "Lime", "Magenta"),
	},
	-- Yellow vs blue is safe for all common colour-vision deficiencies (client-side remap only).
	ColorblindPalette = palette("SunSea", "#ffd21a", "#2a52ff", "Sun", "Sea"),

	NeutralColor = Color3.fromRGB(206, 209, 216), -- unpainted surfaces / no team in UI
	UnknownOwnerColor = Color3.fromRGB(128, 128, 128), -- an owner id nobody holds

	-- Free-for-all owner slots, ordered so neighbouring slots contrast strongly.
	FreeForAllColors = {
		Color3.fromHex("#ff8a14"), -- tangerine
		Color3.fromHex("#2f5bff"), -- cobalt
		Color3.fromHex("#18d48c"), -- mint
		Color3.fromHex("#ff3f9e"), -- bubblegum
		Color3.fromHex("#f2e312"), -- lemon
		Color3.fromHex("#8a3cff"), -- grape
		Color3.fromHex("#10d2e6"), -- aqua
		Color3.fromHex("#ff4150"), -- cherry
		Color3.fromHex("#a6f01a"), -- lime
		Color3.fromHex("#e02cd8"), -- magenta
	},

	-- Gameplay paint stores owners as u8 (Types/Core.PaintOwnerId).
	MaxPaintOwnerId = 255,
}

return Immutable.deepFreeze(config)
