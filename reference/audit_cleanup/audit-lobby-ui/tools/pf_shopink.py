# client_ui_lobby#38, round 4 perf pass (2026-11-13), LobbyController.Screens.ShopPage.ShopInk: a live droplet's Visible and
# Rotation are written when they change (they were written every frame); Position, Size, BackgroundTransparency as before.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.ShopPage.ShopInk"
HUNKS = [
    (
        "\tEnds: number,\n"
        "\tDryAt: number?,\n"
        "\tDryRate: number?,\n"
        "}\n",
        "\tEnds: number,\n"
        "\tDryAt: number?,\n"
        "\tDryRate: number?,\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) its frame's Visible and Rotation as last written: _stepDrops\n"
        "\t-- writes those two only when they change\n"
        "\tShown: boolean?,\n"
        "\tTurn: number?,\n"
        "}\n",
    ),
    (
        "\t\t\tEnds = start + InkSplat.dropEnd(drop, options) / rate,\n"
        "\t\t\tDryAt = nil,\n"
        "\t\t\tDryRate = nil,\n"
        "\t\t})\n",
        "\t\t\tEnds = start + InkSplat.dropEnd(drop, options) / rate,\n"
        "\t\t\tDryAt = nil,\n"
        "\t\t\tDryRate = nil,\n"
        "\t\t\tShown = false, -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) as written above (a pooled frame's Rotation: unknown)\n"
        "\t\t})\n",
    ),
    (
        "\t\tif at == nil then\n"
        "\t\t\tframe.Visible = false\n"
        "\t\t\tcontinue\n"
        "\t\tend\n",
        "\t\tif at == nil then\n"
        "\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#38) Visible / Rotation only when they change: nothing but ShopInk\n"
        "\t\t\t-- writes a droplet frame's Visible or Rotation (made and pooled here; the binder's fader skips the FlyLayer)\n"
        "\t\t\tif droplet.Shown ~= false then\n"
        "\t\t\t\tframe.Visible = false\n"
        "\t\t\t\tdroplet.Shown = false\n"
        "\t\t\tend\n"
        "\t\t\tcontinue\n"
        "\t\tend\n",
    ),
    (
        "\t\tframe.Rotation = at.Rotation\n"
        "\t\tframe.BackgroundTransparency = 1 - alpha\n"
        "\t\tframe.Visible = true\n",
        "\t\tif droplet.Turn ~= at.Rotation then -- (2026-11-13, round 4 perf, audit client_ui_lobby#38) when it changes\n"
        "\t\t\tframe.Rotation = at.Rotation\n"
        "\t\t\tdroplet.Turn = at.Rotation\n"
        "\t\tend\n"
        "\t\tframe.BackgroundTransparency = 1 - alpha\n"
        "\t\tif droplet.Shown ~= true then\n"
        "\t\t\tframe.Visible = true\n"
        "\t\t\tdroplet.Shown = true\n"
        "\t\tend\n",
    ),
]
