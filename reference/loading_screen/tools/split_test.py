# Feasibility check: cut the INKSHOT logo into INK / SHOT halves + loose droplets.
import sys, colorsys
import numpy as np
from PIL import Image
from scipy import ndimage
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGBA")
a = np.asarray(im).astype(np.float32) / 255
H, W = a.shape[:2]
A = a[..., 3]
rgb = a[..., :3]
mx, mn = rgb.max(axis=2), rgb.min(axis=2)
v = mx; s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
# hue in degrees
r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
d = np.maximum(mx - mn, 1e-6)
h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
solid = A > 0.03
# 1) loose droplets: alpha components other than the main body
lab, n = ndimage.label(A > 0.5)
sizes = ndimage.sum(np.ones_like(A), lab, range(1, n + 1))
main = int(np.argmax(sizes)) + 1
drops = []
for i in range(1, n + 1):
    if i == main: continue
    sl = ndimage.find_objects((lab == i).astype(int))[0]
    drops.append((i, sl[1].start, sl[0].start, sl[1].stop, sl[0].stop))
# 2) halves: INK = 1, SHOT = 2, 0 = undecided
label = np.zeros((H, W), np.int8)
X = np.arange(W)[None, :].repeat(H, 0)
label[(X < 800) & solid] = 1
label[(X > 1100) & solid] = 2
band = (X >= 800) & (X <= 1100) & solid
blue = (h >= 170) & (h < 252) & (s > 0.25) & (v > 0.25)
purple = ((h >= 252) & (h < 345)) & (s > 0.25) & (v > 0.25)
whiteish = (s < 0.22) & (v > 0.65)
label[band & blue] = 1
# white counts as INK only when it is part of a white area reaching the K's body (x < 800)
wl, wn = ndimage.label(whiteish & solid & (X <= 1100))
touch = np.unique(wl[(X < 800) & (wl > 0)])
label[band & np.isin(wl, touch[touch > 0])] = 1
label[band & purple] = 2
# propagate the rest (outlines, shadows) from the nearest decided pixel
undecided = band & (label == 0)
dist, (iy, ix) = ndimage.distance_transform_edt(label == 0, return_indices=True)
label[undecided] = label[iy[undecided], ix[undecided]]
# clean speckles: majority filter in the band
for k in (1, 2):
    m = ndimage.binary_opening(label == k, iterations=1)
print("drops", len(drops), drops)
print("INK px", int((label == 1).sum()), "SHOT px", int((label == 2).sum()), "undecided left", int(((label == 0) & solid).sum()))
for k, name in ((1, "ink"), (2, "shot")):
    part = np.asarray(im).copy()
    part[..., 3] = np.where(label == k, part[..., 3], 0)
    ys, xs = np.where(part[..., 3] > 8)
    print(name, "bbox x", xs.min(), xs.max(), "y", ys.min(), ys.max(), "w", xs.max() - xs.min() + 1)
    Image.fromarray(part).save(f"{out}/{name}_half.png")
# preview: halves pulled apart on dark
prev = Image.new("RGBA", (W + 120, H + 40), (12, 14, 28, 255))
prev.alpha_composite(Image.open(f"{out}/ink_half.png"), (0, 20))
prev.alpha_composite(Image.open(f"{out}/shot_half.png"), (120, 20))
prev.convert("RGB").resize(((W + 120) // 2, (H + 40) // 2)).save(f"{out}/halves_apart.jpg", quality=88)
