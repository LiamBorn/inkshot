# CTF HUD: background without HUD or dot grid, traced banner shapes, text ink boxes, textures
import sys, json
sys.path.insert(0, sys.argv[1]); sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as N
import img, vt
W = sys.argv[2]
I1 = np.asarray(Image.open(W + '/work/ref1080.png').convert('RGB')).astype(float)
I2 = np.asarray(Image.open(W + '/work/ref2x.png').convert('RGB')).astype(float)
H, Wd = I1.shape[:2]
out = {}
# ---------- 1. dot grid: find the lattice phase, then remove every dot ----------
L1 = I1.mean(2); res = L1 - N.median_filter(L1, 7)
best = max(((res[py::24, px::24][:44, :79].mean(), px, py) for px in range(24) for py in range(24)))
_, PX, PY = best; out['dots'] = dict(px=int(PX), py=int(PY), score=round(float(best[0]), 2))
dm = np.zeros((H, Wd), bool)
for y in range(PY, H, 24):
    for x in range(PX, Wd, 24): dm[max(0, y - 3):y + 4, max(0, x - 3):x + 4] = True
med = np.dstack([N.median_filter(I1[..., c], 11) for c in range(3)])
clean = np.where(dm[..., None], med, I1)
# dot colour: residual at dots in calm areas
out['dot_res'] = [round(float(v), 1) for v in np.percentile((L1 - N.median_filter(L1, 11))[PY::24, PX::24], [25, 50, 75, 90])]
# ---------- 2. paint the HUD out ----------
BOXES = [(28, 40, 466, 114), (590, 27, 1336, 157), (626, 158, 1296, 282),
         (1664, 392, 1903, 462), (1664, 464, 1903, 534), (1664, 536, 1903, 606), (1664, 608, 1903, 678),
         (12, 958, 616, 1059), (742, 906, 1178, 1048)]
M = np.zeros((H, Wd), bool)
for x0, y0, x1, y1 in BOXES: M[y0:y1, x0:x1] = True
plate = clean.copy()
for x0, y0, x1, y1 in BOXES:
    p = 30; sub = (slice(max(0, y0 - p), min(H, y1 + p)), slice(max(0, x0 - p), min(Wd, x1 + p)))
    f = img.inpaint(plate[sub], M[sub], it=300, k=1); plate[sub] = np.where(M[sub][..., None], f, plate[sub])
lum = clean.mean(2); hp = lum - N.gaussian_filter(lum, 1.0)
sig = np.sqrt(N.gaussian_filter(hp ** 2 * (~M), 10) / np.maximum(N.gaussian_filter((~M).astype(float), 10), 1e-3))
nz = np.random.default_rng(5).standard_normal(lum.shape); nz -= N.gaussian_filter(nz, 1.0); nz /= nz.std()
sm = np.clip(N.gaussian_filter(M.astype(float), 1) * 1.3, 0, 1)
bg = np.clip(clean * (1 - sm[..., None]) + (plate + (nz * sig * 0.8)[..., None]) * sm[..., None], 0, 255).astype(np.uint8)
Image.fromarray(bg).save(W + '/art/game_view.png')
Image.fromarray(I1.astype(np.uint8)).save(W + '/art/reference.png')
Image.fromarray(bg).resize((960, 540), Image.LANCZOS).save(W + '/work/chk_bg.png')
# ---------- 3. banner shapes (2x) ----------
L2 = I2.mean(2); MX = I2.max(2); MN = I2.min(2); Rr, Gg, Bb = I2[..., 0], I2[..., 1], I2[..., 2]
nd = (L2 > 92) | ((MX - MN) > 70) & (MX > 120)
x0, y0, x1, y1 = 2 * 590, 2 * 28, 2 * 1336, 2 * 156
BOX = np.zeros(nd.shape, bool); BOX[y0:y1, x0:x1] = True
m = N.binary_opening(nd & BOX, iterations=1); lab, n = N.label(m)
yy, xx = np.mgrid[0:nd.shape[0], 0:nd.shape[1]]; X = xx / 2.0; Y = yy / 2.0
def comp_at(x, y): return lab == lab[int(2 * y), int(2 * x)]
blue = comp_at(780, 100); red = comp_at(1250, 100); white = N.binary_fill_holes(comp_at(870, 120))
tabs = {'Blue Tab Right': comp_at(836, 121), 'Blue Tab Notch': comp_at(687, 124), 'Red Tab Left': comp_at(1081, 121), 'Red Tab Notch': comp_at(1232, 124)}
spikes = {'Spike L2': comp_at(607, 90), 'Spike L3': comp_at(612, 137), 'Spike R2': comp_at(1313, 85), 'Spike R3': comp_at(1306, 137)}
cutL = (Y < 68) | ((X < 638) & (Y < 100)); cutR = (Y < 68) | ((X > 1285) & (Y < 100))
spikes['Spike L1'] = blue & ((Y < 68) | ((X < 640) & (Y < 100)) | ((X < 662) & (Y < 102) & (MN > 190)))
spikes['Spike R1'] = red & ((Y < 68) | ((X > 1283) & (Y < 100)) | ((X > 1258) & (Y < 102) & (Gg > 165) & (Bb > 165)))
blue_b = blue & ~cutL; red_b = red & ~cutR
blue_b |= (X >= 716) & (X <= 766) & (Y >= 70) & (Y <= 102)   # fill the "5" notch
red_b |= (X >= 1146) & (X <= 1212) & (Y >= 70) & (Y <= 102)  # fill the "10" notch
blue_b = N.binary_fill_holes(blue_b) & BOX; red_b = N.binary_fill_holes(red_b) & BOX
def keepbig(mk):
    l, k = N.label(mk)
    if k <= 1: return mk
    s = N.sum(mk, l, range(1, k + 1)); return l == (1 + int(np.argmax(s)))
