# Per burst (column) of an in-play capture: pixels of the burst's ink hue (count, median colour) inside a box around it.
#   python3 -I measure_captures.py <capture.jpg> <screen.json> <boxHalfWidthStuds-scale> [topScale] [bottomScale]
import sys, os, json, colorsys
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
import numpy as np
from PIL import Image
cap = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(np.float64) / 255.0
info = json.load(open(sys.argv[2]))
vw, vh = info["Viewport"]
H, W = cap.shape[:2]
sx, sy = W / vw, H / vh
cells = sorted(info["Cells"], key=lambda c: c["Col"])
xs = [c["X"] * sx for c in cells]
spacing = xs[1] - xs[0]
up = float(sys.argv[3]) if len(sys.argv) > 3 else 0.85
down = float(sys.argv[4]) if len(sys.argv) > 4 else 0.55
mx, mn = cap.max(-1), cap.min(-1)
sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
r, g, b = cap[..., 0], cap[..., 1], cap[..., 2]
hue = np.zeros_like(r)
d = np.maximum(mx - mn, 1e-6)
hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
INKS = {1: (330, "Bubblegum old"), 2: (330, "Bubblegum new"), 3: (155, "Mint old"), 4: (155, "Mint new")}
for c in cells:
    cx, cy = c["X"] * sx, c["Y"] * sy
    x0, x1 = int(cx - spacing * 0.5), int(cx + spacing * 0.5)
    y0, y1 = int(max(0, cy - spacing * up)), int(min(H, cy + spacing * down))
    target, name = INKS[c["Col"]]
    hh = hue[y0:y1, x0:x1]; ss = sat[y0:y1, x0:x1]; px = cap[y0:y1, x0:x1]
    dh = np.abs(((hh - target) + 180) % 360 - 180)
    m = (dh < 25) & (ss > 0.25)
    med = np.median(px[m], axis=0) * 255 if m.any() else np.zeros(3)
    print("%-15s ink px %6d  median rgb (%3d,%3d,%3d)" % (name, int(m.sum()), med[0], med[1], med[2]))
