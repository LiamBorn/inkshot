# Prep art for the NEWS boards. Run: python3 -I prep.py  (adds the user site for PIL/numpy/scipy)
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageFilter
import numpy as np, os
B='/Users/liamsantos/Roblox Splatoon/reference/'
N=B+'news_screen/'; ART=N+'art/'; DL=B+'ui_textures/dl/'
refs={'1':'ref_1_release_day.webp','2':'ref_2_whats_new.webp','3':'ref_3_balance_changes.webp'}
IM={k:Image.open(N+v).convert('RGB') for k,v in refs.items()}
GV=(0,161,2000,1212)   # game view in the 2000x1301 video frame
# 1. reference crops (1920x1009, placed at y 35.5)
for k,im in IM.items():
    im.crop(GV).resize((1920,1009),Image.LANCZOS).save(ART+f'ref{k}_gameview.jpg',quality=90)
# 2. backdrop: median of the three frames with UI masked, holes filled, blurred
masks={'1':[(170,225,452,322),(1740,218,1856,326),(175,368,604,904),(606,338,628,1162),(636,360,1834,775),(636,790,1100,866),(636,884,940,918),(636,922,1834,936),(636,960,1210,1016),(636,1042,1756,1108),(636,1120,1834,1134)],
       '2':[(170,225,452,322),(1740,218,1856,326),(175,368,604,904),(606,338,628,1162),(636,350,1834,366),(636,385,940,440),(670,465,1800,880),(1096,915,1372,1165)],
       '3':[(170,225,452,322),(1740,218,1856,326),(175,368,604,904),(606,338,628,1162),(636,362,1834,380),(636,400,1072,456),(640,490,1825,852),(636,868,1834,882),(636,905,905,962),(950,985,1800,1165)]}
common=[(0,1160,330,1215),(1490,1160,2000,1215),(0,165,190,230),(1820,155,2000,1215)]
stack=[];wts=[]
for k,im in IM.items():
    a=np.asarray(im).astype(float); w=np.ones(a.shape[:2])
    for (x0,y0,x1,y1) in masks[k]+common: w[y0:y1,x0:x1]=0
    stack.append(a); wts.append(w)
S=np.stack(stack); W=np.stack(wts)
W[:,:GV[1]+1,:]=0; W[:,GV[3]-1:,:]=0
num=(S*W[...,None]).sum(0); den=W.sum(0)
avg=np.where(den[...,None]>0,num/np.maximum(den,1)[...,None],0)
known=(den>0).astype(float)
def gblur(x,s):
    im=Image.fromarray(np.clip(x,0,255).astype(np.uint8)) if x.ndim==3 else None
    return x
from scipy.ndimage import gaussian_filter
fill=avg.copy()
for sig in (6,14,30,60,120):
    nw=gaussian_filter(known,sig); nv=np.stack([gaussian_filter(avg[...,c]*known,sig) for c in range(3)],-1)
    est=nv/np.maximum(nw,1e-6)[...,None]
    hole=(known==0)&(nw>1e-3)
    fill[hole]=est[hole]
    known2=known.copy(); known2[hole]=1; avg=fill.copy(); known=known2
fill=np.stack([gaussian_filter(fill[...,c],16) for c in range(3)],-1)
bd=Image.fromarray(np.clip(fill,0,255).astype(np.uint8)).crop(GV).resize((1920,1009),Image.LANCZOS)
canvas=Image.new('RGB',(1920,1080))
canvas.paste(bd,(0,35))
top=bd.crop((0,0,1920,1)).resize((1920,36)); canvas.paste(top,(0,0))
bot=bd.crop((0,1008,1920,1009)).resize((1920,37)); canvas.paste(bot,(0,1043))
canvas.save(ART+'game_view_backdrop.jpg',quality=88)
# 3. banner placeholder (the other game's island key art) + the release card picture
ban=IM['1'].crop((641,368,1828,768)); ban.save(ART+'banner_island.jpg',quality=92)
ban.crop((110,0,780,400)).save(ART+'card_release_pic.jpg',quality=92)
# 4. axe cut-out (ref 2): dark / grey pixels that are not the light-blue card pattern
a=np.asarray(IM['2']).astype(int); x0,y0,x1,y1=1262,470,1510,700
c=a[y0:y1,x0:x1]; r,g,b=c[...,0],c[...,1],c[...,2]
incard=np.zeros(r.shape,bool); incard[508-y0:,0:1504-x0]=True
above=np.zeros(r.shape,bool); above[:508-y0,1385-x0:1460-x0]=True
blue=(b>r+35)&(b>150)
m=np.where(incard,~blue,above&(c.max(-1)<95))
from scipy.ndimage import binary_opening, binary_closing, label, binary_fill_holes
m=binary_closing(m,iterations=2); m=binary_opening(m,iterations=1)
lab,n=label(m); sizes=np.bincount(lab.ravel()); sizes[0]=0; m=np.isin(lab,np.nonzero(sizes>400)[0]); m=binary_fill_holes(m)
alpha=gaussian_filter(m.astype(float),0.7)
rgba=np.dstack([c,np.clip(alpha*255,0,255)]).astype(np.uint8)
Image.fromarray(rgba).save(ART+'axe_cutout.png')
# 5. textures (white copies; originals untouched in ui_textures/dl)
ck=np.asarray(Image.open(DL+'96/a.png').convert('L')); al=(ck>128).astype(np.uint8)*255
Image.fromarray(np.dstack([np.full_like(ck,255)]*3+[al])).save(ART+'tex_checker_white.png')
for key,name in [('46','tex_sunburst_white.png'),('27','tex_halftone_squares.png'),('20','tex_halftone_dots.png')]:
    im=Image.open(DL+key+'/a.png').convert('RGBA'); arr=np.asarray(im).astype(int)
    lum=arr[...,:3].mean(-1); alpha=arr[...,3]*(lum/255.0)
    out=np.dstack([np.full(lum.shape,255)]*3+[alpha]).astype(np.uint8)
    Image.fromarray(out).save(ART+name)
print('done', os.listdir(ART))
