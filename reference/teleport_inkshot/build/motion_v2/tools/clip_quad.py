"""Per-frame stage outline quad: silhouette (sharp region, UI boxes removed) -> outer boundary -> the 4 sides found as
support lines along the frame's two dominant edge directions, then each side refined by a line fit to the boundary
points within 6 px of it (sides are fitted independently, so the quad is a general quadrilateral). Saves quads.json."""
import sys, os, json, numpy as np
from scipy import ndimage as ndi
from scipy.spatial import ConvexHull
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
from orient import stage_mask
fs, ts = frame_list()
dirs = json.load(open(os.path.join(ROOT, 'tools', 'dirs.json')))
def unit(deg):  # y-up angle -> y-down image unit vector
    a = np.radians(deg); return np.array([np.cos(a), -np.sin(a)])
def fit_line(pts):
    c = pts.mean(0); U, S, Vt = np.linalg.svd(pts - c); d = Vt[0]; return c, d
def inter(c1, d1, c2, d2):
    A = np.c_[d1, -d2]; s = np.linalg.solve(A, c2 - c1); return c1 + s[0]*d1
quads = []
for i, f in enumerate(fs):
    g = load_gray(f); m = stage_mask(g)
    m = ndi.binary_opening(m, iterations=4)  # drop thin dashed lines / cursor streak attached to the silhouette
    lab, n_ = ndi.label(m); m = lab == (1 + int(np.argmax(ndi.sum(m, lab, range(1, n_ + 1)))))
    edge = m & ~ndi.binary_erosion(m)
    by, bx = np.nonzero(edge); B = np.c_[bx, by].astype(float)
    hull = B[ConvexHull(B).vertices]
    a1 = unit(dirs[i]['ax1']); a2 = unit(dirs[i]['ax2'])
    n1 = np.array([-a1[1], a1[0]]); n2 = np.array([-a2[1], a2[0]])  # normals
    sides = {}
    for name, n, d in (('right', n1, a1), ('left', -n1, a1), ('far', n2, a2), ('near', -n2, a2)):
        pb = B @ n; lvl = np.percentile(pb, 99.7)
        sel = pb > lvl - 8
        c, dd = (fit_line(B[sel]) if sel.sum() > 20 else (B[np.argmax(pb)], d))
        for _ in range(3):  # trimmed refit
            nn = np.array([-dd[1], dd[0]]); r = (B[sel] - c) @ nn
            keep = abs(r) < max(2.5, np.percentile(abs(r), 70))
            if keep.sum() > 15: c, dd = fit_line(B[sel][keep])
        if abs(dd @ d) < 0.9: dd = d  # refined side must stay near the dominant direction
        sides[name] = (c, dd)
    side_ang = {k: float(np.degrees(np.arctan2(-v[1][1], v[1][0])) % 180) for k, v in sides.items()}
    # corners in screen terms: top-left (far x left), top-right (far x right), bottom-right (near x right), bottom-left
    C = {}
    for a, b in (('far', 'left'), ('far', 'right'), ('near', 'right'), ('near', 'left')):
        C[a + '_' + b] = inter(*sides[a], *sides[b])
    q = np.array([C['far_left'], C['far_right'], C['near_right'], C['near_left']])
    quads.append(dict(t=float(ts[i]), corners=q.round(1).tolist(), side_angles=side_ang, area_px=float(m.sum())))
    if i % 10 == 0: print(f'{ts[i]:.2f}', q.round(0).tolist(), flush=True)
json.dump(quads, open(os.path.join(ROOT, 'tools', 'quads.json'), 'w'), indent=0)
