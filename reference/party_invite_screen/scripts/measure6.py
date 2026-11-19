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
# dashed divider: x profile at y 417
row = L[416:420, 360:720].mean(0)
d = row < 112; edges = np.nonzero(np.diff(d.astype(int)))[0] + 360
print('dash edges', edges.tolist())
# empty slots: column profile at x 420 and x 650 (luminance), y 560..1060
for x in (380, 420, 650, 700):
    col = L[560:1060, x]; print('col', x, [ (560+i, int(v)) for i, v in enumerate(col) if i % 6 == 0 ])
