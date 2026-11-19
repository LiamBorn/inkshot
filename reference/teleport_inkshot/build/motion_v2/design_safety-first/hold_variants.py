"""Hover-hold variants: when a pin is hovered and the cursor is slower than GATE (look units / s), the look brakes to
p + v / W_HOLD (critically damped at W_HOLD: a monotone stop, no overshoot) and holds there until the hover ends.
Landing: marker drift after the hold and the worst cursor-to-marker gap (a gap over 72 px drops the hover).
Sweep: how much the hold changes a sweep across 3 markers (RMS bank-rate difference to no hold, deg/s)."""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import sim_time as S
G, M = S.G, S.M

def land(gate, whold, start, target, react=0.12, move=0.30, fps=60, T=2.0):
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], S.W / S.H)
    world = M.ground_under(f, *target)
    filt = S.Smooth2(); filt.p = list(start)
    cur = list(start); last = list(start); speed = 0.0; hold = None; hovered = False
    seen = []; first = None; gap = 0.0; drops = 0; held_px = None; drift = 0.0
    aim_from = aim_to = t_aim = None
    for i in range(int(T * fps)):
        t = i / fps
        raw = math.hypot(cur[0] - last[0], cur[1] - last[1]) * fps
        speed += (raw - speed) * (1 - math.exp(-(1 / fps) / S.SPEED_TAU)); last = list(cur)
        w = S.OMEGA['Mouse']; goal = tuple(cur)
        if hovered and hold is None and speed < gate:
            hold = (max(-1, min(1, filt.p[0] + filt.v[0] / whold)), max(-1, min(1, filt.p[1] + filt.v[1] / whold)))
        if not hovered:
            hold = None
        if hold is not None:
            goal, w = hold, whold
        c = filt.step(goal, 1 / fps, w)
        rig, _ = G.pose(f, S.P, c[0], c[1])
        mx, my, _ = G.project(rig, f['Fov'], f['Aspect'], world)
        mpx = S.to_px(mx, my); seen.append((t, mpx))
        cpx = S.to_px(cur[0], -cur[1])
        d = math.hypot(mpx[0] - cpx[0], mpx[1] - cpx[1])
        now = d < S.SNAP
        if now and first is None:
            first = t
        if hovered and not now:
            drops += 1
        hovered = now
        if first is not None:
            gap = max(gap, d)
        if hold is not None and held_px is None:
            held_px = mpx
        if held_px is not None:
            drift = max(drift, math.hypot(mpx[0] - held_px[0], mpx[1] - held_px[1]))
        if t_aim is None or (t - t_aim) >= react:
            old = [s for s in seen if s[0] <= t - react] or seen[:1]
            sx, sy = old[-1][1]
            aim_from, aim_to, t_aim = list(cur), (sx / S.W * 2 - 1, sy / S.H * 2 - 1), t
        dur = move if t_aim == 0 else react
        cur = [S.minjerk(t + 1 / fps, t_aim, t_aim + dur, aim_from[0], aim_to[0]),
               S.minjerk(t + 1 / fps, t_aim, t_aim + dur, aim_from[1], aim_to[1])]
    return gap, drops, drift

def sweep(gate, whold, dur):
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], S.W / S.H)
    marks = [M.ground_under(f, x, 0.05) for x in (-0.22, 0.0, 0.22)]
    out = {}
    for g in (gate, None):
        filt = S.Smooth2(); filt.p = [-0.6, 0.05]; hovered = False; hold = None; speed = 0.0; lastx = -0.6; prev = None; ser = []
        for i in range(int((0.8 + dur) * 240)):
            t = i / 240
            x = S.minjerk(t, 0.1, 0.1 + dur, -0.6, 0.6)
            speed += (abs(x - lastx) * 240 - speed) * (1 - math.exp(-(1 / 240) / S.SPEED_TAU)); lastx = x
            goal, w = (x, 0.05), S.OMEGA['Mouse']
            if g is not None:
                if hovered and hold is None and speed < g:
                    hold = (filt.p[0] + filt.v[0] / whold, filt.p[1] + filt.v[1] / whold)
                if not hovered:
                    hold = None
                if hold is not None:
                    goal, w = hold, whold
            c = filt.step(goal, 1 / 240, w)
            rig, _ = G.pose(f, S.P, c[0], c[1])
            cpx = S.to_px(x, -0.05); hovered = False
            for m in marks:
                mx, my, _ = G.project(rig, f['Fov'], f['Aspect'], m)
                px = S.to_px(mx, my)
                if math.hypot(px[0] - cpx[0], px[1] - cpx[1]) < S.SNAP:
                    hovered = True
            b = S.bank_deg(c)
            if prev is not None:
                ser.append((t, (b - prev) * 240))
            prev = b
        out[g] = ser
    diff = [a[1] - b[1] for a, b in zip(out[gate], out[None])]
    return math.sqrt(sum(d * d for d in diff) / len(diff)), max(abs(d) for d in diff), out

CASES = [((0.0, 0.0), (0.25, -0.55)), ((-0.9, 0.0), (0.25, -0.55)), ((0.95, 0.9), (-0.25, -0.6)),
         ((0.0, -0.9), (-0.2, 0.62)), ((-0.95, -0.9), (0.28, 0.5)), ((0.9, 0.0), (-0.28, 0.0)),
         ((0.6, 0.2), (0.1, 0.1)), ((-0.3, 0.7), (-0.25, -0.3))]
if __name__ == '__main__':
    for gate, whold in ((0.0, 10.0), (1.0, 10.0), (1.0, 18.0), (1.5, 18.0), (2.5, 18.0), (99.0, 18.0), (1.5, 24.0)):
        res = [land(gate, whold, s, t) for s, t in CASES]
        sw = [sweep(gate, whold, d)[:2] for d in (0.55, 1.0, 1.6)]
        print(f'gate {gate:4.1f} w_hold {whold:4.1f}: worst gap {max(r[0] for r in res):5.1f} px, drops {sum(r[1] for r in res)}, '
              f'max drift after hold {max(r[2] for r in res):5.1f} px | sweep change (RMS / max bank-rate deg/s) at 0.55 / 1.0 / 1.6 s: '
              + ' '.join(f'{a:4.1f}/{b:4.1f}' for a, b in sw))
