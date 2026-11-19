import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A = np.asarray(Image.open('ref_party_invite.webp').convert('RGB')).astype(float)
R,G,B = A[...,0],A[...,1],A[...,2]; MN=A.min(2); MX=A.max(2)
dark = (MX < 75) & (B >= R-3)
dark = ndi.binary_closing(dark, iterations=3)
def edges(x0,y0,x1,y1):
    print('card', x0,y0,x1,y1)
    for x in range(x0+3, x1-3, max(1,(x1-x0)//10)):
        ys = np.nonzero(dark[y0-12:y1+14, x])[0]
        if len(ys): print('  col', x, 'top', y0-12+ys.min(), 'bot', y0-12+ys.max())
    for y in range(y0+20, y1-2, max(1,(y1-y0)//6)):
        xs = np.nonzero(dark[y, x0-12:x1+14])[0]
        if len(xs): print('  row', y, 'l', x0-12+xs.min(), 'r', x0-12+xs.max())
edges(360,439,709,572)
edges(741,438,1024,596)
edges(1044,612,1328,769)
# sample colors
print('navy body', A[470,800], A[470,900], A[520,900])
print('dot region', A[570:592,780:800].reshape(-1,3).max(0), A[570:592,780:800].reshape(-1,3).min(0))
