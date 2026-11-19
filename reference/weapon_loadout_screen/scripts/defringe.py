# Remove the light-grey halo a cut-out picked up from its old grey tile (for use on coloured cards).
#   python3 -I scripts/defringe.py in.png out.png
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage
src, out = sys.argv[1], sys.argv[2]
A = np.asarray(Image.open(src).convert('RGBA')).astype(float)
rgb, a = A[..., :3], A[..., 3] / 255
mx, mn = rgb.max(2), rgb.min(2)
inside = a > 0.08
edge_d = ndimage.distance_transform_edt(inside)            # px from the outside
light = (mn > 140) & (mx - mn < 45)                         # light grey / white, not the gold body or the dark metal
halo = light & (edge_d <= 5)
# grow the halo through connected light pixels that touch the edge band
lab, n = ndimage.label(light & (edge_d <= 9))
touch = np.unique(lab[halo]); halo |= np.isin(lab, touch[touch > 0])
a2 = np.where(halo, 0, a)
a2 = np.where(a2 < 0.35, 0, a2)                              # drop the faint fringe
keep = ndimage.binary_opening(a2 > 0, iterations=1)
lab, n = ndimage.label(keep); s = ndimage.sum(keep, lab, range(1, n + 1))
keep = np.isin(lab, [i + 1 for i in range(n) if s[i] > 40])
a2 = ndimage.gaussian_filter((keep * a2), 0.6) * ndimage.binary_dilation(keep, iterations=1)
Image.fromarray(np.dstack([rgb, np.clip(a2, 0, 1) * 255]).astype(np.uint8)).save(out)
print('halo px', int(halo.sum()), 'kept', int(keep.sum()))
