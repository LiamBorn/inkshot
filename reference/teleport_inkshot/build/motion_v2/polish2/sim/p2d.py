import math, sys
import numpy as np
from multiprocessing import Pool
import frame_fix1 as F
from frame_fix1 import *
from p2c import blend_fr, motion_job, R

KW = dict(ahead=48.0, rho_max=6.0, b0=R(90), b1=R(135), p0=R(-15), p1=R(30))

if __name__ == '__main__':
    pitches = (-60.0, -30.0, -12.0, 0.0, 30.0, 66.0)
    with Pool(8) as pool:
        for fps in (30, 60, 144):
            out = pool.map(motion_job, [(KW, p, 22.5 * i, fps) for p in pitches for i in range(16)])
            for p in pitches:
                rows = [r for r in out if r[0] == p]
                print(f'{fps:3d}fps pitch {p:+4.0f}: worst frame ' + ' '.join(f'{r[2]:4.1f}' for r in rows) + f' | peak {max(r[3] for r in rows):5.0f} acc {max(r[4] for r in rows):6.0f}', flush=True)
