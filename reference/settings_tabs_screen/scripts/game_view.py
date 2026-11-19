# art/game_view.png (1920x1080 blurred lobby, settings UI painted out, square overlay removed) + art/reference_<tab>.png.
# Mapping: x' = x*0.96, y' = (y-161)*0.96 + 35 (2000x1301 frame, game view y 161..1212).
# Fill order inside the UI: Tasks capture of the same camera (de-overlaid) where it shows plain lobby ->
# settings info panel un-composited (navy #00051B @ 45 %) -> smooth inpaint.
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
S = 0.96; GT, GB = 161, 1212
for t in ['1_general', '2_visuals', '3_keybinds', '4_crosshair', '5_audio']:
    im = Image.open(f'ref_{t}.webp').convert('RGB').crop((0, GT, 2000, GB))
    im.resize((1920, round((GB-GT)*S)), Image.LANCZOS).save(f'art/reference_{t}.png')
def deoverlay(a, th, p, pu, pv, half):
    H, W = a.shape[:2]; yy, xx = np.mgrid[0:H, 0:W]; fy = yy.astype(float); fx = xx.astype(float)
    t = np.radians(th); u = fx*np.cos(t)+fy*np.sin(t); v = -fx*np.sin(t)+fy*np.cos(t)
    du = np.abs(((u-pu)/p+0.5) % 1-0.5)*p; dv = np.abs(((v-pv)/p+0.5) % 1-0.5)*p
    cov = np.clip(half+0.5-du, 0, 1)*np.clip(half+0.5-dv, 0, 1); cov = ndi.gaussian_filter(cov, 1.0)
    al = np.clip(-0.1556-8.03e-5*fx+3.77e-4*fy, 0, 0.32)  # fitted on this frame (scripts/check_overlay.py)
    k = (al*cov)[..., None]
    return np.clip((a-k*255)/np.maximum(1-k, 1e-3), 0, 255)
RAW = np.asarray(Image.open('ref_1_general.webp').convert('RGB')).astype(float)
SET = deoverlay(RAW, 10.99, 41.69, -1.28, 17.71, 10.5)
TAS = np.load('work/tasks_clean.npy').astype(float)
H, W = SET.shape[:2]
def boxmask(boxes):
    m = np.zeros((H, W), bool)
    for x0, y0, x1, y1 in boxes: m[y0:y1, x0:x1] = True
    return m
ui = boxmask([(0, 1212, 2000, 1301), (0, 0, 2000, 161), (458, 284, 1552, 352), (1570, 220, 1670, 314), (498, 356, 1497, 1092), (8, 163, 182, 230),
              (0, 1183, 330, 1212), (1495, 1160, 2000, 1212), (785, 325, 1200, 405), (1712, 852, 1736, 884),
              (0, 0, 4, 1301), (1996, 0, 2000, 1301)])
tasks_ui = boxmask([(0, 1212, 2000, 1301), (0, 0, 2000, 161), (125, 290, 1000, 1152), (1255, 716, 1872, 1152), (1688, 260, 1842, 404), (8, 163, 182, 230),
                    (0, 1183, 315, 1212), (1495, 1160, 2000, 1212), (860, 318, 1205, 452), (1383, 562, 1412, 597),
                    (0, 0, 4, 1301), (1996, 0, 2000, 1301)])
tasks_ui = ndi.binary_dilation(tasks_ui, iterations=3)
# info panel interior without its texts (GENERAL frame)
panel = boxmask([(1073, 364, 1489, 1081)]) & ~boxmask([(1085, 380, 1416, 422), (1085, 421, 1480, 433), (1085, 436, 1462, 536)])
uncomp = deoverlay(np.clip((RAW - 0.453*np.array([0, 5, 30]))/0.547, 0, 255), 10.99, 41.69, -1.28, 17.71, 10.5)
out = SET.copy(); known = ~ui
src_t = ui & ~tasks_ui
out[src_t] = TAS[src_t]; known = known | src_t
src_p = ui & ~known & panel
out[src_p] = uncomp[src_p]; known = known | src_p
# smooth inpaint of the rest
filled = out*known[..., None]; kn = known.astype(float)
for s in (4, 8, 16, 32, 64, 128, 256):
    num = np.stack([ndi.gaussian_filter(filled[..., c]*kn, s) for c in range(3)], -1)
    den = ndi.gaussian_filter(kn, s)[..., None]
    est = num/np.maximum(den, 1e-9); newk = (den[..., 0] > 0.02) & (kn < 0.5)
    filled = np.where(newk[..., None], est, filled); kn = np.maximum(kn, newk.astype(float))
inp = ui & ~known
out[inp] = filled[inp]
# soften everything that was replaced (seams), keep the untouched lobby as is
rep = ndi.gaussian_filter(ui.astype(float), 4)[..., None]
soft = np.stack([ndi.gaussian_filter(out[..., c], 6) for c in range(3)], -1)
out = out*(1-rep) + soft*rep
gv = Image.fromarray(np.uint8(np.clip(out[GT:GB], 0, 255))).resize((1920, round((GB-GT)*S)), Image.LANCZOS)
can = np.zeros((1080, 1920, 3), float); g = np.asarray(gv).astype(float); can[35:35+g.shape[0]] = g
for r in range(35): can[r] = can[35]
for r in range(35+g.shape[0], 1080): can[r] = can[34+g.shape[0]]
Image.fromarray(np.uint8(np.clip(can, 0, 255))).save('art/game_view.png')
Image.fromarray(np.uint8(np.clip(can, 0, 255))).resize((960, 540)).save('work/game_view_small.png')
print('ok', g.shape)
