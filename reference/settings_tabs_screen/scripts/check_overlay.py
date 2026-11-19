import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A = np.asarray(Image.open('ref_1_general.webp').convert('RGB')).astype(float)
H, W = A.shape[:2]; yy, xx = np.mgrid[0:H, 0:W]; fx = xx.astype(float); fy = yy.astype(float)
th, p, pu, pv, half = 10.99, 41.69, -1.28, 17.71, 10.5
t = np.radians(th); u = fx*np.cos(t)+fy*np.sin(t); v = -fx*np.sin(t)+fy*np.cos(t)
du = np.abs(((u-pu)/p+0.5) % 1-0.5)*p; dv = np.abs(((v-pv)/p+0.5) % 1-0.5)*p
cov = np.clip(half+0.5-du, 0, 1)*np.clip(half+0.5-dv, 0, 1)
regs = [(160,1100,400,1160),(700,1100,1000,1160),(1300,1100,1500,1160),(1700,1000,1990,1150),(1700,700,1990,850),(1700,450,1990,600),(0,450,330,600),(0,650,330,800),(0,800,330,980),(0,980,330,1100),(1550,950,1700,1100)]
for (x0,y0,x1,y1) in regs:
    r = (slice(y0,y1), slice(x0,x1)); mi = cov[r] > 0.95; mo = cov[r] < 0.05
    Lin = A[r][mi].mean(0); Lout = A[r][mo].mean(0)
    a = ((Lin-Lout)/(255-Lout)).mean()
    cx, cy = (x0+x1)/2, (y0+y1)/2
    model = np.clip(0.30-0.00012*(cx-60)+0.00035*(cy-1130), 0, 0.32)
    print((x0,y0,x1,y1), 'alpha', round(a,3), 'tasks-model', round(model,3))
