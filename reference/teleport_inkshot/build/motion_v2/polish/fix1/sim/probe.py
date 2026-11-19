import math, sys
import numpy as np
from frame import *
add_frame('f48', ahead=48.0)
fn, kw = CANDS['f48']
for phi in (0.0, 90.0, 135.0, 180.0):
    for spot_name in ('middle','own base'):
        fr, dt = open_frames(fn, gameplay_cf(SPOTS[spot_name], phi), (0.0,0.0), 60, kw)
        best=None
        for a,b in zip(fr, fr[1:]):
            v = math.degrees(np.linalg.norm(C.rot_vec(a['cf'].R, b['cf'].R))/dt)
            if best is None or v>best[0]:
                pa, ya, _ = euler_yxz(a['cf'].R); pb, yb, _ = euler_yxz(b['cf'].R)
                best=(v, b['k'], b['opening'], math.degrees(pb-pa)/dt, math.degrees(wrap(yb-ya))/dt)
        print(f'phi {phi:5.1f} {spot_name:9s} peak {best[0]:6.0f} deg/s at k {best[1]:.3f} opening={best[2]} pitch rate {best[3]:7.0f} yaw rate {best[4]:7.0f}')
