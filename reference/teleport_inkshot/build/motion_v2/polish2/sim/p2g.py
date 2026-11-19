import math
import numpy as np
import frame_fix1 as F
from frame_fix1 import *
from p2c import blend_fr, R
from p2d import KW
best = (0, None)
for i in range(24):
    phi = 15.0 * i
    for j in range(12):
        land = 30.0 * j
        for cursor in ((0.0, 0.0), (1.0, 0.0)):
            fr, dt = open_frames(blend_fr, gameplay_cf(SPOTS['middle'], phi), cursor, 60, KW,
                                 gameplay_at=flight_gameplay(SPOTS['middle'], phi, land), seed=seed_for(land))
            close = [f for f in fr if not f['opening']]
            # include the last open frame -> first close frame
            idx = fr.index(close[0])
            seq = fr[idx - 1:]
            for a, b in zip(seq, seq[1:]):
                ang = math.degrees(C.rot_angle(a['cf'].R, b['cf'].R))
                if ang > best[0]:
                    best = (ang, (phi, land, cursor, b['k'], b['e'], b['opening']))
print(best)
