import sys, numpy as np
from scipy import ndimage as ndi
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))) if False else None
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
fs, ts = frame_list()
def hist(i, mask=None, sig=1.2):
    g = load_gray(fs[i])
    gx = ndi.gaussian_filter(g, sig, order=(0, 1)); gy = ndi.gaussian_filter(g, sig, order=(1, 0))
    # edge direction angle in y-UP screen coords: edge dir = gradient rotated 90deg
    # gradient (gx, gy) in y-down; in y-up it's (gx, -gy). edge dir = (gy, gx) in y-up (rotate +90: (-(-gy), gx))
    ang = np.degrees(np.arctan2(gx, gy)) % 180.0
    w = gx*gx + gy*gy
    m = ~ui_mask(g.shape, pad=10)
    if mask is not None: m &= mask
    h, e = np.histogram(ang[m], bins=360, range=(0, 180), weights=w[m])
    return h, e
if __name__ == '__main__':
    i = int(sys.argv[1])
    h, e = hist(i)
    hs = ndi.gaussian_filter1d(h, 2, mode='wrap')
    pk = [k for k in range(360) if hs[k] == max(hs[(k-6) % 360], *hs[[(k+j) % 360 for j in range(-6, 7)]]) and hs[k] > 0.15*hs.max()]
    for k in pk: print(f'peak {e[k]+0.25:.2f} deg  rel {hs[k]/hs.max():.2f}')

def stage_mask(g):
    gm = ndi.gaussian_gradient_magnitude(g, 1.0)
    loc = ndi.uniform_filter(gm, 11)
    sharp = (loc > 3.0) & ~ui_mask(g.shape, pad=14)
    sharp[:8] = False; sharp[-8:] = False; sharp[:, :8] = False; sharp[:, -8:] = False
    st = ndi.binary_closing(sharp, iterations=6)
    st = ndi.binary_fill_holes(st)
    lab, n = ndi.label(st)
    sizes = ndi.sum(st, lab, range(1, n + 1))
    return lab == (1 + int(np.argmax(sizes)))
