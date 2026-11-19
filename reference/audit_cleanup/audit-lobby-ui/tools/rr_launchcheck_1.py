# Remove Ranked (round 4): LaunchCheck's ranked rule follows RankedConfig.Enabled. Enabled = false: the storage rule passes
# (nothing to guard) and a ranked playlist that is still queueable is an error (audit-server: QueueConfig derives Queueable
# from the switch; "Ranked == true and Queueable ~= false" while Enabled = false = the removal is incomplete).
PATH = "ServerStorage.DevTools.LaunchCheck"
HUNKS = [
    (
        "\t  RankedConfig.Storage.UseDataStores false while a ranked playlist is queueable outside Studio\n",
        "\t  RankedConfig.Storage.UseDataStores false while a ranked playlist is queueable outside Studio\n"
        "\t  RankedConfig.Enabled false (ranked removed) while a ranked playlist is still queueable (Studio-only ones too; the\n"
        "\t  storage rule passes then)\n",
    ),
    (
        "local function ranked(src: any, errors: { string })\n"
        "\tlocal storage = if type(src.RankedConfig) == \"table\" then src.RankedConfig.Storage else nil\n",
        "local function ranked(src: any, errors: { string })\n"
        "\t-- (2026-11-13, round 4, Remove Ranked) RankedConfig.Enabled = false removes ranked for players: the storage rule\n"
        "\t-- below has nothing to guard, and every ranked playlist must be closed (QueueConfig derives Queueable from the\n"
        "\t-- switch; Studio-only ones included). nil / true = today's rule.\n"
        "\tif type(src.RankedConfig) == \"table\" and src.RankedConfig.Enabled == false then\n"
        "\t\tlocal open = if type(src.QueueConfig) == \"table\" then src.QueueConfig.Playlists else nil\n"
        "\t\tfor id, p in (if type(open) == \"table\" then open else {}) do\n"
        "\t\t\tif type(p) == \"table\" and p.Ranked == true and p.Queueable ~= false then\n"
        "\t\t\t\ttable.insert(errors, string.format(\"RankedConfig.Enabled is false but ranked playlist %s is still queueable\", tostring(id)))\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\t\treturn\n"
        "\tend\n"
        "\tlocal storage = if type(src.RankedConfig) == \"table\" then src.RankedConfig.Storage else nil\n",
    ),
]
