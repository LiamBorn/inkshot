"""Stage-wide dominant edge directions per frame (y-up screen degrees): axis1 (~72), axis2 (~164), vertical edges.
Cursor neighbourhood and UI masked. Saves dirs.json."""
import sys, os, json, numpy as np
from scipy import ndimage as ndi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
from orient import stage_mask
from clip_orient2 import edge_field
fs, ts = frame_list()
cur = json.load(open(os.path.join(ROOT, 'tools', 'cursor_path.json')))
def refine(a, w, lo, hi):
    sel = (a >= lo) & (a < hi)
    h, e = np.histogram(a[sel], bins=int((hi-lo)*8), range=(lo, hi), weights=w[sel])
    hs = ndi.gaussian_filter1d(h, 3)
    k = int(np.argmax(hs)); c = e[k] + 1/16
    for _ in range(3):
        near = sel & (abs(a - c) < 1.5)
        c = (a[near]*w[near]).sum()/w[near].sum()
    # second-moment width
    return float(c), float(hs[k]), hs, e
out = []
for i, f in enumerate(fs):
    g = load_gray(f); m = stage_mask(g)
    if cur['x'][i] is not None:
        yy, xx = np.ogrid[:g.shape[0], :g.shape[1]]
        m &= ~((abs(xx - cur['x'][i]) < 90) & (abs(yy - cur['y'][i]) < 30))  # ring + streak
    ang, w = edge_field(g)
    a = ang[m]; ww = w[m]
    a1 = refine(a, ww, 62, 82); a2 = refine(a, ww, 152, 176)
    # vertical: search 84..130 and 50..96 depending; take the strongest peak in 60..125 excluding +-5 of axis1
    av = refine(np.where(abs(a - a1[0]) < 6, -1, a), ww, 78, 125)
    av2 = refine(np.where(abs(a - a1[0]) < 6, -1, a), ww, 50, 102)
    out.append(dict(t=float(ts[i]), ax1=a1[0], ax2=a2[0], v_hi=av[0], v_hi_s=av[1], v_lo=av2[0], v_lo_s=av2[1], s1=a1[1], s2=a2[1]))
    print(f"{ts[i]:.2f} ax1={a1[0]:7.2f} ax2={a2[0]:7.2f} vert(78-125)={av[0]:7.2f} [{av[1]:.0f}]  vert(50-102)={av2[0]:7.2f} [{av2[1]:.0f}]", flush=True)
json.dump(out, open(os.path.join(ROOT, 'tools', 'dirs.json'), 'w'), indent=0)
