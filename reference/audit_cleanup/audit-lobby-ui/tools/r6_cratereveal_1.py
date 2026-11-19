# Round 6, client_ui_meta#31 second part ("Each visible card writes its offset and stroke every frame"): the card's
# Enabled, StudsOffsetWorldSpace and stroke Thickness are written only when they change (same values on screen; the
# card's gui is written by Set alone). The Mythic gradient's Offset still moves every frame (it is animated).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Crates.CrateReveal"
TAG = "(audit 2026-11-14, round 6, client_ui_meta#31)"
HUNKS = [
    (
        "\tlocal lastFade = 1\n\tlocal lastScale = -1\n\tlocal card = {} :: Card\n",
        "\tlocal lastFade = 1\n\tlocal lastScale = -1\n"
        "\t-- " + TAG + " written only when they change (they were written every frame)\n"
        "\tlocal written: { Shown: boolean, Height: number?, Stroke: number } = { Shown = false, Height = nil, Stroke = 3 }\n"
        "\tlocal card = {} :: Card\n",
    ),
    (
        "\t\tif not visible or scale <= 0 or fade <= 0 then\n\t\t\tgui.Enabled = false\n\t\t\treturn\n\t\tend\n\t\tgui.Enabled = true\n",
        "\t\tif not visible or scale <= 0 or fade <= 0 then\n"
        "\t\t\tif written.Shown then\n"
        "\t\t\t\twritten.Shown = false\n"
        "\t\t\t\tgui.Enabled = false\n"
        "\t\t\tend\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tif not written.Shown then\n"
        "\t\t\twritten.Shown = true\n"
        "\t\t\tgui.Enabled = true\n"
        "\t\tend\n",
    ),
    (
        "\t\tgui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)\n",
        "\t\tif height ~= written.Height then\n"
        "\t\t\twritten.Height = height\n"
        "\t\t\tgui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)\n"
        "\t\tend\n",
    ),
    (
        "\t\tif pixels > 0 then\n\t\t\tpanelStroke.Thickness = math.max(1, pixels * 8 / 700)\n\t\tend\n",
        "\t\tif pixels > 0 then\n"
        "\t\t\tlocal stroke = math.max(1, pixels * 8 / 700)\n"
        "\t\t\tif stroke ~= written.Stroke then\n"
        "\t\t\t\twritten.Stroke = stroke\n"
        "\t\t\t\tpanelStroke.Thickness = stroke\n"
        "\t\t\tend\n"
        "\t\tend\n",
    ),
]
