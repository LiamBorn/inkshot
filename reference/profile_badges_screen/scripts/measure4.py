import sys
sys.path.append("/Users/liamsantos/Library/Python/3.9/lib/python/site-packages")
from PIL import Image
import numpy as np
b=np.asarray(Image.open('ref_2_badges_scrolled.webp').convert('RGB')).astype(int)
R,G,B=b[...,0],b[...,1],b[...,2]
white=(R>215)&(G>215)&(B>215)
cyan=(B>200)&(G>140)&(R<120)
# title rows: white pixels in x 735..1100
m=white[161:1212,735:1100].sum(axis=1)
ys=np.where(m>3)[0]+161
# group
groups=[]; start=ys[0]; prev=ys[0]
for y in ys[1:]:
    if y-prev>3: groups.append((start,prev)); start=y
    prev=y
groups.append((start,prev))
print('white text bands x735..1100:',groups)
m=white[161:1212,1320:1395].sum(axis=1); ys=np.where(m>2)[0]+161
g=[];s=ys[0];p=ys[0]
for y in ys[1:]:
    if y-p>3: g.append((s,p)); s=y
    p=y
g.append((s,p)); print('count bands:',g)
# progress bars: white bar rows x 750..1360 with >500 white
m=white[161:1212,740:1370].sum(axis=1); ys=np.where(m>500)[0]+161
g=[];s=ys[0];p=ys[0]
for y in ys[1:]:
    if y-p>2: g.append((s,p)); s=y
    p=y
g.append((s,p)); print('bar bands:',g)
for y0,y1 in g:
    yy=(y0+y1)//2
    c=np.where(cyan[yy,738:1380])[0]
    w=np.where(white[yy,738:1390])[0]
    print('  bar y',yy,'cyan',(738+c.min(),738+c.max()) if len(c) else None,'white',(738+w.min(),738+w.max()))
# thumb column
L=b.mean(axis=2)
col=L[161:1212,1416:1422].mean(axis=1)
tr=L[161:1212,1413:1425].mean(axis=1)
print('thumb col per 10:',[int(v) for v in col[::10]])
