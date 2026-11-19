import math, sys
import numpy as np
sys.path.insert(0, '.')
import frame_fix1 as F
from frame_fix1 import *
fn, kw = F.CANDS['lookat (pre-polish)']
for phi in (0.0, 45.0, 90.0, 135.0, 157.5, 180.0):
    for cursor in ((0.0, 0.0), (1.0, 0.0)):
        fr, dt = open_frames(fn, gameplay_cf(SPOTS['middle'], phi), cursor, 60, kw)
        best = None
        for a, b in zip(fr, fr[1:]):
            v = math.degrees(np.linalg.norm(C.rot_vec(a['cf'].R, b['cf'].R)) / dt)
            if best is None or v > best[0]:
                best = (v, b['e'], b['k'], b['opening'])
        print(f'phi {phi:6.1f} cursor {cursor} peak {best[0]:7.0f} deg/s at e {best[1]:.3f} k {best[2]:.3f} opening={best[3]}')
