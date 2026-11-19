# (stage 8a, 2026-10-29, the polish lead's addition) HudCallouts.inkName out: no game caller since 2026-10-28 (the CTF
# call-out words went with GameplayHUDNew.flagLine), only HudRedesignCallouts.spec's inkName case read it (that case goes
# too). The TeamConfig require and the ReplicatedStorage service were inkName's only users. The quest call-out stays
# (the Quest Completed banner's backup: the lead keeps it). Every other line is byte-identical. Notes:
# strip/stage8a/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.HudCallouts"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """New text: "⇥" = a tab (the file has no "⇥")."""
    return text.replace("⇥", "\t")


HUNKS = []


def cut(a, b, first, last, new=""):
    if not B[a - 1].startswith(first):
        raise SystemExit("HudCallouts.py: line %d is %r, expected %r" % (a, B[a - 1][:90], first))
    if not B[b - 1].startswith(last):
        raise SystemExit("HudCallouts.py: line %d is %r, expected %r" % (b, B[b - 1][:90], last))
    HUNKS.append((a, b, D(new)))


if len(B) != 1385 or "⇥" in "".join(B):
    raise SystemExit("HudCallouts.py: not the 60,864-byte stage-7 copy (%d lines)" % len(B))

cut(45, 47, "\t  HudCallouts.inkName(teamId, palette?) -> string", "\t  game code calls it since 2026-10-28", """\
⇥  (2026-10-29, old HUD cleanup stage 8a) HudCallouts.inkName (a team's ink name in a palette: "Magenta") went: no game
⇥  code called it since 2026-10-28 (the match HUD's Store:TeamName(teamId) reads the team folder's DisplayName).
""")
cut(76, 76, "local ReplicatedStorage = game:GetService(\"ReplicatedStorage\")", "local ReplicatedStorage")
cut(79, 79, "local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig) -- (2026-10-16) inkName", "local TeamConfig")
cut(305, 305, "-- (2026-10-16, GameplayHUDNew) the ink name, the call-out's line and the new looks (pure)", "-- (2026-10-16", """\
-- (2026-10-16, GameplayHUDNew) the call-out's line and the new looks (pure)
""")
cut(308, 341, "-- The ink name of team `teamId`", "")  # inkName (+ the blank line after it)

HUNKS.sort()
for (a1, b1, _), (a2, _b2, _n) in zip(HUNKS, HUNKS[1:]):
    if a2 <= b1:
        raise SystemExit("HudCallouts.py: hunks %d-%d and %d overlap" % (a1, b1, a2))
SOURCE = "".join(B)
EDITS = []
for a, b, new in HUNKS:
    old = L(a, b)
    if SOURCE.count(old) != 1:
        raise SystemExit("HudCallouts.py: lines %d-%d are not unique (%d)" % (a, b, SOURCE.count(old)))
    EDITS.append(("replace", old, new))
