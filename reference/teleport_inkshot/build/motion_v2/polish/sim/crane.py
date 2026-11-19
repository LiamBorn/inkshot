"""Crane rotation path: after/ blend vs candidates, 16 facings x 4 spots x 3 cursors x 30/60/144 fps, open + close.
python3 -I crane.py > crane.txt"""
import math
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cam as C  # noqa: E402

STAGE = C.STAGES['Tidewater']
DOWN = np.array([0.0, 0.0, 1.0])
FIT = C.fit(STAGE, DOWN, 16 / 9)
SPOTS = {'own base': (0, 4, 150), 'middle': (0, 4, 0), 'enemy side': (0, 4, -150), 'side': (80, 4, 60)}
CURSORS = [(0.0, 0.0), (1.0, 0.0), (-0.8, -0.6)]


def gameplay_cf(spot, phi_deg, pitch_deg=-12.0):
    phi = math.radians(phi_deg)
    fwd = np.array([math.sin(phi) * 0 - math.sin(phi), 0.0, -math.cos(phi)])  # yaw phi from forward (-Z)
    fwd = np.array([-math.sin(phi), 0.0, -math.cos(phi)])
    p = math.radians(pitch_deg)
    look = fwd * math.cos(p) + np.array([0, 1.0, 0]) * math.sin(p)
    char = np.array(spot, float)
    eye = char + np.array([0, 5.0, 0]) - fwd * 11
    return C.look_at(eye, eye + look * 10)


def run(blend, gameplay, cursor, fps, mode=None, close=True):
    dt = 1 / fps
    k, since, look, hint = 0.0, None, C.new_look(), None
    goal = C.look_goal(FIT, cursor)
    frames = []
    n_open = int(math.ceil((C.OPEN_TIME + 0.35) * fps))
    n_close = int(math.ceil((C.CLOSE_TIME + 0.05) * fps)) if close else 0
    for i in range(n_open + n_close):
        opening = i < n_open
        k = min(1.0, k + min(dt, C.CRANE['MaxDt']) / C.OPEN_TIME) if opening else max(0.0, k - dt / C.CLOSE_TIME)
        if k <= 0:
            frames.append((gameplay.R, 0.0))
            break
        look = C.step_look(look, goal, dt)
        if since is not None:
            since += min(dt, 0.1)
        elif k >= 1:
            since = 0.0
        pose, target = C.look_pose(FIT, look['P'], C.crane_orbit(k, since))
        e = C.ease(k)
        if mode is None:
            cf = blend(gameplay, pose, target, e)
            hint = None
        else:
            cf, hint = blend(gameplay, pose, target, e, hint, mode)
        frames.append((cf.R, e))
    return frames, dt


def metrics(frames, dt):
    worst, wv, wa = 0.0, 0.0, 0.0
    prev_w = None
    for (Ra, _), (Rb, _) in zip(frames, frames[1:]):
        w = C.rot_vec(Ra, Rb) / dt
        ang = np.linalg.norm(w) * dt
        worst = max(worst, ang)
        wv = max(wv, np.linalg.norm(w))
        if prev_w is not None:
            wa = max(wa, np.linalg.norm(w - prev_w) / dt)
        prev_w = w
    return math.degrees(worst), math.degrees(wv), math.degrees(wa)


def step85(blend, gameplay, cursor, mode=None):
    """Angular speed just below / above e = 0.85 on a settled stage pose (2000 fps sampling of the crane)."""
    look = C.new_look()
    goal = C.look_goal(FIT, cursor)
    for _ in range(120):
        look = C.step_look(look, goal, 1 / 60)
    k85 = C.uneased(0.85)
    pose, target = C.look_pose(FIT, look['P'], C.crane_orbit(k85, None))
    out = []
    for k0 in (k85 - 0.004, k85 + 0.002):
        ks = (k0, k0 + 0.002)
        Rs = []
        for k in ks:
            if mode is None:
                Rs.append(blend(gameplay, pose, target, C.ease(k)).R)
            else:
                Rs.append(blend(gameplay, pose, target, C.ease(k), None, mode)[0].R)
        out.append(C.rot_angle(Rs[0], Rs[1]) / (0.002 * C.OPEN_TIME))
    return math.degrees(out[0]), math.degrees(out[1])


if __name__ == '__main__':
    cands = [('after/ (live V2)', C.blend_old, None), ('euler e', C.blend_new, 'e'), ('euler smoothstep(k)', C.blend_new, 'smooth'),
             ('slerp e', C.blend_slerp, 'e')]
    phis = [i * 22.5 for i in range(16)]
    for fps in (30, 60, 144):
        print(f'== {fps} fps: worst over 16 facings x {len(SPOTS)} spots x {len(CURSORS)} cursors (open then close)')
        for name, fn, mode in cands:
            rows = []
            for spot_name, spot in SPOTS.items():
                for cursor in CURSORS:
                    for phi in phis:
                        g = gameplay_cf(spot, phi)
                        frames, dt = run(fn, g, cursor, fps, mode)
                        rows.append((metrics(frames, dt), spot_name, cursor, phi))
            wf = max(rows, key=lambda r: r[0][0])
            wv = max(rows, key=lambda r: r[0][1])
            wa = max(rows, key=lambda r: r[0][2])
            # typical: facing away (phi 0) in the middle, centre cursor
            typ = [r for r in rows if r[1] == 'middle' and r[2] == (0.0, 0.0) and r[3] == 0][0][0]
            base = [r for r in rows if r[1] == 'own base' and r[3] == 180.0]
            bw = max(b[0][0] for b in base)
            print(f'  {name:22s} max/frame {wf[0][0]:6.1f} deg ({wf[1]}, {wf[2]}, phi {wf[3]:.1f}) | peak {wv[0][1]:7.0f} deg/s '
                  f'| peak accel {wa[0][2]:8.0f} deg/s^2 | facing own base {bw:5.1f} deg/frame | facing away (middle) '
                  f'{typ[0]:4.1f} deg/frame {typ[1]:5.0f} deg/s {typ[2]:6.0f} deg/s^2')
    print()
    print('== angular speed (deg/s of crane time, cubic ease, 0.42 s) just below / above e = 0.85, settled tray at cursor (1, 0)')
    for name, fn, mode in cands:
        for phi in (0, 90, 180):
            g = gameplay_cf(SPOTS['middle'], phi)
            a, b = step85(fn, g, (1.0, 0.0), mode)
            print(f'  {name:22s} phi {phi:5.1f}: {a:7.1f} -> {b:7.1f}  (x{b / a:.2f})')
