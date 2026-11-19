--!strict
--[[
	ModeCatalog — display metadata for every game mode (menus, playlists, HUD, results).

	This is presentation data only: rules live in each server ModeDefinition (Server/Modes) and are
	validated by ModeService. Catalog Ids are the canonical mode Ids; a ModeDefinition must use the
	same Id as its catalog entry (Documentation/MODE_API.md §6).
	Owner: Chat 09.
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type TeamType = "Teams" | "FreeForAll"

export type ModeCatalogEntry = {
	Id: string,
	DisplayName: string,
	ShortName: string, -- compact label for badges and playlist chips
	Description: string,
	TeamType: TeamType,
	TeamCount: number, -- 0 for free-for-all
	PlayersLabel: string, -- "4v4", "1v1 / 2v2", "6-10 players"
	UsesTurf: boolean, -- turf coverage decides the result
	Hidden: boolean, -- development/test modes never shown in menus
	SortOrder: number,
	AccentColor: Color3,
	Icon: string, -- image asset id; "" until UI art exists
}

local ENTRIES: { ModeCatalogEntry } = {
	{
		Id = "TurfWar",
		DisplayName = "Turf War",
		ShortName = "Turf",
		Description = "Ink the most ground before time runs out. Walls do not count; the floor does.",
		TeamType = "Teams",
		TeamCount = 2,
		PlayersLabel = "4v4",
		UsesTurf = true,
		Hidden = false,
		SortOrder = 10,
		AccentColor = Color3.fromHex("#a6f01a"),
		Icon = "",
	},
	{
		Id = "TeamDeathmatch",
		DisplayName = "Team Deathmatch",
		ShortName = "TDM",
		Description = "Splat the other team. First to the splat limit, or the most splats at time, wins.",
		TeamType = "Teams",
		TeamCount = 2,
		PlayersLabel = "4v4",
		UsesTurf = false,
		Hidden = false,
		SortOrder = 20,
		AccentColor = Color3.fromHex("#ff4150"),
		Icon = "",
	},
	{
		Id = "CaptureTheFlag",
		DisplayName = "Capture the Flag",
		ShortName = "CTF",
		-- (2026-10-11) a capture no longer needs the own flag at home (FlagConfig.RequireOwnFlagHome)
		Description = "Steal the enemy flag and bring it to your base to score.",
		TeamType = "Teams",
		TeamCount = 2,
		PlayersLabel = "4v4",
		UsesTurf = false,
		Hidden = false,
		SortOrder = 30,
		AccentColor = Color3.fromHex("#2f5bff"),
		Icon = "",
	},
	{
		Id = "FreeForAll",
		DisplayName = "Free-for-all",
		ShortName = "FFA",
		Description = "Every inkling for themselves. Your ink is friendly only to you.",
		TeamType = "FreeForAll",
		TeamCount = 0,
		PlayersLabel = "6-10 players",
		UsesTurf = false,
		Hidden = false,
		SortOrder = 40,
		AccentColor = Color3.fromHex("#f2e312"),
		Icon = "",
	},
	{
		Id = "GunGame",
		DisplayName = "Gun Game",
		ShortName = "Gun Game",
		Description = "Every splat moves you up the weapon ladder. First through the ladder wins.",
		TeamType = "FreeForAll",
		TeamCount = 0,
		PlayersLabel = "6-10 players",
		UsesTurf = false,
		Hidden = false,
		SortOrder = 50,
		AccentColor = Color3.fromHex("#8a3cff"),
		Icon = "",
	},
	{
		Id = "Duel",
		DisplayName = "Duels",
		ShortName = "Duel",
		Description = "Short rounds of 1v1 to 4v4. Win the rounds, win the duel.",
		TeamType = "Teams",
		TeamCount = 2,
		PlayersLabel = "1v1 – 4v4", -- (matchmaking 2026-10-20) was "1v1 / 2v2"
		UsesTurf = false,
		Hidden = false,
		SortOrder = 60,
		AccentColor = Color3.fromHex("#10d2e6"),
		Icon = "",
	},
	{
		Id = "Dummy",
		DisplayName = "Dummy",
		ShortName = "Dummy",
		Description = "Framework test mode: team splats to a score limit or most splats at time.",
		TeamType = "Teams",
		TeamCount = 2,
		PlayersLabel = "1-8 players",
		UsesTurf = false,
		Hidden = true,
		SortOrder = 1000,
		AccentColor = Color3.fromHex("#9aa0ad"),
		Icon = "",
	},
}

local byId: { [string]: ModeCatalogEntry } = {}
for _, entry in ENTRIES do
	byId[entry.Id] = entry
end

local sorted = table.clone(ENTRIES)
table.sort(sorted, function(a, b)
	if a.SortOrder ~= b.SortOrder then
		return a.SortOrder < b.SortOrder
	end
	return a.Id < b.Id
end)

Immutable.deepFreeze(ENTRIES)
table.freeze(byId)
table.freeze(sorted)

local ModeCatalog = {}

-- Entry for a mode id, or nil for an unknown id.
function ModeCatalog.Get(modeId: string): ModeCatalogEntry?
	return byId[modeId]
end

-- Entries in menu order. Hidden (development) modes are included only when asked for.
function ModeCatalog.GetAll(includeHidden: boolean?): { ModeCatalogEntry }
	local list: { ModeCatalogEntry } = {}
	for _, entry in sorted do
		if includeHidden or not entry.Hidden then
			table.insert(list, entry)
		end
	end
	return list
end

-- Display name for UI; falls back to the id so an uncatalogued mode still shows something.
function ModeCatalog.GetDisplayName(modeId: string): string
	local entry = byId[modeId]
	return if entry then entry.DisplayName else modeId
end

return table.freeze(ModeCatalog)
