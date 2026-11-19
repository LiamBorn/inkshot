# (stage 5, 2026-10-29) Tests.CrossPlatform.TouchLayout.spec: the Trythis card rows' RosterScale growth went with the
# rows (nothing makes a "RosterScale" UIScale any more), so the Top loop's undo of it is dead: out. No case changes.
# Notes: strip/stage5/NOTES.md.
PATH = "ServerStorage.Tests.CrossPlatform.TouchLayout.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    # the header: a dated sentence after the 2026-10-28 one
    ("replace", L(25, 27), L(25, 26) + T("""-- (2026-10-29, old HUD cleanup stage 5: build/cleanup/strip/stage5/NOTES.md) the Trythis roster rows went with Trythis'
-- top bar, and so did their RosterScale growth: a Top row counts at its own size.
""") + L(27, 27)),
    # the Top rows: no RosterScale to undo
    ("replace", L(821, 831), L(821, 822) + L(831, 831)),
]
