import math, sys
import numpy as np
from frame import *
ahead = float(sys.argv[1]) if len(sys.argv) > 1 else 250.0
add_frame('c', ahead=ahead, param='smooth')
fn, kw = CANDS['c']
for phi in (0.0, 45.0, 90.0, 112.5, 135.0, 157.5, 180.0):
    for cursor in CURSORS:
        fr, dt = open_frames(fn, gameplay_cf(SPOTS['middle'], phi), cursor, 60, kw)
        best=None
        for a,b in zip(fr, fr[1:]):
            v = math.degrees(np.linalg.norm(C.rot_vec(a['cf'].R, b['cf'].R))/dt)
            if best is None or v>best[0]:
                pa, ya, _ = euler_yxz(a['cf'].R); pb, yb, _ = euler_yxz(b['cf'].R)
                best=(v, b['k'], b['opening'], math.degrees(pb-pa)/dt, math.degrees(wrap(yb-ya))/dt, math.degrees(b['turn']) if b.get('turn') is not None else 0)
        print(f'phi {phi:5.1f} cursor {cursor} peak {best[0]:6.0f} deg/s at k {best[1]:.3f} opening={best[2]} pitch {best[3]:6.0f} yaw {best[4]:6.0f} turn {best[5]:6.1f}')
