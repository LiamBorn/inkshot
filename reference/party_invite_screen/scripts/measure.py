# Measures the reference (2000x1301 frame). Run: python3 -I scripts/measure.py
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A = np.asarray(Image.open('ref_party_invite.webp').convert('RGB')).astype(float)
R,G,B = A[...,0],A[...,1],A[...,2]; MN=A.min(2); MX=A.max(2)
def bbox(m, x0,y0,x1,y1):
    s = m[y0:y1, x0:x1]; ys,xs = np.nonzero(s)
    if len(xs)==0: return None
    return (x0+xs.min(), y0+ys.min(), x0+xs.max()+1, y0+ys.max()+1)
navy = (MX < 40) & (B >= R)
lab, n = ndi.label(navy)
objs = ndi.find_objects(lab)
big = []
for i,sl in enumerate(objs):
    h = sl[0].stop-sl[0].start; w = sl[1].stop-sl[1].start
    if w>150 and h>60: big.append((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop, int((lab[sl]==i+1).sum())))
big.sort(key=lambda b:(b[1]//50,b[0]))
for b in big: print('navy comp', b)
