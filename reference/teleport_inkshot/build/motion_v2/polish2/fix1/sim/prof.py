import math, sys
import numpy as np
from up import *
def prof(kw, stage, spot, heading, pitch, cursor=(0.0,0.0), fps=60):
    f = FITS[stage]; dt = 1/fps
    goal = C.look_goal(f, cursor)
    g = gameplay_facing(spot, heading, pitch)
    st = STAGES[stage]
    cs = corners(st)
    centre = np.array([(st['MinX'] + st['MaxX']) / 2, (st['FloorY'] + st['RoofY']) / 2, (st['MinZ'] + st['MaxZ']) / 2])
    k=0.0; last=None
    while k < 1:
        k = step_open(k, True, crane_dt(dt, True))
        pose, look = C.look_pose(f, goal, C.crane_orbit(k, None))
        e = C.ease(k)
        cf, _ = blend(g, pose, look, e, None, **kw)
        fov = 70 + (C.FOV - 70) * e
        p, h, r = euler_yxz(cf.R)
        x, y, front = F.project(cf, fov, 16/9, centre)
        ys=[F.project(cf, fov, 16/9, c)[1] for c in cs]
        sp = math.degrees(C.rot_angle(last.R, cf.R))/dt if last is not None else 0
        print(f'k {k:.3f} e {e:.3f} pitch {math.degrees(p):7.1f} head {math.degrees(h):7.1f} speed {sp:6.0f} centre y {y:6.2f} box y {min(ys):6.2f}..{max(ys):6.2f} lensY {cf.p[1]:6.1f}')
        last = cf
kw = CANDS[sys.argv[1]]
prof(kw, 'Tidewater', np.array([0,4,0.0]), float(sys.argv[2]), float(sys.argv[3]))
