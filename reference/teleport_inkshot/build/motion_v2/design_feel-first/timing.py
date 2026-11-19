"""Time response of the look smoothing (feel-first proposal) vs the live spring, at 30 / 60 / 144 fps.
Signals are in look units (fraction of the full bank). Traces: a step (a cursor jump: touch begin, DevBridge, open),
a 0.12 s minimum-jerk mouse flick, a reversal, the clip's own stick-cursor trace, and a jittery hand sweep.
Writes timing.json and timing.png (PIL)."""
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import tilt as T  # noqa: E402

CANDIDATES = {
    'live k42 c12 (no filter)': dict(kind='live', K=42.0, C=12.0),
    'proposed tau .045 w9 (x) / w8 (y)': dict(kind='tilt', Tau=0.045, OmegaX=9.0, OmegaY=8.0),
    'no filter w9': dict(kind='tilt', Tau=0.0, OmegaX=9.0, OmegaY=9.0),
    'softer tau .06 w6.5': dict(kind='tilt', Tau=0.06, OmegaX=6.5, OmegaY=6.5),
    'snappier tau .03 w12': dict(kind='tilt', Tau=0.03, OmegaX=12.0, OmegaY=12.0),
}


def live_step(state, target, dt, K, C):
    """The live MapCamera.stepLook: semi-implicit Euler, 1/240 s sub-steps, dt capped at 0.25."""
    x, v = state
    remaining = min(max(dt, 0), 0.25)
    while remaining > 1e-9:
        h = min(remaining, 1 / 240)
        v += (K * (target - x) - C * v) * h
        x += v * h
        remaining -= h
    return (x, v)


def simulate(cand, trace, fps, seconds, axis=0):
    """trace(t) -> target; returns lists of (t, output)."""
    n = int(round(seconds * fps))
    out = [(-2 / fps, 0.0), (-1 / fps, 0.0), (0.0, 0.0)]  # at rest before the input starts
    if cand['kind'] == 'live':
        st = (0.0, 0.0)
        for i in range(n):
            t = (i + 1) / fps
            st = live_step(st, trace(i / fps), 1 / fps, cand['K'], cand['C'])
            out.append((t, st[0]))
    else:
        cfg = dict(T.TILT, Tau=cand['Tau'], OmegaX=cand['OmegaX'], OmegaY=cand['OmegaY'])
        st = T.new_state()
        for i in range(n):
            t = (i + 1) / fps
            tg = trace(i / fps)
            st = T.step_look(st, (tg, tg) if axis is None else ((tg, 0.0) if axis == 0 else (0.0, tg)), 1 / fps, cfg)
            out.append((t, st['P'][0 if axis in (0, None) else 1]))
    return out


def minjerk(t, t0, t1, a, b):
    if t <= t0:
        return a
    if t >= t1:
        return b
    s = (t - t0) / (t1 - t0)
    return a + (b - a) * (10 * s ** 3 - 15 * s ** 4 + 6 * s ** 5)


def clip_trace():
    rows = json.load(open(os.path.join(os.path.dirname(HERE), 'tools', 'final_rows.json')))
    pts = [(r['t'], r['cur_x']) for r in rows if r['cur_x'] is not None]
    clip_stage_half = 0.55  # the clip stage's half-width as a fraction of its screen half-width

    def f(t):
        if t <= pts[0][0]:
            return 0.0
        for (ta, xa), (tb, xb) in zip(pts, pts[1:]):
            if ta <= t <= tb:
                x = xa + (xb - xa) * (t - ta) / (tb - ta)
                return max(-1.5, min(1.5, x / clip_stage_half)) / 1.5  # fraction of Reach
        return pts[-1][1] / clip_stage_half / 1.5
    return f, pts


def hand_trace():
    """A sweep left -> right -> hold with 125 Hz mouse polling and 1.5 px hand tremor (1080p), in Reach units
    (Reach = 1.5 stage half-widths = 460 px on Tidewater 16:9)."""
    px_per_unit = 460.0

    def f(t):
        base = -1.0 + minjerk(t, 0.1, 0.5, 0.0, 1.0) + minjerk(t, 0.5, 0.9, 0.0, 0.8) - minjerk(t, 1.4, 1.55, 0.0, 0.15)
        tq = math.floor(t * 125) / 125  # 125 Hz polling: the cursor moves in steps
        tremor = 1.5 * (math.sin(2 * math.pi * 9.3 * tq) + 0.6 * math.sin(2 * math.pi * 23.1 * tq + 1.0)) / px_per_unit
        return base + tremor
    return f


