# Fix pass 1: trophy with real holes (handles + star), seamless row dots. python3 -I scripts/fix1.py
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages'); sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from tracer import trace
S = 0.96; GT = 161; OFF = 35.52
bx = lambda x: x * S; by = lambda y: (y - GT) * S + OFF
A = np.asarray(Image.open('ref_1_profile_top.webp').convert('RGB')).astype(float)
TB = (600, 386, 716, 506); s_ = A[TB[1]:TB[3], TB[0]:TB[2]]; R_, G_, B_ = s_[..., 0], s_[..., 1], s_[..., 2]
orange = (R_ > 190) & (G_ < 185) & (B_ < 110)
white = s_.min(2) > 200
m = ndi.binary_closing(orange | ndi.binary_dilation(white, iterations=2), iterations=1)
outer = ndi.binary_fill_holes(m)
holes = outer & ~m
lab, n = ndi.label(holes)
polys = []
outer_poly = trace(ndi.gaussian_filter(outer.astype(float), 0.8), TB[0], TB[1], up=4, thr=0.5, eps=1.4)
for i in range(1, n + 1):
    hm = lab == i
    if hm.sum() < 25: continue
    ys, xs = np.where(hm)
    print('hole', i, hm.sum(), (TB[0] + xs.min(), TB[1] + ys.min(), TB[0] + xs.max(), TB[1] + ys.max()))
    polys.append(trace(ndi.gaussian_filter(hm.astype(float), 0.6), TB[0], TB[1], up=4, thr=0.5, eps=1.0))
def path(poly): return 'M ' + ' L '.join(f'{bx(x):.2f} {by(y):.2f}' for x, y in poly) + ' Z'
allpts = [(bx(x), by(y)) for x, y in outer_poly]
mx = min(p[0] for p in allpts); my = min(p[1] for p in allpts)
def rel(poly): return 'M ' + ' L '.join(f'{bx(x) - mx:.2f} {by(y) - my:.2f}' for x, y in poly) + ' Z'
out = {'origin': [mx, my], 'data': ' '.join([rel(outer_poly)] + [rel(p) for p in polys]), 'holes': len(polys)}
json.dump(out, open('work/trophy_holes.json', 'w'))
print('outer pts', len(outer_poly), 'holes', len(polys), 'origin', round(mx, 2), round(my, 2))
# row dots: Sinister halftone (20), cropped to whole dot periods so tiling has no seams, faded toward the top
sn = np.asarray(Image.open('../ui_textures/dl/20/a.png').convert('RGBA'))[..., 3].astype(float)
col = sn[-20:].mean(0)
best = None
for per in np.arange(8, 30, 0.05):
    # score: correlation of the profile with itself shifted by per
    k = int(round(per)); c = np.corrcoef(col[:-k], col[k:])[0, 1]
    if best is None or c > best[0]: best = (c, per)
print('sinister period', best)
per = best[1]
ncols = int((sn.shape[1] - 2) // per) * per
w = int(round(ncols))
# choose w so that the pattern at the right edge continues at the left: test small shifts
cands = []
for ww in range(w - 6, w + 7):
    cands.append((np.abs(sn[:, :2].mean(1) - sn[:, ww:ww + 2].mean(1)).mean() if ww + 2 <= sn.shape[1] else 1e9, ww))
w = min(cands)[1]; print('tile width', w)
band = sn[60:, 60:60 + 230]   # 10 whole periods (23 px: staggered rows, 11.5 half-pitch) from the middle: tiles without seams
w = 230
reps = int(np.ceil(763 * 2 / (w * 1.6))) + 1
band = np.tile(band, (1, reps))
im = Image.fromarray(np.uint8(band)).resize((round(band.shape[1] * 1.6), round(band.shape[0] * 1.6)), Image.BICUBIC).crop((0, 0, 763 * 2, round(87 * 1.6)))
a = np.asarray(im).astype(float)
fade = np.clip(np.linspace(-0.2, 1.0, a.shape[0]), 0, 1)[:, None] ** 1.3
t = np.zeros(a.shape + (4,), np.uint8); t[..., :3] = 255; t[..., 3] = np.clip(a * fade, 0, 255)
Image.fromarray(t, 'RGBA').save('art/tex_row_dots_v2.png'); print('row dots v2', im.size)
