# Cuts the INKSHOT logo into the loading screen's art (PLAN.md §6):
#   LogoInk / LogoShot        the INK and SHOT halves (colour cut), loose droplets removed, scaled to fit 1024 px
#   LogoInkMask / ...ShotMask white silhouettes of the halves (shine band, brightness flashes)
#   LogoGlow                  the whole logo's silhouette blurred, with padding (tinted in Roblox)
#   Drops                     the 9 loose droplets on one sheet
# Writes art/*.png and art/layout.json (every piece's place in source pixels, sheet rects, the O's centre).
# Check: halves + drops composited back at full size == the source (max error printed).
import json, os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
SCALE = 0.88  # the halves are 1101 / 1156 px wide at full size: Roblox caps images at 1024
OVERLAP = 2  # source px each half reaches into the other (no see-through seam once scaled)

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

# 1) loose droplets: every alpha component except the body (soft edges included: grown from the A > 0.5 core)
core, n = ndimage.label(A > 0.5)
sizes = ndimage.sum(np.ones_like(A), core, range(1, n + 1))
body = int(np.argmax(sizes)) + 1
dist_body = ndimage.distance_transform_edt(core != body)
drops = []
dropmask = np.zeros((H, W), bool)
for i in range(1, n + 1):
    if i == body:
        continue
    mine = core == i
    dist_me = ndimage.distance_transform_edt(~mine)
    m = ndimage.binary_dilation(mine, iterations=5) & solid & (dist_me < dist_body)
    dropmask |= m
    ys, xs = np.where(m)
    drops.append({"x": int(xs.min()), "y": int(ys.min()), "w": int(xs.max() - xs.min() + 1), "h": int(ys.max() - ys.min() + 1), "mask": m})
drops.sort(key=lambda dr: dr["x"])

# 2) halves: INK = 1, SHOT = 2 (split_test.py's rule)
label = np.zeros((H, W), np.int8)
label[(X < 800) & solid] = 1
label[(X > 1100) & solid] = 2
band = (X >= 800) & (X <= 1100) & solid
blue = (h >= 170) & (h < 252) & (s > 0.25) & (v > 0.25)
purple = (h >= 252) & (h < 345) & (s > 0.25) & (v > 0.25)
whiteish = (s < 0.22) & (v > 0.65)
label[band & blue] = 1
wl, _ = ndimage.label(whiteish & solid & (X <= 1100))
touch = np.unique(wl[(X < 800) & (wl > 0)])
label[band & np.isin(wl, touch[touch > 0])] = 1
label[band & purple] = 2
undecided = band & (label == 0)
_, (iy, ix) = ndimage.distance_transform_edt(label == 0, return_indices=True)
label[undecided] = label[iy[undecided], ix[undecided]]
label[dropmask] = 0

# 3) clean-up: small islands of one half inside the other's area go to the other half; thin strands (hairline
#    outlines) on the seam go to the half they touch most
for _ in range(2):
    for k, other in ((1, 2), (2, 1)):
        lab, m = ndimage.label(label == k)
        if m == 0:
            continue
        sz = ndimage.sum(np.ones_like(A), lab, range(1, m + 1))
        big = int(np.argmax(sz)) + 1
        centres = ndimage.center_of_mass(np.ones_like(A), lab, range(1, m + 1))
        for j in range(1, m + 1):
            if j != big and sz[j - 1] < 6000 and 760 <= centres[j - 1][1] <= 1140:
                label[lab == j] = other
for k, other in ((1, 2), (2, 1)):
    mine = label == k
    opened = ndimage.binary_opening(mine, structure=np.ones((5, 5)))
    thin = mine & ~opened & band
    lab, m = ndimage.label(thin)
    for j in range(1, m + 1):
        piece = lab == j
        ring = ndimage.binary_dilation(piece, iterations=2) & ~piece
        if (label[ring] == other).sum() > (label[ring] == k).sum():
            label[piece] = other

# the S's pale top outline runs left into the K as a hairline: thin INK strands right of the K go to SHOT
mine = label == 1
thin = mine & ~ndimage.binary_opening(mine, structure=np.ones((7, 7))) & (X > 950)
label[thin] = 2

# 4) export
layout = {"source": {"w": W, "h": H}, "scale": SCALE, "pieces": {}, "drops": []}

def save_piece(name, alpha_mask, white=False):
    part = px.copy()
    part[..., 3] = np.where(alpha_mask, part[..., 3], 0)
    if white:
        part[..., :3] = 255
    ys, xs = np.where(part[..., 3] > 2)
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    crop = Image.fromarray(part[y0:y1, x0:x1])
    ow, oh = round((x1 - x0) * SCALE), round((y1 - y0) * SCALE)
    crop = crop.resize((ow, oh), Image.LANCZOS)
    crop.save(os.path.join(OUT, name + ".png"))
    layout["pieces"][name] = {"x": x0, "y": y0, "w": x1 - x0, "h": y1 - y0, "png": [ow, oh]}
    return part

