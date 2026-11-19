"""clip-match: time-domain checks of the look filter (pre-smoothing + critically damped spring) against the clip.
python3 -I dyn.py > dyn.txt   (also writes dyn.json for plot.py)"""
import json, math, os, sys
import numpy as np
from scipy.interpolate import CubicSpline
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import camv2 as C  # noqa: E402
M = C.M

ROWS = json.load(open(os.path.join(os.path.dirname(HERE), 'tools', 'final_rows.json')))
R = [r for r in ROWS if r['cur_x'] is not None]
T = np.array([r['t'] for r in R]); X = np.array([r['cur_x'] for r in R]); Y = np.array([r['cur_y'] for r in R])
BANK = np.array([r['bank'] for r in R])
SPX = CubicSpline(T, X); SPY = CubicSpline(T, Y)
T0, T1 = T[0], T[-1]
BANK_GAIN = 17.4


def cur_clip(t):
    t = min(max(t, T0), T1)
    return float(SPX(t)), float(SPY(t))


CANDS = [
    ('LIVE k42 c12 (w6.5 z0.93)', 42.0, 12.0, 0.0),
    ('w12 z1 (k144 c24)', 144.0, 24.0, 0.0),
    ('w14 z1 tau.04 (k196 c28)', 196.0, 28.0, 0.04),
    ('w16 z1 (k256 c32)', 256.0, 32.0, 0.0),
    ('w16 z1 tau.03 (k256 c32) *', 256.0, 32.0, 0.03),
    ('w20 z1 tau.03 (k400 c40)', 400.0, 40.0, 0.03),
    ('w24 z1 tau.04 (k576 c48)', 576.0, 48.0, 0.04),
]


def run_scalar(goal_fn, k, c, tau, fps, t_end, t_start=0.0):
    """Scalar version of stepLook (aim one-pole + spring, 1/240 sub-steps); goal sampled at each frame start."""
    L = dict(SpringK=k, SpringC=c, Smooth=tau)
    st = C.new_state()
    out_t, out_p, out_v = [], [], []
    n = int(round((t_end - t_start) * fps))
    for i in range(n):
        t = t_start + i / fps
        g = goal_fn(t)
        goal = dict(Yaw=0.0, Bank=g, Pitch=0.0, PanX=0.0, PanZ=0.0, Scale=1.0)
        st = C.step_look(st, goal, 1 / fps, L)
        out_t.append(t + 1 / fps); out_p.append(st['P']['Bank']); out_v.append(st['V']['Bank'])
    return np.array(out_t), np.array(out_p), np.array(out_v)


def best_delay(t, a, ref_fn):
    best = (1e9, 0.0)
    for d in np.arange(-0.05, 0.40, 0.005):
        e = a - np.array([ref_fn(tt - d) for tt in t])
        r = float(np.sqrt(np.mean(e[t > 0.4] ** 2)))
        best = min(best, (r, float(d)))
    return best


def step_metrics(k, c, tau, amp, fps=60):
    t, p, v = run_scalar(lambda tt: amp, k, c, tau, fps, 1.5)
    def first(frac):
        idx = np.argmax(p >= frac * amp)
        return float(t[idx]) if p[idx] >= frac * amp else float('nan')
    acc = np.diff(np.r_[0.0, v]) * fps
    return dict(t10=first(0.1), t50=first(0.5), t90=first(0.9), t99=first(0.99), overshoot=float(p.max() / amp - 1),
                vpeak=float(np.degrees(np.abs(v).max())), apeak=float(np.degrees(np.abs(acc).max())),
                a_first=float(np.degrees(abs(acc[0]))))


if __name__ == '__main__':
    out = dict(clip=dict(t=T.tolist(), x=X.tolist(), bank=BANK.tolist()), cands={})
    ideal = lambda tt: math.radians(BANK_GAIN * C.curve(cur_clip(tt)[0], 0.7))  # noqa: E731
    clip_speed = np.abs(np.gradient(np.array([math.degrees(ideal(tt)) for tt in np.arange(T0, T1, 1/240)]), 1/240))
    print(f'clip trace {T0:.2f}..{T1:.2f} s: peak cursor speed {np.abs(SPX(np.arange(T0, T1, 0.004), 1)).max():.2f} '
          f'half-widths/s; ideal bank (17.4 s(x)) peak speed {clip_speed.max():.1f} deg/s')
    # measured bank vs the ideal (noise floor)
    e = BANK - np.array([math.degrees(ideal(tt)) for tt in T])
    print(f'noise floor: measured lattice bank vs 17.4*s(x) with zero lag: RMS {np.sqrt(np.mean(e ** 2)):.2f} deg')
    print()
    print('== clip cursor trace through each filter (60 fps): error vs the zero-lag ideal and vs the measured bank')
    print(f'{"candidate":32s} {"rms_ideal":>9s} {"max_ideal":>9s} {"rms_meas":>9s} {"delay_s":>7s} | step 0->0.8 (13.6 deg): '
          't50 t90 t99 overshoot vpeak(deg/s) apeak(deg/s2) a_at_frame1 | fps30/60/144 max diff (deg)')
    for name, k, c, tau in CANDS:
        t, p, _ = run_scalar(ideal, k, c, tau, 60, T1 + 0.3, T0)
        pd = np.degrees(p)
        ideal_d = np.array([math.degrees(ideal(tt)) for tt in t])
        msk = t <= T1
        rms_i = float(np.sqrt(np.mean((pd - ideal_d)[msk] ** 2))); max_i = float(np.abs(pd - ideal_d)[msk].max())
        meas = np.interp(t[msk], T, BANK)
        rms_m = float(np.sqrt(np.mean((pd[msk] - meas) ** 2)))
        rd = best_delay(t[msk], pd[msk], lambda tt: math.degrees(ideal(tt)))
        sm = step_metrics(k, c, tau, math.radians(BANK_GAIN * C.curve(0.8, 0.7)))
        # frame-rate agreement on the clip trace
        series = {}
        for fps in (30, 60, 144):
            tt, pp, _ = run_scalar(ideal, k, c, tau, fps, T1, T0)
            series[fps] = (tt, np.degrees(pp))
        grid = np.arange(T0 + 0.1, T1 - 0.05, 1 / 30)
        diffs = [np.abs(np.interp(grid, *series[a]) - np.interp(grid, *series[60])).max() for a in (30, 144)]
        print(f'{name:32s} {rms_i:9.2f} {max_i:9.2f} {rms_m:9.2f} {rd[1]:7.3f} | {sm["t50"]:.3f} {sm["t90"]:.3f} '
              f'{sm["t99"]:.3f} {sm["overshoot"]*100:5.2f}% {sm["vpeak"]:6.1f} {sm["apeak"]:7.0f} {sm["a_first"]:7.0f} | '
              f'{diffs[0]:.3f} / {diffs[1]:.3f}')
        out['cands'][name] = dict(t=t.tolist(), bank=pd.tolist(), k=k, c=c, tau=tau, rms_ideal=rms_i, step=sm)
    json.dump(out, open(os.path.join(HERE, 'dyn.json'), 'w'))
