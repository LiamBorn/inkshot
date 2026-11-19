"""Find the map cursor ring per frame: NCC with ring templates (several radii) on gray,
top peaks per frame, then a Viterbi path that favours high score and small jumps."""
import sys, json, numpy as np
from scipy import ndimage as ndi
from scipy.signal import fftconvolve
sys.path.insert(0, sys.argv[1]); from common import *
fs, ts = frame_list(); F = len(fs)
def ring(rad, w=1.6, size=None):
    s = size or int(rad*2 + 14) | 1
    c = s // 2
    y, x = np.mgrid[:s, :s] - c
    d = np.sqrt(x*x + y*y)
    t = np.exp(-0.5*((d - rad)/w)**2)
    m = d < rad + 6
    t = np.where(m, t, 0.0)
    return t, m
def ncc_map(img, t, m):
    n = m.sum()
    tz = np.where(m, t - t[m].mean(), 0.0); tz /= np.sqrt((tz**2).sum())
    num = fftconvolve(img, tz[::-1, ::-1], mode='same')
    mk = m.astype(float)[::-1, ::-1]
    s1 = fftconvolve(img, mk, mode='same'); s2 = fftconvolve(img*img, mk, mode='same')
    var = np.maximum(s2 - s1*s1/n, 1e-3)
    return num / np.sqrt(var)
cands = []
for i, f in enumerate(fs):
    g = load_gray(f)
    best = None
    for rad in (12.5, 14.5, 16.5, 19.0):
        t, m = ring(rad)
        c = ncc_map(g, t, m)
        best = c if best is None else np.maximum(best, c)
    best[:20] = 0; best[-20:] = 0; best[:, :20] = 0; best[:, -20:] = 0
    mx = ndi.maximum_filter(best, 25)
    pk = np.argwhere((best == mx) & (best > 0.35))
    v = best[pk[:, 0], pk[:, 1]]
    o = np.argsort(-v)[:8]
    cands.append([(float(pk[k, 1]), float(pk[k, 0]), float(v[k])) for k in o])
    print(f'{ts[i]:.2f}', ' '.join(f'({x:.0f},{y:.0f},{s:.2f})' for x, y, s in cands[-1][:4]), flush=True)
json.dump({'ts': ts.tolist(), 'cands': cands}, open(os.path.join(ROOT, 'tools', 'cursor_cands.json'), 'w'))
