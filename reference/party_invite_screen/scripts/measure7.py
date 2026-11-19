import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A = np.asarray(Image.open('ref_party_invite.webp').convert('RGB')).astype(float)
R,G,B = A[...,0],A[...,1],A[...,2]; MN=A.min(2); MX=A.max(2); L=A.mean(2)
def bbox(m, x0,y0,x1,y1):
    s = m[y0:y1, x0:x1]; ys,xs = np.nonzero(s)
    if len(xs)==0: return None
    return tuple(int(v) for v in (x0+xs.min(), y0+ys.min(), x0+xs.max()+1, y0+ys.max()+1))
O = np.stack([ndi.grey_opening(A[..., c], size=(23, 23)) for c in range(3)], -1)
def col(x0, y0, x1, y1): return O[y0:y1, x0:x1].reshape(-1, 3).mean(0).round(1)
for i, (inside, outside) in enumerate([((400, 640, 650, 700), (400, 575, 650, 592)), ((400, 780, 600, 840), (400, 727, 600, 742)), ((400, 940, 600, 1000), (400, 1032, 600, 1050))]):
    ci, co = col(*inside), col(*outside); print('slot', i, 'in', ci, 'out', co)
    for a in (0.18, 0.2, 0.22, 0.25, 0.3):
        print('   a', a, 'implied colour', ((ci - (1 - a) * co) / a).round(0))
# search bar, friends tab: dark translucent bands; row profile at y 383 (opened image)
for y in (366, 383, 398):
    r = O[y, 700:1560].mean(1); print('row', y, [(700 + i, int(v)) for i, v in enumerate(r) if i % 10 == 0])
for x in (790, 1100, 1400):
    c = O[330:430, x].mean(1); print('col', x, [(330 + i, int(v)) for i, v in enumerate(c) if i % 3 == 0])
# scroll bar near x 1650
for y in (450, 500, 560, 600):
    r = A[y, 1630:1680].mean(1); print('sb row', y, [int(v) for v in r])
