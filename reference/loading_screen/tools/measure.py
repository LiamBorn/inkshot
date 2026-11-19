import sys, glob, os
import numpy as np
from PIL import Image
d = sys.argv[1]
files = sorted(glob.glob(os.path.join(d, "*.jpg")))
def load(f): return np.asarray(Image.open(f).convert("RGB")).astype(np.float32)
f0 = load(files[0]); H, W, _ = f0.shape
def box(a, x0, y0, x1, y1): return a[int(y0*H):int(y1*H), int(x0*W):int(x1*W)]
LOGO = (0.33, 0.27, 0.80, 0.47)   # right of the chat window
BG = (0.80, 0.55, 1.0, 0.85)      # background patch, right side
BAR = (0.336, 0.859, 0.658, 0.889)
TIP = (0.30, 0.72, 0.70, 0.77)
WARN = (0.28, 0.685, 0.72, 0.715)
STATUS = (0.38, 0.895, 0.62, 0.93)
prev = None
print("t      logoDiff0 logoDiffPrev logoLum  bgLum  barFill  tipLum warnRed statusLum")
for f in files:
    a = load(f)
    t = float(os.path.basename(f).split("_")[1][:-4])
    lg = box(a, *LOGO); lg0 = box(f0, *LOGO)
    dl0 = np.abs(lg - lg0).mean()
    dlp = np.abs(lg - box(prev, *LOGO)).mean() if prev is not None else 0
    bg = box(a, *BG).mean()
    bar = box(a, *BAR)
    # yellow fill: R>180, G>120, B<90 ; measure columns that have yellow in the middle row band
    mid = bar[bar.shape[0]//3: 2*bar.shape[0]//3]
    yel = ((mid[...,0] > 170) & (mid[...,1] > 110) & (mid[...,2] < 100)).mean(axis=0)
    cols = np.where(yel > 0.5)[0]
    fill = (cols.max() - cols.min() + 1) / bar.shape[1] if len(cols) else 0
    tip = box(a, *TIP); tipl = (tip.mean(axis=2) > 200).mean()
    w = box(a, *WARN); red = ((w[...,0] > 180) & (w[...,1] < 80)).mean()
    s = box(a, *STATUS); sl = (s.mean(axis=2) > 200).mean()
    print(f"{t:6.2f} {dl0:9.2f} {dlp:11.2f} {lg.mean():8.1f} {bg:6.1f} {fill:8.3f} {tipl:7.4f} {red:7.4f} {sl:8.4f}")
    prev = a