shapes = {'Blue Body': keepbig(blue_b), 'Red Body': keepbig(red_b), 'Timer Box': keepbig(white)}
shapes.update({k: keepbig(N.binary_fill_holes(v)) for k, v in tabs.items()})
spk = {k: keepbig(N.binary_fill_holes(v)) for k, v in spikes.items()}
U = np.zeros(nd.shape, bool)
for k, v in shapes.items(): U |= v
sil = N.distance_transform_edt(~U) <= 8.5
sil = N.binary_fill_holes(N.binary_closing(sil, iterations=4))
def trace(mk, tol=0.45, sig=0.9):
    ys, xs = np.nonzero(mk); a, b, c, d = ys.min() - 6, ys.max() + 7, xs.min() - 6, xs.max() + 7
    F = N.gaussian_filter(mk[a:b, c:d].astype(float), sig)
    loops = vt.trace(F, 0.5, 0.5, minarea=20, tol=tol, origin=(c / 2.0, b * 0 + a / 2.0))
    pts = np.vstack(loops); ox, oy = pts[:, 0].min(), pts[:, 1].min()
    return dict(x=round(float(ox), 2), y=round(float(oy), 2), d=vt.path(loops, (ox, oy)), n=int(sum(len(l) for l in loops)))
banner = {'Outline': trace(sil, 0.5)}
for k, v in shapes.items(): banner[k] = trace(v)
for k, v in spk.items(): banner[k] = trace(v, 0.5)
# mean colours
for k, v in list(shapes.items()) + list(spk.items()):
    c = I2[v].mean(0); banner[k]['col'] = '#%02X%02X%02X' % tuple(int(t) for t in c)
out['banner'] = banner
# ---------- 4. dark text ink boxes ----------
def darkbox(box, th=90):
    x0, y0, x1, y1 = [int(2 * v) for v in box]
    mk = L2[y0:y1, x0:x1] < th; mk = N.binary_opening(mk, iterations=1)
    ys, xs = np.nonzero(mk)
    return [round((x0 + xs.min()) / 2, 1), round((y0 + ys.min()) / 2, 1), round((x0 + xs.max() + 1) / 2, 1), round((y0 + ys.max() + 1) / 2, 1)]
out['timer_ink'] = darkbox((880, 78, 1040, 122))
out['pill_ink'] = [darkbox((1690, 404 + 72 * i, 1830, 450 + 72 * i)) for i in range(4)]
# pill key square: darkest block right of the white pill
out['pill_key'] = darkbox((1836, 398, 1900, 458), th=60)
json.dump(out, open(W + '/work/prep.json', 'w'), indent=1)
print(json.dumps({k: (v if k != 'banner' else {kk: (vv['x'], vv['y'], vv['n'], vv.get('col')) for kk, vv in v.items()}) for k, v in out.items()}, indent=0))
# preview of traced shapes
pv = (I2 * 0.35).astype(np.uint8).copy()
for k, v in list(shapes.items()) + list(spk.items()):
    pv[v] = (np.array([255, 255, 0]) if 'Tab' in k else np.array([0, 255, 255]) if 'Spike' in k else np.array([255, 120, 255]))
pv[sil & ~U & ~np.any([v for v in spk.values()], axis=0)] = (90, 90, 90)
Image.fromarray(pv[y0:y1, x0:x1]).save(W + '/work/chk_banner.png')
