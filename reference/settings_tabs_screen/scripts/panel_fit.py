# Estimate the settings panels' tint (alpha + colour) against the Tasks capture of the same camera.
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
def deoverlay(a, th, p, pu, pv, half, alpha_fn):
    H, W = a.shape[:2]; yy, xx = np.mgrid[0:H, 0:W]; fy = yy.astype(float); fx = xx.astype(float)
    t = np.radians(th); u = fx*np.cos(t)+fy*np.sin(t); v = -fx*np.sin(t)+fy*np.cos(t)
    du = np.abs(((u-pu)/p+0.5) % 1-0.5)*p; dv = np.abs(((v-pv)/p+0.5) % 1-0.5)*p
    cov = np.clip(half+0.5-du, 0, 1)*np.clip(half+0.5-dv, 0, 1); cov = ndi.gaussian_filter(cov, 1.0)
    k = (alpha_fn(fx, fy)*cov)[..., None]
    return np.clip((a-k*255)/np.maximum(1-k, 1e-3), 0, 255)
alpha = lambda x, y: np.clip(0.30-0.00012*(x-60)+0.00035*(y-1130), 0, 0.32)
T = np.asarray(Image.open('../tasks_screen/ref_tasks.webp').convert('RGB')).astype(float)
S = np.asarray(Image.open('ref_1_general.webp').convert('RGB')).astype(float)
T = deoverlay(T, 11.0, 41.74, -2.333, 16.956, 10.2, alpha)
S2 = deoverlay(S, 10.99, 41.69, -1.28, 17.71, 10.5, alpha)
np.save('work/tasks_clean.npy', T.astype(np.float32))
# sample regions inside the settings info panel where the Tasks frame shows plain lobby, away from text
regs = {'right': [(1100, 560, 1250, 1070), (1260, 560, 1480, 700)],
        'left_margin': [(506, 600, 514, 1080), (1042, 470, 1052, 1080)]}
for name, rr in regs.items():
    xs = []; ys = []
    for (x0, y0, x1, y1) in rr:
        bg = T[y0:y1, x0:x1].reshape(-1, 3); ob = S[y0:y1, x0:x1].reshape(-1, 3)
        xs.append(bg); ys.append(ob)
    bg = np.concatenate(xs); ob = np.concatenate(ys)
    res = []
    for c in range(3):
        k, b = np.polyfit(bg[:, c], ob[:, c], 1); res.append((k, b))
    kk = np.mean([r[0] for r in res]); a = 1-kk
    C = [r[1]/a for r in res]
    print(name, 'k per ch', [round(r[0], 3) for r in res], 'alpha', round(a, 3), 'colour', [round(c) for c in C], 'n', len(bg))
    # residual check
    pred = np.stack([res[c][0]*bg[:, c]+res[c][1] for c in range(3)], 1)
    print('   mean abs resid', np.abs(pred-ob).mean().round(2), 'corr', np.corrcoef(bg[:, 1], ob[:, 1])[0, 1].round(3))
