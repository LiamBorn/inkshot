# card dot lattice: find dot centres in the bottom band of each grid card. python3 -I scripts/dots.py
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A = np.asarray(Image.open('ref_party_invite.webp').convert('RGB')).astype(float)
L = A.mean(2)
for (cx, cy) in [(741, 438), (1044, 438), (1347, 438), (741, 611), (741, 785)]:
    reg = L[cy+70:cy+156, cx+8:cx+140]
    hp = reg - ndi.uniform_filter(reg, 9)
    pk = (hp == ndi.maximum_filter(hp, 7)) & (hp > 1.5)
    ys, xs = np.nonzero(pk); ys = ys + cy + 70; xs = xs + cx + 8
    rows = {}
    for y, x in zip(ys, xs): rows.setdefault(int(round(y)), []).append(x)
    ry = sorted(k for k, v in rows.items() if len(v) >= 4)
    print('card', cx, cy, 'rows', ry)
    for r in ry[:6]: print('   ', r, sorted(rows[r])[:8], 'contrast', round(float(L[r, sorted(rows[r])[:8]].mean() - L[r-3:r+4, cx+8:cx+140].min()), 1))
# leader card
reg = L[439+60:439+130, 370:560]; hp = reg - ndi.uniform_filter(reg, 9)
pk = (hp == ndi.maximum_filter(hp, 7)) & (hp > 1.5); ys, xs = np.nonzero(pk)
rows = {}
for y, x in zip(ys + 499, xs + 370): rows.setdefault(int(y), []).append(x)
print('leader rows', [(k, sorted(v)[:5]) for k, v in sorted(rows.items()) if len(v) >= 4])