def metrics(series, dt_fps):
    ts = [t for t, _ in series]
    xs = [x for _, x in series]
    v = [(xs[i + 1] - xs[i]) / (ts[i + 1] - ts[i]) for i in range(len(xs) - 1)]
    a = [(v[i + 1] - v[i]) / (ts[i + 1] - ts[i]) for i in range(len(v) - 1)]
    j = [(a[i + 1] - a[i]) / (ts[i + 1] - ts[i]) for i in range(len(a) - 1)]
    return dict(peak_v=max(abs(x) for x in v), peak_a=max(abs(x) for x in a), peak_jerk=max(abs(x) for x in j) if j else 0,
                rms_jerk=math.sqrt(sum(x * x for x in j) / max(1, len(j))))


def first_time(series, pred):
    for t, x in series:
        if pred(x):
            return t
    return None


def main():
    res = {}
    step = (lambda t: 1.0)
    flick = (lambda t: minjerk(t, 0.0, 0.12, 0.0, 1.0))
    reversal = (lambda t: minjerk(t, 0.0, 0.15, 0.0, 1.0) - 2 * minjerk(t, 0.3, 0.45, 0.0, 1.0))
    clip, pts = clip_trace()
    hand = hand_trace()
    for name, cand in CANDIDATES.items():
        r = {}
        s60 = simulate(cand, step, 240, 2.0)
        r['step_50'] = first_time(s60, lambda x: x >= 0.5)
        r['step_90'] = first_time(s60, lambda x: x >= 0.9)
        r['step_99'] = first_time(s60, lambda x: x >= 0.99)
        r['at_one_third'] = [x for t, x in s60 if abs(t - 1 / 3) < 1e-6 or t >= 1 / 3][0]
        r['overshoot_step'] = max(0.0, max(x for _, x in s60) - 1.0)
        m = metrics(simulate(cand, step, 240, 1.0), 240)
        r['step_peak_accel'] = m['peak_a']
        r['step_peak_jerk'] = m['peak_jerk']
        # ramp lag: slope 1/s for 2 s
        ramp = simulate(cand, lambda t: t, 240, 2.0)
        r['ramp_lag_s'] = 2.0 - ramp[-1][1]
        fl = simulate(cand, flick, 240, 1.5)
        mf = metrics(fl, 240)
        r['flick_peak_accel'] = mf['peak_a']
        r['flick_peak_jerk'] = mf['peak_jerk']
        r['flick_settle_0.5deg'] = first_time(fl, lambda x: x >= 1 - 0.5 / 14)
        rv = simulate(cand, reversal, 240, 1.5)
        r['reversal_min'] = min(x for _, x in rv)
        r['reversal_max'] = max(x for _, x in rv)
        # integrator frame-rate independence: the same step at 30 vs 144 fps, compared every 1/6 s
        s30 = {round(t, 4): x for t, x in simulate(cand, step, 30, 1.5)}
        s144 = {round(t, 4): x for t, x in simulate(cand, step, 144, 1.5)}
        r['step_fps30_vs_144_maxdiff'] = max(abs(s30[k] - s144[k]) for k in s30 if k in s144 and k > 0)
        # input-sampling difference too: 30 vs 144 on the hand trace at common times
        a30 = simulate(cand, hand, 30, 2.0)
        a144 = simulate(cand, hand, 144, 2.0)
        d144 = {round(t, 4): x for t, x in a144}
        r['fps30_vs_144_maxdiff'] = max(abs(x - d144[round(t, 4)]) for t, x in a30 if round(t, 4) in d144)
        mh = metrics(simulate(cand, hand, 144, 2.0), 144)
        r['hand_rms_jerk'] = mh['rms_jerk']
        r['hand_peak_accel'] = mh['peak_a']
        # the clip: our bank (fraction of max) against the clip cursor in the same units (zero-lag reference)
        cs = simulate(cand, clip, 60, 3.8)
        lag_best, err_best = None, 1e9
        for lag_ms in range(0, 401, 5):
            e = 0.0
            nn = 0
            for t, x in cs:
                if t - lag_ms / 1000 < 0.1:
                    continue
                e += (x - clip(t - lag_ms / 1000)) ** 2
                nn += 1
            e = math.sqrt(e / nn)
            if e < err_best:
                lag_best, err_best = lag_ms, e
        r['clip_lag_ms'] = lag_best
        r['clip_rms_vs_cursor_at0'] = math.sqrt(sum((x - clip(t)) ** 2 for t, x in cs if t > 0.1) / sum(1 for t, _ in cs if t > 0.1))
        res[name] = {k: (round(v, 4) if isinstance(v, float) else v) for k, v in r.items()}
        print(f'{name:36s} ' + ' '.join(f'{k}={res[name][k]}' for k in res[name]))
    # discrete impulse-response sign check of the proposed chain (ĉ is a convex mix of past targets)
    cand = CANDIDATES['proposed tau .045 w9 (x) / w8 (y)']
    imp = simulate(cand, lambda t: 1.0 if t < 1 / 240 else 0.0, 240, 2.0)
    res['impulse_min'] = min(x for _, x in imp)
    print('proposed impulse response min (>= 0 means no overshoot ever):', res['impulse_min'])
    json.dump(res, open(os.path.join(HERE, 'timing.json'), 'w'), indent=1)
    plot(clip, CANDIDATES)


