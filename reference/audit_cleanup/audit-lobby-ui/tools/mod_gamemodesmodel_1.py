# Modular (2026-11-13, client_ui_lobby#46), GamemodesController.GamemodesModel: the Minimal rows' team sizes, chips and
# the free-for-all lobby size read QueueConfig's playlists (the cards' own QueueIds) instead of copies; the same values
# today (4 / 4 / 0 and 1..4; "4v4", "8 players"). Map names, the Ranked level and the party wording are left (listed).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesModel"
HUNKS = [
    (
        """local function mode(m: MinimalMode): MinimalMode
    return table.freeze(m)
end""",
        """local function mode(m: MinimalMode): MinimalMode
    return table.freeze(m)
end

-- (2026-11-13, audit Modular client_ui_lobby#46) team sizes and the free-for-all lobby size: QueueConfig.Playlists
local Playlists = (require(game:GetService("ReplicatedStorage").Shared.Config.QueueConfig) :: any).Playlists
local function sizeOf(queueId: string): number
    return Playlists[queueId].TeamSize
end
local function chipOf(queueId: string): string
    local p = Playlists[queueId]
    return if p.TeamSize == 0 then p.MaxPlayers .. " players" else p.TeamSize .. "v" .. p.TeamSize
end""",
    ),
    (
        """Icon = "flag", Chip = "4v4",""",
        """Icon = "flag", Chip = chipOf("QuickCaptureTheFlag"),""",
    ),
    (
        """Map = "Tidewater", Size = 4 }),
        mode({ Card = "TeamDeathmatchCard\"""",
        """Map = "Tidewater", Size = sizeOf("QuickCaptureTheFlag") }),
        mode({ Card = "TeamDeathmatchCard\"""",
    ),
    (
        """Icon = "users", Chip = "4v4",""",
        """Icon = "users", Chip = chipOf("QuickTeamDeathmatch"),""",
    ),
    (
        """Map = "Tidewater", Size = 4 }),
        mode({ Card = "FreeForAllCard\"""",
        """Map = "Tidewater", Size = sizeOf("QuickTeamDeathmatch") }),
        mode({ Card = "FreeForAllCard\"""",
    ),
    (
        """Icon = "target", Chip = "8 players",""",
        """Icon = "target", Chip = chipOf("QuickFreeForAll"),""",
    ),
    (
        """Map = "Tidewater", Size = 0 }),""",
        """Map = "Tidewater", Size = sizeOf("QuickFreeForAll") }),""",
    ),
    (
        """Map = "Starter Arena 1v1", Size = 1 }),""",
        """Map = "Starter Arena 1v1", Size = sizeOf("Duels1v1") }),""",
    ),
    (
        """Map = "Starter Arena 2v2", Size = 2 }),""",
        """Map = "Starter Arena 2v2", Size = sizeOf("Duels2v2") }),""",
    ),
    (
        """Map = "Starter Arena 3v3", Size = 3 }),""",
        """Map = "Starter Arena 3v3", Size = sizeOf("Duels3v3") }),""",
    ),
    (
        """Map = "Starter Arena 4v4", Size = 4 }),""",
        """Map = "Starter Arena 4v4", Size = sizeOf("Duels4v4") }),""",
    ),
    (
        """        local teams = if m.Size == 0 then "No teams " .. DOT .. " 8 players" else ("%d v %d"):format(m.Size :: number, m.Size :: number)""",
        """        -- (audit Modular client_ui_lobby#46) the free-for-all lobby size from its playlist
        local teams = if m.Size == 0 then "No teams " .. DOT .. " " .. chipOf("QuickFreeForAll") else ("%d v %d"):format(m.Size :: number, m.Size :: number)""",
    ),
]
