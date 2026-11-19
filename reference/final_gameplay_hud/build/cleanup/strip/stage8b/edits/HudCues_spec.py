# (stage 8b, 2026-10-29) Hud/HudCues.spec: MatchHud.grenadeThrown went with the BombEvent hook (it fed
# GameplayScreen:OnGrenade, gone since stage 8a): its pure case goes, and the feedback case stops stubbing an OnGrenade
# nothing calls. 18 -> 17 cases. Notes: strip/stage8b/NOTES.md.
PATH = "ServerStorage.Tests.Hud.HudCues.spec"
B = before(PATH)


def csum(data):
    h = 0
    for x in data:
        h = (h * 31 + x) % 4294967296
    return h


_raw = "".join(B).encode("utf-8")
if len(_raw) != 33052 or csum(_raw) != 1785517116:
    raise SystemExit("HudCues_spec.py: not the 33,052-byte before copy (%d bytes)" % len(_raw))
if not B[371].startswith("\t\tt.it(\"knows the viewer's own grenade leaving the hand\"") or not B[377].startswith("\t\tend)"):
    raise SystemExit("HudCues_spec.py: the grenade case is not at lines 372-378")

EDITS = [
    ("replace", """\
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked and draft HUD templates are gone: every check
-- reads the live template.
""", """\
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked and draft HUD templates are gone: every check
-- reads the live template.
-- (2026-10-29, old HUD cleanup stage 8b: build/cleanup/strip/stage8b/NOTES.md) MatchHud's BombEvent hook and its pure test
-- (grenadeThrown) went: the hook fed GameplayScreen:OnGrenade, gone since stage 8a.
"""),
    ("drop_case", "knows the viewer's own grenade leaving the hand"),
    ("replace", "\t\t\t\tfor _, method in { \"OnShot\", \"OnHit\", \"OnSplat\", \"OnGrenade\" } do\n",
     "\t\t\t\tfor _, method in { \"OnShot\", \"OnHit\", \"OnSplat\" } do\n"),
]
