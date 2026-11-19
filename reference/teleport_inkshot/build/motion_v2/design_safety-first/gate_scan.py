"""Soft hold: which speed gate? Landing (8 cases, 1.5x hysteresis): drops / worst gap; sweeps over the 3-marker row
at 0.55 / 1.0 / 1.6 / 2.4 s: how long the look is held (s) and the largest catch-up bank rate after the cluster."""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import hold_soft as H
import sim_time as S
cases = [((0.0, 0.0), (0.25, -0.55)), ((-0.9, 0.0), (0.25, -0.55)), ((0.95, 0.9), (-0.25, -0.6)),
         ((0.0, -0.9), (-0.2, 0.62)), ((-0.95, -0.9), (0.28, 0.5)), ((0.9, 0.0), (-0.28, 0.0)),
         ((0.6, 0.2), (0.1, 0.1)), ((-0.3, 0.7), (-0.25, -0.3))]
G, M = S.G, S.M
def sweep_hold(dur):
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], S.W / S.H)
    marks = [M.ground_under(f, x, 0.05) for x in (-0.22, 0.0, 0.22)]
    filt = S.Smooth2(); filt.p = [-0.6, 0.05]; h = H.Holder(True); hovered = False; speed = 0.0; lastx = -0.6; prev = None; held = 0.0; late = 0.0
    for i in range(int((0.8 + dur) * 240)):
        t = i / 240
        x = S.minjerk(t, 0.1, 0.1 + dur, -0.6, 0.6)
        speed += (abs(x - lastx) * 240 - speed) * (1 - math.exp(-(1 / 240) / S.SPEED_TAU)); lastx = x
        g, w = h.goal(filt, (x, 0.05), hovered, speed, 1 / 240)
        held += h.w / 240
        c = filt.step(g, 1 / 240, w)
        rig, _ = G.pose(f, S.P, c[0], c[1])
        cpx = S.to_px(x, -0.05); hovered = False
        for m in marks:
            mx, my, _ = G.project(rig, f['Fov'], f['Aspect'], m)
            px = S.to_px(mx, my)
            if math.hypot(px[0] - cpx[0], px[1] - cpx[1]) < S.SNAP * (1.5 if h.point is not None else 1.0):
                hovered = True
        b = S.bank_deg(c)
        if prev is not None and t > 0.1 + dur * 0.7:
            late = max(late, (b - prev) * 240)
        prev = b
    return held, late
for gate in (0.4, 0.6, 0.8, 1.0, 1.5):
    H.GATE = gate
    res = [H.land(True, s, t) for s, t in cases]
    sw = [sweep_hold(d) for d in (0.55, 1.0, 1.6, 2.4)]
    print(f'gate {gate:3.1f}: landing drops {sum(r[0] for r in res)}, worst gap {max(r[1] for r in res):5.1f} px | sweeps 0.55/1.0/1.6/2.4 s: held s / late catch-up deg/s: '
          + ' '.join(f'{a:.2f}/{b:4.1f}' for a, b in sw))
