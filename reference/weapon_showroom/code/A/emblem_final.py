# Final koi badge geometry (as authored by A_build_WeaponSkins.lua), GRIP space triangles for render.py.
import json, math, sys
YAW = math.radians(16)
def from_gun(p):
    x, y, z = p
    c, s = math.cos(YAW), math.sin(YAW)
    return [x * c + z * s, y, -x * s + z * c]
GOLD, KOI, WHITE = [255, 190, 60], [255, 84, 44], [250, 247, 240]
def disc(xplane, cy, cz, r, col, shine, seg=32):
    tris = []
    for i in range(seg):
        a0, a1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
        p0 = (xplane, cy, cz)
        p1 = (xplane, cy + r * math.sin(a0), cz + r * math.cos(a0))
        p2 = (xplane, cy + r * math.sin(a1), cz + r * math.cos(a1))
        tris.append(col + from_gun(p0) + from_gun(p1) + from_gun(p2) + [shine])
    return tris
SPEC = {"InkAK": (0.3573, 0.0740, 0.39, -0.79, 0.095), "InkPistol": (0.3352, 0.0399, 0.51, -0.726, 0.085)}
gun = sys.argv[1]
xr, xl, cy, cz, r = SPEC[gun]
out = []
for face, sign in ((xr, 1), (xl, -1)):
    out += disc(face + sign * 0.016, cy, cz, r, GOLD, 0.6)
    out += disc(face + sign * 0.020, cy, cz, r * 0.76, KOI, 0.2)
    out += disc(face + sign * 0.024, cy + r * 0.22, cz - r * 0.22, r * 0.34, WHITE, 0.2)
json.dump({"Decor": out}, open("decor_final_%s.json" % gun, "w"))
