# Builds art/game_view.png (1920x1080 blurred lobby, UI painted out, square overlay removed) and art/reference.png (1920x1010 game view).
# Mapping: x' = x*0.96, y' = (y-161)*1010/1051 + 35  (2000x1301 video frame, game view y 161..1212).
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import os
D = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
im = Image.open(os.path.join(D, 'ref_tasks.webp')).convert('RGB')
gv = im.crop((0, 161, 2000, 1212))
gv.resize((1920, 1010), Image.LANCZOS).save(os.path.join(D, 'art', 'reference.png'))
a = np.asarray(gv).astype(float)            # 1051 x 2000, frame y = row + 161
a[:, :3] = a[:, 3:4]; a[:, -3:] = a[:, -4:-3]   # orange window border
H, W = a.shape[:2]
yy, xx = np.mgrid[0:H, 0:W]; fy = yy + 161
# 1) remove the square overlay (lattice fit: 11.0 deg, pitch 41.74, phase u -2.333 v 16.956 in frame coords)
th, p, pu, pv = np.radians(11.0), 41.74, -2.333, 16.956
u = xx*np.cos(th) + fy*np.sin(th); v = -xx*np.sin(th) + fy*np.cos(th)
du = np.abs(((u - pu)/p + 0.5) % 1 - 0.5) * p; dv = np.abs(((v - pv)/p + 0.5) % 1 - 0.5) * p
half = 10.2
cov = np.clip(half + 0.5 - du, 0, 1) * np.clip(half + 0.5 - dv, 0, 1)
cov = ndi.gaussian_filter(cov, 1.0)
alpha = np.clip(0.30 - 0.00012*(xx - 60) + 0.00035*(fy - 1130), 0, 0.32)
k = (alpha*cov)[..., None]
a = np.clip((a - k*255) / np.maximum(1 - k, 1e-3), 0, 255)
# 2) paint out UI + world name plate + cursor (frame coords boxes)
boxes = [(125, 290, 1000, 1152), (1255, 716, 1872, 1152), (1688, 260, 1842, 404), (8, 163, 182, 230),
         (0, 1183, 315, 1212), (1495, 1160, 2000, 1212), (860, 318, 1205, 452), (1383, 562, 1412, 597)]
m = np.ones((H, W))
for x0, y0, x1, y1 in boxes: m[max(y0-161, 0):y1-161, x0:x1] = 0
filled = a*m[..., None]; known = m.copy()
for s in (6, 12, 24, 48, 96, 192, 384):
    num = np.stack([ndi.gaussian_filter(filled[..., c]*known, s) for c in range(3)], -1)
    den = ndi.gaussian_filter(known, s)[..., None]
    est = num / np.maximum(den, 1e-9)
    newk = (den[..., 0] > 0.02) & (known < 0.5)
    filled = np.where(newk[..., None], est, filled)
    known = np.maximum(known, newk.astype(float))
# soften the filled areas (they are seen through the panels / blurred anyway)
soft = np.stack([ndi.gaussian_filter(filled[..., c], 18) for c in range(3)], -1)
w = ndi.gaussian_filter(1 - m, 6)[..., None]
out = a*m[..., None] + (1 - m[..., None])*soft
out = out*(1 - w*0) 
out = np.stack([ndi.gaussian_filter(out[..., c], 3.0) for c in range(3)], -1)
img = Image.fromarray(np.uint8(np.clip(out, 0, 255))).resize((1920, 1010), Image.LANCZOS)
can = np.zeros((1080, 1920, 3), float); can[35:1045] = np.asarray(img)
for r in range(35): can[r] = can[35]; can[1079 - r] = can[1044]
can = np.stack([ndi.gaussian_filter(can[..., c], (2, 0)) for c in range(3)], -1)
Image.fromarray(np.uint8(np.clip(can, 0, 255))).save(os.path.join(D, 'art', 'game_view.png'))
print('ok')
