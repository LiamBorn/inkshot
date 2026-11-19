"""White (tintable) template art for Drafts.InventoryScreen_Final, made from the Figma import's own 2x pictures
(reference/final_inventory_figma_export/final/*.png = Figma renders of FInalInventory 1606:1144), inv-import 2026-11-04.

A coloured Figma render of a one-colour shape over its black drop shadow is c * a_face / a_total per channel (the
shadow is black), so  r = channel / c  is the face's share of each pixel. The white copy keeps a_total and sets
RGB = 255 * r: tinted with ImageColor3 = c it gives c * r back (the shadow stays black). Every white copy is checked
by re-tinting it and comparing with the Figma render it came from.

Outputs (art/, 2x, design px boxes in brackets, relative to their parent part in the template):
  face_white.png    the card face + its 0,2,r6 35 % shadow          [Card: -3, -1, 276 x 341]    from R27 R32 R38 R48
  face_flat.png     the face shape alone (Shade / Lift source)       [Card: 4, 4, 262 x 327]
  b159_white.png    CONTENTS shape + its 0,4,r6 35 % shadow          [button: -7, -3, 173 x 64]  from R8
  b75_white.png     amount shape + its shadow                        [button: -7, -3, 89 x 64]   from R13
  tex_face.png      bold halftone (full alpha) cut to the face's top-right corner [face: 119, 0, 143 x 144.5]
  tex_b159.png      bold halftone cut to CONTENTS' right end         [button: 103.5, 0, 55.5 x 50]
  tex_b75.png       bold halftone cut to an amount's right end       [button: 19.5, 0, 55.5 x 50]
  lift.png          black hover shadow of the face, 0,8,r12 at full alpha (the binder shows it at 50 %)
                                                                     [Card: -14, -6, 298 x 361]
  spinner.png       the preview's spinner ring: white ring at 35 % + a white top quarter [24 x 24, 96 px]
"""
import json
import os

import numpy as np
from PIL import Image, ImageFilter

EXP = "/Users/liamsantos/Roblox Splatoon/reference/final_inventory_figma_export"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "art")
os.makedirs(OUT, exist_ok=True)
report = {}


def load(key):
    return np.asarray(Image.open(os.path.join(EXP, "final", key + ".png")).convert("RGBA"), dtype=np.float64)


def save(name, arr):
    arr = np.clip(np.rint(arr), 0, 255).astype(np.uint8)
    Image.fromarray(arr, "RGBA").save(os.path.join(OUT, name), optimize=True)
    return arr


def hexrgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], dtype=np.float64)


def white_from(pics):
    """pics: [(array, colour hex)] of the same shape -> white copy (alpha averaged, face share averaged)."""
    shares, alphas = [], []
    for arr, col in pics:
        c = hexrgb(col)
        d = int(np.argmax(c))
        shares.append(np.clip(arr[..., d] / c[d], 0, 1))
        alphas.append(arr[..., 3])
    a = np.mean(alphas, axis=0)
    r = np.mean(shares, axis=0)
    r[a < 1] = 1
    out = np.zeros(a.shape + (4,))
    out[..., :3] = (255 * r)[..., None]
    out[..., 3] = a
    return out


def check(name, white, pics):
    """Re-tint the white copy with each source colour and compare with the Figma render (premultiplied, /255)."""
    w = white / 255
    res = {}
    for arr, col in pics:
        c = hexrgb(col) / 255
        t = arr / 255
        pre_w = np.dstack([w[..., :3] * c * w[..., 3:], w[..., 3:]])
        pre_t = np.dstack([t[..., :3] * t[..., 3:], t[..., 3:]])
        diff = np.abs(pre_w - pre_t) * 255
        res[col] = [round(float(diff.mean()), 3), round(float(diff.max()), 1)]
    report[name] = res
    print(name, "re-tint vs Figma (mean, max /255):", res)


# ---------------------------------------------------------------- card face (+ shadow) and the flat face
faces = [(load("R27"), "#bc01f5"), (load("R32"), "#f58f01"), (load("R38"), "#01f511"), (load("R48"), "#0192f5")]
face_white = white_from(faces)
save("face_white.png", face_white)
check("face_white", face_white, faces + [(load("R43"), "#e9e9e9")])
# the face shape alone: alpha = a_total * share, cropped to the face box (picture origin = face - (7, 5) design px)
share = face_white[..., 0] / 255
flat_a = face_white[..., 3] * share
fx, fy = 14, 10                                   # 7, 5 design px at 2x
flat = np.zeros((654, 524, 4))
flat[..., :3] = 255
flat[..., 3] = flat_a[fy:fy + 654, fx:fx + 524]
save("face_flat.png", flat)
cov_face = flat[..., 3] / 255                     # face coverage on the 2x face grid (524 x 654)

