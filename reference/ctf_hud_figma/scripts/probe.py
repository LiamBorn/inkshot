import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as N
W = sys.argv[1]
I = np.asarray(Image.open(W + '/work/ref2x.png')).astype(float)
L = I.mean(2); MX = I.max(2); MN = I.min(2)
def probe(name, box, minarea=150, th=92):
    x0, y0, x1, y1 = [int(2 * v) for v in box]; sub = (slice(y0, y1), slice(x0, x1))
    nd = (L > th) | ((MX - MN) > 70) & (MX > 120)
    m = N.binary_opening(nd[sub], iterations=1); lab, n = N.label(m); res = []
    for k in range(1, n + 1):
        c = lab == k; a = int(c.sum())
        if a < minarea: continue
        ys, xs = np.nonzero(c); col = I[sub][c].mean(0)
        res.append((round((x0 + xs.min()) / 2, 1), round((y0 + ys.min()) / 2, 1), round((x0 + xs.max() + 1) / 2, 1), round((y0 + ys.max() + 1) / 2, 1), a, '#%02X%02X%02X' % tuple(int(v) for v in col)))
    res.sort(key=lambda r: (r[0], r[1]))
    print('==', name); [print('  ', r) for r in res]
probe('cards', (625, 155, 1320, 285))
probe('slots', (745, 905, 1175, 1050))
probe('pills', (1665, 395, 1905, 680), th=110)
probe('hp', (12, 960, 625, 1058))
probe('objective', (25, 40, 470, 125))
