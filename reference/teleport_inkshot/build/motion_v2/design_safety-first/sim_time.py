"""Time-domain checks of the safety-first Look v2 vs v1 (live 2026-10-16): frame-rate independence, lag, overshoot,
rotation speed / acceleration, tremor jitter, the clip's own cursor trace, hover landing and sweeps.
Run: python3 -I sim_time.py   (writes plots next to this file)"""
import json, math, os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import geom as G  # noqa: E402
from plot import Chart  # noqa: E402
M = G.M

STEP = 1 / 240
MAXDT = 0.25

# ---- the proposal's time constants ---------------------------------------------------------------------------------
OMEGA = {'Mouse': 10.0, 'Gamepad': 18.0, 'Touch': 10.0}  # rad/s, critically damped (k = w^2, c = 2w)
OMEGA_HOVER = 3.5                                        # (rejected variant) slower while hovered
HOLD_SPEED = 0.6   # look units (half-screens) / s: a hover only holds the look once the cursor is slower than this
OMEGA_HOLD = 18.0  # the brake while held: stops at p + v / 18 without overshoot
SPEED_TAU = 0.05   # s, the cursor-speed estimate's smoothing


def holdPoint(filt, w):
    """Where the look stops if it brakes now without overshoot: p + v / w (critically damped, monotone)."""
    return (max(-1.0, min(1.0, filt.p[0] + filt.v[0] / w)), max(-1.0, min(1.0, filt.p[1] + filt.v[1] / w)))


class Smooth2:
    """Critically damped 2-D spring on the look target (fixed 1/240 s sub-steps; dt capped at 0.25 s)."""

    def __init__(self):
        self.p = [0.0, 0.0]; self.v = [0.0, 0.0]

    def step(self, goal, dt, omega):
        rem = max(0.0, min(dt if dt == dt else 0.0, MAXDT))
        k, c = omega * omega, 2 * omega
        while rem > 1e-7:
            h = min(rem, STEP)
            for i in (0, 1):
                self.v[i] += (k * (goal[i] - self.p[i]) - c * self.v[i]) * h
                self.p[i] += self.v[i] * h
            rem -= h
        # a filtered cursor never leaves the unit square (it cannot overshoot from rest, this is a guard)
        self.p = [max(-1.0, min(1.0, self.p[0])), max(-1.0, min(1.0, self.p[1]))]
        return tuple(self.p)


class SpringV1:
    """v1: independent k 42 / c 12 springs on Yaw, Pitch, Pan.X, Pan.Z, Scale (here: on the goal channels)."""

    def __init__(self, n):
        self.p = [0.0] * n; self.v = [0.0] * n

    def step(self, goal, dt):
        rem = max(0.0, min(dt, MAXDT))
        while rem > 1e-7:
            h = min(rem, STEP)
            for i in range(len(goal)):
                self.v[i] += (42 * (goal[i] - self.p[i]) - 12 * self.v[i]) * h
                self.p[i] += self.v[i] * h
            rem -= h
        return list(self.p)


def minjerk(t, t0, t1, a, b):
    if t <= t0:
        return a
    if t >= t1:
        return b
    s = (t - t0) / (t1 - t0)
    s = s * s * s * (10 - 15 * s + 6 * s * s)
    return a + (b - a) * s


def mouse_trace(t):
    """A mouse session: a slow move, a hold, a fast flick across, a hold, a diagonal, hand tremor (8.5 Hz, 2 px)."""
    moves = [(0.10, 0.40, (0.0, 0.0), (0.3, -0.1)), (0.80, 0.95, (0.3, -0.1), (-0.9, 0.0)),
             (1.60, 1.95, (-0.9, 0.0), (0.2, 0.6)), (2.50, 2.62, (0.2, 0.6), (0.95, -0.9))]
    x, y = 0.0, 0.0
    for t0, t1, a, b in moves:
        if t >= t0:
            x, y = minjerk(t, t0, t1, a[0], b[0]), minjerk(t, t0, t1, a[1], b[1])
    trem = 2 / 960 * math.sin(2 * math.pi * 8.5 * t), 2 / 540 * math.sin(2 * math.pi * 7.3 * t + 1)
    return max(-1, min(1, x + trem[0])), max(-1, min(1, y + trem[1]))


