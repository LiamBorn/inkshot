"""Perspective check: lattice scale on three dotted tops at different screen heights (far/top vs near/bottom)."""
import sys, os, json, glob, numpy as np
from scipy.optimize import least_squares
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
import clip_lattice2 as CL
S = CL.S
patches = {'far_top(y=238)': (np.array([1950.0, 238.0])/2, 34), 'bigblock(y=728)': (np.array([1765.0, 728.0])/2, 64), 'near_mid(y=920)': (np.array([1185.0, 925.0])/2, 52)}
fs = sorted(glob.glob(os.path.join(ROOT, 'clip_full', '*.jpg')))
out = {k: [] for k in patches}
for f in fs:
    t = round(float(f.split('_')[-1][:-4]), 3)
    if t < 0.04 or t not in S: continue
    g = load_gray(f)
    for name, (p, half) in patches.items():
        c = CL.centre(t, p)*2
        try:
            v1, v2 = CL.lattice(g, c, half)
        except Exception as e:
            continue
        M = np.c_[v1, v2]
        fb = least_squares(lambda q: (CL.M_bank(q) - M).ravel(), [22.6, 1.16, 1.27, 0.0])
        out[name].append((t, fb.x[0], np.degrees(fb.x[1]), np.degrees(fb.x[2]), np.degrees(fb.x[3]), c[1]))
for name, v in out.items():
    a = np.array(v)
    print(f'{name:18s} n={len(a)} s={np.median(a[:,1]):.3f} (IQR {np.percentile(a[:,1],25):.3f}-{np.percentile(a[:,1],75):.3f})  theta={np.median(a[:,2]):.2f}  psi={np.median(a[:,3]):.2f}  screen_y~{np.median(a[:,5]):.0f}')
json.dump({k: v for k, v in out.items()}, open(os.path.join(ROOT, 'tools', 'persp_check.json'), 'w'))
# bank agreement between patches
A = {k: {round(r[0], 3): r[4] for r in v} for k, v in out.items()}
ks = list(A)
for i in range(len(ks)):
    for j in range(i+1, len(ks)):
        com = sorted(set(A[ks[i]]) & set(A[ks[j]]))
        a = np.array([A[ks[i]][t] for t in com]); b = np.array([A[ks[j]][t] for t in com])
        print(f'bank {ks[i]} vs {ks[j]}: slope={np.polyfit(a, b, 1)[0]:.3f} corr={np.corrcoef(a, b)[0,1]:.3f} mean diff={np.mean(b-a):+.2f}')
