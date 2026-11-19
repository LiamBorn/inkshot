EDITS = [
    (
        "\tDisplayName: string?,\n\tAvatarUserId: number?,\n}\n\nexport type ShowcaseTeam = {",
        "\tDisplayName: string?,\n\tAvatarUserId: number?,\n"
        "\t-- (top 3 show, t3-server, 2026-10-21, additive; reference/top3_show/build/CONTRACT.md \"Data\") the player's\n"
        "\t-- lifetime splats once this match is granted (the profile's Stats.Kills before the grant + LifetimeAdd) and the\n"
        "\t-- splats this match adds to them (its Kills, whole, up to ProgressionConfig.MatchStatCaps.Kills; 0 when the\n"
        "\t-- match grants nothing). Both nil for bots and players without a loaded profile (the Top 3 plate folds the line).\n"
        "\tLifetime: number?,\n\tLifetimeAdd: number?,\n}\n\nexport type ShowcaseTeam = {",
    ),
    (
        "\tTeams: { ShowcaseTeam }, -- team totals, TeamId order; empty in free-for-all\n}",
        "\tTeams: { ShowcaseTeam }, -- team totals, TeamId order; empty in free-for-all\n"
        "\t-- (top 3 show, 2026-10-21, additive) where the Top 3 stand: a part's name under the map's Showcase/Top3 folder\n"
        "\t-- (Shared/Maps/Top3Spots), the same for every client; nil = no spot on this map (the stage's fallback)\n"
        "\tSpot: string?,\n}",
    ),
]
