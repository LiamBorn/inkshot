# (stage 7, 2026-10-29) Tests.Quests.QuestBurst.spec: HudCallouts draws no kill banner any more (stage 7), so the HUD
# call-out case loses its banner lines (a banner line giving way to the quest call-out, and waiting behind it); the quest
# call-out's own checks are unchanged. 13 -> 13 cases. Notes: strip/stage7/NOTES.md.
PATH = "ServerStorage.Tests.Quests.QuestBurst.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(8, 9), L(8, 8) + T("""-- (2026-10-29, old HUD cleanup stage 7: build/cleanup/strip/stage7/NOTES.md) HudCallouts draws no kill banner any
-- more: the call-out case no longer checks a banner line giving way to the quest call-out and waiting behind it.
""") + L(9, 9)),
    # a kill banner showing gave way to it
    ("replace", L(564, 569), L(564, 564) + L(569, 569)),
    ("replace", L(577, 580), L(577, 577) + L(580, 580)),
    # the banner had waited behind it
    ("replace", L(605, 610), L(605, 605) + L(610, 610)),
]
