import math
import numpy as np
import frame_fix1 as F
from frame_fix1 import *
from p2c import blend_fr, R
from p2d import KW
import sys
facing, land = float(sys.argv[1]), float(sys.argv[2])
cursor = (float(sys.argv[4]) if len(sys.argv) > 4 else 0.0, 0.0)
kw = dict(KW)
if len(sys.argv) > 3:
    kw.update(eval(sys.argv[3]))
fr, dt = open_frames(blend_fr, gameplay_cf(SPOTS['middle'], facing), cursor, 60, kw,
                     gameplay_at=flight_gameplay(SPOTS['middle'], facing, land), seed=seed_for(land))
close = [f for f in fr if not f['opening']]
prev = None
for f in close:
    look = f['cf'].look
    h = math.degrees(math.atan2(-look[0], -look[2])); p = math.degrees(math.asin(look[1]))
    s = '' if prev is None else f"{math.degrees(C.rot_angle(prev['cf'].R, f['cf'].R)):5.1f}"
    print(f"k {f['k']:.3f} e {f['e']:.3f} heading {h:7.1f} pitch {p:6.1f} turn {math.degrees(f['turn']) if f.get('turn') is not None else 0:7.1f} step {s}")
    prev = f
