"""polish 2: focused candidates (heading lead cap, pitch blend), framing + motion, multiprocessing."""
import math, sys
import numpy as np
from multiprocessing import Pool
import frame_fix1 as F
from frame_fix1 import *
from p2 import crane_weight

TAU = 2 * math.pi
R = math.radians


def blend_fr(g, s, look, e, turn=None, ahead=48.0, b0=R(90), b1=R(135), p0=R(-15), p1=R(30), rho_max=None, **_):
    t = min(1.0, max(0.0, e))
    gp, gy, gr = euler_yxz(g.R)
    sp, sy, sr = euler_yxz(s.R)
    a3 = g.look * ahead
    b3 = np.asarray(look, float) - s.p
    ha = math.atan2(-a3[0], -a3[2])
    hb = math.atan2(-b3[0], -b3[2])
    d = wrap(hb - ha)
    if t <= 0:
        return g, d, 0.0
    if t >= 1:
        return s, d, 1.0
    if turn is not None:
        d += TAU * round((turn - d) / TAU)
    ma, mb = math.hypot(a3[0], a3[2]), math.hypot(b3[0], b3[2])
    mh = max(ma, mb / rho_max) if rho_max else ma
    D = abs(d)
    Dc = min(D, math.pi)
    if Dc > 1e-9:
        theta = math.atan2(t * mb * math.sin(Dc), (1 - t) * mh + t * mb * math.cos(Dc))
        phiL = min(1.0, theta / Dc)
    else:
        phiL = t * mb / ((1 - t) * mh + t * mb)
    w = crane_weight(t)
    beta = C.smooth(b0, b1, D)
    phi = phiL + (w - phiL) * beta
    chord = math.sqrt(max(0.0, ((1 - t) * ma) ** 2 + (t * mb) ** 2 + 2 * (1 - t) * t * ma * mb * math.cos(Dc)))
    polar = (1 - t) * ma + t * mb
    r = chord + (polar - chord) * beta
    dy = (1 - t) * a3[1] + t * b3[1] - (s.p[1] - g.p[1]) * C.RISE * t * (1 - t)
    pL = math.atan2(dy, r)
    if p0 is not None:
        gpl = math.asin(max(-1, min(1, g.look[1])))
        spl = math.atan2(b3[1], mb)
        gamma = C.smooth(p0, p1, gpl)
        pitch = pL + (gpl + (spl - gpl) * w - pL) * gamma
    else:
        pitch = pL
    roll = gr + wrap(sr - gr) * w
    return C.CF(from_yxz(pitch, ha + d * phi, roll), crane_pos(g, s, t)), d, t


def motion_job(args):
    kw, pitch, phi, fps = args
    wf = wv = wa = 0.0
    for spot in SPOTS.values():
        for cursor in CURSORS:
            fr, dt = open_frames(blend_fr, gameplay_cf(spot, phi, pitch), cursor, fps, kw)
            f, v, a = motion_metrics(fr, dt)
            wf, wv, wa = max(wf, f), max(wv, v), max(wa, a)
    return pitch, phi, wf, wv, wa


def framing_job(args):
    kw, phi = args
    res = []
    for spot in SPOTS.values():
        for cursor in ((0.0, 0.0), (1.0, 0.0)):
            fr, dt = open_frames(blend_fr, gameplay_cf(spot, phi), cursor, 60, kw, close=False)
            b, c, low = framing(fr)
            _, c4, _ = framing(fr, kmin=0.4)
            res.append((b, c4, low))
    return phi, res


def evaluate(name, kw, pool, pitches=(-60.0, -30.0, -12.0, 0.0, 30.0, 66.0), fps=60):
    jobs = [(kw, p, 22.5 * i, fps) for p in pitches for i in range(16)]
    out = pool.map(motion_job, jobs)
    worst = max(out, key=lambda r: r[2])
    peakv = max(r[3] for r in out)
    peaka = max(r[4] for r in out)
    way = max(r[3] for r in out if r[1] in (0.0, 22.5, 337.5))
    side = max(r[3] for r in out if r[1] in (90.0, 270.0))
    fj = pool.map(framing_job, [(kw, phi) for phi in (0.0, 22.5, -22.5, 45.0, -45.0, 90.0, -90.0)])
    way_b = [b for phi, r in fj if abs(phi) < 50 for b, c4, low in r]
    side_b = [b for phi, r in fj if abs(phi) == 90 for b, c4, low in r]
    c4min = min(c4 for phi, r in fj for b, c4, low in r)
    low = min(lw for phi, r in fj for b, c4, lw in r)
    print(f'{name:34s} worst {worst[2]:5.1f}deg (pitch {worst[0]:+.0f} facing {worst[1]:.1f}) peak {peakv:5.0f} (way {way:5.0f} side {side:5.0f}) acc {peaka:6.0f} | '
          f'box way {np.mean(way_b) * 100:4.1f}% (min {min(way_b) * 100:4.1f}) side {np.mean(side_b) * 100:4.1f}% (min {min(side_b) * 100:4.1f}) centre k>=.4 {c4min * 100:5.1f}% low {low:5.2f}', flush=True)


if __name__ == '__main__':
    cands = {}
    for a in (48.0, 72.0, 96.0):
        for rho in (None, 6.0, 4.0):
            cands[f'a{a:.0f} b90-135 p-15..30 rho{rho}'] = dict(ahead=a, rho_max=rho)
    with Pool(8) as pool:
        for name, kw in cands.items():
            evaluate(name, kw, pool)