# Shade check: face_flat tinted #151515 + the Figma gradient (alpha 0 at 2.2 %, .15 at 17.4 %, .429 at 41.9 %,
# .67 at 61.8 %, .99 at 84.3 %, 1 at 86.7 %, top to bottom) vs the Figma Shade render R28 (face box at 1, 1 design)
stops = [(0, 0), (0.022, 0), (0.174, 0.15), (0.419, 0.429), (0.618, 0.67), (0.843, 0.99), (0.867, 1), (1, 1)]
ys = (np.arange(654) + 0.5) / 654
ga = np.interp(ys, [s[0] for s in stops], [s[1] for s in stops])
shade_a = cov_face * ga[:, None]
r28 = load("R28")
fig = r28[2:2 + 654, 2:2 + 524]
d = np.abs(shade_a * 255 - fig[..., 3])
report["shade_gradient"] = [round(float(d.mean()), 3), round(float(d.max()), 1)]
print("shade (face_flat x gradient) vs Figma R28 alpha (mean, max /255):", report["shade_gradient"])

# ---------------------------------------------------------------- the pop-up buttons (+ their 0,4,r6 shadow)
b159 = [(load("R8"), "#5ab2ff")]
b159_white = white_from(b159)
save("b159_white.png", b159_white)
check("b159_white", b159_white, b159)
b75 = [(load("R13"), "#49f365")]
b75_white = white_from(b75)
save("b75_white.png", b75_white)
check("b75_white", b75_white, b75)


def coverage(white, x0, y0, w, h):
    """Shape coverage (face share x alpha) on the button's own 2x grid (picture origin = button - (7, 3))."""
    a = white[..., 3] / 255 * (white[..., 0] / 255)
    return a[y0:y0 + h, x0:x0 + w]


cov_b159 = coverage(b159_white, 14, 6, 318, 100)
cov_b75 = coverage(b75_white, 14, 6, 150, 100)

# ---------------------------------------------------------------- the bold halftone (Figma image fill, FILL mode)
tex = np.asarray(Image.open(os.path.join(EXP, "raw", "3983a07f.png")).convert("RGBA"), dtype=np.float64)


def fill_into(rect_w, rect_h, scale=2):
    """Figma FILL (cover, centred) of the halftone into a rect -> premultiplied RGBA at `scale`, the rect's size."""
    th, tw = tex.shape[:2]
    k = max(rect_w / tw, rect_h / th)
    dw, dh = tw * k, th * k
    big = np.dstack([tex[..., :3] * tex[..., 3:] / 255, tex[..., 3:]])           # premultiplied
    img = Image.fromarray(np.clip(np.rint(big), 0, 255).astype(np.uint8), "RGBA")
    W, H = int(round(dw * scale)), int(round(dh * scale))
    img = np.asarray(img.resize((W, H), Image.LANCZOS), dtype=np.float64)
    ox, oy = int(round((dw - rect_w) / 2 * scale)), int(round((dh - rect_h) / 2 * scale))
    return img[oy:oy + int(round(rect_h * scale)), ox:ox + int(round(rect_w * scale))]


