"""Fit cursor x(t) -> stage bank shear k(t) (and pan dcx) with delay / first-order / spring models."""
import sys, os, json, numpy as np
from scipy.optimize import least_squares
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
S = json.load(open(os.path.join(ROOT, 'tools', 'series.json')))['rows']
t = np.array([r['t'] for r in S]); x = np.array([np.nan if r['cur_x'] is None else r['cur_x'] for r in S])
y = np.array([np.nan if r['cur_y'] is None else r['cur_y'] for r in S])
sig = {'k': np.array([r['L10'] for r in S]), 'pan': np.array([r['dcen_x'] for r in S]), 'ax2': np.array([r['ax2'] for r in S])}
m = ~np.isnan(x); tt = t[m]; xx = x[m]
dt = 1/240.0
tf = np.arange(tt[0], tt[-1] + 1e-9, dt)
xf = np.interp(tf, tt, xx)
def sample(sim):
    return np.interp(tt, tf, sim)
def sim_delay(g, d, c):
    return g*np.interp(tf - d, tf, xf) + c
def sim_first(g, tau, c, k0):
    k = np.empty_like(tf); k[0] = k0
    a = dt/max(tau, 1e-4)
    for i in range(1, len(tf)):
        k[i] = k[i-1] + min(a, 1.0)*(g*xf[i] + c - k[i-1])
    return k
def sim_spring(g, w, z, c, k0, v0=0.0):
    k = np.empty_like(tf); k[0] = k0; v = v0
    for i in range(1, len(tf)):
        acc = w*w*(g*xf[i] + c - k[i-1]) - 2*z*w*v
        v += acc*dt; k[i] = k[i-1] + v*dt
    return k
out = {}
for name, s in sig.items():
    obs = s[m]
    res = {}
    # delay grid
    best = None
    for d in np.arange(-0.10, 0.301, 0.005):
        A = np.c_[np.interp(tt - d, tt, xx), np.ones(len(tt))]
        sol, *_ = np.linalg.lstsq(A, obs, rcond=None)
        r = A @ sol - obs; rms = np.sqrt((r**2).mean())
        if best is None or rms < best[0]: best = (rms, d, sol)
    res['delay'] = dict(rms=best[0], d=best[1], g=best[2][0], c=best[2][1])
    f1 = least_squares(lambda p: sample(sim_first(p[0], p[1], p[2], obs[0])) - obs, [best[2][0], 0.05, 0.0], bounds=([-10, 0.001, -1], [10, 2, 1]))
    res['first'] = dict(rms=np.sqrt((f1.fun**2).mean()), g=f1.x[0], tau=f1.x[1], c=f1.x[2])
    f2 = least_squares(lambda p: sample(sim_spring(p[0], p[1], p[2], p[3], obs[0])) - obs, [best[2][0], 20.0, 1.0, 0.0], bounds=([-10, 1, 0.1, -1], [10, 200, 5, 1]))
    g, w, z, c = f2.x
    # step response 63% time and overshoot
    tf_step = np.arange(0, 3, dt); kk = 0.0; v = 0.0; ks = []
    for _ in tf_step:
        acc = w*w*(1 - kk) - 2*z*w*v; v += acc*dt; kk += v*dt; ks.append(kk)
    ks = np.array(ks); t63 = tf_step[np.argmax(ks >= 0.632)]; ov = ks.max() - 1
    res['spring'] = dict(rms=np.sqrt((f2.fun**2).mean()), g=g, omega=w, zeta=z, c=c, t63=t63, overshoot=ov, K=w*w, C=2*z*w)
    # cross-correlation lag (finite differences to whiten)
    dx = np.diff(xx); ds = np.diff(obs)
    lags = np.arange(-6, 7); cc = [np.corrcoef(dx[max(0, -L):len(dx)-max(0, L)], ds[max(0, L):len(ds)-max(0, -L)])[0, 1] for L in lags]
    res['xcorr_diff'] = dict(lags_s=(lags*0.05).tolist(), cc=[round(c_, 3) for c_ in cc])
    out[name] = res
    print(name)
    for k_, v_ in res.items(): print('  ', k_, {a: (round(b, 4) if isinstance(b, float) else b) for a, b in v_.items()})
json.dump(out, open(os.path.join(ROOT, 'tools', 'lagfit.json'), 'w'), indent=1, default=float)
