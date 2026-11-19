import sys
sys.path.append("/Users/liamsantos/Library/Python/3.9/lib/python/site-packages")
from PIL import Image
import numpy as np
a=np.asarray(Image.open('ref_1_profile_top.webp').convert('RGB')).astype(int)
b=np.asarray(Image.open('ref_2_badges_scrolled.webp').convert('RGB')).astype(int)
L=lambda im: im.mean(axis=2)
La,Lb=L(a),L(b)
print('panel left edge bottom y1150-1210:',[int(v) for v in La[1150:1210,560:640].mean(axis=0)[::3]])
print('panel right edge bottom y1150-1210 x1395..1440:',[int(v) for v in La[1150:1210,1395:1440].mean(axis=0)[::2]])
# sample colours
def s(im,x,y,r=3): return tuple(int(v) for v in im[y-r:y+r+1,x-r:x+r+1].reshape(-1,3).mean(axis=0))
print('row bg victory (900,960)',s(a,900,960),'(1200,945)',s(a,1200,945))
print('row bottom dots area (900,1045)',s(a,900,1045))
# row mask: dark pixels
for name,im,yr in (('ref1 victory',a,(905,1070)),('ref2 comeback',b,(161,320)),('ref2 clutch',b,(300,470))):
    Lm=L(im)
    print(name)
    for y in range(yr[0],yr[1],4):
        row=Lm[y,580:1440]
        dark=np.where(row<55)[0]
        if len(dark)>50: print('  y',y,'dark x',580+dark.min(),580+dark.max(),'n',len(dark))
        else: print('  y',y,'-')
