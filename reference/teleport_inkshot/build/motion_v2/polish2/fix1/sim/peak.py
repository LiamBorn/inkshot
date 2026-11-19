import math, sys
import numpy as np
from up import *
def where(kw, pitch, fps):
    best = (0,)
    f = FITS['Tidewater']; dt = 1/fps
    for i in range(16):
        for si, spot in enumerate(SPOTS3):
            for ci, cursor in enumerate(CURSORS3):
                goal = C.look_goal(f, cursor)
                g = gameplay_facing(spot, 22.5*i, pitch)
                open_frames = math.ceil((OPEN_TIME + 0.3) * fps)
                k, since, turn, last = 0.0, None, None, None
                for frame in range(1, open_frames + math.ceil((CLOSE_TIME + 0.05) * fps) + 1):
                    opening = frame <= open_frames
                    k = step_open(k, opening, crane_dt(dt, opening))
                    if since is not None: since += dt
                    elif k >= 1: since = 0.0
                    pose, look = C.look_pose(f, goal, C.crane_orbit(k, since))
                    cf, turn = blend(g, pose, look, C.ease(k), turn, **kw)
                    if last is not None:
                        sp = math.degrees(C.rot_angle(last.R, cf.R))/dt
                        if sp > best[0]:
                            p1,h1,_ = euler_yxz(last.R); p2,h2,_ = euler_yxz(cf.R)
                            best = (sp, 22.5*i, si, ci, 'open' if opening else 'close', round(k,3), math.degrees(p2-p1)/dt, math.degrees(wrap(h2-h1))/dt)
                    last = cf
                    if k <= 0 and not opening: break
    return best
kw = CANDS[sys.argv[1]]
for p in [float(x) for x in sys.argv[2].split(',')]:
    print(p, where(kw, p, int(sys.argv[3]) if len(sys.argv) > 3 else 60))
