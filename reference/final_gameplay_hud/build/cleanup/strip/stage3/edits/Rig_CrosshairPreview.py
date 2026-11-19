# (2026-10-28, old HUD cleanup stage 3) CrosshairPreview: the rig always draws NewCrossHair, so stage 1's reading of the
# template's CrosshairStyle goes (the SetStyle Reset stays). Line numbers: strip/stage3/before (12822 B / 841985850).
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CrosshairPreview"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def doc(*lines):
    """Header lines as written (tabs / spaces kept), each ending in a newline."""
    return "".join(line + "\n" for line in lines)


EDITS = [
    # :16-25 the stage 1 paragraph (the template rule) -> the stage 3 one
    ("replace", L(16, 25), doc(
        "\t(2026-10-28, old HUD cleanup: reference/final_gameplay_hud/build/cleanup) The rig draws NewCrossHair, the match's",
        "\tonly crosshair (stage 3: the per-class rig is gone), so the preview shows what every match shows; stage 1's reading",
        "\tof the live template's CrosshairStyle (opts.Templates, matchStyle, FallbackStyle, the holder's attribute) went with",
        "\tit. The class only moves the four lines to its rest spread (the Rest of CrosshairConfig.New.Classes: Pistol x0.85,",
        "\tSMG x1.1, Shotgun x1.3, the others x1); SetStyle starts the rig over first, so the new spread is drawn at once.",
    )),
    # :38-39 ReplicatedStorage / StarterGui, :42-43 Keys, :45 ScreenCloner: only the template read used them
    ("replace", L(38, 46), L(40, 41) + L(44, 44) + L(46, 46)),
    ("replace", L(52, 52), ""),
    ("replace", L(60, 60), ""),
    ("replace", L(69, 70), ""),
    ("replace", L(83, 83), ""),
    # :116-131 matchStyle (and the blank line before it)
    ("replace", L(114, 131), L(114, 114)),
    ("replace", L(147, 149), ""),
    ("replace", L(160, 160), ""),
    ("replace", L(175, 176), ""),
    ("replace", L(275, 277), T("""-- Another class, drawn idle at once. (2026-10-28) The rig starts over first: NewCrossHair eases its lines to a new
-- class's rest over frames the preview never draws, Reset makes the next frame take it at once.
""")),
    ("replace", L(288, 288), T("""-- The rig's Inspect() plus the values drawn, the holder and the pop's scale.
""")),
    ("replace", L(294, 295), ""),
]
