# Row-by-row half-width (alpha sum / 2, in texture widths) and centre of a still silhouette, top to bottom.
import sys, os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
from PIL import Image
import numpy as np
im = Image.open(sys.argv[1]).convert("RGBA")
a = np.asarray(im).astype(np.float64)[..., 3] / 255.0
H, W = a.shape
n = int(sys.argv[2]) if len(sys.argv) > 2 else 40
xs = np.arange(W)
rows = []
for k in range(n + 1):
    v = min(H - 1, int(round(k / n * (H - 1))))
    row = a[v]
    s = row.sum()
    c = (row * xs).sum() / s if s > 0 else float("nan")
    rows.append((v / (H - 1), s / W / 2, c / W))
    print("v=%.3f half=%.4f centre=%.4f" % rows[-1])
