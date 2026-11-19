"""polish 2: look-at crane framing with a continuous heading, the roll once, no joins.  python3 p2.py"""
import math, sys
import numpy as np
import frame_fix1 as F
from frame_fix1 import *

TAU = 2 * math.pi


def crane_weight(t):
    k = C.uneased(min(1.0, max(0.0, t)))
    return k * k * (3 - 2 * k)


def blend_la2(g, s, look, e, turn=None, ahead=48.0, b0=math.radians(100), b1=math.radians(150), roll_w='crane',
              heading_param=None, pitch_cap=None, rho_max=None, **_):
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
    if rho_max is not None and mb > rho_max * ma:
        ma_h = mb / rho_max
    else:
        ma_h = ma
    D = abs(d)
    if D > 1e-9:
        theta = math.atan2(t * mb * math.sin(min(D, math.pi)), (1 - t) * ma_h + t * mb * math.cos(min(D, math.pi)))
        phiL = min(1.0, theta / min(D, math.pi))
    else:
        phiL = t
    w = crane_weight(t)
    beta = C.smooth(b0, b1, D)
    phi = phiL + (w - phiL) * beta
    chord = math.sqrt(max(0.0, ((1 - t) * ma) ** 2 + (t * mb) ** 2 + 2 * (1 - t) * t * ma * mb * math.cos(D)))
    polar = (1 - t) * ma + t * mb
    r = chord + (polar - chord) * beta
    dy = (1 - t) * a3[1] + t * b3[1] - (s.p[1] - g.p[1]) * C.RISE * t * (1 - t)
    pitch = math.atan2(dy, r)
    heading = ha + d * phi
    rw = w if roll_w == 'crane' else t
    roll = gr + wrap(sr - gr) * rw
    return C.CF(from_yxz(pitch, heading, roll), crane_pos(g, s, t)), d, t


F.CANDS['LA2 a48'] = (blend_la2, dict())
for a in (72.0, 96.0, 128.0):
    F.CANDS[f'LA2 a{a:.0f}'] = (blend_la2, dict(ahead=a))

if __name__ == '__main__':
    names = ['lookat (pre-polish)', 'turn (live)', 'LA2 a48', 'LA2 a72', 'LA2 a96', 'LA2 a128']
    study_framing(names)
    study_motion(names, (60,))
