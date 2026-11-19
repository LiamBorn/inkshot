import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
A = np.asarray(Image.open('ref_party_invite.webp').convert('RGB')).astype(float)
R,G,B = A[...,0],A[...,1],A[...,2]; MN=A.min(2); MX=A.max(2)
navy = (MX < 40) & (B >= R)
def edges(x0,y0,x1,y1):
    print('card', x0,y0,x1,y1)
    for y in range(y0, y1, max(1,(y1-y0)//8)):
        xs = np.nonzero(navy[y, x0-10:x1+10])[0]
        if len(xs): print('  row', y, 'x', x0-10+xs.min(), x0-10+xs.max())
    for x in range(x0, x1, max(1,(x1-x0)//8)):
        ys = np.nonzero(navy[y0-10:y1+10, x])[0]
        if len(ys): print('  col', x, 'y', y0-10+ys.min(), y0-10+ys.max())
edges(360,439,709,572)
edges(741,438,1024,596)
edges(1347,612,1632,769)
