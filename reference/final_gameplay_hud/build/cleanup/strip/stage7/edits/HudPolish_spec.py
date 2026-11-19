# (stage 7, 2026-10-29) Tests.Hud.HudPolish.spec: HudCallouts no longer draws a kill banner (stage 7), so its one case
# ("shows one feat at a time in the kill banner; a bigger chain takes over the one showing", on the live template
# without a stack: the drawing that went) is out, with the HudCallouts require and the state() helper only it used.
# What still exists of it is Final.Announce's (Hud/FinalAnnounce: the hand-off, the stack's chain take-over).
# 13 -> 12 cases. Notes: strip/stage7/NOTES.md.
PATH = "ServerStorage.Tests.Hud.HudPolish.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(9, 10), L(9, 9) + T("""-- (2026-10-29, old HUD cleanup stage 7: build/cleanup/strip/stage7/NOTES.md) HudCallouts draws no kill banner any more:
-- its case went (on the live Final template every feat goes to the announcement stack; Hud/FinalAnnounce covers the
-- hand-off and the stack's chain take-over).
""") + L(10, 10)),
    ("replace", L(26, 28), L(26, 26) + L(28, 28)),
    ("replace", L(57, 73), L(57, 57) + L(73, 73)),
    ("drop_describe", "HudCallouts"),
]
