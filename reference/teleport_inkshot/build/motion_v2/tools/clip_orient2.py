"""Per-region dominant edge directions (axis1 ~72deg, axis2 ~164deg, vertical ~90deg) in y-up screen coords."""
import sys, os, numpy as np
from scipy import ndimage as ndi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
from orient import stage_mask
fs, ts = frame_list()
def edge_field(g, sig=1.2):
    gx = ndi.gaussian_filter(g, sig, order=(0, 1)); gy = ndi.gaussian_filter(g, sig, order=(1, 0))
    ang = np.degrees(np.arctan2(gx, gy)) % 180.0
    return ang, gx*gx + gy*gy
def peak_in(ang, w, m, lo, hi):
    a = ang[m]; ww = w[m]
    sel = (a >= lo) & (a < hi)
    if sel.sum() < 50: return np.nan, 0
    h, e = np.histogram(a[sel], bins=int((hi-lo)*4), range=(lo, hi), weights=ww[sel])
    hs = ndi.gaussian_filter1d(h, 2)
    k = int(np.argmax(hs))
    # refine: weighted mean within +-1.5 deg of the peak
    c = e[k] + 0.125
    s2 = sel & (abs(ang[m] - c) < 1.5) if False else None
    aa = a[sel]; w2 = ww[sel]; near = abs(aa - c) < 1.5
    return float((aa[near]*w2[near]).sum()/w2[near].sum()), float(hs[k])
if __name__ == '__main__':
    i = int(sys.argv[1])
    g = load_gray(fs[i]); m0 = stage_mask(g)
    ang, w = edge_field(g)
    ys, xs = np.nonzero(m0)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    print('stage bbox', x0, x1, y0, y1)
    for gy_ in range(3):
        for gx_ in range(3):
            rx0 = x0 + (x1-x0)*gx_/3; rx1 = x0 + (x1-x0)*(gx_+1)/3
            ry0 = y0 + (y1-y0)*gy_/3; ry1 = y0 + (y1-y0)*(gy_+1)/3
            m = m0.copy(); m[:int(ry0)] = 0; m[int(ry1):] = 0; m[:, :int(rx0)] = 0; m[:, int(rx1):] = 0
            if m.sum() < 2000: continue
            a1 = peak_in(ang, w, m, 60, 82); a2 = peak_in(ang, w, m, 150, 178); av = peak_in(ang, w, m, 82, 125)
            print(f'region cx={(rx0+rx1)/2:.0f} cy={(ry0+ry1)/2:.0f} n={m.sum()}  ax1={a1[0]:.2f}  ax2={a2[0]:.2f}  vert={av[0]:.2f} ({av[1]:.0f})')
