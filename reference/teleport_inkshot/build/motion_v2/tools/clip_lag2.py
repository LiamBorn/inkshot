"""Two-part response: k = g*((1-a)*x + a*lowpass(x,tau2)) + c ; also pure first-order on k and dcx; report fits."""
import sys, os, json, numpy as np
from scipy.optimize import least_squares
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
S = json.load(open(os.path.join(ROOT, 'tools', 'series.json')))['rows']
R = [r for r in S if r['cur_x'] is not None]
t = np.array([r['t'] for r in R]); x = np.array([r['cur_x'] for r in R])
dt = 1/240; tf = np.arange(t[0], t[-1] + 1e-9, dt); xf = np.interp(tf, t, x)
def lp(tau, x0):
    o = np.empty_like(xf); o[0] = x0; a = min(dt/max(tau, 1e-4), 1)
    for i in range(1, len(xf)): o[i] = o[i-1] + a*(xf[i] - o[i-1])
    return np.interp(t, tf, o)
out = {}
for name in ('L10', 'dcen_x', 'L00'):
    obs = np.array([r[name] for r in R])
    def model(p):
        g, a, tau, c, x0 = p
        return g*((1-a)*x + a*lp(tau, x0)) + c
    best = None
    for tau0 in (0.1, 0.3, 0.6):
        for a0 in (0.1, 0.3):
            f = least_squares(lambda p: model(p) - obs, [0.13 if name == 'L10' else (-0.05 if name == 'dcen_x' else 0.03), a0, tau0, 0, 0], bounds=([-1, 0, 0.01, -1, -1], [1, 1, 3, 1, 1]))
            if best is None or f.cost < best.cost: best = f
    g, a, tau, c, x0 = best.x
    rms = np.sqrt((best.fun**2).mean())
    # step response 63%
    ts_ = np.arange(0, 3, dt); step = (1-a) + a*(1-np.exp(-ts_/tau)); t63 = ts_[np.argmax(step >= 0.632)]
    print(f'{name}: g={g:+.4f} a(slow share)={a:.3f} tau2={tau:.3f}s c={c:+.4f} rms={rms:.4f} t63={t63:.3f}s  (instant-only rms see clip_lag)')
    r = best.fun
    for i in range(len(t)):
        if t[i] >= 3.5 or 2.65 <= t[i] <= 2.9: print(f'    t={t[i]:.2f} res={r[i]:+.4f}')
    out[name] = dict(g=g, slow_share=a, tau2=tau, c=c, rms=rms, t63=t63)
json.dump(out, open(os.path.join(ROOT, 'tools', 'lagfit2.json'), 'w'), indent=1)
