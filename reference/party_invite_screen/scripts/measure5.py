import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A = np.asarray(Image.open('ref_party_invite.webp').convert('RGB')).astype(float)
R,G,B = A[...,0],A[...,1],A[...,2]; MN=A.min(2); MX=A.max(2)
def bbox(m, x0,y0,x1,y1):
    s = m[y0:y1, x0:x1]; ys,xs = np.nonzero(s)
    if len(xs)==0: return None
    return tuple(int(v) for v in (x0+xs.min(), y0+ys.min(), x0+xs.max()+1, y0+ys.max()+1))
white = MN > 225
print('YOUR PARTY', bbox(white, 380,350,700,410))
print('SEARCH txt', bbox(white, 745,360,880,400))
print('ALL tab white', bbox(MN>200, 1205,350,1330,410))
navyT = (B > R+25) & (MX < 120) & (B>60)
print('ALL txt navy', bbox(navyT, 1225,360,1310,400))
print('FRIENDS txt', bbox(white, 1340,360,1490,400))
red = (R > 150) & (G < 80) & (B < 120)
print('close red', bbox(red, 1500,300,1650,420))
print('close X', bbox(white, 1540,320,1620,400))
# close rim vs face colours
for x in range(1528,1600,4): print('close row y360 x',x, A[360,x].astype(int))
for y in range(312,410,4): print('close col x1600 y',y, A[y,1600].astype(int))
# dashed underline row
for y in range(408,425): 
    row = A[y,370:700].mean(1); print('dash y',y,int(row.mean()), int(row.min()))