def clip_trace():
    rows = json.load(open(os.path.join(os.path.dirname(HERE), 'tools', 'final_rows.json')))
    pts = [(r['t'], r['cur_x'], r['cur_y'], r['bank']) for r in rows if r['cur_x'] is not None]
    def at(t):
        if t <= pts[0][0]:
            return pts[0][1], pts[0][2]
        for a, b in zip(pts, pts[1:]):
            if a[0] <= t <= b[0]:
                s = (t - a[0]) / (b[0] - a[0])
                return a[1] + (b[1] - a[1]) * s, a[2] + (b[2] - a[2]) * s
        return pts[-1][1], pts[-1][2]
    return at, pts


P = dict(G.PROPOSAL, AnchorX=0.0, AnchorY=0.0)


def bank_deg(c):
    return math.degrees(G.look_angles(P, c[0], c[1], 1.0)[0])


def pitch_deg(c):
    return math.degrees(G.look_angles(P, c[0], c[1], 1.0)[2])


def run(trace, fps, T, omega, hover=None):
    f = Smooth2(); out = []
    n = int(round(T * fps))
    for i in range(1, n + 1):
        t = i / fps
        w = omega
        if hover is not None and hover(t):
            w = OMEGA_HOVER
        c = f.step(trace(t), 1 / fps, w)
        out.append((t, c))
    return out


def run_v1(trace, fps, T):
    s = SpringV1(2); out = []
    for i in range(1, int(round(T * fps)) + 1):
        t = i / fps
        c = trace(t)
        g = [-11 * c[0], 5 * c[1]]  # v1 yaw / pitch goals in degrees (linear in the cursor)
        out.append((t, s.step(g, 1 / fps)))
    return out


def deriv(series):
    d = []
    for (t0, a), (t1, b) in zip(series, series[1:]):
        d.append(((t0 + t1) / 2, (b - a) / (t1 - t0)))
    return d


def report_frame_rates():
    print('== frame-rate independence, constant goal (0 -> (1, 0.5)): 30 / 144 fps vs 240 fps after 1/3 s and 1 s')
    for w in (10.0, 18.0):
        res = {}
        for fps in (30, 144, 240):
            fl = Smooth2(); out = {}
            for i in range(1, fps + 1):
                c = fl.step((1, 0.5), 1 / fps, w)
                if i == fps // 3 or i == fps:
                    out[i / fps] = bank_deg(c)
            res[fps] = out
        print(f'  w {w}: ' + ', '.join(f'{fps} fps {list(v.values())[0]:.5f} / {list(v.values())[1]:.5f} deg' for fps, v in res.items()))
    print('== input sampling only (a moving cursor sampled once per frame), mouse trace, bank: 30 / 60 / 144 fps vs 240 fps')
    for dev, w in OMEGA.items():
        ref = {round(t, 4): bank_deg(c) for t, c in run(mouse_trace, 240, 3.2, w)}
        for fps in (30, 60, 144):
            err = 0.0
            for t, c in run(mouse_trace, fps, 3.2, w):
                k = round(t, 4)
                if k in ref:
                    err = max(err, abs(bank_deg(c) - ref[k]))
            print(f'  {dev:8s} w {w:4.1f}: {fps:3d} fps max |bank - bank@240| = {err:.4f} deg')
    # a 5 s hitch
    f = Smooth2(); f.step((1, 1), 5.0, OMEGA['Mouse'])
    print(f'  a 5 s hitch: filtered cursor {f.p[0]:.3f}, {f.p[1]:.3f} (goal 1, 1; never past it)')


def report_steps():
    print('== step response of the filtered cursor (0 -> 1): time to 50 / 90 / 99 %, overshoot, peak bank rate for a full step')
    for name, w in [('Mouse/Touch w10', 10.0), ('Gamepad w18', 18.0), ('hover w3.5', 3.5)]:
        f = Smooth2(); t = 0.0; marks = {}; peak = 0.0; prev = 0.0; mx = 0.0
        while t < 3:
            c = f.step((1, 0), 1 / 240, w); t += 1 / 240
            for q in (0.5, 0.9, 0.99):
                if q not in marks and c[0] >= q:
                    marks[q] = t
            b = bank_deg(c); peak = max(peak, (b - prev) * 240); prev = b; mx = max(mx, c[0])
        print(f'  {name:16s}: 50% {marks[0.5]:.3f} s, 90% {marks[0.9]:.3f} s, 99% {marks[0.99]:.3f} s, overshoot {max(0, mx - 1):.4f}, '
              f'peak bank rate {peak:5.1f} deg/s (0 -> x=1)')
    s = SpringV1(1); t = 0.0; marks = {}; mx = 0
    while t < 3:
        v = s.step([1.0], 1 / 240)[0]; t += 1 / 240; mx = max(mx, v)
        for q in (0.5, 0.9, 0.99):
            if q not in marks and v >= q:
                marks[q] = t
    print(f'  v1 k42 c12      : 50% {marks[0.5]:.3f} s, 90% {marks[0.9]:.3f} s, 99% {marks[0.99]:.3f} s, overshoot {max(0, mx - 1):.4f}')


