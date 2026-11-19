"""Per-frame robust affine of the stage (all good tracks, Huber IRLS) relative to the ref frame, decomposed;
centroid; cursor; saves series.json"""
import sys, os, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
d = np.load(os.path.join(ROOT, 'tools', 'tracks.npz'))
P, POS, SC, ts, REF = d['P'], d['POS'], d['SC'], d['ts'], int(d['REF'])
ok = (SC > 0.8).all(0); Pr = P[ok]; X = POS[:, ok]; F = len(ts)
cur = json.load(open(os.path.join(ROOT, 'tools', 'cursor_path.json')))
dirs = json.load(open(os.path.join(ROOT, 'tools', 'dirs.json')))
W, H = 1470.0, 826.0
c0 = Pr.mean(0)  # stage feature centroid in ref
def irls(a, b, it=10, c=1.5):
    A = np.c_[a, np.ones(len(a))]; w = np.ones(len(a))
    for _ in range(it):
        sol, *_ = np.linalg.lstsq(A*w[:, None], b*w[:, None], rcond=None)
        r = np.linalg.norm(A @ sol - b, axis=1)
        w = np.sqrt(np.where(r < c, 1.0, c/np.maximum(r, 1e-9)))
    return sol, r
rows = []
for t in range(F):
    sol, r = irls(Pr, X[t])
    L = sol[:2].T; b = sol[2]
    cen = L @ c0 + b  # where the ref centroid went
    U, S, Vt = np.linalg.svd(L); Rm = U @ Vt
    rot_yup = -np.degrees(np.arctan2(Rm[1, 0], Rm[0, 0]))
    cx = cur['x'][t]; cy = cur['y'][t]
    rows.append(dict(t=float(ts[t]),
        cur_x=None if cx is None else (cx - W/2)/(W/2), cur_y=None if cy is None else (cy - H/2)/(H/2),
        cur_px=cx, cur_py=cy, cur_detected=bool(cur['detected'][t]),
        L00=L[0, 0], L01=L[0, 1], L10=L[1, 0], L11=L[1, 1], bx=b[0], by=b[1],
        cen_x=cen[0], cen_y=cen[1], dcen_x=(cen[0]-c0[0])/W, dcen_y=(cen[1]-c0[1])/W,
        rot_yup=rot_yup, area=float(np.linalg.det(L)), res_med=float(np.median(r)),
        ax1=dirs[t]['ax1'], ax2=dirs[t]['ax2']))
json.dump(dict(c0=c0.tolist(), rows=rows), open(os.path.join(ROOT, 'tools', 'series.json'), 'w'), indent=0)
print('ref centroid', c0.round(1))
for r in rows:
    print(f"{r['t']:.2f} cx={r['cur_x'] if r['cur_x'] is None else round(r['cur_x'],3)!s:>6} cy={r['cur_y'] if r['cur_y'] is None else round(r['cur_y'],3)!s:>6}  k={r['L10']:+.4f} L01={r['L01']:+.4f} sx={r['L00']:.4f} sy={r['L11']:.4f} dcx={r['dcen_x']*100:+.2f}% dcy={r['dcen_y']*100:+.2f}%W ax2={r['ax2']:.2f} res={r['res_med']:.2f}")
