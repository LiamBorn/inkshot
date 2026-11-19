PATH = "ServerStorage.Tests.Hud.CrosshairNew.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(12, 12), L(12, 12) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the FinalV2 draft is live (no Drafts copy): only the live
-- template's check is left of the two.
""")),
    ("replace", L(897, 899), ""),
    ("replace", L(929, 940), ""),
]