def halftone_cut(rect, box, cov, cov_origin=(0, 0)):
    """rect = the Tex Halftone rect, box = the output box (both in the parent's design px); cov = the parent shape's
    coverage on its 2x grid (origin cov_origin). Returns the white-ish halftone (un-premultiplied) cut by the shape."""
    rx, ry, rw, rh = rect
    bx, by, bw, bh = box
    pre = fill_into(rw, rh)
    W, H = int(round(bw * 2)), int(round(bh * 2))
    out = np.zeros((H, W, 4))
    # paste the rect's pixels into the box grid (both on whole 2x pixels: offsets rounded)
    ox, oy = int(round((rx - bx) * 2)), int(round((ry - by) * 2))
    ph, pw = pre.shape[:2]
    x0, y0 = max(0, ox), max(0, oy)
    x1, y1 = min(W, ox + pw), min(H, oy + ph)
    out[y0:y1, x0:x1] = pre[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
    # the parent's shape coverage on the box grid
    cx, cy = int(round(bx * 2)) - cov_origin[0], int(round(by * 2)) - cov_origin[1]
    c = np.zeros((H, W))
    sub = cov[max(0, cy):cy + H, max(0, cx):cx + W]
    c[:sub.shape[0], :sub.shape[1]] = sub
    out *= c[..., None]
    a = out[..., 3]
    rgb = np.where(a[..., None] > 0, out[..., :3] / np.maximum(a[..., None], 1e-6) * 255, 255)
    return np.dstack([np.clip(rgb, 0, 255), a])


save("tex_face.png", halftone_cut((119, 0, 143, 144.5), (119, 0, 143, 144.5), cov_face))
save("tex_b159.png", halftone_cut((103.61, 0, 55.39, 69.9), (103.5, 0, 55.5, 50), cov_b159))
save("tex_b75.png", halftone_cut((19.61, 0, 55.39, 69.9), (19.5, 0, 55.5, 50), cov_b75))

# Texture check: the import's Card Texture render R34 = this halftone at 25 % cut by the face (face at 1, 1 design)
r34 = load("R34")
tf = np.asarray(Image.open(os.path.join(OUT, "tex_face.png")).convert("RGBA"), dtype=np.float64)
fig_t = r34[2:2 + 289, 2 + 238:2 + 238 + 286, 3]
d = np.abs(tf[..., 3] * 0.25 - fig_t)
report["tex_face_vs_R34_alpha"] = [round(float(d.mean()), 3), round(float(d.max()), 1)]
print("tex_face at 25 % vs Figma Card Texture R34 alpha (mean, max /255):", report["tex_face_vs_R34_alpha"])

# ---------------------------------------------------------------- the hover shadow (M2: 0, 8, r 12, 50 %)
# Figma's radius r ~ a Gaussian of sigma r / 2 (fitted below on the face's own 0,2,r6 shadow)
def shadow_of(cov, pad, dy, radius):
    H, W = cov.shape
    big = np.zeros((H + 2 * pad, W + 2 * pad))
    big[pad + dy:pad + dy + H, pad:pad + W] = cov
    img = Image.fromarray(np.clip(np.rint(big * 255), 0, 255).astype(np.uint8), "L")
    return np.asarray(img.filter(ImageFilter.GaussianBlur(radius)), dtype=np.float64) / 255


# fit: the face's own shadow outside the face (alpha where share == 0) vs blur(face, 0,2) at 35 %
cov_pic = face_white[..., 3] / 255 * share                          # face coverage on the face_white grid
outside = share < 0.02
best = None
for sig in np.arange(1.5, 7.01, 0.25):                               # sigma in 2x px
    H, W = cov_pic.shape
    sh = np.zeros_like(cov_pic)
    sh[4:, :] = cov_pic[:-4, :]                                      # 2 design px down = 4 at 2x
    blur = np.asarray(Image.fromarray(np.clip(np.rint(sh * 255), 0, 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(sig)), dtype=np.float64) / 255
    err = np.abs(blur * 0.35 * 255 - face_white[..., 3])[outside].mean()
    if best is None or err < best[1]:
        best = (sig, err)
report["shadow_sigma_fit_2x"] = [float(best[0]), round(float(best[1]), 3)]
k = best[0] / 12                                                     # sigma per Figma radius px at 2x (r6 -> 12 px)
print("Figma r6 shadow ~ sigma %.2f px at 2x (mean err %.3f /255) -> sigma = %.3f x radius(2x)" % (best[0], best[1], k))
lift_sigma = k * 24                                                  # r12 at 2x = 24 px
pad = 48                                                             # 24 design px: room for the 3-sigma tail below
lift = shadow_of(cov_face, pad, 16, lift_sigma)                      # 8 design px down = 16 at 2x
# keep 10 design px above the face and 18 at the sides (24 below): box = face (4, 4) - (18, 10)
lift = lift[pad - 20:, pad - 36:lift.shape[1] - (pad - 36)]
la = np.zeros(lift.shape + (4,))
la[..., 3] = lift * 255
save("lift.png", la)
report["lift_edge_max_alpha"] = [round(float(lift[0, :].max() * 255), 2), round(float(lift[-1, :].max() * 255), 2), round(float(lift[:, 0].max() * 255), 2)]
report["lift_box_card"] = [4 - 18, 4 - 10, la.shape[1] / 2, la.shape[0] / 2]
print("lift.png", la.shape[1], "x", la.shape[0], "box in Card:", report["lift_box_card"])

# ---------------------------------------------------------------- spinner ring (the preview's E11 ring)
N, SS = 96, 4
yy, xx = np.mgrid[0:N * SS, 0:N * SS]
cx = cy = N * SS / 2
dx, dy = (xx + 0.5 - cx), (yy + 0.5 - cy)
rr = np.hypot(dx, dy) / SS
ring = ((rr <= 48) & (rr >= 48 - 14)).astype(np.float64)
ang = np.degrees(np.arctan2(dy, dx))                                 # screen: -90 = up
top_q = (ang >= -135) & (ang <= -45)
alpha = ring * np.where(top_q, 1.0, 0.35)
alpha = alpha.reshape(N, SS, N, SS).mean(axis=(1, 3))
sp = np.zeros((N, N, 4))
sp[..., :3] = 255
sp[..., 3] = alpha * 255
save("spinner.png", sp)

json.dump(report, open(os.path.join(OUT, "checks.json"), "w"), indent=1)
for f in sorted(os.listdir(OUT)):
    if f.endswith(".png"):
        im = Image.open(os.path.join(OUT, f))
        print("  art/%s %s" % (f, im.size))
