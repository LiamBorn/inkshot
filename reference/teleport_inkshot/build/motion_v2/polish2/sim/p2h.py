import math, sys
import numpy as np
from multiprocessing import Pool
import frame_fix1 as F
from frame_fix1 import *
from p2c import blend_fr, R, evaluate
from p2d import KW

def launch_job(args):
    kw, phi = args
    worst = 0.0
    extra = 0.0
    for j in range(12):
        land = 30.0 * j
        for cursor in ((0.0, 0.0), (1.0, 0.0)):
            fr, dt = open_frames(blend_fr, gameplay_cf(SPOTS['middle'], phi), cursor, 60, kw,
                                 gameplay_at=flight_gameplay(SPOTS['middle'], phi, land), seed=seed_for(land))
            close = [f for f in fr if not f['opening']]
            idx = fr.index(close[0])
            seq = fr[idx - 1:]
            for a, b in zip(seq, seq[1:]):
                worst = max(worst, math.degrees(C.rot_angle(a['cf'].R, b['cf'].R)))
            path, direct = heading_path(fr)
            extra = max(extra, path - direct)
    return worst, extra

if __name__ == '__main__':
    with Pool(8) as pool:
        for lm in (6.0, 4.0, 3.0, 2.0):
            for b0, b1 in ((90, 135), (60, 135)):
                kw = dict(KW, rho_max=lm, b0=R(b0), b1=R(b1))
                res = pool.map(launch_job, [(kw, 15.0 * i) for i in range(24)])
                print(f'LeadMax {lm} big {b0}-{b1}: launch worst frame {max(r[0] for r in res):5.1f} extra {max(r[1] for r in res):5.1f}', flush=True)
                evaluate(f'  LeadMax {lm} big {b0}-{b1}', kw, pool)
