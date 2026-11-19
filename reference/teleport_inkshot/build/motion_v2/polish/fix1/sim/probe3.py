import math, sys
import numpy as np
from frame import *
add_arc('c', ahead=float(sys.argv[1]) if len(sys.argv) > 1 else 150.0, b0=math.radians(60), b1=math.radians(180))
fn, kw = CANDS['c']
fps = 60
for phi in (0.0, 45.0, 90.0, 135.0, 180.0):
    for sname, spot in SPOTS.items():
        for cursor in CURSORS:
            fr, dt = open_frames(fn, gameplay_cf(spot, phi), cursor, fps, kw)
            prev = None; best = (0, 0, None)
            for i, (a, b) in enumerate(zip(fr, fr[1:])):
                w = C.rot_vec(a['cf'].R, b['cf'].R) / dt
                if prev is not None:
                    acc = math.degrees(np.linalg.norm(w - prev) / dt)
                    if acc > best[0]:
                        best = (acc, b['k'], b['opening'])
                prev = w
            if phi in (0.0, 90.0, 180.0) and cursor == (0.0, 0.0) or best[0] > 13000:
                print(f'phi {phi:5.1f} {sname:9s} cursor {cursor}: peak accel {best[0]:7.0f} at k {best[1]:.3f} opening={best[2]}')
