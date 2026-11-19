# Cuts the new transparent INKSHOT logo (art/inkshot_logo_v3.png, from cut_background.py) into the loading screens'
# pieces, like reference/loading_screen/tools/slice_logo.py did for the old logo:
#   V2 (live, LoadingGuiV2):  Ink / Shot halves WITH every loose droplet (V2 shows no droplet pictures of its own)
#                             + their white masks (the shine band)
#   V1 (rollback, LoadingGui): Ink / Shot halves WITHOUT the 9 biggest loose droplets + masks (shine, flash),
#                             the droplets on one sheet (they fly in from the seam), LogoGlow (blurred silhouette)
# Halves: INK = blue/cyan, SHOT = purple/pink; left of the band = INK, right of it = SHOT; in the band the hue
# decides, dark outline and pale pixels go to the nearest decided half; 2 px overlap so no seam shows.
# Writes art/v3/*.png + art/v3/layout.json (every piece in crop px, the O, the baseline). Add-back check printed.
# Usage: python3 slice_logo_v3.py <inkshot_logo_v3.png> <out_dir>
import json, os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
MAXPX = 1024  # Roblox image cap
OVERLAP = 2
BAND = (776, 916)  # crop px (source 870..1010): K's right leg .. S's left half
N_V1_DROPS = 9

im = Image.open(SRC).convert("RGBA")
px = np.asarray(im).copy()
a = px.astype(np.float32) / 255
H, W = a.shape[:2]
A = a[..., 3]
rgb = a[..., :3]
mx, mn = rgb.max(axis=2), rgb.min(axis=2)
s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
v = mx
r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
d = np.maximum(mx - mn, 1e-6)
h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
solid = A > 0.01
X = np.arange(W)[None, :].repeat(H, 0)

# 1) loose droplets: alpha islands apart from the body (soft edges grown from the A > 0.5 core)
core, n = ndimage.label(A > 0.5)
sizes = ndimage.sum(np.ones_like(A), core, range(1, n + 1))
body = int(np.argmax(sizes)) + 1
dist_body = ndimage.distance_transform_edt(core != body)
islands = []
for i in range(1, n + 1):
    if i == body:
        continue
    mine = core == i
    dist_me = ndimage.distance_transform_edt(~mine)
    m = ndimage.binary_dilation(mine, iterations=4) & solid & (dist_me < dist_body)
    ys, xs = np.where(m)
    islands.append({"area": int(mine.sum()), "x": int(xs.min()), "y": int(ys.min()), "w": int(xs.max() - xs.min() + 1),
                    "h": int(ys.max() - ys.min() + 1), "mask": m})
islands.sort(key=lambda it: -it["area"])
v1drops = sorted(islands[:N_V1_DROPS], key=lambda it: it["x"])
v1dropmask = np.zeros((H, W), bool)
for it in v1drops:
    v1dropmask |= it["mask"]

# 2) halves
label = np.zeros((H, W), np.int8)
label[(X < BAND[0]) & solid] = 1
label[(X > BAND[1]) & solid] = 2
band = (X >= BAND[0]) & (X <= BAND[1]) & solid
# light areas (faces, rims, splash) are decided as whole connected pieces: every piece touching the band votes,
# pixels outside the band by side, tinted pixels inside it by hue; a clear winner takes the piece's band pixels
# (no zig-zag seam). Mixed pieces fall back to a per-pixel hue vote. Dark outline follows the nearest half.
tinted = (s > 0.06) & (v > 0.3)
blue = tinted & (h >= 165) & (h < 252)
purple = tinted & (h >= 252) & (h < 350)
light = solid & (v > 0.55)
llab, ln = ndimage.label(light)
for j in np.unique(llab[band & light]):
    if j == 0:
        continue
    comp = llab == j
    inb = comp & band
    v1 = int((comp & (X < BAND[0])).sum() + (inb & blue).sum())
    v2 = int((comp & (X > BAND[1])).sum() + (inb & purple).sum())
    if v1 + v2 == 0:
        continue
    if max(v1, v2) >= 0.8 * (v1 + v2):
        label[inb] = 1 if v1 > v2 else 2
    else:
        label[inb & blue] = 1
        label[inb & purple] = 2
coloured = (s > 0.22) & (v > 0.3)
label[band & (label == 0) & coloured & blue] = 1
label[band & (label == 0) & coloured & purple] = 2
undecided = band & (label == 0)
_, (iy, ix) = ndimage.distance_transform_edt(label == 0, return_indices=True)
label[undecided] = label[iy[undecided], ix[undecided]]

# clean-up: small pieces of one half in the band that mostly touch the other half join it
for _ in range(2):
    for k, other in ((1, 2), (2, 1)):
        lab, m = ndimage.label(label == k)
        if m == 0:
            continue
        sz = ndimage.sum(np.ones_like(A), lab, range(1, m + 1))
        cen = ndimage.center_of_mass(np.ones_like(A), lab, range(1, m + 1))
        for j in range(1, m + 1):
            if sz[j - 1] >= 4000 or not (BAND[0] - 20 <= cen[j - 1][1] <= BAND[1] + 20):
                continue
            piece = lab == j
            ring = ndimage.binary_dilation(piece, iterations=2) & ~piece & solid
            if (label[ring] == other).sum() > 2 * (label[ring] == k).sum():
                label[piece] = other

layout = {"crop": {"w": W, "h": H}, "pieces": {}, "drops": []}