for k, name in ((1, "LogoInk"), (2, "LogoShot")):
    mine = label == k
    reach = ndimage.binary_dilation(mine, iterations=OVERLAP) & (label > 0)
    save_piece(name, reach)
    save_piece(name + "Mask", reach, white=True)

# glow: the whole logo's silhouette, padded and blurred (white; a UIGradient tints it)
PAD = 140
sil = np.zeros((H + 2 * PAD, W + 2 * PAD), np.uint8)
sil[PAD:PAD + H, PAD:PAD + W] = (A * 255).astype(np.uint8)
glow = Image.fromarray(sil).filter(ImageFilter.GaussianBlur(34))
gw = 1024
gh = round(glow.height * gw / glow.width)
glow = glow.resize((gw, gh), Image.LANCZOS)
ga = np.asarray(glow).astype(np.float32)
ga = np.clip(ga * 1.6, 0, 255).astype(np.uint8)  # a fuller core
gimg = np.zeros((gh, gw, 4), np.uint8)
gimg[..., :3] = 255
gimg[..., 3] = ga
Image.fromarray(gimg).save(os.path.join(OUT, "LogoGlow.png"))
layout["pieces"]["LogoGlow"] = {"x": -PAD, "y": -PAD, "w": W + 2 * PAD, "h": H + 2 * PAD, "png": [gw, gh]}

# drops sheet: one row, 4 px apart, at the halves' scale
cells = []
for i, dr in enumerate(drops):
    part = px.copy()
    part[..., 3] = np.where(dr["mask"], part[..., 3], 0)
    crop = Image.fromarray(part[dr["y"]:dr["y"] + dr["h"], dr["x"]:dr["x"] + dr["w"]])
    ow, oh = max(1, round(dr["w"] * SCALE)), max(1, round(dr["h"] * SCALE))
    cells.append((crop.resize((ow, oh), Image.LANCZOS), dr))
sw = sum(c.width for c, _ in cells) + 4 * (len(cells) + 1)
sh = max(c.height for c, _ in cells) + 8
sheet = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
cx = 4
for i, (c, dr) in enumerate(cells):
    sheet.paste(c, (cx, 4))
    layout["drops"].append({"name": "Drop%d" % (i + 1), "x": dr["x"], "y": dr["y"], "w": dr["w"], "h": dr["h"],
                            "rect": [cx, 4, c.width, c.height]})
    cx += c.width + 4
sheet.save(os.path.join(OUT, "Drops.png"))
layout["pieces"]["Drops"] = {"png": [sw, sh]}

# the crosshair O's centre and ring (measured: centre dot 1483-1519 x 389-422; ring radii ~100 / ~140)
layout["o"] = {"x": 1501, "y": 405, "inner": 100, "outer": 140}

# add-back check at full size (before scaling): halves (without overlap) + drops == source
check = np.zeros_like(px)
for k in (1, 2):
    check = np.where(((label == k) | ((label == 0) & dropmask & (k == 1)))[..., None], px, check)
diff = np.abs(check.astype(int) - np.where(solid[..., None], px, 0).astype(int))
undecided_left = int(((label == 0) & solid & ~dropmask).sum())
print("drops", len(drops), "undecided", undecided_left, "add-back max diff", int(diff.max()))
for name, p in layout["pieces"].items():
    print(name, p)
json.dump(layout, open(os.path.join(OUT, "layout.json"), "w"), indent=1)

# preview: the halves pulled apart + the whole put back together, on the backdrop colour
prev = Image.new("RGBA", (W + 160, 2 * H + 60), (12, 14, 28, 255))
for name, dx in (("LogoInk", 0), ("LogoShot", 160)):
    p = layout["pieces"][name]
    img = Image.open(os.path.join(OUT, name + ".png")).resize((p["w"], p["h"]), Image.LANCZOS)
    prev.alpha_composite(img, (p["x"] + dx, p["y"] + 20))
    prev.alpha_composite(img, (p["x"] + 80, p["y"] + H + 40))
for dr in layout["drops"]:
    c = sheet.crop((dr["rect"][0], dr["rect"][1], dr["rect"][0] + dr["rect"][2], dr["rect"][1] + dr["rect"][3])).resize((dr["w"], dr["h"]))
    prev.alpha_composite(c, (dr["x"] + 80, dr["y"] + H + 40))
prev.convert("RGB").resize(((W + 160) // 2, (2 * H + 60) // 2)).save(os.path.join(OUT, "preview_halves.jpg"), quality=88)
