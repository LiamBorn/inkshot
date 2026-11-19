# (stage 8a, 2026-10-29, the polish lead's addition) Tests.Hud.HudRedesignCallouts.spec: HudCallouts.inkName went (no
# game caller since 2026-10-28), so its one case ("inkName: the palette's ink name for a team ...") goes, with the
# describe that held only it ("(2026-10-16) GameplayHUDNew call-out") and the TeamConfig require only it used.
# 9 -> 8 cases. Notes: strip/stage8a/NOTES.md.
PATH = "ServerStorage.Tests.Hud.HudRedesignCallouts.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def at(n, text):
    """Fails loudly unless before line `n` starts with `text`."""
    if not B[n - 1].startswith(text):
        raise SystemExit("HudRedesignCallouts_spec.py: line %d is %r, expected %r" % (n, B[n - 1][:90], text))


if len(B) != 532:
    raise SystemExit("HudRedesignCallouts_spec.py: not the 27,256-byte stage-7 copy (%d lines)" % len(B))
for n, text in [
    (25, "-- Redesign) binds with every part hidden."),
    (40, "local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig) -- (2026-10-16)"),
    (238, "\tt.describe(\"(2026-10-16) GameplayHUDNew call-out\", function()"),
    (239, "\t\tt.it(\"inkName: the palette's ink name for a team"),
    (248, "\t\tend)"),
    (249, "\tend)"),
    (250, ""),
    (251, "\tt.describe(\"(2026-10-29) what a template binds (old HUD cleanup stage 7)\""),
]:
    at(n, text)
KEPT = L(1, 39) + L(41, 237) + L(251, 532)
if "TeamConfig" in KEPT or "inkName" in KEPT:
    raise SystemExit("HudRedesignCallouts_spec.py: TeamConfig / inkName are used outside the lines cut here")

EDITS = [
    ("replace", L(25, 25), L(25, 25) + """\
-- (2026-10-29, old HUD cleanup stage 8a: build/cleanup/strip/stage8a/NOTES.md) HudCallouts.inkName went (no game caller
-- since 2026-10-28): its case and the TeamConfig require with it.
"""),
    ("replace", L(40, 40), ""),
    ("replace", L(238, 250), ""),  # the describe (its one case, the inkName one) and the blank line after it
]
