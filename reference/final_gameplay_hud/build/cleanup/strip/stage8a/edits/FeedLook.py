# (stage 8a, 2026-10-29) GameplayScreen.FeedLook: the pill-only helpers went with GameplayScreen's pill feed (every kill
# feed is the strip feed now): capture / apply / hold (the pill's gradient, edge, glow and the names' outlines on a row
# clone), nameColor, edgeOf, the KillFeed FeedColors switch (enabled: only drawRow read it), the glow's sizes
# (GlowBlur / GlowSpread), the Base / StrokeHome / LabelHome types, YELLOW and the UiScale require. Kept: kindOf and pop
# (StripFeed's), iconColor and Looks (the brief keeps them; no game caller after this stage), byte-identical.
# Notes: strip/stage8a/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen.FeedLook"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """New text: "⇥" = a tab (the file has no "⇥")."""
    return text.replace("⇥", "\t")


HUNKS = []


def cut(a, b, first, last, new=""):
    if not B[a - 1].startswith(first):
        raise SystemExit("FeedLook.py: line %d is %r, expected %r" % (a, B[a - 1][:90], first))
    if not B[b - 1].startswith(last):
        raise SystemExit("FeedLook.py: line %d is %r, expected %r" % (b, B[b - 1][:90], last))
    HUNKS.append((a, b, D(new)))


if len(B) != 326 or "⇥" in "".join(B):
    raise SystemExit("FeedLook.py: not the 12,272-byte before copy (%d lines)" % len(B))

cut(3, 28, "\tFeedLook — (2026-10-16, user request;", "\tFeedLook.Looks                                             the gold and red looks", """\
⇥FeedLook — (2026-10-16, user request; GameplayHUDNew, reference/gameplay_hud_new/PLAN.md §7 "Kill feed", D25) the kill
⇥feed's gold / red looks. A child of Screens/GameplayScreen; GameplayScreen.StripFeed calls kindOf and pop:
⇥  Normal   every row that isn't about the viewer, teammates' splats included
⇥  Mine     the viewer's splat: gold (#ffe36b -> #ffb31a), dark names and gun (#1d1230)
⇥  Died     the viewer splatted (by anyone, or by themself): red (#ff5d67 -> #d41f35), white names
⇥Mine and Died pop x1.08 as they arrive (PopDelay s in, as the slide settles; real time).
⇥(2026-10-29, old HUD cleanup stage 8a: reference/final_gameplay_hud/build/cleanup/strip/stage8a/NOTES.md) The pills
⇥this drew went with GameplayScreen's pill feed (every kill feed is the strip feed): their capture / apply / hold on the
⇥row clone's own parts (its gradient, Outline's edge, its UIShadow glow, the names' outlines), nameColor, edgeOf, the
⇥KillFeed FeedColors switch (enabled; kindOf still returns "Off" when its `enabled` is false) and the glow's sizes
⇥(GlowBlur / GlowSpread). iconColor and Looks stay (the gold / red colours; no game caller after this stage).

⇥FeedLook.kindOf(item, localId?, enabled?) -> Kind          pure
⇥FeedLook.pop(age, kind, reduced?) -> number                pure: the arrival pop's scale
⇥FeedLook.iconColor(kind) -> (Color3, number)               the gun sketch / pictogram colour and transparency
⇥FeedLook.Looks                                             the gold and red looks
""")
cut(31, 32, "local UiScale = require(", "")
cut(47, 67, "type StrokeHome = ", "")  # StrokeHome, LabelHome, Base (+ the blank line after Base)
cut(71, 71, "local YELLOW = ", "local YELLOW = ")
cut(98, 99, "FeedLook.GlowBlur = ", "FeedLook.GlowSpread = ")
cut(108, 112, "-- The FeedColors switch on Screen.KillFeed", "")  # enabled (+ the blank line after it)
cut(113, 114, "-- A feed item's look: the viewer splatted", "-- the switch is off.", """\
-- A feed item's look: the viewer splatted (or splatted themself) = Died, the viewer's splat = Mine, else Normal; Off when
-- `enabled` is false (the pills' FeedColors switch passed it; StripFeed passes true). `item` is a FeedModel line
-- (VictimId, KillerId, HasKiller).
""")
cut(154, 159, "-- The names' colour (nil: the team inks drawRow writes).", "")  # nameColor (+ the blank line after it)
cut(169, 325, "-- The edge (Outline's stroke) a row wears", "")  # edgeOf, capture, apply, hold (+ the blank line after hold)

HUNKS.sort()
for (a1, b1, _), (a2, _b2, _n) in zip(HUNKS, HUNKS[1:]):
    if a2 <= b1:
        raise SystemExit("FeedLook.py: hunks %d-%d and %d overlap" % (a1, b1, a2))
SOURCE = "".join(B)
EDITS = []
for a, b, new in HUNKS:
    old = L(a, b)
    if SOURCE.count(old) != 1:
        raise SystemExit("FeedLook.py: lines %d-%d are not unique (%d)" % (a, b, SOURCE.count(old)))
    EDITS.append(("replace", old, new))
