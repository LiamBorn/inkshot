import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
A = np.asarray(Image.open('ref_party_invite.webp').convert('RGB')).astype(float)
H0, W0 = A.shape[:2]
TH, P, PU, PV, HALF = 11.01, 41.74, -1.84, 15.55, 10.4
yy, xx = np.mgrid[0:H0, 0:W0].astype(float); t = np.radians(TH)
u = xx*np.cos(t) + yy*np.sin(t); v = -xx*np.sin(t) + yy*np.cos(t)
du = np.abs(((u-PU)/P+0.5)%1-0.5)*P; dv = np.abs(((v-PV)/P+0.5)%1-0.5)*P
cov = np.clip(HALF+0.5-du,0,1)*np.clip(HALF+0.5-dv,0,1)
def al(x0,y0,x1,y1):
    reg=(slice(y0,y1),slice(x0,x1)); mi=cov[reg]>0.95; mo=cov[reg]<0.05
    if mi.sum()<20 or mo.sum()<20: return None
    Lin=A[reg][mi].mean(0); Lout=A[reg][mo].mean(0); return round(float(((Lin-Lout)/np.maximum(255-Lout,1)).mean()),3)
for xs in [(0,110),(110,220),(220,330),(1670,1780),(1780,1890),(1890,2000)]:
    print('x', xs, [ (y, al(xs[0], y, xs[1], y+50)) for y in range(220, 1180, 80)])
print('bottom strip y1120..1180', [(x, al(x,1120,x+80,1180)) for x in range(0, 760, 80)])
print('bottom strip y1150..1186 right', [(x, al(x,1125,x+80,1160)) for x in range(1640, 2000, 80)])
