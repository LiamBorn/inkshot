"""Orbit / tilt limits before a stage-box corner leaves the screen (uses mapcam.py, the MapCamera port)."""
import math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mapcam as M

def lk(yaw=0.0, pitch=0.0, pan=(0.0, 0.0, 0.0), scale=1.0):
    return dict(Yaw=yaw, Pitch=pitch, Pan=pan, Scale=scale)

def inside(cam, f, st, lim=(1, -1, 1)):
    e = M.extents(cam, f, st)
    return e is not None and e[0] >= -lim[0] and e[1] <= lim[0] and e[2] >= lim[1] and e[3] <= lim[2]

def scan(f, st, make, vmax, step):
    v = 0.0
    while v + step <= vmax + 1e-12:
        cam, _ = M.look_pose(f, make(v + step))
        if not inside(cam, f, st): return v
        v += step
    return v

BORDER = [(i/8, -1) for i in range(-8, 9)] + [(i/8, 1) for i in range(-8, 9)] + [(-1, i/8) for i in range(-8, 9)] + [(1, i/8) for i in range(-8, 9)]

def ok_all(f, st, yaw_deg, pitch_deg, pan, zoom, cursors=BORDER):
    L = dict(Yaw=math.radians(yaw_deg), Pitch=math.radians(pitch_deg), Pan=pan, Zoom=zoom)
    for c in cursors:
        g = M.look_goal(f, c[0], c[1], L)
        cam, _ = M.look_pose(f, g)
        if not inside(cam, f, st): return False
    return True

def worst(f, st, yaw_deg, pitch_deg, pan, zoom, cursors=BORDER):
    L = dict(Yaw=math.radians(yaw_deg), Pitch=math.radians(pitch_deg), Pan=pan, Zoom=zoom)
    wx, wb, wt, arg = 0, 0, 0, None
    for c in cursors:
        g = M.look_goal(f, c[0], c[1], L)
        cam, _ = M.look_pose(f, g)
        e = M.extents(cam, f, st)
        if e[2] < wb: arg = c
        wx, wb, wt = max(wx, -e[0], e[1]), min(wb, e[2]), max(wt, e[3])
    return wx, wb, wt, arg

if __name__ == '__main__':
    print('== rest fit and pure rotations (no pan / zoom), team-1 side; limit = NDC +-1 (screen edge)')
    for an, a in M.ASPECTS:
        for name, st in M.STAGES.items():
            f = M.fit(st, st['Down'], a)
            cam, _ = M.look_pose(f, lk())
            e = M.extents(cam, f, st)
            yaw = min(scan(f, st, lambda v: lk(yaw=v), math.pi, math.radians(0.5)), scan(f, st, lambda v: lk(yaw=-v), math.pi, math.radians(0.5)))
            flat = scan(f, st, lambda v: lk(pitch=-v), M.PITCH - math.radians(5), math.radians(0.25))
            steep = scan(f, st, lambda v: lk(pitch=v), math.radians(89) - M.PITCH, math.radians(0.25))
            print(f'{an:7s} {name:15s} dist {f["Distance"]:6.0f} shift {f["Shift"]:6.1f} rest x {e[0]:.2f}..{e[1]:.2f} y {e[2]:.2f}..{e[3]:.2f}'
                  f' | pure yaw {math.degrees(yaw):5.1f} | flatter {math.degrees(flat):4.1f} steeper {math.degrees(steep):4.1f}')
    print()
    print('== current Look (Yaw 11, Pitch 5, Pan 0.17, Zoom 0.04): worst corner over border cursors, and split by part (16:9)')
    for name, st in M.STAGES.items():
        f = M.fit(st, st['Down'], 16/9)
        print(name, 'full worst |x| %.3f y %.3f..%.3f at cursor %s' % worst(f, st, 11, 5, 0.17, 0.04))
        for c in [(0, -1), (0, 1), (1, 0), (1, -1), (1, 1), (0.8, 0), (0, -0.8)]:
            g = M.look_goal(f, *c)
            row = []
            for k, l in (('full', g), ('rot', lk(g['Yaw'], g['Pitch'])), ('pan', lk(pan=g['Pan'])), ('zoom', lk(scale=g['Scale']))):
                cam, _ = M.look_pose(f, l); e = M.extents(cam, f, st)
                row.append(f'{k} y {e[2]:+.2f}..{e[3]:+.2f} x {e[0]:+.2f}..{e[1]:+.2f}')
            pm = math.hypot(g['Pan'][0], g['Pan'][2])
            print(f'   cursor {c}  pan {pm:5.1f} studs | ' + ' | '.join(row))
    print()
    print('== largest Yaw (deg) keeping every corner on screen for every border cursor, Pitch = Yaw x 5/11, by pan / zoom')
    combos = [(0, 0), (0.04, 0), (0.08, 0), (0.08, 0.04), (0.12, 0), (0.17, 0), (0.17, 0.04)]
    print('aspect  map             ' + ' '.join(f'p{p:.2f}z{z:.2f}' for p, z in combos))
    for an, a in M.ASPECTS:
        for name, st in M.STAGES.items():
            f = M.fit(st, st['Down'], a)
            cells = []
            for p, z in combos:
                if not ok_all(f, st, 0, 0, p, z):
                    cells.append('   OFF@0  '); continue
                y = 0.0
                while y < 90 and ok_all(f, st, y + 0.5, (y + 0.5) * 5 / 11, p, z): y += 0.5
                cells.append(f'  {y:5.1f}   ')
            print(f'{an:7s} {name:15s}' + ''.join(cells))
    print()
    print('== separate axes, pan 0 / zoom 0: largest Yaw alone (pitch 0) and Pitch alone (yaw 0) over the border cursors')
    for an, a in M.ASPECTS:
        for name, st in M.STAGES.items():
            f = M.fit(st, st['Down'], a)
            y = 0.0
            while y < 90 and ok_all(f, st, y + 0.5, 0, 0, 0): y += 0.5
            p = 0.0
            while p < 34 and ok_all(f, st, 0, p + 0.5, 0, 0): p += 0.5
            yp = 0.0
            while yp < 90 and ok_all(f, st, yp + 0.5, 12, 0, 0): yp += 0.5
            print(f'{an:7s} {name:15s} yaw alone {y:5.1f} | pitch alone {p:5.1f} (34 = scan cap at 89 deg) | yaw with pitch 12: {yp:5.1f}')