def report_mouse():
    print('== mouse session (60 fps): peak rotation speed / acceleration, tremor jitter while holding')
    rows = []
    for name, w in [('v2 w10', 10.0), ('v2 w14', 14.0), ('v2 w8', 8.0)]:
        out = run(mouse_trace, 60, 3.2, w)
        b = [(t, bank_deg(c)) for t, c in out]
        p = [(t, pitch_deg(c)) for t, c in out]
        db, ddb = deriv(b), deriv(deriv(b))
        hold = [v for t, v in db if 0.45 < t < 0.78]
        rows.append((name, max(abs(v) for _, v in db), max(abs(v) for _, v in ddb), max(abs(v) for v in hold), b, p))
        print(f'  {name}: peak bank rate {rows[-1][1]:6.1f} deg/s, peak bank accel {rows[-1][2]:7.0f} deg/s^2, '
              f'tremor bank-rate while holding {rows[-1][3]:.3f} deg/s')
    still = lambda t: (0.3 + 2 / 960 * math.sin(2 * math.pi * 8.5 * t), -0.1 + 2 / 540 * math.sin(2 * math.pi * 7.3 * t))
    for w in (10.0, 18.0):
        ser = [bank_deg(c) for t, c in run(still, 144, 4.0, w)][144 * 2:]
        raw = [bank_deg(still(i / 144)) for i in range(144 * 2, 144 * 4)]
        print(f'  hand tremor 2 px @ 8.5 Hz, cursor held: raw bank wobble +-{(max(raw) - min(raw)) / 2:.4f} deg -> w {w}: +-{(max(ser) - min(ser)) / 2:.5f} deg')
    v1 = run_v1(mouse_trace, 60, 3.2)
    y1 = [(t, -g[0]) for t, g in v1]
    d1 = deriv(y1)
    print(f'  v1 (yaw 11, k42 c12): peak yaw rate {max(abs(v) for _, v in d1):6.1f} deg/s, peak yaw accel {max(abs(v) for _, v in deriv(d1)):7.0f} deg/s^2')
    ch = Chart(1200, 520, 'Mouse session (60 fps): look angle vs time', 'time (s)', 'degrees')
    ch.series([(t, bank_deg(mouse_trace(t))) for t in [i / 240 for i in range(0, 3 * 240 + 48)]], (170, 170, 170), 'raw cursor -> bank (no filter)')
    ch.series(rows[0][4], (30, 110, 220), 'v2 bank (w 10, proposal)')
    ch.series(rows[0][5], (40, 170, 90), 'v2 pitch change (w 10)')
    ch.series(y1, (220, 80, 60), 'v1 yaw (k42 c12, 11 deg)')
    ch.save(os.path.join(HERE, 'plot_mouse_session.png'))


def report_clip():
    at, pts = clip_trace()
    print('== the clip\'s own (stick) cursor through v2: bank vs the bank measured in the clip')
    ch = Chart(1200, 520, "Clip cursor trace: measured clip bank vs v2 bank (Gamepad w 18) vs v2 at w 10", 'time (s)', 'bank (deg)')
    ch.series([(p[0], p[3]) for p in pts], (120, 120, 120), 'clip: measured bank (lattice)')
    for name, w, col in [('w18', 18.0, (30, 110, 220)), ('w10', 10.0, (230, 140, 30))]:
        out = run(lambda t: (at(t)[0], at(t)[1]), 60, 3.8, w)
        ser = [(t, bank_deg(c)) for t, c in out]
        ch.series(ser, col, f'v2 bank, filter {name}')
        lookup = {round(t, 2): v for t, v in ser}
        err = [lookup[round(p[0], 2)] - p[3] for p in pts if round(p[0], 2) in lookup and p[0] > 0.2]
        lagbest = None
        for lag in [i / 100 for i in range(0, 26)]:
            e = [v - bank_deg((at(t - lag)[0], 0)) for t, v in ser if t > 0.4]
            r = math.sqrt(sum(x * x for x in e) / len(e))
            if lagbest is None or r < lagbest[1]:
                lagbest = (lag, r)
        print(f'  {name}: RMS (v2 - clip bank) {math.sqrt(sum(e * e for e in err) / len(err)):.2f} deg, mean {sum(err) / len(err):+.2f} deg, '
              f'best-fit lag behind the cursor {lagbest[0]:.2f} s')
    ch.save(os.path.join(HERE, 'plot_clip_trace.png'))


