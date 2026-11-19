# Squid-mode VFX (2026-10-08): the spec additions, re-applied to freshly pulled specs.
#   python3 -I apply_squid_specs.py <pulled dir with ShotVfxSpec.lua, QualitySpec.lua> <out dir>
import os
import sys

SRC, OUT = sys.argv[1], sys.argv[2]
PARTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "parts")


def part(name):
    with open(os.path.join(PARTS, name)) as f:
        return f.read()


def patch(text, anchor, replacement, label):
    count = text.count(anchor)
    if count != 1:
        raise SystemExit("%s: anchor found %d times:\n%s" % (label, count, anchor[:300]))
    return text.replace(anchor, replacement)


CHANGES = {
    "ShotVfxSpec.lua": [
        ("-- (paint match, 2026-10-09) the paint tint (ShotVfxConfig.PaintLook) on particles, trails and ribbons.\n",
         "-- (paint match, 2026-10-09) the paint tint (ShotVfxConfig.PaintLook) on particles, trails and ribbons.\n"
         "-- (squid, 2026-10-08) the squid sets (pale swirl rings, bubbles) and globs that land back in their surface.\n",
         "header"),
        ("\tt.describe(\"ShotVfx tiers and cleanup\", function()\n",
         part("spec_squid.lua") + "\tt.describe(\"ShotVfx tiers and cleanup\", function()\n",
         "squid block"),
    ],
    "QualitySpec.lua": [
        ("-- (VFX audit, 2026-10-09) recipes' Ink lines name real ShotVfx sets, and no recipe draws the old ink particles.\n",
         "-- (VFX audit, 2026-10-09) recipes' Ink lines name real ShotVfx sets, and no recipe draws the old ink particles.\n"
         "-- (squid VFX, 2026-10-08) the squid splashes and wakes.\n",
         "header"),
        ("\t\t\t\t\tt.expect((line.Scale or 1) > 0).toBe(true)\n",
         "\t\t\t\t\tt.expect((line.Scale or 1) > 0).toBe(true)\n"
         "\t\t\t\t\tif line.Chance ~= nil then\n"
         "\t\t\t\t\t\tt.expect(line.Chance > 0 and line.Chance <= 1).toBe(true)\n"
         "\t\t\t\t\tend\n",
         "chance"),
        ("\"SwimWake\", \"LandSplash\"", "\"SwimWake\", \"WallWake\", \"LandSplash\"", "wall wake listed"),
        ("\t\tt.it(\"every recipe line names a style and every style has valid sequences\", function()\n",
         part("spec_quality.lua") + "\t\tt.it(\"every recipe line names a style and every style has valid sequences\", function()\n",
         "squid test"),
    ],
}

os.makedirs(OUT, exist_ok=True)
for name, edits in CHANGES.items():
    with open(os.path.join(SRC, name)) as f:
        text = f.read()
    for anchor, replacement, label in edits:
        text = patch(text, anchor, replacement, name + ": " + label)
    with open(os.path.join(OUT, name), "w") as f:
        f.write(text)
    print("wrote", name)
