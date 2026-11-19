# Prints the logo's alpha components (loose droplets), and the crosshair O's white centre blobs.
import sys, numpy as np
from PIL import Image
from scipy import ndimage
im = Image.open(sys.argv[1]).convert("RGBA"); a = np.asarray(im).astype(np.float32)/255
H, W = a.shape[:2]; A = a[...,3]
print("size", W, H)
ys, xs = np.where(A > 0.03); print("alpha bbox", xs.min(), xs.max(), ys.min(), ys.max())
lab, n = ndimage.label(A > 0.5)
sizes = ndimage.sum(np.ones_like(A), lab, range(1, n+1))
order = np.argsort(-sizes)
print("components", n, "largest", sizes[order[:3]])
for i in order[1:]:
    sl = ndimage.find_objects((lab == i+1).astype(int))[0]
    print("comp", i+1, int(sizes[i]), "x", sl[1].start, sl[1].stop, "y", sl[0].start, sl[0].stop)
rgb = a[..., :3]
mn = rgb.min(2)
white = (mn > 0.85) & (A > 0.9)
x0, y0 = 1380, 250
sub = white[y0:550, x0:1650]
lab2, n2 = ndimage.label(sub)
s2 = ndimage.sum(np.ones_like(sub, dtype=float), lab2, range(1, n2+1))
for i in range(n2):
    if s2[i] > 30:
        sl = ndimage.find_objects((lab2 == i+1).astype(int))[0]
        print("white blob", int(s2[i]), "x", sl[1].start+x0, sl[1].stop+x0, "y", sl[0].start+y0, sl[0].stop+y0)
