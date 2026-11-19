# (stage 8a, 2026-10-29) Tests.Hud.StripFeed.spec: the user dropped the V1 KeyBar landing ("Drop it", 2026-10-29), so
# no template's KeyBar gets GameplayScreen's pose part (its "HudMotion" UIScale) any more: the "MapStyle = Round ... Design
# = Trythis: no KeyBar pose" case now expects none on the plain (no Design) copy either, and says so in its name. Its map
# card checks are unchanged (the card minimap is a later stage). + a dated header note. 18 cases, 1 renamed.
# Notes: strip/stage8a/NOTES.md.
PATH = "ServerStorage.Tests.Hud.StripFeed.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """New text: "⇥" = a tab (the file has no "⇥")."""
    return text.replace("⇥", "\t")


HUNKS = []


def cut(a, b, first, last, new=""):
    if not B[a - 1].startswith(first):
        raise SystemExit("StripFeed_spec.py: line %d is %r, expected %r" % (a, B[a - 1][:90], first))
    if not B[b - 1].startswith(last):
        raise SystemExit("StripFeed_spec.py: line %d is %r, expected %r" % (b, B[b - 1][:90], last))
    HUNKS.append((a, b, D(new)))


if len(B) != 1032 or "⇥" in "".join(B):
    raise SystemExit("StripFeed_spec.py: not the 49,204-byte stage-6 copy (%d lines)" % len(B))

cut(25, 25, "-- stay; \"without FeedAnchor\" now expects the bottom-left rows", "-- stay;", L(25, 25) + """\
-- (2026-10-29, old HUD cleanup stage 8a: build/cleanup/strip/stage8a/NOTES.md) the pills went (every KillFeed is a strip
-- feed, FeedStyle or not) and so did the V1 KeyBar landing (the user: "Drop it"): no template's KeyBar gets a pose part.
""")
cut(798, 798, "\t\tt.it(\"MapStyle = Round: no pose parts or shine on the map card (GameplayHUDNew moves it); Design = Trythis: no KeyBar pose\"",
    "\t\tt.it(\"MapStyle = Round:", """\
⇥⇥t.it("MapStyle = Round: no pose parts or shine on the map card (GameplayHUDNew moves it); (2026-10-29) no KeyBar pose on any template", function()
""")
cut(846, 846, "\t\t\t\tt.expect(plainBar:FindFirstChild(\"HudMotion\") ~= nil).toBe(true)", "\t\t\t\tt.expect(plainBar", """\
⇥⇥⇥⇥t.expect(plainBar:FindFirstChild("HudMotion")).toBeNil() -- (2026-10-29) the V1 KeyBar landing went (the user: "Drop it")
""")

HUNKS.sort()
SOURCE = "".join(B)
EDITS = []
for a, b, new in HUNKS:
    old = L(a, b)
    if SOURCE.count(old) != 1:
        raise SystemExit("StripFeed_spec.py: lines %d-%d are not unique (%d)" % (a, b, SOURCE.count(old)))
    EDITS.append(("replace", old, new))
