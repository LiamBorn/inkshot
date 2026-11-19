import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
A = np.asarray(Image.open('ref_select_a_mode.webp').convert('RGB')).astype(float)
R,G,B = A[...,0],A[...,1],A[...,2]; MX=A.max(2)
navy = (MX < 34)
for ci,(x0,x1) in enumerate([(340,790),(780,1225),(1215,1660)]):
    print('CARD', ci)
    out=[]
    for y in range(404, 972, 24):
        xs = np.nonzero(navy[y, x0:x1])[0]
        if len(xs)==0: out.append((y,None)); continue
        L = x0+xs.min(); Rr = x0+xs.max()
        # inner: first non-navy after L run, last non-navy before R
        row = navy[y, L:Rr+1]
        i = np.argmin(row) if not row.all() else None
        j = len(row)-1-np.argmin(row[::-1]) if not row.all() else None
        out.append((y, L, Rr, (L+i) if i is not None else None, (L+j) if j is not None else None))
    for o in out: print('  row', o)
    for x in range(x0+30, x1-20, 50):
        col = navy[395:980, x]; ys = np.nonzero(col)[0]+395
        if len(ys)==0: continue
        T=ys.min(); Bt=ys.max()
        c = navy[T:Bt+1, x]
        i = np.argmin(c); j = len(c)-1-np.argmin(c[::-1])
        print('  col', x, 'outer', T, Bt, 'inner', T+i, T+j)
# dashes at y 388
row = A[388, 330:1530].mean(1); ref = A[380, 330:1530].mean(1)
d = (ref - row) > 12
segs=[]; s=None
for i,v in enumerate(d):
    if v and s is None: s=i
    if not v and s is not None: segs.append((330+s,330+i)); s=None
if s is not None: segs.append((330+s,1530))
print('dashes', len(segs), segs[:12], segs[-6:])
print('dash colour', A[388, 380:395].mean(0).round(), 'bg', A[380,380:395].mean(0).round())
