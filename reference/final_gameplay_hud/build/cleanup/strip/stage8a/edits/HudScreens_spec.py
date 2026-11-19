# (stage 8a, 2026-10-29) Tests.Hud.HudScreens.spec (the polish lead's file, handed to stage 8a; base 71847 / 143902306):
# GameplayScreen's pill feed went, so its pure case (GameplayScreen.feedGroup, the pill's group layout) is out, and the
# feed case no longer sets Layout = GameplayScreen.HudNewLayout (gone): it now proves that a KillFeed WITHOUT FeedStyle
# gets the strip feed (5 rows for 8 s, Inspect().StripFeed, no Line1 pill clones, Kill1 / Kill2 hidden). Minimal exact
# hunks, each asserting its before lines (re-apply on a fresh copy: python3 -I tools/patch_stage.py stage8a
# HudScreens_spec). The CombatTextScreen cases (the Ink look's shoulder spot, inset, running total, splat pin) and
# everything else are byte-identical. 2 -> 1 GameplayScreen case, 1 renamed. Notes: strip/stage8a/NOTES.md.
PATH = "ServerStorage.Tests.Hud.HudScreens.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """New text: "⇥" = a tab (the file has no "⇥")."""
    return text.replace("⇥", "\t")


HUNKS = []


def cut(a, b, first, last, new=""):
    if not B[a - 1].startswith(first):
        raise SystemExit("HudScreens_spec.py: line %d is %r, expected %r" % (a, B[a - 1][:90], first))
    if not B[b - 1].startswith(last):
        raise SystemExit("HudScreens_spec.py: line %d is %r, expected %r" % (b, B[b - 1][:90], last))
    HUNKS.append((a, b, D(new)))


def csum(data):
    h = 0
    for x in data:
        h = (h * 31 + x) % 4294967296
    return h


RAW = "".join(B).encode("utf-8")
if (len(RAW), csum(RAW)) != (71847, 143902306) or "⇥" in "".join(B):
    raise SystemExit("HudScreens_spec.py: not the 71847 / 143902306 copy (%d / %d)" % (len(RAW), csum(RAW)))

# hunk 1 (before line 10): the header's dated note
cut(10, 10, "-- health bar, pill feed) and the V1 AbilityBar went with it.", "-- health bar, pill feed)", L(10, 10) + """\
-- (2026-10-29, old HUD cleanup stage 8a: build/cleanup/strip/stage8a/NOTES.md) the pill feed's code went too: its pure
-- case (feedGroup) is out, and the feed case runs on a KillFeed without FeedStyle (the strip feed now, 5 rows for 8 s).
""")
# hunk 2 (before lines 111-129): the pill's group-layout case (GameplayScreen.feedGroup is gone) and the blank line after
cut(111, 129, "\t\tt.it(\"(2026-10-08) centres a pill's killer, gun and victim as one group", "")
# hunk 3 (before lines 130-131): the feed case's comment and name
cut(130, 131, "\t\t-- (2026-10-16, GameplayHUDNew §7) that layout's feed keeps 5 pills", "\t\tt.it(\"(2026-10-16) on a GameplayHUDNew layout the feed keeps 5 pills for 8 s\"", """\
⇥⇥-- (2026-10-16, GameplayHUDNew §7) that layout's feed keeps 5 pills, each for 8 s; other layouts keep theirs.
⇥⇥-- (2026-10-29, old HUD cleanup stage 8a) the pills went: every KillFeed is the strip feed (5 rows, each for 8 s),
⇥⇥-- with FeedStyle = "Strip" or without it; Kill1 / Kill2 stay hidden and no pill rows (Line1 ...) are made
⇥⇥t.it("(2026-10-29) a KillFeed without FeedStyle gets the strip feed: 5 rows for 8 s, no pills", function()
""")
# hunk 4 (before line 152): no Layout = GameplayScreen.HudNewLayout (gone; the live template's Layout is GameplayHUDNew
# anyway): the copy's KillFeed loses its FeedStyle instead
cut(152, 152, "\t\t\tgui:SetAttribute(\"Layout\", GameplayScreen.HudNewLayout)", "\t\t\tgui:SetAttribute(", """\
⇥⇥⇥local feed = (gui:FindFirstChild("Screen") :: Instance):FindFirstChild("KillFeed") :: GuiObject
⇥⇥⇥feed:SetAttribute("FeedStyle", nil) -- (2026-10-29) as the pill templates had it
""")
# hunk 5 (before lines 155-156): the strip feed's rows, not pills
cut(155, 156, "\t\t\tscreen:Step(frame(1.1))", "\t\t\tt.expect(#screen:Inspect().Feed).toBe(5)", L(155, 156) + """\
⇥⇥⇥-- (2026-10-29) the strip feed draws them: no Line1 .. clones of Kill1; Kill1 / Kill2 hidden
⇥⇥⇥t.expect(screen:Inspect().StripFeed ~= nil).toBe(true)
⇥⇥⇥t.expect(feed:FindFirstChild("Line1")).toBeNil()
⇥⇥⇥for _, name in { "Kill1", "Kill2" } do
⇥⇥⇥⇥local pill = feed:FindFirstChild(name)
⇥⇥⇥⇥t.expect(pill == nil or not (pill :: GuiObject).Visible).toBe(true)
⇥⇥⇥end
""")

HUNKS.sort()
for (a1, b1, _), (a2, _b2, _n) in zip(HUNKS, HUNKS[1:]):
    if a2 <= b1:
        raise SystemExit("HudScreens_spec.py: hunks %d-%d and %d overlap" % (a1, b1, a2))
SOURCE = "".join(B)
EDITS = []
for a, b, new in HUNKS:
    old = L(a, b)
    if SOURCE.count(old) != 1:
        raise SystemExit("HudScreens_spec.py: lines %d-%d are not unique (%d)" % (a, b, SOURCE.count(old)))
    EDITS.append(("replace", old, new))
