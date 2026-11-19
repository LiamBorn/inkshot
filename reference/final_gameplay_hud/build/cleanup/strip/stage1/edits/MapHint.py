PATH = "ServerStorage.Tests.SuperJump.Map.MapHint.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    # the GameplayNew binder is gone (old HUD cleanup stage 1, 2026-10-28): a plate row takes GameplayHUDNew's touch spot
    ("replace", L(36, 36), ""),
    ("replace", T("""                    elseif gunSlots then
                        loadout.Position = GameplayNew.TouchSlots
"""), T("""                    elseif gunSlots then
                        loadout.Position = HudNew.TouchSlots -- (2026-10-28) GameplayNew.TouchSlots before its binder went
""")),
]
