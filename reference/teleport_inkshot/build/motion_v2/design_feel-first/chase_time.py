"""Chase over time (1920x1080, 60 fps): the mouse flicks in 0.15 s from the middle onto a marker on the floor and
stops. How far does that marker sit from the cursor while the look settles (and once settled)? Live Look-to
(yaw/pan/zoom springs, k42 c12) vs feel-first Tilt candidates. Writes chase_time.json."""
import json, math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import tilt as T
from timing import minjerk, live_step
M = T.M
W, H, FPS = 1920, 1080, 60

def live_run(f, st, start, end, secs=1.5):
    marker = M.ground_under(f, end[0], end[1])
    keys = ('Yaw', 'Pitch', 'PX', 'PZ', 'Scale')
    s = {k: (0.0 if k != 'Scale' else 1.0, 0.0) for k in keys}
    out = []
    for i in range(int(secs * FPS)):
        t = i / FPS
        c = (minjerk(t, 0, 0.15, start[0], end[0]), minjerk(t, 0, 0.15, start[1], end[1]))
        g = M.look_goal(f, c[0], c[1])
        goal = dict(Yaw=g['Yaw'], Pitch=g['Pitch'], PX=g['Pan'][0], PZ=g['Pan'][2], Scale=g['Scale'])
        for k in keys:
            s[k] = live_step(s[k], goal[k], 1 / FPS, 42, 12)
        lk = dict(Yaw=s['Yaw'][0], Pitch=s['Pitch'][0], Pan=(s['PX'][0], 0, s['PZ'][0]), Scale=s['Scale'][0])
        cam, _ = M.look_pose(f, lk)
        x, y, _ = M.project(cam, f['Fov'], f['Aspect'], marker)
        out.append((t + 1 / FPS, math.hypot((x - c[0]) * W / 2, (-y - c[1]) * H / 2)))
    return out

def tilt_run(f, st, start, end, cfg, secs=1.5):
    fr = T.frame(f, st); sig = T.safety_sigma(f, st, fr, cfg)
    marker = M.ground_under(f, end[0], end[1])
    s = T.new_state(); s['L'] = list(start); s['P'] = list(start)
    out = []
    for i in range(int(secs * FPS)):
        t = i / FPS
        c = (minjerk(t, 0, 0.15, start[0], end[0]), minjerk(t, 0, 0.15, start[1], end[1]))
        s = T.step_look(s, c, 1 / FPS, cfg)
        rc, _ = T.tilt_pose(f, fr, s['P'][0], s['P'][1], sig, cfg)
        x, y, _ = T.project(rc, f['Fov'], f['Aspect'], marker)
        out.append((t + 1 / FPS, math.hypot((x - c[0]) * W / 2, (-y - c[1]) * H / 2)))
    return out

if __name__ == '__main__':
    st = M.STAGES['TidewaterPlaza']; f = M.fit(st, st['Down'], W / H); fr = T.frame(f, st)
    targets = {'stage right edge': (fr['MidX'] + 0.95 * fr['HalfX'], 0.0), 'near-right base': (fr['MidX'] + 0.7 * fr['HalfX'], 0.6),
               'far-left': (fr['MidX'] - 0.8 * fr['HalfX'], -0.6)}
    cands = {'proposed': dict(T.TILT), 'snappier tau.03 w12': dict(T.TILT, Tau=0.03, OmegaX=12.0, OmegaY=12.0),
             'softer tau.06 w6.5': dict(T.TILT, Tau=0.06, OmegaX=6.5, OmegaY=6.5)}
    res = {}
    for tn, end in targets.items():
        rows = {'live': live_run(f, st, (0.0, 0.0), end)}
        for cn, cfg in cands.items():
            rows[cn] = tilt_run(f, st, (0.0, 0.0), end, cfg)
        res[tn] = {}
        for cn, r in rows.items():
            after = [d for t, d in r if t - 1 / FPS >= 0.15]
            res[tn][cn] = dict(max_after_stop_px=round(max(after), 1), at_0_3s=round([d for t, d in r if t >= 0.45][0], 1), settled_px=round(r[-1][1], 1))
            print(f'{tn:16s} {cn:20s} marker-to-cursor after the stop: max {max(after):5.1f}px, 0.3 s after {res[tn][cn]["at_0_3s"]:5.1f}px, settled {r[-1][1]:5.1f}px')
    json.dump(res, open(os.path.join(HERE, 'chase_time.json'), 'w'), indent=1)
