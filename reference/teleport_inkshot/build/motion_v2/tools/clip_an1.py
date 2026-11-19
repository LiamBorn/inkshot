import sys, os, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
d = np.load(os.path.join(ROOT, 'tools', 'tracks.npz'))
P, POS, SC, ts = d['P'], d['POS'], d['SC'], d['ts']
F, N = SC.shape
ok = (SC[1:] > 0.8).all(0)
print('points good in frames 1..', ok.sum(), 'of', N, '; incl frame0:', ((SC > 0.8).all(0)).sum())
X = POS[:, ok]  # F, n, 2
# per frame affine fit
for t in range(F):
    A = np.c_[P[ok], np.ones(ok.sum())]
    sol, *_ = np.linalg.lstsq(A, X[t], rcond=None)
    r = np.linalg.norm(A @ sol - X[t], axis=1)
    L = sol[:2].T  # 2x2: x' = L p + b
    # decompose: rotation angle (polar), scales
    U, S, Vt = np.linalg.svd(L)
    Rm = U @ Vt; rot = np.degrees(np.arctan2(Rm[1, 0], Rm[0, 0]))
    if t % 5 == 0 or t < 3:
        print(f't={ts[t]:.2f} rot={-rot:+.2f}deg(ccw,yup) sv={S[0]:.4f},{S[1]:.4f} det={np.linalg.det(L):.4f} res med={np.median(r):.2f} p90={np.percentile(r,90):.2f}  L={L.ravel().round(4)} b={sol[2].round(1)}')
# rank check
Xc = X[1:] - X[1:].mean(1, keepdims=True)
W = np.concatenate([Xc[..., 0], Xc[..., 1]], 0)
s = np.linalg.svd(W, compute_uv=False)
print('singular values', (s[:8]/s[0]).round(5))