# ---- hover landing ------------------------------------------------------------------------------------------------
W, H = 1920, 1080
SNAP = 72


def to_px(nx, ny):
    return (nx + 1) / 2 * W, (1 - ny) / 2 * H


def v1_rig(f, look):
    cam, tgt = M.look_pose(f, look)
    return G.Rig.look_at(cam.pos, tgt)


def land(design, start, target_rest, fps=60, T=2.0, react=0.12, move=0.30):
    """A user moves the cursor from `start` to the marker they see, then keeps correcting toward it (visual delay
    `react`). The marker is the floor point under `target_rest` at rest. Returns hover timeline stats."""
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], W / H)
    world = M.ground_under(f, *target_rest)
    filt = Smooth2(); sv1 = SpringV1(5)
    if design == 'v1':
        # v1 starts settled at the start cursor
        g = M.look_goal(f, *start)
        sv1.p = [g['Yaw'], g['Pitch'], g['Pan'][0], g['Pan'][2], g['Scale']]
    else:
        filt.p = list(start)
    cur = list(start)
    seen = []  # (t, marker px) history for the visual delay
    hovered = False; first = None; drops = 0; drift_after = 0.0; anchor = None
    hold = None; speed = 0.0; last = list(start)
    gap_max = 0.0; stable_from = None; held_at = None; held_px = None; drift_held = 0.0
    aim_from, aim_to, t_aim = list(start), None, None
    for i in range(int(T * fps)):
        t = i / fps
        # camera
        if design == 'v1':
            g = M.look_goal(f, cur[0], cur[1])
            p = sv1.step([g['Yaw'], g['Pitch'], g['Pan'][0], g['Pan'][2], g['Scale']], 1 / fps)
            rig = v1_rig(f, dict(Yaw=p[0], Pitch=p[1], Pan=(p[2], 0, p[3]), Scale=p[4]))
        else:
            w = OMEGA['Mouse']
            raw = math.hypot(cur[0] - last[0], cur[1] - last[1]) * fps
            speed += (raw - speed) * (1 - math.exp(-(1 / fps) / SPEED_TAU)); last = list(cur)
            if design == 'v2+hover' and hovered:
                w = OMEGA_HOVER
            goal = tuple(cur)
            if design == 'v2+hold':
                if hovered and hold is None and speed < HOLD_SPEED:
                    hold = holdPoint(filt, OMEGA_HOLD)
                if not hovered:
                    hold = None
                if hold is not None:
                    goal, w = hold, OMEGA_HOLD
            c = filt.step(goal, 1 / fps, w)
            rig, _ = G.pose(f, P, c[0], c[1])
        mx, my, _ = G.project(rig, f['Fov'], f['Aspect'], world)
        mpx = to_px(mx, my)
        seen.append((t, mpx))
        cpx = to_px(cur[0], -cur[1])
        d = math.hypot(mpx[0] - cpx[0], mpx[1] - cpx[1])
        now = d < SNAP
        if now and first is None:
            first = t; anchor = mpx
        if hovered and not now:
            drops += 1
        hovered = now
        if first is not None:
            drift_after = max(drift_after, math.hypot(mpx[0] - anchor[0], mpx[1] - anchor[1]))
            gap_max = max(gap_max, d)
        if not now:
            stable_from = None
        elif stable_from is None:
            stable_from = t
        if hold is not None and held_at is None:
            held_at, held_px = t, mpx
        if held_at is not None:
            drift_held = max(drift_held, math.hypot(mpx[0] - held_px[0], mpx[1] - held_px[1]))
        # the user: aims at what they saw `react` s ago; a minimum-jerk move, re-aimed every `react` s
        if t_aim is None or (t - t_aim) >= react:
            old = [s for s in seen if s[0] <= t - react] or seen[:1]
            sx, sy = old[-1][1]
            tx, ty = sx / W * 2 - 1, sy / H * 2 - 1
            aim_from, aim_to, t_aim = list(cur), (tx, ty), t
        dur = move if t_aim == 0 else react
        cur = [minjerk(t + 1 / fps, t_aim, t_aim + dur, aim_from[0], aim_to[0]),
               minjerk(t + 1 / fps, t_aim, t_aim + dur, aim_from[1], aim_to[1])]
    end = math.hypot(*(a - b for a, b in zip(to_px(cur[0], -cur[1]), mpx)))
    return first, drops, drift_after, end, gap_max, stable_from, held_at, drift_held