def save_piece(name, alpha_mask, white=False):
    part = px.copy()
    part[..., 3] = np.where(alpha_mask, part[..., 3], 0)
    if white:
        part[..., :3] = 255
    ys, xs = np.where(part[..., 3] > 2)
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    crop = Image.fromarray(part[y0:y1, x0:x1])
    sc = min(1.0, MAXPX / max(x1 - x0, y1 - y0))
    ow, oh = round((x1 - x0) * sc), round((y1 - y0) * sc)
    if sc < 1:
        crop = crop.resize((ow, oh), Image.LANCZOS)
    crop.save(os.path.join(OUT, name + ".png"))
    layout["pieces"][name] = {"x": x0, "y": y0, "w": x1 - x0, "h": y1 - y0, "png": [ow, oh]}


for k, half in ((1, "Ink"), (2, "Shot")):
    mine = label == k
    reach = ndimage.binary_dilation(mine, iterations=OVERLAP) & (label > 0)
    # V2: everything
    save_piece("V2_Logo" + half, reach)
    save_piece("V2_Logo" + half + "Mask", reach, white=True)
    # V1: without the sheet's droplets (the halves' own bounds are kept the same as V2's for simple placement)
    save_piece("V1_Logo" + half, reach & ~v1dropmask)
    save_piece("V1_Logo" + half + "Mask", reach & ~v1dropmask, white=True)

# V1 glow: the whole logo's silhouette, padded and blurred (white; a UIGradient tints it)
PAD = 140
sil = np.zeros((H + 2 * PAD, W + 2 * PAD), np.uint8)
sil[PAD:PAD + H, PAD:PAD + W] = (A * 255).astype(np.uint8)
glow = Image.fromarray(sil).filter(ImageFilter.GaussianBlur(34))
gw = 1024
gh = round(glow.height * gw / glow.width)
glow = glow.resize((gw, gh), Image.LANCZOS)
ga = np.clip(np.asarray(glow).astype(np.float32) * 1.6, 0, 255).astype(np.uint8)
gimg = np.zeros((gh, gw, 4), np.uint8)
gimg[..., :3] = 255
gimg[..., 3] = ga
Image.fromarray(gimg).save(os.path.join(OUT, "V1_LogoGlow.png"))
layout["pieces"]["V1_LogoGlow"] = {"x": -PAD, "y": -PAD, "w": W + 2 * PAD, "h": H + 2 * PAD, "png": [gw, gh]}

# V1 drops sheet: one row, 4 px apart, full size
cells = []
for it in v1drops:
    part = px.copy()
    part[..., 3] = np.where(it["mask"], part[..., 3], 0)
    cells.append((Image.fromarray(part[it["y"]:it["y"] + it["h"], it["x"]:it["x"] + it["w"]]), it))
sw = sum(c.width for c, _ in cells) + 4 * (len(cells) + 1)
sh = max(c.height for c, _ in cells) + 8
sheet = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
cx = 4
for i, (c, it) in enumerate(cells):
    sheet.paste(c, (cx, 4))
    layout["drops"].append({"name": "Drop%d" % (i + 1), "x": it["x"], "y": it["y"], "w": it["w"], "h": it["h"],
                            "rect": [cx, 4, c.width, c.height]})
    cx += c.width + 4
assert sw <= MAXPX, sw
sheet.save(os.path.join(OUT, "V1_Drops.png"))
layout["pieces"]["V1_Drops"] = {"png": [sw, sh]}

# the crosshair O (measured on check/o_grid.png: centre dot 1462,406 in the source; white ring ~80 / ~125 px)
cut = json.load(open(os.path.join(os.path.dirname(SRC), "cut.json")))
ox, oy = cut["crop"]["x"], cut["crop"]["y"]
layout["o"] = {"x": 1462 - ox, "y": 406 - oy, "inner": 80, "outer": 125}
# the letters' baseline (bottom of the 3D base under the letters, source y ~585) for V1's zoom pivot
layout["baseline_y"] = 585 - oy
layout["loose_islands"] = len(islands)

# add-back check: V2 halves composited == the logo; V1 halves + drops == the logo
def comp(names_masks):
    out = np.zeros_like(px)
    for m in names_masks:
        out = np.where(m[..., None], px, out)
    return out


m1, m2 = label == 1, label == 2
full = np.where(solid[..., None], px, 0)
d2 = np.abs(comp([m1, m2]).astype(int) - full.astype(int)).max()
d1 = np.abs(comp([m1 & ~v1dropmask, m2 & ~v1dropmask, v1dropmask]).astype(int) - full.astype(int)).max()
print("islands", len(islands), "v1 drops", len(v1drops), "unlabelled", int((solid & (label == 0)).sum()),
      "add-back V2", int(d2), "V1", int(d1))
for name, p in layout["pieces"].items():
    print(name, p)
json.dump(layout, open(os.path.join(OUT, "layout.json"), "w"), indent=1)

# previews: the halves pulled apart on the backdrop colour (V2 top, V1 bottom with the drops moved down)
prev = Image.new("RGBA", (W + 200, 2 * H + 60), (12, 14, 28, 255))
for row, pre in ((0, "V2_"), (1, "V1_")):
    for name, dx in (("LogoInk", 0), ("LogoShot", 200)):
        p = layout["pieces"][pre + name]
        img = Image.open(os.path.join(OUT, pre + name + ".png")).resize((p["w"], p["h"]), Image.LANCZOS)
        prev.alpha_composite(img, (p["x"] + dx, p["y"] + 20 + row * (H + 20)))
for dr in layout["drops"]:
    c = sheet.crop((dr["rect"][0], dr["rect"][1], dr["rect"][0] + dr["rect"][2], dr["rect"][1] + dr["rect"][3]))
    prev.alpha_composite(c, (dr["x"] + 100, dr["y"] + H + 40 + 20))
prev.convert("RGB").resize(((W + 200) // 2, (2 * H + 60) // 2)).save(os.path.join(OUT, "preview_halves.jpg"), quality=88)
