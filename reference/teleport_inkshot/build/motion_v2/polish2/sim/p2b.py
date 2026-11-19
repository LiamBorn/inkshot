"""polish 2 candidates: LA2 + pitch blend for an upward gameplay view."""
import math, sys
import numpy as np
import frame_fix1 as F
from frame_fix1 import *
from p2 import crane_weight

TAU = 2 * math.pi


def blend_la3(g, s, look, e, turn=None, ahead=48.0, b0=math.radians(90), b1=math.radians(150), p0=None, p1=None,
              gamma_mode='gameplay', **_):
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
    D = abs(d)
    Dc = min(D, math.pi)
    if D > 1e-9:
        theta = math.atan2(t * mb * math.sin(Dc), (1 - t) * ma + t * mb * math.cos(Dc))
        phiL = min(1.0, theta / Dc) if Dc > 1e-9 else t
    else:
        phiL = t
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
        pS = gpl + (spl - gpl) * w
        pitch = pL + (pS - pL) * gamma
    else:
        pitch = pL
    heading = ha + d * phi
    roll = gr + wrap(sr - gr) * w
    return C.CF(from_yxz(pitch, heading, roll), crane_pos(g, s, t)), d, t


def worst_over(name, pitches=(-60.0, -12.0, 30.0, 66.0), fps=60, facings=16):
    fn, kw = F.CANDS[name]
    out = {}
    for pitch in pitches:
        wf = (0.0, None)
        for i in range(facings):
            phi = 360.0 / facings * i
            for spot in SPOTS.values():
                for cursor in CURSORS:
                    fr, dt = open_frames(fn, gameplay_cf(spot, phi, pitch), cursor, fps, kw)
                    f, v, a = motion_metrics(fr, dt)
                    if f > wf[0]:
                        wf = (f, phi)
        out[pitch] = wf
    return out


if __name__ == '__main__':
    R = math.radians
    cands = []
    for ahead in (48.0, 72.0, 96.0):
        for (b0, b1) in ((90, 150), (90, 135), (100, 160)):
            for pp in (None, (0, 45), (-15, 30)):
                name = f'a{ahead:.0f} b{b0}-{b1} p{pp}'
                kw = dict(ahead=ahead, b0=R(b0), b1=R(b1))
                if pp:
                    kw.update(p0=R(pp[0]), p1=R(pp[1]))
                F.CANDS[name] = (blend_la3, kw)
                cands.append(name)
    which = sys.argv[1] if len(sys.argv) > 1 else 'motion'
    if which == 'motion':
        for name in cands:
            res = worst_over(name)
            print(f'{name:28s} ' + ' '.join(f'{p:+.0f}:{v[0]:5.1f}@{v[1]:.0f}' for p, v in res.items()), flush=True)
    else:
        study_framing(cands)
