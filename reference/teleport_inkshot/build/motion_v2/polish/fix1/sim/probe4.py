import math, sys
import numpy as np
from frame import *
add_arc('arc', ahead=150.0, b0=math.radians(60), b1=math.radians(180))
add_arc('arcq', ahead=150.0, b0=math.radians(60), b1=math.radians(180), prof='smoother')
for name in ('turn (live)', 'arc', 'arcq'):
    fn, kw = CANDS[name]
    for phi in (0.0, 90.0):
        fr, dt = open_frames(fn, gameplay_cf(SPOTS['middle'], phi), (0.0, 0.0), 60, kw)
        sp = [math.degrees(np.linalg.norm(C.rot_vec(a['cf'].R, b['cf'].R)) / dt) for a, b in zip(fr, fr[1:])]
        n_open = int(math.ceil((C.OPEN_TIME) * 60))
        print(f'{name:12s} phi {phi:4.0f} open : ' + ' '.join(f'{v:4.0f}' for v in sp[:n_open+1]))
        close = sp[-22:]
        print(f'{name:12s} phi {phi:4.0f} close: ' + ' '.join(f'{v:4.0f}' for v in close))
