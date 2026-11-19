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
nonnavy = (MX > 50)
for r,y in enumerate([438, 611, 785, 958, 1132]):
    for c,x in enumerate([741, 1044, 1347]):
        m = ndi.binary_opening(nonnavy, iterations=1)
        print(r, c, 'avatar', bbox(m, x+4, y+18, x+78, y+100 if r < 4 else min(y+90, 1214)))
print('leader avatar', bbox(ndi.binary_opening(nonnavy, iterations=1), 366, 458, 450, 560))
print('device icon', bbox(MN > 200, 595, 455, 640, 495))
grey = (MN > 110) & (MX < 215) & (MX - MN < 35)
print('user grey colour', A[grey[460:520, 820:1000].nonzero()[0] + 460, grey[460:520, 820:1000].nonzero()[1] + 820].mean(0).round(1) if False else '')
ys, xs = np.nonzero(grey[488:506, 824:902]); print('user grey mean', A[ys + 488, xs + 824].mean(0).round(1), 'max', A[ys + 488, xs + 824].max(0))
ys, xs = np.nonzero(MN[463:482, 822:871] > 225); print('name white mean', A[ys + 463, xs + 822].mean(0).round(1))
# name drop shadow? sample just below/right of name glyphs
print('below name', A[483:487, 822:870].reshape(-1, 3).mean(0).round(1), 'card', A[455:460, 900:950].reshape(-1, 3).mean(0).round(1))
# scroll bar vertical extent
c = A[420:620, 1655].mean(1); print('sb col', [(420 + i, int(v)) for i, v in enumerate(c) if i % 4 == 0])
# card shadow: below card 0,0 bottom (y 596..612) at x 800, and right of card (x 1024..1044) at y 520
print('below card', [int(v) for v in A[594:612, 800].mean(1)], 'right of card', [int(v) for v in A[520, 1012:1046].mean(1)])
print('below leader', [int(v) for v in A[566:590, 500].mean(1)])
