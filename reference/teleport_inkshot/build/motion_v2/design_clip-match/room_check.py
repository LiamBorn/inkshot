"""clip-match: the two-stage room guard (turn first, then slide) over the live maps and the spec matrix; worst corner
after the guard over the full 64-cursor border.  python3 room_check.py > room_check.txt"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import camv2 as C, spec_check as S  # noqa: E402
M = C.M
L = dict(C.V2, SpringK=400.0, SpringC=40.0)
def worst_after(f, st, turn, pan, orbit=0.0):
    w = 0.0
    for c in C.BORDER:
        g = C.scale_parts(C.look_goal(f, c[0], c[1], L), turn, pan)
        rig, _ = C.look_pose(f, g, orbit)
        e = C.extents(rig, f, st)
        w = max(w, -e[0], e[1], -e[2], e[3])
    return w
print('== live maps (team 1 / team 2 Down), 16:9 19.5:9 4:3 21:9 1:1')
for name, st in M.STAGES.items():
    for sgn in (1, -1):
        for a in (16/9, 19.5/9, 4/3, 21/9, 1.0):
            down = (0, 0, st['Down'][2] * sgn); f = M.fit(st, down, a)
            t, p = C.look_room2(f, st, L)
            print(f'   {name:15s} down {down[2]:+d} aspect {a:5.3f}: room turn {t:.3f} pan {p:.3f}; worst corner {worst_after(f, st, t, p):.3f}'
                  f' (+3 deg crane orbit {worst_after(f, st, t, p, math.radians(3)):.3f})')
print('== spec matrix')
low = []
for name, st in S.STAGES.items():
    for d in S.DOWNS:
        for a in S.ASPECTS:
            f = M.fit(st, d, a)
            t, p = C.look_room2(f, st, L)
            w = worst_after(f, st, t, p)
            low.append((t, p, w, name, d, a))
            print(f'   {name:9s} down {str(d):10s} aspect {a:5.3f}: turn {t:.3f} pan {p:.3f} worst {w:.3f}')
print('   min turn room %.3f, min pan room %.3f, worst corner after the guard %.3f' % (min(r[0] for r in low), min(r[1] for r in low), max(r[2] for r in low)))
