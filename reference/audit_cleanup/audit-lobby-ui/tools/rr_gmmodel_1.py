# Remove Ranked (round 4, ROUND4.md "Added 13:5xZ"; the user: "Remove Ranked"): RankedConfig.Enabled = false (audit-server's
# switch; nil = today) takes the RANKED section and the Ranked card off the minimal Gamemodes screen (gone, not locked).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.GamemodesController.GamemodesModel"
HUNKS = [
    (
        "GamemodesModel.Minimal = table.freeze({\n\tSections = table.freeze({\n",
        "-- (2026-11-13, round 4, Remove Ranked: ROUND4.md \"Added 13:5xZ\", the user: \"Remove Ranked\") RankedConfig.Enabled =\n"
        "-- false (audit-server's switch; nil = today's screen) takes the RANKED section and the Ranked card off the minimal\n"
        "-- Gamemodes screen: gone, not locked or greyed (the hide-until-available rule). Ranked is the last section, so the\n"
        "-- other sections keep their numbers. Read once, when this module loads (the config is static).\n"
        "function GamemodesModel.rankedShown(): boolean\n"
        "\treturn RankedConfig.Enabled ~= false\n"
        "end\n"
        "local function withoutRanked(list: { any }, field: string, value: string): { any }\n"
        "\tif GamemodesModel.rankedShown() then\n"
        "\t\treturn list\n"
        "\tend\n"
        "\tlocal kept = {}\n"
        "\tfor _, item in list do\n"
        "\t\tif item[field] ~= value then\n"
        "\t\t\ttable.insert(kept, item)\n"
        "\t\tend\n"
        "\tend\n"
        "\treturn table.freeze(kept)\n"
        "end\n"
        "\n"
        "GamemodesModel.Minimal = table.freeze({\n\tSections = withoutRanked(table.freeze({\n",
    ),
    (
        "\t\ttable.freeze({ Name = \"Ranked\", Label = \"RANKED\", Sub = \"Season 1\", Steps = nil }),\n\t}),\n\tModes = table.freeze({\n",
        "\t\ttable.freeze({ Name = \"Ranked\", Label = \"RANKED\", Sub = \"Season 1\", Steps = nil }),\n"
        "\t}), \"Name\", \"Ranked\"), -- (2026-11-13, round 4, Remove Ranked) without it while RankedConfig.Enabled = false\n"
        "\tModes = withoutRanked(table.freeze({\n",
    ),
    (
        "\t\t\tRule = \"Season 1. Locked until you reach level \" .. RANKED_LEVEL .. \".\", Locked = not rankedOpen() }),\n\t}),\n",
        "\t\t\tRule = \"Season 1. Locked until you reach level \" .. RANKED_LEVEL .. \".\", Locked = not rankedOpen() }),\n"
        "\t}), \"Card\", \"RankedCard\"), -- (2026-11-13, round 4, Remove Ranked) without it while RankedConfig.Enabled = false\n",
    ),
]