def plot(clip, cands):
    from PIL import Image, ImageDraw
    Wd, Hd = 1400, 900
    img = Image.new('RGB', (Wd, Hd), (250, 250, 248))
    d = ImageDraw.Draw(img)
    panels = [
        ('step (cursor jump)', lambda t: 1.0, 1.2, (0.0, 1.1)),
        ('0.12 s mouse flick, then hold', lambda t: minjerk(t, 0.0, 0.12, 0.0, 1.0), 1.2, (0.0, 1.1)),
        ('clip stick-cursor trace (fraction of max tilt)', clip, 3.8, (-1.0, 1.0)),
    ]
    colours = {'live k42 c12 (no filter)': (200, 60, 60), 'proposed tau .045 w9 (x) / w8 (y)': (30, 110, 200),
               'softer tau .06 w6.5': (150, 150, 150), 'snappier tau .03 w12': (60, 160, 90), 'no filter w9': (220, 160, 40)}
    ph = (Hd - 40) // 3
    for pi, (title, tr, secs, (lo, hi)) in enumerate(panels):
        y0 = 20 + pi * ph
        x0, x1, yt, yb = 60, Wd - 20, y0 + 22, y0 + ph - 20
        d.rectangle([x0, yt, x1, yb], outline=(200, 200, 200))
        d.text((x0, y0 + 4), title, fill=(30, 30, 30))

        def P(t, v):
            return x0 + (x1 - x0) * t / secs, yb - (yb - yt) * (v - lo) / (hi - lo)
        if lo < 0 < hi:
            d.line([P(0, 0), P(secs, 0)], fill=(220, 220, 220))
        pts = [P(i / 240, tr(i / 240)) for i in range(int(secs * 240))]
        d.line(pts, fill=(0, 0, 0), width=1)
        for name, cand in cands.items():
            s = simulate(cand, tr, 60, secs)
            d.line([P(t, x) for t, x in s], fill=colours[name], width=2)
        for k in range(int(secs * 10) + 1):
            if k % 2 == 0:
                d.text((P(k / 10, lo)[0] - 8, yb + 3), f'{k / 10:.1f}', fill=(90, 90, 90))
    ly = Hd - 18
    lx = 60
    d.text((lx, ly), 'black = cursor target', fill=(0, 0, 0))
    lx += 150
    for name, c in colours.items():
        d.text((lx, ly), name, fill=c)
        lx += 7 * len(name) + 20
    img.save(os.path.join(HERE, 'timing.png'))


if __name__ == '__main__':
    main()
