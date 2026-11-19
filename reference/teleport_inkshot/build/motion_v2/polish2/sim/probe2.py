import math, sys
import numpy as np
import frame_fix1 as F
from frame_fix1 import *
fn, kw = F.CANDS['lookat (pre-polish)']
for phi in (0.0, 90.0):
    fr, dt = open_frames(fn, gameplay_cf(SPOTS['middle'], phi), (0.0, 0.0), 60, kw)
    for a, b in zip(fr, fr[1:]):
        v = math.degrees(np.linalg.norm(C.rot_vec(a['cf'].R, b['cf'].R)) / dt)
        pa = math.degrees(math.asin(a['cf'].look[1])); pb = math.degrees(math.asin(b['cf'].look[1]))
        print(f'phi {phi:5.1f} {"open " if b["opening"] else "close"} k {b["k"]:.3f} e {b["e"]:.4f} speed {v:7.1f} pitch {pb:6.1f}')
