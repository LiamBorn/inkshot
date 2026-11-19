import sys, json
sys.path.append("/Users/liamsantos/Library/Python/3.9/lib/python/site-packages")
from PIL import Image
import numpy as np
a=np.asarray(Image.open('ref_1_profile_top.webp').convert('RGB')).astype(int)
R,G,B=a[...,0],a[...,1],a[...,2]
L=a.mean(axis=2)
def box(mask,x0,y0,x1,y1,name,minc=3):
    m=mask[y0:y1,x0:x1]
    ys=np.where(m.sum(axis=1)>=minc)[0]; xs=np.where(m.sum(axis=0)>=minc)[0]
    if len(ys)==0: print(name,'none'); return None
    bb=(x0+xs.min(),y0+ys.min(),x0+xs.max()+1,y0+ys.max()+1)
    print(f'{name:22s} x {bb[0]}..{bb[2]} y {bb[1]}..{bb[3]}  ({bb[2]-bb[0]}x{bb[3]-bb[1]})'); return bb
white=(R>215)&(G>215)&(B>215)
box(white,600,280,690,375,'avatar(white)')
box(white,690,285,840,338,'NIGHT')
box(white,1290,290,1410,332,'LEVEL 1')
red=(R>170)&(G<80)&(B<110)
box(red,1415,255,1535,365,'X button red')
box(white,1440,270,1510,345,'X glyph')
orange=(R>200)&(G>60)&(G<170)&(B<80)
box(orange,595,385,720,510,'trophy')
box(white,630,420,690,475,'trophy 1')
blue=(B>200)&(R<120)
box(blue,745,415,810,480,'7 blue')
box(white,750,415,810,480,'7 white')
pink=(R>200)&(G<90)&(B>60)
box(pink,855,415,920,480,'5 pink')
box(white,855,415,920,480,'5 white')
box(white,1052,385,1408,510,'weapon tiles white',minc=20)
for x0,x1 in ((1052,1172),(1172,1288),(1288,1408)): box(white,x0,385,x1,510,' tile',minc=20)
light=(L>150)
for i,(x0,x1) in enumerate(((598,760),(760,920),(920,1082),(1082,1243),(1243,1405))):
    box(light|((G>180)&(R<120)),x0,515,x1,745,f' card{i}',minc=30)
box(white,598,765,820,830,'BADGES tab white',minc=30)
box(white,815,770,1030,825,'REPLAYS text')
box(white,598,838,910,885,'TOTAL PROGRESS')
box(white,1310,840,1400,885,'20%')
cyan=(B>200)&(G>140)&(R<120)
box(cyan,598,885,1400,915,'progress fill')
box(cyan,598,920,735,1060,'octagon cyan')
box(white,615,935,725,1050,'octagon white',minc=10)
box(white,733,935,900,975,'VICTORY')
box((L>110)&(L<200),733,975,900,1002,'win a match grey')
box(white,1320,970,1395,1012,'1/1')
box(cyan,733,1005,1395,1045,'bar fill')
box(white,733,1060,960,1130,'FIRST BLOOD',minc=3)
box(white,1320,1120,1395,1162,'1/1 b')
box(cyan,733,1150,1395,1195,'bar2 fill')
