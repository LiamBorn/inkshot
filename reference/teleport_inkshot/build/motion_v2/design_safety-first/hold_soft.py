"""Soft hover hold: the look's goal = lerp(cursor target, hold point, w); w rides 0 -> 1 over HOLD_IN s when a slow hover
begins and 1 -> 0 over HOLD_OUT s when it ends (smoothstep), so the goal never jumps (no catch-and-release kick).
The hold point (p + v / 18 at engagement) is frozen while w > 0. Compares the hard hold (gate 1.5, w 18) on the
landing cases and the slow sweep; writes plot_sweep_soft.png."""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import sim_time as S
from plot import Chart
G, M = S.G, S.M
GATE = 0.6

def smoothstep(x):
    x = max(0.0, min(1.0, x)); return x * x * (3 - 2 * x)

class Holder:
    def __init__(self, soft, hold_in=0.08, hold_out=0.20):
        self.soft, self.hin, self.hout = soft, hold_in, hold_out
        self.point = None; self.w = 0.0; self.state = 0.0  # state 0..1 linear clock
    def goal(self, filt, target, hovered, speed, dt):
        if hovered and self.point is None and speed < GATE:
            self.point = (filt.p[0] + filt.v[0] / S.OMEGA_HOLD, filt.p[1] + filt.v[1] / S.OMEGA_HOLD)
        engaged = hovered and self.point is not None
        if not self.soft:
            if not hovered:
                self.point = None
            return (self.point, S.OMEGA_HOLD) if engaged else (target, S.OMEGA['Mouse'])
        self.state = min(1.0, self.state + dt / self.hin) if engaged else max(0.0, self.state - dt / self.hout)
        self.w = smoothstep(self.state)
        if self.state <= 0 and not engaged:
            self.point = None
        if self.point is None:
            return target, S.OMEGA['Mouse']
        g = (target[0] + (self.point[0] - target[0]) * self.w, target[1] + (self.point[1] - target[1]) * self.w)
        omega = S.OMEGA['Mouse'] + (S.OMEGA_HOLD - S.OMEGA['Mouse']) * self.w
        return g, omega

def sweep(soft, dur):
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], S.W / S.H)
    marks = [M.ground_under(f, x, 0.05) for x in (-0.22, 0.0, 0.22)]
    filt = S.Smooth2(); filt.p = [-0.6, 0.05]; h = Holder(soft); hovered = False; speed = 0.0; lastx = -0.6; prev = None; ser = []; acc = []
    for i in range(int((0.8 + dur) * 240)):
        t = i / 240
        x = S.minjerk(t, 0.1, 0.1 + dur, -0.6, 0.6)
        speed += (abs(x - lastx) * 240 - speed) * (1 - math.exp(-(1 / 240) / S.SPEED_TAU)); lastx = x
        g, w = h.goal(filt, (x, 0.05), hovered, speed, 1 / 240)
        c = filt.step(g, 1 / 240, w)
        rig, _ = G.pose(f, S.P, c[0], c[1])
        cpx = S.to_px(x, -0.05); hovered = False
        for m in marks:
            mx, my, _ = G.project(rig, f['Fov'], f['Aspect'], m)
            px = S.to_px(mx, my)
            if math.hypot(px[0] - cpx[0], px[1] - cpx[1]) < S.SNAP * 1.5 ** (1 if h.point is not None else 0):
                hovered = True
        b = S.bank_deg(c)
        if prev is not None:
            ser.append((t, (b - prev) * 240))
        prev = b
    d2 = [(ser[i + 1][1] - ser[i][1]) * 240 for i in range(len(ser) - 1)]
    jerkish = max(abs(d2[i + 1] - d2[i]) * 240 for i in range(len(d2) - 1))
    return ser, max(abs(v) for v in d2), jerkish

def land(soft, start, target, react=0.12, fps=60, T=2.0):
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], S.W / S.H)
    world = M.ground_under(f, *target)
    filt = S.Smooth2(); filt.p = list(start); h = Holder(soft)
    cur = list(start); last = list(start); speed = 0.0; hovered = False; seen = []; drops = 0; gap = 0.0; first = None
    aim_from = aim_to = t_aim = None
    for i in range(int(T * fps)):
        t = i / fps
        speed += (math.hypot(cur[0] - last[0], cur[1] - last[1]) * fps - speed) * (1 - math.exp(-(1 / fps) / S.SPEED_TAU)); last = list(cur)
        g, w = h.goal(filt, tuple(cur), hovered, speed, 1 / fps)
        c = filt.step(g, 1 / fps, w)
        rig, _ = G.pose(f, S.P, c[0], c[1])
        mx, my, _ = G.project(rig, f['Fov'], f['Aspect'], world)
        mpx = S.to_px(mx, my); seen.append((t, mpx)); cpx = S.to_px(cur[0], -cur[1])
        d = math.hypot(mpx[0] - cpx[0], mpx[1] - cpx[1])
        now = d < S.SNAP * (1.5 if hovered else 1.0)
        if now and first is None:
            first = t
        if hovered and not now:
            drops += 1
        hovered = now
        if first is not None:
            gap = max(gap, d)
        if t_aim is None or (t - t_aim) >= react:
            old = [s for s in seen if s[0] <= t - react] or seen[:1]
            sx, sy = old[-1][1]
            aim_from, aim_to, t_aim = list(cur), (sx / S.W * 2 - 1, sy / S.H * 2 - 1), t
        dur = 0.30 if t_aim == 0 else react
        cur = [S.minjerk(t + 1 / fps, t_aim, t_aim + dur, aim_from[0], aim_to[0]), S.minjerk(t + 1 / fps, t_aim, t_aim + dur, aim_from[1], aim_to[1])]
    return drops, gap

if __name__ == '__main__':
    ch = Chart(1200, 460, 'Slow sweep (1.6 s) over 3 markers: bank rate, hard hold vs soft hold (in 0.08 s / out 0.20 s) vs none', 'time (s)', 'bank rate (deg/s)')
    for soft, col, lab in ((False, (150, 60, 200), 'hard hold'), (True, (30, 110, 220), 'soft hold (proposal)')):
        for dur in (0.55, 1.0, 1.6):
            ser, acc, jerk = sweep(soft, dur)
            print(f'{lab:20s} sweep {dur:.2f} s: peak bank accel {acc:6.0f} deg/s^2, peak jerk {jerk:9.0f} deg/s^3')
            if dur == 1.6:
                ch.series(ser, col, lab)
    # no hold at all, for reference
    ref, _, _ = sweep(False, 1.6) if False else (None, None, None)
    cases = [((0.0, 0.0), (0.25, -0.55)), ((-0.9, 0.0), (0.25, -0.55)), ((0.95, 0.9), (-0.25, -0.6)),
             ((0.0, -0.9), (-0.2, 0.62)), ((-0.95, -0.9), (0.28, 0.5)), ((0.9, 0.0), (-0.28, 0.0)),
             ((0.6, 0.2), (0.1, 0.1)), ((-0.3, 0.7), (-0.25, -0.3))]
    for soft in (False, True):
        res = [land(soft, s, t) for s, t in cases]
        print(f'{"soft" if soft else "hard"} hold landing (hysteresis 1.5x): drops {sum(r[0] for r in res)}, worst gap {max(r[1] for r in res):.1f} px')
    ch.save(os.path.join(HERE, 'plot_sweep_soft.png'))
