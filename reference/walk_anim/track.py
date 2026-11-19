import sys, os, glob
from PIL import Image
import numpy as np
for d in sys.argv[1:]:
    print("==", d)
    files = sorted(glob.glob(os.path.join(d, "*.jpg")))
    rows = []
    for f in files:
        t = float(os.path.basename(f).split("_")[1][:-4])
        im = np.asarray(Image.open(f).convert("RGB")).astype(int)
        H, W, _ = im.shape
        x0, x1, y0, y1 = int(0.55*W), int(0.79*W), int(0.50*H), int(0.86*H)
        reg = im[y0:y1, x0:x1]
        mx = reg.max(axis=2); mn = reg.min(axis=2)
        white = (mn > 190) & (mx - mn < 45)
        dark = (mx < 90) & (reg[:,:,2] > reg[:,:,0])  # navy parts
        m = white | dark
        ys, xs = np.nonzero(m)
        if len(xs) < 50:
            rows.append((t, None)); continue
        cx, cy = xs.mean() + x0, ys.mean() + y0
        # top edge: first row with >= 6 gun pixels
        cnt = m.sum(axis=1)
        top = next((i for i, c in enumerate(cnt) if c >= 6), -1) + y0
        rows.append((t, (cx, cy, top, len(xs))))
    prev = None
    for t, r in rows:
        if r is None:
            print(f"{t:6.3f}  none"); continue
        cx, cy, top, n = r
        d = "" if prev is None else f" d=({cx-prev[0]:+5.1f},{cy-prev[1]:+5.1f})"
        print(f"{t:6.3f} c=({cx:6.1f},{cy:6.1f}) top={top:4d} n={n:5d}{d}")
        prev = r
