"""After prepare.py (run with every key in no_merge, on plan_forprep.lua = plan_fixed.lua without the S1 / E1 parts):
 1. R1 Background = Base Color #2FDD78 under the pattern (the sheet's 2x crop, its 1 px margin cut), 1024 x 576.
 2. Faces R10 / R15 / R23 / R31 -> white face + the black drop shadow (ImageColor3 = the rarity face colour gives the
    Figma look back: checked below).
 3. Card1's plate R30 (#4D4D4D fill + white 3 px outside stroke) -> R30 = the fill only, white, cropped to the plate
    + 1 px (202 x 219 board px), and E1 = the white outline (every pixel the stroke touches at full coverage, so the
    plate drawn over it leaves no seam). Checked: E1 white + R30 tinted #4D4D4D = the original.
 4. S1 = the Map Voting splat (raw c0c1118a, an ALPHA mask over a white Ink rect) as a white 512 px picture.
 5. Merge duplicates (exact: mean |diff| < 0.5; same part name + parent family + size: < 12, printed), then write
    final/ (unique files), pieces.json and plan.lua (= plan_fixed.lua with braces)."""
import json, os, re, sys
import numpy as np
from PIL import Image, ImageChops, ImageStat
sys.path.insert(0, ".")
from planlib import Plan

S = 2
P = Plan("plan_fixed.lua", root=(0, 0))
by_img = {}
for e in P.els:
    if "img" in e:
        by_img.setdefault(e["img"], e)
pieces = {k: Image.open("final/%s.png" % k).convert("RGBA") for k in by_img if k not in ("S1", "E1")}
sheet = Image.open("sheet.png").convert("RGBA")
rects = {}
for entry in open("rects.txt").read().strip().split(";"):
    k, x, y, w, h = entry.split()
    rects[k] = tuple(float(v) for v in (x, y, w, h))
report = []


def crop2x(k):
    x, y, w, h = rects[k]
    return sheet.crop(tuple(round(v) for v in (x * S, y * S, (x + w) * S, (y + h) * S)))


def f32(im):
    return np.asarray(im, dtype=np.float64) / 255.0


def u8(arr):
    return Image.fromarray(np.round(np.clip(arr, 0, 1) * 255).astype(np.uint8))


def over_bg(rgba, bg):
    """Composite an RGBA float array over a solid colour -> rgb."""
    a = rgba[..., 3:4]
    return rgba[..., :3] * a + np.array(bg) / 255.0 * (1 - a)


# 1. Background ------------------------------------------------------------------------------------------------
pat = crop2x("R1")                      # 1922 x 1082 board px at 2x, a 1 px margin all round
pat = pat.crop((2, 2, pat.size[0] - 2, pat.size[1] - 2))
assert pat.size == (3840, 2160), pat.size
base = Image.new("RGBA", pat.size, (0x2F, 0xDD, 0x78, 255))
bgpic = Image.alpha_composite(base, pat).resize((1024, 576), Image.LANCZOS)
pieces["R1"] = bgpic
report.append("R1 Background: pattern over #2FDD78, 3840x2160 -> 1024x576 (opaque)")

# 2. Faces ------------------------------------------------------------------------------------------------------
FACES = {"R10": (1, 245, 17), "R15": (1, 146, 245), "R23": (188, 1, 245), "R31": (233, 233, 233)}
for k, col in FACES.items():
    arr = f32(pieces[k])
    ch = int(np.argmax(col))
    white = np.clip(arr[..., ch] * 255.0 / col[ch], 0, 1)
    out = np.dstack([white, white, white, arr[..., 3]])
    # check: tint back with the face colour, compare premultiplied with the original
    back = out.copy()
    back[..., :3] = out[..., :3] * (np.array(col) / 255.0)
    d = np.abs(over_bg(back, (47, 221, 120)) - over_bg(arr, (47, 221, 120))).max() * 255
    pieces[k] = u8(out)
    report.append("%s Face whitened (channel %s of %s); tinted back vs Figma colour: max diff %.1f / 255" % (k, "RGB"[ch], col, d))

