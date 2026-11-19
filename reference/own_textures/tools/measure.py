# Per-frame stats of a flipbook (or a still): alpha coverage, alpha-weighted luminance, radial profile of alpha mass,
# bounding box. Used to give the new art the old art's numbers (size, fade, brightness), not its pixels.
#   python3 -I measure.py <png> <grid> [label]
import sys, os, json
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
from PIL import Image
import numpy as np

def frames(path, grid):
    im = Image.open(path).convert("RGBA")
    a = np.asarray(im).astype(np.float64) / 255.0
    H, W = a.shape[:2]
    fh, fw = H / grid, W / grid
    out = []
    for r in range(grid):
        for c in range(grid):
            y0, y1 = int(round(r * fh)), int(round((r + 1) * fh))
            x0, x1 = int(round(c * fw)), int(round((c + 1) * fw))
            out.append(a[y0:y1, x0:x1])
    return out

def stats(f):
    al = f[..., 3]
    lum = f[..., :3].mean(-1)
    h, w = al.shape
    cov = al.mean()
    tot = al.sum()
    yy, xx = np.mgrid[0:h, 0:w]
    cx, cy = (w - 1) / 2, (h - 1) / 2
    rr = np.hypot((xx - cx) / w, (yy - cy) / h)  # in frame widths
    if tot <= 1e-6:
        return dict(cov=0, lum=0, r_mean=0, r_std=0, bbox=None, opaque=0)
    r_mean = (rr * al).sum() / tot
    r_std = np.sqrt(((rr - r_mean) ** 2 * al).sum() / tot)
    m = al > 0.05
    ys, xs = np.where(m)
    bbox = [round(xs.min() / w, 3), round(ys.min() / h, 3), round((xs.max() + 1) / w, 3), round((ys.max() + 1) / h, 3)] if len(xs) else None
    return dict(cov=round(cov, 4), lum=round((lum * al).sum() / tot, 3), r_mean=round(r_mean, 3), r_std=round(r_std, 3),
                bbox=bbox, opaque=round((al > 0.9).mean(), 4), soft=round(((al > 0.05) & (al < 0.9)).mean(), 4))

path, grid = sys.argv[1], int(sys.argv[2])
res = [stats(f) for f in frames(path, grid)]
for i, s in enumerate(res):
    print(i + 1, json.dumps(s))