def report_hover():
    print('== hover landing (Tidewater 16:9, 1080p, snap 72 px, human re-aim every 0.12 s on what they saw):')
    print('   time to first hover / hover drops / marker drift after the first hover (px) / cursor-to-marker at 2 s (px)')
    cases = [((0.0, 0.0), (0.25, -0.55)), ((-0.9, 0.0), (0.25, -0.55)), ((0.95, 0.9), (-0.25, -0.6)),
             ((0.0, -0.9), (-0.2, 0.62)), ((-0.95, -0.9), (0.28, 0.5)), ((0.9, 0.0), (-0.28, 0.0))]
    for design in ('v1', 'v2', 'v2+hover', 'v2+hold'):
        for s, tr in cases:
            first, drops, drift, end, gap, stable, held, dh = land(design, s, tr)
            print(f'  {design:9s} {str(s):13s} -> {str(tr):13s}: first hover {first:.3f} s, stable from {stable:.3f} s, drops {drops}, '
                  f'marker drift after 1st hover {drift:5.1f} px, worst cursor gap after 1st hover {gap:5.1f} px'
                  + (f', hold at {held:.3f} s then drift {dh:4.1f} px' if held is not None else ''))


def report_sweep():
    print('== sweep across three markers at 1.1 screens/s (bank rate profile): with and without the hover slow-down')
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], W / H)
    marks = [M.ground_under(f, x, 0.05) for x in (-0.22, 0.0, 0.22)]
    ch = Chart(1200, 460, 'Sweep x -0.6 -> 0.6 in 0.55 s over 3 markers: bank rate', 'time (s)', 'bank rate (deg/s)')
    for design, col in (('v2', (30, 110, 220)), ('v2+hover', (220, 80, 60)), ('v2+hold', (40, 170, 90)), ('v2+hold slow sweep', (150, 60, 200))):
        filt = Smooth2(); filt.p = [-0.6, 0.05]; hovered = False; prev = None; ser = []; hov_t = 0; hold = None; speed = 0.0; lastx = -0.6
        dur = 0.55 if 'slow' not in design else 1.6
        for i in range(int((0.8 + dur) * 240)):
            t = i / 240
            x = minjerk(t, 0.1, 0.1 + dur, -0.6, 0.6)
            w = OMEGA_HOVER if (design == 'v2+hover' and hovered) else OMEGA['Mouse']
            speed += (abs(x - lastx) * 240 - speed) * (1 - math.exp(-(1 / 240) / SPEED_TAU)); lastx = x
            goal = (x, 0.05)
            if design.startswith('v2+hold'):
                if hovered and hold is None and speed < HOLD_SPEED:
                    hold = holdPoint(filt, OMEGA_HOLD)
                if not hovered:
                    hold = None
                if hold is not None:
                    goal, w = hold, OMEGA_HOLD
            c = filt.step(goal, 1 / 240, w)
            rig, _ = G.pose(f, P, c[0], c[1])
            cpx = to_px(x, -0.05)
            hovered = False
            for m in marks:
                mx, my, _ = G.project(rig, f['Fov'], f['Aspect'], m)
                px = to_px(mx, my)
                if math.hypot(px[0] - cpx[0], px[1] - cpx[1]) < SNAP:
                    hovered = True
            hov_t += hovered / 240
            b = bank_deg(c)
            if prev is not None:
                ser.append((t, (b - prev) * 240))
            prev = b
        rates = [v for t, v in ser if 0.2 < t < 0.35 + dur]
        # the "dip": the deepest drop of the rate below its running max while the sweep is under way
        dip, best = 0.0, 0.0
        for v in rates:
            best = max(best, v); dip = max(dip, best - v) if v > 0 else dip
        print(f'  {design:18s}: peak rate {max(rates):5.1f} deg/s, min rate mid-sweep {min(rates):5.1f} deg/s, deepest dip {dip:5.1f} deg/s, '
              f'time hovered {hov_t:.2f} s, final bank {bank_deg(filt.p):.2f} (goal {bank_deg((0.6, 0.05)):.2f})')
        ch.series(ser, col, design)
    ch.save(os.path.join(HERE, 'plot_sweep.png'))


if __name__ == '__main__':
    report_steps()
    report_frame_rates()
    report_mouse()
    report_clip()
    report_hover()
    report_sweep()
