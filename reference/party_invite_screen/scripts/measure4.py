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
blue = (B > 170) & (R < 120) & (G > 100) & (B - R > 90)
white = MN > 222
grey = (MN > 120) & (MX < 200) & (MX - MN < 30)
cards = []
for r,y in enumerate([438, 611, 785, 958]):
    for c,x in enumerate([741, 1044, 1347]):
        cards.append((r,c,x,y))
for r,c,x,y in cards:
    bt = bbox(blue, x+120, y+80, x+290, y+160)
    nm = bbox(white, x+70, y+12, x+280, y+52)
    un = bbox(grey, x+70, y+52, x+280, y+75)
    inv = bbox(white, x+150, y+100, x+280, y+150)
    print(r,c,'btn',bt,'name',nm,'user',un,'invite',inv)
print('leader name', bbox(white, 450,450,700,500), 'user', bbox(grey, 450,495,700,520))
print('button colours', A[555,900], A[545,900], A[570,900], A[548,890], A[540,890])
for y in range(528,600,3): print(y, A[y,895].astype(int), A[y,1005].astype(int))
