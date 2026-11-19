"""Device checks for the proposal: (1) mouse landing with the speed-gated hold + 1.5x hover hysteresis (drops);
(2) gamepad landing with today's stick (hard 0.15 dead zone, linear 0.75 screens/s) vs the proposed stick (radial
rescaled dead zone, ^1.5 curve, x0.55 while hovered) and the Gamepad filter (w 18); (3) touch: v1 absolute finger
vs the proposed drag offset (R = 0.4 x screen height after the 14 px slop): look jump when the slop is passed."""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import sim_time as S
G, M = S.G, S.M
GATE, WHOLD, STICKY = 0.6, 18.0, 1.5

def land_mouse(start, target, sticky, react=0.12, fps=60, T=2.0):
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], S.W / S.H)
    world = M.ground_under(f, *target)
    filt = S.Smooth2(); filt.p = list(start)
    cur = list(start); last = list(start); speed = 0.0; hold = None; hovered = False; seen = []; drops = 0; gap = 0.0; first = None
    aim_from = aim_to = t_aim = None
    for i in range(int(T * fps)):
        t = i / fps
        speed += (math.hypot(cur[0] - last[0], cur[1] - last[1]) * fps - speed) * (1 - math.exp(-(1 / fps) / S.SPEED_TAU)); last = list(cur)
        goal, w = tuple(cur), S.OMEGA['Mouse']
        if hovered and hold is None and speed < GATE:
            hold = (filt.p[0] + filt.v[0] / WHOLD, filt.p[1] + filt.v[1] / WHOLD)
        if not hovered:
            hold = None
        if hold is not None:
            goal, w = hold, WHOLD
        c = filt.step(goal, 1 / fps, w)
        rig, _ = G.pose(f, S.P, c[0], c[1])
        mx, my, _ = G.project(rig, f['Fov'], f['Aspect'], world)
        mpx = S.to_px(mx, my); seen.append((t, mpx)); cpx = S.to_px(cur[0], -cur[1])
        d = math.hypot(mpx[0] - cpx[0], mpx[1] - cpx[1])
        now = d < S.SNAP * (sticky if hovered else 1.0)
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

def stick_today(s):
    m = math.hypot(*s)
    return (0.0, 0.0) if m < 0.15 else s

def stick_new(s, hovered):
    m = math.hypot(*s)
    if m < 0.15:
        return (0.0, 0.0)
    r = min(1.0, (m - 0.15) / 0.85) ** 1.5 * (0.55 if hovered else 1.0)
    return (s[0] / m * r, s[1] / m * r)

def land_pad(start, target, new, fps=60, T=3.0, react=0.15, gain=2.2):
    """A player steers the stick toward what they saw `react` s ago (deflection = gain x gap in screens, capped 1)."""
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], S.W / S.H)
    world = M.ground_under(f, *target)
    filt = S.Smooth2(); filt.p = list(start)
    cx, cy = (start[0] + 1) / 2, (start[1] + 1) / 2  # cursor in screen fractions, y down
    lastc = (start[0], start[1]); speed = 0.0; hold = None; hovered = False; seen = []; t_stable = None; cross = 0; prevside = None
    for i in range(int(T * fps)):
        t = i / fps
        c_look = (cx * 2 - 1, cy * 2 - 1)
        speed += (math.hypot(c_look[0] - lastc[0], c_look[1] - lastc[1]) * fps - speed) * (1 - math.exp(-(1 / fps) / S.SPEED_TAU)); lastc = c_look
        goal, w = c_look, (S.OMEGA['Gamepad'])
        if new:
            if hovered and hold is None and speed < GATE:
                hold = (filt.p[0] + filt.v[0] / WHOLD, filt.p[1] + filt.v[1] / WHOLD)
            if not hovered:
                hold = None
            if hold is not None:
                goal, w = hold, WHOLD
        else:
            w = 6.48  # roughly v1's spring speed (k42 c12) for the comparison
        c = filt.step(goal, 1 / fps, w)
        rig, _ = G.pose(f, S.P, c[0], c[1])
        mx, my, _ = G.project(rig, f['Fov'], f['Aspect'], world)
        mpx = S.to_px(mx, my); seen.append((t, mpx))
        d = math.hypot(mpx[0] - cx * S.W, mpx[1] - cy * S.H)
        now = d < S.SNAP * (STICKY if (hovered and new) else 1.0)
        hovered = now
        if now and t_stable is None:
            t_stable = t
        if not now:
            t_stable = None
        old = [s for s in seen if s[0] <= t - react] or seen[:1]
        ex, ey = old[-1][1][0] / S.W - cx, old[-1][1][1] / S.H - cy
        side = (ex > 0, ey > 0)
        if prevside is not None and side != prevside and not now:
            cross += 1
        prevside = side
        defl = (max(-1, min(1, gain * ex / 0.25)), max(-1, min(1, gain * ey / 0.25)))
        if hovered:  # the player lets go once the marker lights up
            defl = (0.0, 0.0)
        sx, sy = (stick_new(defl, hovered) if new else stick_today(defl))
        cx = max(0.02, min(0.98, cx + sx * (1 / fps) * 0.75 * S.W / S.W))
        cy = max(0.04, min(0.96, cy + sy * (1 / fps) * 0.75))
    return t_stable, cross

def touch_jump():
    """How far the look target jumps the moment a drag passes the 14 px slop (1080p), finger starting at x px."""
    out = []
    for start_x in (1100, 1500, 1850):
        slop = 14
        absolute = ((start_x + slop) / 1920 - 0.5) * 2  # v1: the finger's absolute place
        offset = 0.0  # proposal: (|d| - slop) / R = 0 at the slop
        full = 0.4 * 1080 + slop  # proposal: px of drag for a full look
        out.append((start_x, absolute, offset, full))
    return out

if __name__ == '__main__':
    cases = [((0.0, 0.0), (0.25, -0.55)), ((-0.9, 0.0), (0.25, -0.55)), ((0.95, 0.9), (-0.25, -0.6)),
             ((0.0, -0.9), (-0.2, 0.62)), ((-0.95, -0.9), (0.28, 0.5)), ((0.9, 0.0), (-0.28, 0.0)),
             ((0.6, 0.2), (0.1, 0.1)), ((-0.3, 0.7), (-0.25, -0.3))]
    print('== mouse landing, soft-less hold (gate 0.6, w 18): hover drops without / with 1.5x hysteresis, worst gap px')
    for s, t in cases:
        a, b = land_mouse(s, t, 1.0), land_mouse(s, t, STICKY)
        print(f'  {str(s):13s} -> {str(t):13s}: drops {a[0]} (gap {a[1]:5.1f}) | with hysteresis: drops {b[0]} (gap {b[1]:5.1f})')
    print('== gamepad landing from the start cursor (0, 0.24): time until the hover stays, wrong-way crossings')
    for t in [(0.25, -0.55), (-0.2, 0.62), (-0.28, 0.0), (0.1, 0.1), (0.28, 0.5)]:
        a, b = land_pad((0.0, 0.24), t, False), land_pad((0.0, 0.24), t, True)
        print(f'  -> {str(t):13s}: today stick + slow spring: stable hover at {a[0]} s, overshoots {a[1]} | proposal: {b[0]} s, overshoots {b[1]}')
    print('== touch: look target the moment the drag passes the 14 px slop (x px at 1080p), and px for a full look')
    for sx, ab, off, full in touch_jump():
        print(f'  finger down at x {sx}: v1 absolute -> x {ab:+.2f} at once; proposal -> {off:+.2f}, full look after {full:.0f} px of drag')
