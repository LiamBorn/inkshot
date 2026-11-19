PATH = "ServerStorage.Tests.Hud.GameplayHUDNew.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    # the GameplayNew binder is gone (old HUD cleanup stage 1, 2026-10-28)
    ("replace", L(33, 33), ""),
    ("replace", L(478, 478), ""),
]
