# client_ui_lobby#32, round 4 perf (2026-11-13): a range dummy is placed again only when it moved (feet, sink,
# scale or a new mark); the strafer still every frame. Look and behaviour identical.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Showroom.Range.Dummies"
HUNKS = [
    (
        "\tBarTween: Tween?,\n"
        "\tMarkCount: number,\n"
        "}\n",
        "\tBarTween: Tween?,\n"
        "\tMarkCount: number,\n"
        "\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) what place() last put down\n"
        "\tPlacedFeet: Vector3?,\n"
        "\tPlacedSink: number?,\n"
        "\tPlacedScale: number?,\n"
        "\tPlacedMarks: number?,\n"
        "}\n",
    ),
    (
        "\tlocal function place(dummy: Dummy)\n"
        "\t\tlocal figure = dummy.Figure\n"
        "\t\tlocal stand = standAt(dummy.Feet)\n"
        "\t\tfigure.Anchor.CFrame = stand\n"
        "\t\tfigure.Base.CFrame = stand * CFrame.new(0, 0.125, 0) * CFrame.Angles(0, 0, math.rad(90))\n"
        "\t\tfigure.Puddle.CFrame = stand * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.rad(90))\n"
        "\t\t-- the body: its parts at their figure offsets, sunk / scaled while splatted or rising\n",
        "\tlocal function place(dummy: Dummy)\n"
        "\t\tlocal figure = dummy.Figure\n"
        "\t\t-- the body: its parts at their figure offsets, sunk / scaled while splatted or rising\n",
    ),
    (
        "\t\t\tif u >= 1 then\n"
        "\t\t\t\tdummy.RiseAt = nil\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\t\tfor _, p in figure.Parts do\n",
        "\t\t\tif u >= 1 then\n"
        "\t\t\t\tdummy.RiseAt = nil\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\t\t-- (2026-11-13, round 4 perf, audit client_ui_lobby#32) placed again only when it moved: the same feet, sink,\n"
        "\t\t-- scale and marks as last time give the same CFrames, sizes and transparencies, and nothing else writes them.\n"
        "\t\t-- The strafer, a sinking or rising dummy and one with a new mark still go every frame (all 4 went every frame\n"
        "\t\t-- before).\n"
        "\t\tlocal still = dummy.PlacedFeet == dummy.Feet and dummy.PlacedSink == sink and dummy.PlacedScale == scale\n"
        "\t\tif still and dummy.PlacedMarks == dummy.MarkCount then\n"
        "\t\t\treturn\n"
        "\t\tend\n"
        "\t\tdummy.PlacedFeet, dummy.PlacedSink, dummy.PlacedScale, dummy.PlacedMarks = dummy.Feet, sink, scale, dummy.MarkCount\n"
        "\t\tlocal stand = standAt(dummy.Feet)\n"
        "\t\tfigure.Anchor.CFrame = stand\n"
        "\t\tfigure.Base.CFrame = stand * CFrame.new(0, 0.125, 0) * CFrame.Angles(0, 0, math.rad(90))\n"
        "\t\tfigure.Puddle.CFrame = stand * CFrame.new(0, 0.04, 0) * CFrame.Angles(0, 0, math.rad(90))\n"
        "\t\tfor _, p in figure.Parts do\n",
    ),
]
