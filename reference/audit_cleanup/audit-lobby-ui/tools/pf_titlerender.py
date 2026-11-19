# client_ui_meta#21 (2026-11-13, round 4 perf), UI.Titles.TitleRender: the audit's two LOOK changes as switches, both OFF
# (today's look): LiteSimple (Lite = outline + fill word labels) and RowWordLabels (TAB rows = word labels).
PATH = "StarterPlayer.StarterPlayerScripts.Client.UI.Titles.TitleRender"
HUNKS = [
    # 1. the switches (module constants, off)
    (
        "local BOUNDS = {\n"
        "\tStandard = { 10, 4.375 }, -- 320 x 140 px at Size 32\n"
        "\tShowcase = { 13.75, 6.875 }, -- 440 x 220 px at Size 32\n"
        "}\n",
        "local BOUNDS = {\n"
        "\tStandard = { 10, 4.375 }, -- 320 x 140 px at Size 32\n"
        "\tShowcase = { 13.75, 6.875 }, -- 440 x 220 px at Size 32\n"
        "}\n"
        "\n"
        "-- (2026-11-13, round 4 perf, audit client_ui_meta#21) two LOOK switches for slow devices, both OFF = today's look:\n"
        "--   LiteSimple     at Lite LOD (graphics 1-3; overhead titles past the Full slots / range) the name shows as its\n"
        "--                  outline + fill word labels only: no glow / shadow / split / shine copies, no per-letter motion\n"
        "--                  (a 20-letter Inferno: ~100 labels + 80 strokes shown -> 2 labels + 1 stroke)\n"
        "--   RowWordLabels  TAB-row titles use word labels: no per-letter motion (Inferno / Glitch lose their tracking)\n"
        "TitleRender.LiteSimple = false\n"
        "TitleRender.RowWordLabels = false\n",
    ),
    # 2. Step hands the switches to the name (false, false while both are off: Flush unchanged)
    (
        "\tctx.Lite = lod ~= \"Full\"\n"
        "\tlocal painter = ctx.P\n",
        "\tctx.Lite = lod ~= \"Full\"\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_meta#21) the look switches above (both off: the name flags stay false)\n"
        "\tlocal simple = ctx.Lite and TitleRender.LiteSimple == true\n"
        "\tname.Plain = simple\n"
        "\tname.WordsOnly = simple or (ctx.S.row and TitleRender.RowWordLabels == true)\n"
        "\tlocal painter = ctx.P\n",
    ),
]
