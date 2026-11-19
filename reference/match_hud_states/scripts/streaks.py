# Detect the white light streaks in the round-won frame (game-view coords 2000x1052)
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
import numpy as np
from scipy import ndimage
src, out = sys.argv[1], sys.argv[2]
im = np.asarray(Image.open(src).convert('RGB').crop((0, 137, 2000, 1189))).astype(float)
mn = im.min(2)
th = mn - ndimage.median_filter(mn, size=25)
m = th > 28
m = ndimage.binary_opening(m, iterations=1) | (th > 60)
lab, n = ndimage.label(m)
keep = np.zeros_like(m)
objs = ndimage.find_objects(lab)
for i, sl in enumerate(objs):
    comp = lab[sl] == i + 1
    h = sl[0].stop - sl[0].start; w = sl[1].stop - sl[1].start
    area = comp.sum()
    if max(h, w) > 60 and area / (h * w) < 0.35:  # long, thin, diagonal-ish
        keep[sl] |= comp
Image.fromarray((keep * 255).astype(np.uint8)).save(out)
print('components', n, 'kept px', int(keep.sum()))
