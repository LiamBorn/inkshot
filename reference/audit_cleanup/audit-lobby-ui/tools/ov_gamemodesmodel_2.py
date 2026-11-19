# Overnight decisions (2026-11-13, the user's blanket permission via the lead; CHANGES.md "Overnight decisions"),
# GamemodesController.GamemodesModel, round 2 (after Modular #46): the Ranked card's level comes from
# RankedConfig.AntiFarm.MinLevel (5 today, was a copied 100) and it stays locked while ranked can't be queued here (storage
# off, or no queueable ranked playlist outside Studio: the case today); the FFA row's map is its playlist's
# (QueueConfig.QuickFreeForAll.MapPool: Testing Map, was "Tidewater"); "no parties" shows only for a playlist whose
# MaxPartySize is 1 (FFA allows parties since 11-08).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesModel"
HUNKS = [
    (
        """local function chipOf(queueId: string): string
    local p = Playlists[queueId]
    return if p.TeamSize == 0 then p.MaxPlayers .. " players" else p.TeamSize .. "v" .. p.TeamSize
end""",
        """local function chipOf(queueId: string): string
    local p = Playlists[queueId]
    return if p.TeamSize == 0 then p.MaxPlayers .. " players" else p.TeamSize .. "v" .. p.TeamSize
end
-- (2026-11-13, overnight decision via the lead) a row's map: its playlist's first map (QueueConfig MapPool), by name
local function mapOf(queueId: string): string
    local pool = Playlists[queueId].MapPool
    return GamemodesModel.mapName(if type(pool) == "table" then pool[1] else nil)
end
-- (2026-11-13, overnight decision via the lead) the Ranked lock from its owners: the level RankedConfig.AntiFarm.MinLevel,
-- and locked whenever ranked can't be queued here (storage off, or no queueable ranked playlist outside Studio)
local RankedConfig = require(game:GetService("ReplicatedStorage").Shared.Config.RankedConfig) :: any
local RANKED_LEVEL: number = RankedConfig.AntiFarm.MinLevel
local function rankedOpen(): boolean
    if RankedConfig.Storage.UseDataStores ~= true then
        return false
    end
    for _, p in Playlists do
        if p.Ranked == true and p.Queueable == true and p.StudioOnly ~= true then
            return true
        end
    end
    return false
end""",
    ),
    (
        """Map = "Tidewater", Size = sizeOf("QuickFreeForAll") }),""",
        """Map = mapOf("QuickFreeForAll"), Size = sizeOf("QuickFreeForAll") }),""",
    ),
    (
        """Row = "Reach level 100 to unlock",
            Rule = "Season 1. Locked until you reach level 100.", Locked = true }),""",
        """Row = "Reach level " .. RANKED_LEVEL .. " to unlock",
            Rule = "Season 1. Locked until you reach level " .. RANKED_LEVEL .. ".", Locked = not rankedOpen() }),""",
    ),
    (
        """    RankedLevel = 100,""",
        """    RankedLevel = RANKED_LEVEL, -- (overnight decision) RankedConfig.AntiFarm.MinLevel (was a copied 100)""",
    ),
    (
        """        local players = "Up to 4 players " .. DOT .. " bots fill the rest" .. (if m.Size == 0 then " " .. DOT .. " no parties" else "")""",
        """        -- (overnight decision) "no parties" only where the playlist takes no parties (MaxPartySize 1; FFA takes them since 11-08)
        local queueId = GamemodesModel.queueOf(card)
        local playlist = if queueId ~= nil then Playlists[queueId] else nil
        local solo = playlist ~= nil and (playlist.MaxPartySize or 1) <= 1
        local players = "Up to 4 players " .. DOT .. " bots fill the rest" .. (if solo then " " .. DOT .. " no parties" else "")""",
    ),
]
