# client_ui_lobby#33 (round 4 perf): WeaponsScreenMin (the parked minimal look). The counting stats are formatted again only when
# their number or suffix changed, and Step's stage step has no closure per frame. Nothing else in its per-frame block is changed.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Screens.WeaponsScreenMin"
HUNKS = [
    (
        "\tlocal statText = {} :: { any }\n"
        "\tfor i = 1, 6 do\n"
        "\t\tstatFill[i], statTick[i], statTickA[i], statNum[i] = m:val(0), m:val(0), m:val(0), m:val(0)\n"
        "\t\tstatText[i] = { Text = \"\", Count = false, Suffix = \"\" }\n"
        "\tend\n",
        "\tlocal statText = {} :: { any }\n"
        "\tlocal statShown = {} :: { any } -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) each counter's last number, suffix, text\n"
        "\tfor i = 1, 6 do\n"
        "\t\tstatFill[i], statTick[i], statTickA[i], statNum[i] = m:val(0), m:val(0), m:val(0), m:val(0)\n"
        "\t\tstatText[i] = { Text = \"\", Count = false, Suffix = \"\" }\n"
        "\t\tstatShown[i] = { Text = \"\" }\n"
        "\tend\n",
    ),
    (
        "\t\t\tif tx.Count then\n"
        "\t\t\t\tKit.setText(s.Value, Kit.fmt(statNum[i].V) .. tx.Suffix)\n"
        "\t\t\telse\n",
        "\t\t\tif tx.Count then\n"
        "\t\t\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) formatted again only when the number or its suffix changed (Kit.fmt\n"
        "\t\t\t\t-- is a pure function of it); Kit.setText still runs every frame, as before\n"
        "\t\t\t\tlocal n = statNum[i].V\n"
        "\t\t\t\tlocal shown = statShown[i]\n"
        "\t\t\t\tif shown.N ~= n or shown.Suffix ~= tx.Suffix then\n"
        "\t\t\t\t\tshown.N, shown.Suffix, shown.Text = n, tx.Suffix, Kit.fmt(n) .. tx.Suffix\n"
        "\t\t\t\tend\n"
        "\t\t\t\tKit.setText(s.Value, shown.Text)\n"
        "\t\t\telse\n",
    ),
    (
        "\tfunction self.Step(_self: any, dt: number)\n"
        "\t\tif destroyed then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tlocal d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)\n"
        "\t\tm:Step(d)\n"
        "\t\tsafe(function()\n"
        "\t\t\tstage:Step(d)\n"
        "\t\tend)\n",
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) Step's stage step, made once (a new closure every frame before)\n"
        "\tlocal stageDt = 0\n"
        "\tlocal function stepStage()\n"
        "\t\tstage:Step(stageDt)\n"
        "\tend\n"
        "\n"
        "\tfunction self.Step(_self: any, dt: number)\n"
        "\t\tif destroyed then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tlocal d = if dt ~= dt then 0 else math.clamp(dt, 0, 0.25)\n"
        "\t\tm:Step(d)\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the same pcall and warning as safe(), without its closure and pack\n"
        "\t\tstageDt = d\n"
        "\t\tlocal stepped, problem = pcall(stepStage)\n"
        "\t\tif not stepped then\n"
        "\t\t\twarn(\"[WeaponsScreenMin] \" .. tostring(problem))\n"
        "\t\tend\n",
    ),
]
