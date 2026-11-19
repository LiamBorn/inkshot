# Measures the reference (2000x1301 frame). Run: python3 -I scripts/measure.py
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A = np.asarray(Image.open('ref_select_a_mode.webp').convert('RGB')).astype(float)
R,G,B = A[...,0],A[...,1],A[...,2]; MN=A.min(2); MX=A.max(2)
def bbox(m, x0,y0,x1,y1):
    s = m[y0:y1, x0:x1]; ys,xs = np.nonzero(s)
    if len(xs)==0: return None
    return (x0+xs.min(), y0+ys.min(), x0+xs.max()+1, y0+ys.max()+1)
white = MN > 228
print('title white', bbox(white, 340,290,880,380))
for i,(x0,x1) in enumerate([(470,680),(900,1110),(1330,1550)]):
    print('mode', i, bbox(MN>235, x0,600,x1,725))
navy = (MX < 32) & (B >= R)
for i,(x0,x1) in enumerate([(340,790),(780,1225),(1215,1660)]):
    print('card', i, bbox(navy, x0,395,x1,985))
    # left / right edges per row at a few heights
    for y in (412, 420, 500, 700, 900, 940, 960):
        row = navy[y, x0:x1]; xs = np.nonzero(row)[0]
        print('   y', y, 'navy x', (x0+xs.min(), x0+xs.max()) if len(xs) else None)
pink = (R > 180) & (G < 90) & (B < 130)
print('close pink', bbox(pink, 1520,280,1670,410))
crim = (R > 150) & (R < 225) & (G < 50) & (B > 35) & (B < 90)
print('close crimson', bbox(crim, 1520,280,1670,410))
print('close X white', bbox(MN>220, 1560,300,1630,380))
print('plus square', bbox(MN>215, 40,995,135,1080))
print('plus glyph', bbox((MX<60)&(B>R), 60,1012,118,1068))
print('avatar navy', bbox(navy, 20,1075,160,1200))
yel = (R>200)&(G>150)&(B<80)
print('crown', bbox(yel, 20,1070,140,1150))
print('session id', bbox(MN>200, 0,1188,340,1212))
print('commit', bbox(MN>200, 1500,1165,2000,1186))
print('branch', bbox(MN>200, 1600,1188,2000,1212))
# dashed divider: row profile near y 388
for y in range(382,396):
    row = A[y, 340:1520].mean(1)
    print('div y', y, int(row.mean()))
