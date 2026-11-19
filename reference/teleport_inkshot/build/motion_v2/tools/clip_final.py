"""Assemble the per-frame table + final regressions (bank/pitch/yaw/pan/zoom vs cursor) -> final.json"""
import sys, os, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
d = np.load(os.path.join(ROOT, 'tools', 'tracks.npz')); P, POS, SC, ts = d['P'], d['POS'], d['SC'], d['ts']
ok = (SC > 0.8).all(0); Pr = P[ok]; X = POS[:, ok]; F = len(ts)
S = json.load(open(os.path.join(ROOT, 'tools', 'series.json')))['rows']
LAT = {round(r['t'], 3): r for r in json.load(open(os.path.join(ROOT, 'tools', 'lattice_series.json')))}
PC = json.load(open(os.path.join(ROOT, 'tools', 'persp_check.json')))
NM = {round(r[0], 3): r for r in PC['near_mid(y=920)']}
W, H = 1470.0, 826.0
# --- constructed stage rectangle: ground-axis rectangle through the outer rim's bottom-left and top-right corners
BL0, TR0 = np.array([366.0, 690.0]), np.array([1104.0, 140.0])
def local_track(p0, t, rad=45):
    dd = np.linalg.norm(Pr - p0, axis=1); idx = np.argsort(dd)[:6]
    A = np.c_[Pr[idx], np.ones(len(idx))]; sol, *_ = np.linalg.lstsq(A, X[t, idx], rcond=None)
    return np.r_[p0, 1] @ sol, dd[idx].max()
rows = []
for t in range(F):
    tt = round(float(ts[t]), 3); s = S[t]; la = LAT.get(tt)
    BL, r1 = local_track(BL0, t); TR, r2 = local_track(TR0, t)
    v1 = np.array(la['v1']); v2 = np.array(la['v2'])          # y-up, full-res px: axis1 (long), axis2 (short)
    u1 = np.array([v1[0], -v1[1]]); u2 = np.array([v2[0], -v2[1]])  # -> y-down
    ab = np.linalg.solve(np.c_[u1, u2], TR - BL)
    TL = BL + ab[0]*u1; BR = BL + ab[1]*u2
    q = np.array([TL, TR, BR, BL])
    nm = NM.get(tt)
    bank2 = np.nan if nm is None else nm[4]
    rows.append(dict(t=tt, cur_px=s['cur_px'], cur_py=s['cur_py'], cur_x=s['cur_x'], cur_y=s['cur_y'], cur_detected=s['cur_detected'],
        quad=q.round(1).tolist(), long_axis_deg=float(np.degrees(np.arctan2(v1[1], v1[0]))), short_axis_deg=float(np.degrees(np.arctan2(v2[1], v2[0])) % 180),
        long_len=float(np.linalg.norm(TL - BL)), short_len=float(np.linalg.norm(BR - BL)),
        cen_x=s['cen_x'], cen_y=s['cen_y'], dcen_x=s['dcen_x'], dcen_y=s['dcen_y'], k=s['L10'],
        bank=la['bank']['bank'], bank_nearmid=bank2, pitch=la['bank']['theta'], psi=la['bank']['psi'], scale=la['bank']['s']))
json.dump(rows, open(os.path.join(ROOT, 'tools', 'final_rows.json'), 'w'), indent=0)
R = [r for r in rows if r['cur_x'] is not None]
x = np.array([r['cur_x'] for r in R]); y = np.array([r['cur_y'] for r in R]); tt = np.array([r['t'] for r in R])
bank = np.array([r['bank'] for r in R]); bank2 = np.array([r['bank_nearmid'] for r in R]); bavg = np.nanmean(np.c_[bank, bank2], 1)
pitch = np.array([r['pitch'] for r in R]); psi = np.array([r['psi'] for r in R]); sc = np.array([r['scale'] for r in R])
dcx = np.array([r['dcen_x'] for r in R]); dcy = np.array([r['dcen_y'] for r in R])
def fit(Y, cols, names):
    A = np.column_stack(cols + [np.ones(len(Y))]); sol, *_ = np.linalg.lstsq(A, Y, rcond=None); r = A @ sol - Y
    se = np.sqrt(np.diag(np.linalg.inv(A.T @ A))*(r**2).sum()/(len(Y) - A.shape[1]))
    return {n: (float(a), float(e)) for n, a, e in zip(names + ['c'], sol, se)}, float(np.sqrt((r**2).mean()))
out = {}
for nm, Y in (('bank_bigblock', bank), ('bank_avg2patches', bavg)):
    out[nm] = dict(lin=fit(Y, [x], ['x']), cubic=fit(Y, [x, x**3], ['x', 'x3']), split=fit(Y, [np.maximum(x, 0), np.minimum(x, 0)], ['xpos', 'xneg']), with_y=fit(Y, [x, y], ['x', 'y']))
    best = None
    for dl in np.arange(-0.10, 0.2001, 0.005):
        xs = np.interp(tt - dl, tt, x); A = np.c_[xs, np.ones(len(xs))]; sol, *_ = np.linalg.lstsq(A, Y, rcond=None); rms = np.sqrt(((A @ sol - Y)**2).mean())
        if best is None or rms < best[0]: best = (float(rms), float(dl), float(sol[0]))
    out[nm]['delay'] = dict(rms=best[0], delay_s=best[1], slope=best[2])
out['pitch'] = dict(xy=fit(pitch, [x, y, abs(x)], ['x', 'y', 'absx']), mean=float(pitch.mean()), sd=float(pitch.std()))
out['psi_yaw_about_vertical'] = dict(x=fit(psi, [x, y], ['x', 'y']), mean=float(psi.mean()), sd=float(psi.std()))
out['scale_zoom'] = dict(fit=fit(sc, [x, abs(x)], ['x', 'absx']), mean=float(sc.mean()), sd=float(sc.std()))
out['pan_x'] = dict(lin=fit(dcx, [x], ['x']), cubic=fit(dcx, [x, x**3], ['x', 'x3']))
out['pan_y'] = fit(dcy, [x, y], ['x', 'y'])
sy = np.array([s['L11'] for s in S if s['cur_x'] is not None])
out['ground_vertical_scale_sy'] = fit(sy, [x, y, abs(x)], ['x', 'y', 'absx'])
out['cursor'] = dict(x_range=[float(x.min()), float(x.max())], y_range=[float(y.min()), float(y.max())], max_speed=float(np.abs(np.diff(x)/0.05).max()))
json.dump(out, open(os.path.join(ROOT, 'tools', 'final_fits.json'), 'w'), indent=1)
for k, v in out.items(): print(k, json.dumps(v, default=lambda o: round(o, 4))[:600])
