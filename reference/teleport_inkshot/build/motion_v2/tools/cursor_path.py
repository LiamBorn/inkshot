"""Greedy cursor tracker over ring-NCC candidates: constant-velocity prediction, pick the best
score - 0.004*distance within reach; gaps interpolated (flagged)."""
import sys, json, numpy as np
sys.path.insert(0, sys.argv[1]); from common import *
d = json.load(open(os.path.join(ROOT, 'tools', 'cursor_cands.json')))
ts = np.array(d['ts']); C = d['cands']; F = len(ts)
# drop static candidates (stage/UI features that never move): same spot (+-3 px) in > 6 frames
allc = [(i, x, y) for i in range(F) for x, y, v in C[i]]
def static(x, y):
    return sum(1 for j, a, b in allc if abs(a-x) <= 3 and abs(b-y) <= 3) > 6
C = [[(x, y, v) for x, y, v in C[i] if not static(x, y)] for i in range(F)]
xs = np.full(F, np.nan); ys = np.full(F, np.nan); sc = np.zeros(F)
xs[1], ys[1], sc[1] = 762, 412, 0.93   # t=0.05: cursor appears at screen centre (seen in the sheet)
last = 1; vel = np.zeros(2)
for i in range(2, F):
    gap = i - last
    pred = np.array([xs[last], ys[last]]) + vel*gap
    best = None
    for x, y, v in C[i]:
        if not (0.5 <= v <= 1.0): continue
        dist = np.hypot(x-pred[0], y-pred[1])
        if dist > 60*gap: continue
        val = v - 0.004*dist
        if best is None or val > best[0]: best = (val, x, y, v)
    if best:
        xs[i], ys[i], sc[i] = best[1], best[2], best[3]
        vel = (np.array([xs[i], ys[i]]) - np.array([xs[last], ys[last]]))/gap
        last = i
det = ~np.isnan(xs); idx = np.arange(F)
xi = xs.copy(); yi = ys.copy()
xi[1:] = np.interp(idx[1:], idx[det], xs[det]); yi[1:] = np.interp(idx[1:], idx[det], ys[det])
for i in range(F):
    print(f'{ts[i]:.2f} det={det[i]!s:5} x={xi[i]:7.1f} y={yi[i]:6.1f} s={sc[i]:.2f}')
json.dump({'ts': ts.tolist(), 'x': [None if np.isnan(v) else v for v in xi], 'y': [None if np.isnan(v) else v for v in yi], 'detected': det.tolist(), 'score': sc.tolist()}, open(os.path.join(ROOT, 'tools', 'cursor_path.json'), 'w'))
