import sys, json
sys.path.append(sys.argv[1]); sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as N
W = sys.argv[2]
src = Image.open(W + '/source.webp').convert('RGB')
src.resize((1920, 1080), Image.LANCZOS).save(W + '/work/ref1080.png')
src.resize((3840, 2160), Image.LANCZOS).save(W + '/work/ref2x.png')
I = np.asarray(Image.open(W + '/work/ref2x.png')).astype(float)
R, G, B = I[..., 0], I[..., 1], I[..., 2]; L = I.mean(2); MX = I.max(2); MN = I.min(2)
x0, y0, x1, y1 = 2 * 596, 2 * 30, 2 * 1330, 2 * 152
sub = (slice(y0, y1), slice(x0, x1))
nd = (L > 92) | ((MX - MN) > 70) & (MX > 120)
m = nd[sub]
m = N.binary_opening(m, iterations=1)
lab, n = N.label(m)
out = []
for k in range(1, n + 1):
    c = lab == k; a = int(c.sum())
    if a < 120: continue
    ys, xs = np.nonzero(c)
    col = I[sub][c].mean(0)
    out.append(dict(k=k, area=a, box=[round((x0 + xs.min()) / 2, 1), round((y0 + ys.min()) / 2, 1), round((x0 + xs.max() + 1) / 2, 1), round((y0 + ys.max() + 1) / 2, 1)], col='#%02X%02X%02X' % tuple(int(v) for v in col)))
out.sort(key=lambda d: -d['area'])
for d in out[:40]: print(d)
np.save(W + '/work/banner_lab.npy', lab)
pv = (I[sub] * 0.3).astype(np.uint8); rng = np.random.default_rng(1)
cols = rng.integers(60, 255, (n + 1, 3)); cols[0] = 0
pv = np.where((lab > 0)[..., None], cols[lab], pv)
Image.fromarray(pv.astype(np.uint8)).save(W + '/work/banner_lab.png')
