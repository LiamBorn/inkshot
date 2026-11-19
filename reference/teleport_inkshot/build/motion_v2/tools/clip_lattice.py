"""Dot-lattice vectors on the big block's dotted top (full-res frames) via autocorrelation; solve pitch/bank."""
import sys, os, json, glob, numpy as np
from scipy import ndimage as ndi
from scipy.signal import fftconvolve
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
S = {round(r['t'], 3): r for r in json.load(open(os.path.join(ROOT, 'tools', 'series.json')))['rows']}
def patch_center(t, p_ref):
    r = S[round(t, 3)]; L = np.array([[r['L00'], r['L01']], [r['L10'], r['L11']]]); b = np.array([r['bx'], r['by']])
    return L @ p_ref + b
def lattice(g, c, half=60):
    x0, y0 = int(c[0]) - half, int(c[1]) - half
    p = g[y0:y0+2*half, x0:x0+2*half].astype(float)
    p = -(p - ndi.gaussian_filter(p, 12))  # dots dark -> positive blobs
    p = ndi.gaussian_filter(p, 1.5)
    ac = fftconvolve(p, p[::-1, ::-1], mode='full')
    cy, cx = np.array(ac.shape)//2
    mx = ndi.maximum_filter(ac, 9)
    pk = np.argwhere((ac == mx) & (ac > 0.15*ac[cy, cx]))
    v = pk - [cy, cx]
    d = np.hypot(v[:, 0], v[:, 1]); sel = (d > 10) & (d < 45)
    vs = []
    for (yy, xx) in pk[sel]:
        # subpixel quadratic
        def q(a, b, c_): den = a - 2*b + c_; return 0.5*(a - c_)/den if den < 0 else 0
        sy = q(ac[yy-1, xx], ac[yy, xx], ac[yy+1, xx]); sx = q(ac[yy, xx-1], ac[yy, xx], ac[yy, xx+1])
        vs.append((xx - cx + sx, -(yy - cy + sy), ac[yy, xx]/ac[cy, cx]))  # y-up
    return vs
p_ref = np.array([1765.0, 728.0])/2  # big block dotted top centre in ref (1470 coords, t=1.0)
res = {}
for f in sorted(glob.glob(os.path.join(ROOT, 'clip_full', '*.jpg'))):
    t = float(f.split('_')[-1][:-4])
    g = load_gray(f)
    c = patch_center(t, p_ref)*2
    vs = lattice(g, c)
    vs = sorted(vs, key=lambda v: -v[2])
    print(f't={t} centre={c.round(1)}')
    for v in vs[:8]: print(f'    v=({v[0]:+.2f},{v[1]:+.2f}) len={np.hypot(v[0], v[1]):.2f} ang={np.degrees(np.arctan2(v[1], v[0])) % 180:.2f} strength={v[2]:.2f}')
    res[t] = vs
json.dump({str(k): v for k, v in res.items()}, open(os.path.join(ROOT, 'tools', 'lattice.json'), 'w'))
