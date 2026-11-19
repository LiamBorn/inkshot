"""Perspective bundle adjustment of the tracked stage points (ref camera fixed), for a given vertical FOV
and initial ground pitch. Saves cameras + points. Usage: clip_ba.py <vfov_deg> <init_pitch_deg> [tag]"""
import sys, os, json, numpy as np
from scipy.optimize import least_squares
from scipy.sparse import lil_matrix
from scipy.spatial.transform import Rotation as Rot
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
vfov = float(sys.argv[1]); th0 = np.radians(float(sys.argv[2])); tag = sys.argv[3] if len(sys.argv) > 3 else ''
d = np.load(os.path.join(ROOT, 'tools', 'tracks.npz'))
P, POS, SC, ts, REF = d['P'], d['POS'], d['SC'], d['ts'], int(d['REF'])
ok = (SC > 0.8).all(0)
Pr = P[ok]; X = POS[:, ok]; F = len(ts); n = ok.sum()
W, Hh = 1470.0, 826.0; cx, cy = W/2, Hh/2
f = (Hh/2)/np.tan(np.radians(vfov)/2)
D = 1000.0
# init points on a ground plane with pitch th0 through the pivot at depth D
z = D/(1 + (Pr[:, 1]-cy)/np.tan(th0)/f)
pts0 = np.c_[(Pr[:, 0]-cx)*z/f, (Pr[:, 1]-cy)*z/f, z]
cams = [t for t in range(F) if t != REF]
def unpack(p):
    cam = p[:6*len(cams)].reshape(-1, 6); pts = p[6*len(cams):].reshape(-1, 3); return cam, pts
def project(cam, pts):
    out = np.zeros((F, n, 2))
    for t in range(F):
        if t == REF:
            Xc = pts
        else:
            c = cam[cams.index(t)]
            Xc = Rot.from_rotvec(c[:3]).apply(pts) + c[3:]
        out[t] = np.c_[f*Xc[:, 0]/Xc[:, 2] + cx, f*Xc[:, 1]/Xc[:, 2] + cy]
    return out
def resid(p):
    cam, pts = unpack(p)
    r = (project(cam, pts) - X).ravel()
    return np.r_[r, 10*(pts[:, 2].mean() - D)/D*100]
# init cams by small affine-like guess: zero rotation, zero translation
p0 = np.r_[np.zeros(6*len(cams)), pts0.ravel()]
m = 2*F*n + 1; npar = len(p0)
S = lil_matrix((m, npar), dtype=int)
for t in range(F):
    for k in range(n):
        rows = [2*(t*n + k), 2*(t*n + k) + 1]
        for r_ in rows:
            S[r_, 6*len(cams) + 3*k: 6*len(cams) + 3*k + 3] = 1
            if t != REF:
                ci = cams.index(t); S[r_, 6*ci: 6*ci + 6] = 1
S[m-1, 6*len(cams) + 2::3] = 1
res = least_squares(resid, p0, jac_sparsity=S, loss='linear', x_scale='jac', max_nfev=300, verbose=0)
print('stage1', res.status, res.nfev, res.cost)
res = least_squares(resid, res.x, jac_sparsity=S, loss='soft_l1', f_scale=1.5, x_scale='jac', max_nfev=300, verbose=0)
print('stage2', res.status, res.nfev, res.message)
cam, pts = unpack(res.x)
rr = (project(cam, pts) - X)
e = np.linalg.norm(rr, axis=2)
print(f'vfov={vfov} init={np.degrees(th0):.0f} cost={res.cost:.1f} med={np.median(e):.3f} p90={np.percentile(e,90):.3f} nfev={res.nfev}')
np.savez(os.path.join(ROOT, 'tools', f'ba_{vfov:g}_{np.degrees(th0):.0f}{tag}.npz'), cam=cam, pts=pts, cams=np.array(cams), f=f, ok=ok, err=e, REF=REF, ts=ts)
