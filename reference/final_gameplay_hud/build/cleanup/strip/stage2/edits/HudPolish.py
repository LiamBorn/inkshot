PATH = "ServerStorage.Tests.Hud.HudPolish.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

# (stage 2, 2026-10-28) its damage-arrow cases went in the 10-28 template cleanup: the two requires were left unused
EDITS = [
    ("replace", L(3, 5), T("""-- banner / final countdown / time call-outs / notification pill (Screens/HudCallouts), the map card and the touch
-- places (Screens/GameplayScreen) and the enemies' health bars (Screens/EnemyBars), on DETACHED, script-free copies
-- of the designer's GameplayHUDScreen
""")),
    ("replace", L(23, 24), ""),
]
