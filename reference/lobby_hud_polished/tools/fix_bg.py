"""Repairs the 10-12 lobby capture (reference/lobby_hud_new/preview/art/bg_lobby_clean.jpg). The old HUD was painted
out with soft patches that smear the yellow floor ring around SPAWN and the bottom-left. This refills the floor there
and redraws the ring along a hand-placed centre line, with the core / halo colours measured from the clean parts
(core ~(245,245,33), 36-48 px; a whitish halo ~30 px each side).
    python3 tools/fix_bg.py <in.jpg> <out.jpg>
"""
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

src, dst = sys.argv[1], sys.argv[2]
im = np.asarray(Image.open(src).convert("RGB")).astype(np.float64)
H, W, _ = im.shape
yy, xx = np.mgrid[0:H, 0:W]


def rrect(x0, y0, x1, y1, r):
    cx = np.clip(xx, x0 + r, x1 - r)
    cy = np.clip(yy, y0 + r, y1 - r)
    return (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r


def catmull(pts, n=24):
    out = []
    P = [pts[0]] + pts + [pts[-1]]
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = map(np.array, (P[i - 1], P[i], P[i + 1], P[i + 2]))
        for k in range(n):
            t = k / n
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(np.array(pts[-1]))
    return [tuple(p) for p in out]


# the ring's centre line (image px), read off a grid over the capture; clean at both ends
CENTRE = [(1137, 670), (1135, 690), (1122, 720), (1116, 742), (1114, 770), (1104, 805), (1078, 838), (1000, 858), (900, 872), (800, 883),
          (700, 894), (600, 903), (480, 909), (360, 908), (250, 900), (150, 886), (88, 858), (55, 820)]
line = catmull(CENTRE)
mask_img = Image.new("L", (W, H), 0)
ImageDraw.Draw(mask_img).line(line, fill=255, width=1)
on = np.asarray(mask_img) > 0
dist = ndimage.distance_transform_edt(~on)  # px to the centre line

# what gets repainted: the old patches + the ring corridor between the clean ends
patch = (rrect(760, 728, 1158, 938, 24) & ~rrect(866, 690, 1034, 752, 6)) | rrect(360, 890, 540, 990, 12) | rrect(495, 918, 880, 1080, 40) | rrect(80, 895, 520, 992, 20)
corridor = (dist < 62) & (xx > 120) & (yy > 728)
repaint = patch | corridor

# floor: normalised convolution of everything that is neither ring nor repaint area nor bright yellow
R, G, B = im[..., 0], im[..., 1], im[..., 2]
yellowish = (R > 140) & (G > 140) & ((R + G) / 2 - B > 40)
known = ~(repaint | ndimage.binary_dilation(yellowish, iterations=26) | rrect(840, 470, 1100, 760, 10))
# the floor is a smooth lighting gradient: fit a cubic surface per channel to the known floor of the lower half
# (the character's shadow, right of its legs, is left out so the patch gets plain floor)
shadow = rrect(1100, 760, 1400, 940, 30)
fitm = known & (yy > 700) & (xx < 1500) & ~shadow
fy, fx = np.nonzero(fitm)
sel = np.random.default_rng(3).choice(len(fx), size=min(60000, len(fx)), replace=False)
fx, fy = fx[sel] / W, fy[sel] / H
def terms(x, y):
    return np.stack([np.ones_like(x), x, y, x * x, x * y, y * y, x ** 3, x * x * y, x * y * y, y ** 3], -1)
A = terms(fx, fy)
floor = np.zeros_like(im)
TX, TY = terms(xx.ravel() / W, yy.ravel() / H).reshape(H, W, -1), None
for c in range(3):
    coef, *_ = np.linalg.lstsq(A, im[..., c][fitm][sel], rcond=None)
    floor[..., c] = TX @ coef

# ring: core + halo; the core gets a little wider towards the camera (lower in the picture)
hw = 17 + 6 * np.clip((yy - 780) / 140, 0, 1)
core = np.array([243.0, 244.0, 34.0])
halo = np.array([222.0, 228.0, 138.0])
edge = np.clip((hw + 1.5 - dist) / 3.0, 0, 1)[..., None]
g = np.exp(-(np.maximum(dist - hw, 0) / 15.0) ** 2)[..., None] * 0.92
ring = floor + (halo - floor) * g
ring = ring * (1 - edge) + core * edge

# soft join with the clean ring above y 728 (a 22 px vertical blend), 4 px feather elsewhere
m = ndimage.gaussian_filter(repaint.astype(np.float64), 4)
top = (xx > 1040) & (yy < 760)
m = np.where(top, m * np.clip((yy - 726) / 22.0, 0, 1), m)[..., None]
grain = np.random.default_rng(7).normal(0, 1.4, im.shape)
out = im * (1 - m) + (ring + grain) * m
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(dst, quality=94)
print("saved", dst)
