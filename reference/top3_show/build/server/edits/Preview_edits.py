EDITS = [
    (
        "local SHOW_WEAPONS = { \"InkAK\", \"InkSniper\", \"InkShotgun\", \"InkBurstRifle\", \"InkRPG\" }\n",
        "local SHOW_WEAPONS = { \"InkAK\", \"InkSniper\", \"InkShotgun\", \"InkBurstRifle\", \"InkRPG\" }\n"
        "-- (top 3 show, t3-server, 2026-10-21) each combatant's lifetime splats once the match is granted (Showcase Lifetime;\n"
        "-- LifetimeAdd = its splats this match); carlos (#3, a bot, rank 2 here) has none, so its plate folds that line\n"
        "local SHOW_LIFETIME: { [number]: number } = { [1] = 1066, [2] = 2417, [4] = 52, [5] = 731 }\n",
    ),
    (
        "-- place has them, else the default weights and the fallback award.\n",
        "-- place has them, else the default weights and the fallback award. (top 3 show, 2026-10-21) Plus each entry's\n"
        "-- Lifetime / LifetimeAdd (SHOW_LIFETIME) and the Spot on Tidewater (AlphaStage, Shared/Maps/Top3Spots).\n",
    ),
    (
        "\t\t\tWeaponId = SHOW_WEAPONS[rank],\n"
        "\t\t\tAwards = awards,\n"
        "\t\t\tAwardValues = values,\n"
        "\t\t\tDisplayName = row.DisplayName,\n"
        "\t\t})\n",
        "\t\t\tWeaponId = SHOW_WEAPONS[rank],\n"
        "\t\t\tAwards = awards,\n"
        "\t\t\tAwardValues = values,\n"
        "\t\t\tDisplayName = row.DisplayName,\n"
        "\t\t\tLifetime = SHOW_LIFETIME[row.CombatantId],\n"
        "\t\t\tLifetimeAdd = if SHOW_LIFETIME[row.CombatantId] ~= nil then row.Kills else nil,\n"
        "\t\t})\n",
    ),
    (
        "\t\tTop = top,\n\t\tTeams = teams,\n\t}\nend\n",
        "\t\tTop = top,\n\t\tTeams = teams,\n\t\tSpot = \"AlphaStage\", -- (top 3 show) Tidewater's Alpha deck\n\t}\nend\n",
    ),
]
