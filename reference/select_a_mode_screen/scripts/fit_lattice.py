# Fits the square overlay lattice (angle, pitch, phase, square size) in frame coords. python3 -I scripts/fit_lattice.py
# Starts from the Tasks board's fit (11.0 deg, pitch 41.74) and refines on overlay-only pixels.
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A = np.asarray(Image.open('ref_select_a_mode.webp').convert('RGB')).astype(float)
L = A.mean(2); hp = L - ndi.gaussian_filter(L, 12)
regs = [(160, 975, 1500, 1160), (1660, 420, 1990, 1150), (0, 420, 340, 990)]
pts = []
for x0,y0,x1,y1 in regs:
    yy, xx = np.mgrid[y0:y1:2, x0:x1:2]; pts.append((xx.ravel(), yy.ravel()))
X = np.concatenate([p[0] for p in pts]).astype(float); Y = np.concatenate([p[1] for p in pts]).astype(float)
H = hp[Y.astype(int), X.astype(int)]; H = H - H.mean()
def model(th, p, pu, pv, half, x=X, y=Y):
    t = np.radians(th); u = x*np.cos(t) + y*np.sin(t); v = -x*np.sin(t) + y*np.cos(t)
    du = np.abs(((u-pu)/p + 0.5) % 1 - 0.5)*p; dv = np.abs(((v-pv)/p + 0.5) % 1 - 0.5)*p
    return np.clip(half+0.5-du, 0, 1)*np.clip(half+0.5-dv, 0, 1)
def score(th, p, pu, pv, half=10.2):
    m = model(th, p, pu, pv, half); m = m - m.mean(); return (m*H).sum()/np.sqrt((m**2).sum())
best = None
for th in np.arange(-13, 13.01, 1.0):
    for p in np.arange(39.0, 45.01, 0.5):
        for pu in np.arange(0, p, p/6):
            for pv in np.arange(0, p, p/6):
                s = score(th, p, pu, pv)
                if best is None or s > best[0]: best = (s, th, p, pu, pv)
print('coarse', [round(float(v),3) for v in best])
s, th, p, pu, pv = best
for step in (0.25, 0.1, 0.03, 0.01):
    for _ in range(6):
        for d in [(step,0,0,0),(-step,0,0,0),(0,step,0,0),(0,-step,0,0),(0,0,step*8,0),(0,0,-step*8,0),(0,0,0,step*8),(0,0,0,-step*8)]:
            c = score(th+d[0], p+d[1], pu+d[2], pv+d[3])
            if c > s: s, th, p, pu, pv = c, th+d[0], p+d[1], pu+d[2], pv+d[3]
print('fine', round(s,2), 'th', round(th,3), 'p', round(p,3), 'pu', round(pu,3), 'pv', round(pv,3))
for half in (8.5, 9.0, 9.5, 10.0, 10.5, 11.0, 11.5):
    print('half', half, round(score(th, p, pu, pv, half), 2))
yy, xx = np.mgrid[0:L.shape[0], 0:L.shape[1]]
m = model(th, p, pu, pv, 10.2, xx.astype(float), yy.astype(float))
for (x0,y0,x1,y1) in [(160,1100,400,1160),(700,1100,1000,1160),(1300,1100,1500,1160),(1700,1000,1990,1150),(1700,450,1990,600),(0,450,330,600),(0,800,330,980),(1700,200,1990,300),(200,200,330,280)]:
    reg = (slice(y0,y1), slice(x0,x1)); mi = m[reg] > 0.95; mo = m[reg] < 0.05
    if mi.sum() < 10: continue
    Lin = A[reg][mi].mean(0); Lout = A[reg][mo].mean(0)
    a = ((Lin - Lout)/(255 - Lout)).mean()
    print('region', (x0,y0,x1,y1), 'in', Lin.round(), 'out', Lout.round(), 'alpha', round(a,3))