# 3. Card1 plate -> Plate (fill) + Edge (outline) ---------------------------------------------------------------
orig = f32(crop2x("R30"))
A = orig[..., 3]
c = orig[..., :3].mean(axis=2)
G, W = 77 / 255.0, 1.0
s = np.clip(A * (c - G) / (W - G), 0, 1)           # stroke coverage
f = np.clip(A * (W - c) / (W - G), 0, 1)           # fill coverage
f[A < 1e-6] = 0
edge_a = np.where(s > 0.02, A, 0.0)
edge = np.dstack([np.ones_like(A)] * 3 + [edge_a])
fill = np.dstack([np.ones_like(A)] * 3 + [f])
# check: Edge (white) under Plate (tinted #4D4D4D) over green = the original over green
plate_t = fill.copy()
plate_t[..., :3] = G
lay = over_bg(edge, (47, 221, 120))
pa = plate_t[..., 3:4]
lay = plate_t[..., :3] * pa + lay * (1 - pa)
d = np.abs(lay - over_bg(orig, (47, 221, 120))).max() * 255
e1 = P.find("Grid/Card1/Edge")
pl = P.find("Grid/Card1/Plate")
ox, oy = round((pl["X"] - e1["X"]) * S), round((pl["Y"] - e1["Y"]) * S)
cw, chh = round(pl["w"] * S), round(pl["h"] * S)
assert np.all(f[:oy, :] < 0.01) and np.all(f[:, :ox] < 0.01) and np.all(f[oy + chh:, :] < 0.01) and np.all(f[:, ox + cw:] < 0.01), "fill outside the crop"
pieces["E1"] = u8(edge)
pieces["R30"] = u8(fill[oy:oy + chh, ox:ox + cw])
report.append("R30 split: E1 outline %s + R30 plate fill %s (cropped at %d,%d); layered vs Figma: max diff %.1f / 255" % (
    pieces["E1"].size, pieces["R30"].size, ox, oy, d))

# 4. S1 white splat ---------------------------------------------------------------------------------------------
raw = Image.open("raw/c0c1118a.png").convert("RGBA")
alpha = raw.split()[3]
spl = Image.merge("RGBA", (Image.new("L", raw.size, 255),) * 3 + (alpha,)).resize((512, 512), Image.LANCZOS)
# premultiplied resize artefacts: force white RGB
arr = np.asarray(spl).copy()
arr[..., :3] = 255
pieces["S1"] = Image.fromarray(arr)
bb = alpha.getbbox()
report.append("S1 splat: raw %s (alpha bbox %s) -> white 512x512" % (raw.size, bb))

# 5. merge --------------------------------------------------------------------------------------------------------
def diff(a, b):
    return 999 if a.size != b.size else sum(ImageStat.Stat(ImageChops.difference(a, b)).mean) / 4


def family(k):
    e = by_img[k]
    parent = P.by.get(e["p"])
    return (e["n"], re.sub(r"\d+", "", parent["n"]) if parent else "", pieces[k].size)


def order(k):
    return (0 if k[0] == "R" else 1, int(k[1:]))


files, owner, loose = [], {}, []
for key in sorted(pieces, key=order):
    match = next((g for g in files if diff(pieces[g], pieces[key]) < 0.5), None)
    if match is None:
        for g in files:
            if family(g) == family(key):
                d = diff(pieces[g], pieces[key])
                if d < 12:
                    match = g
                    loose.append("%s -> %s (%s / %s, mean diff %.2f)" % (key, g, family(key)[1], family(key)[0], d))
                    break
    owner[key] = match or key
    if match is None:
        files.append(key)
# the tab shapes must be ONE picture (CONTRACT): report how close the four are
tabk = [P.find("Tabs/%s" % n)["img"] for n in ("PrimaryTab", "SecondaryTab", "UtilityTab", "AbilityTab")]
report.append("tab shapes %s -> owners %s; diffs vs %s: %s" % (tabk, [owner[k] for k in tabk], tabk[0],
              ["%.2f" % diff(pieces[tabk[0]], pieces[k]) for k in tabk[1:]]))
for f_ in os.listdir("final"):
    os.remove(os.path.join("final", f_))
for key in files:
    pieces[key].save(os.path.join("final", key + ".png"))
lines = [l.strip().rstrip(",") for l in open("plan_fixed.lua", encoding="utf-8") if l.strip()]
open("plan.lua", "w", encoding="utf-8").write("{\n" + ",\n".join(lines) + "\n}\n")
json.dump({"owner": owner, "pieces": {k: {"file": owner[k] + ".png", "px": list(pieces[k].size),
                                          "part": (P.by[by_img[k]["p"]]["n"] if by_img[k]["p"] else "Board") + "/" + by_img[k]["n"]}
                                      for k in sorted(pieces, key=order)}}, open("pieces.json", "w"), indent=1)
print("\n".join(report))
print("merges:\n  " + "\n  ".join(loose))
print(len(pieces), "pictures ->", len(files), "uploads:", " ".join(files))
