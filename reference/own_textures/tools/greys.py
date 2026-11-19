# Per frame: the grey levels of the visible pixels (alpha > 0.5): fractions dark (< 0.35), body (0.35-0.75), light
# (0.75-0.9), highlight (>= 0.9), and the median grey of each class (sRGB 0..1); plus the frame's centre of mass.
import sys, os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
import numpy as np
from PIL import Image
im = np.asarray(Image.open(sys.argv[1]).convert("RGBA")).astype(np.float64) / 255.0
g = int(sys.argv[2])
H, W = im.shape[:2]
fh, fw = H // g, W // g
for k in range(g * g):
    r, c = divmod(k, g)
    f = im[r * fh:(r + 1) * fh, c * fw:(c + 1) * fw]
    a = f[..., 3]; l = f[..., :3].mean(-1)
    m = a > 0.5
    if m.sum() < 5:
        print(k + 1, "empty"); continue
    L = l[m]
    cls = [L < 0.35, (L >= 0.35) & (L < 0.75), (L >= 0.75) & (L < 0.9), L >= 0.9]
    fr = [round(float(x.mean()), 3) for x in cls]
    md = [round(float(np.median(L[x])), 3) if x.any() else None for x in cls]
    yy, xx = np.mgrid[0:fh, 0:fw]
    cy, cx = (yy * a).sum() / a.sum() / fh, (xx * a).sum() / a.sum() / fw
    print(k + 1, "fractions dark/body/light/hi", fr, "medians", md, "centre (%.3f, %.3f)" % (cx, cy))
