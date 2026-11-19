"""Chase / drift numbers for the live Look (1920x1080): how far the spot under the cursor and the stage centre move on
screen once the look settles, and where a cursor must end up to reach a marker (fixed point)."""
import math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mapcam as M
from limits import ok_all

W, H = 1920, 1080
def px(nx, ny): return ((nx + 1) / 2 * W, (1 - ny) / 2 * H)

def settle_screen(f, world, cx, cy, L):
    g = M.look_goal(f, cx, cy, L); cam, _ = M.look_pose(f, g)
    x, y, _ = M.project(cam, f['Fov'], f['Aspect'], world)
    return x, y

if __name__ == '__main__':
    variants = [('live 11/5/0.17/0.04', M.LOOK), ('pan 0.08', dict(M.LOOK, Pan=0.08)), ('pan 0', dict(M.LOOK, Pan=0.0)),
                ('rot only x2 (22/10, pan 0, zoom 0)', dict(Yaw=math.radians(22), Pitch=math.radians(10), Pan=0.0, Zoom=0.0))]
    for name, st in M.STAGES.items():
        f = M.fit(st, st['Down'], W / H)
        _, centre = M.place(f['Center'], f['Down'], f['Distance'], f['Shift'], 0, f['Pitch'])
        print(f'== {name} 16:9')
        for vn, L in variants:
            rows = []
            for c in [(0.8, 0), (1, 0), (0, 0.8), (0, -0.8), (0.8, -0.8)]:
                g = M.ground_under(f, c[0], c[1])
                gx, gy = settle_screen(f, g, c[0], c[1], L)
                ax, ay = px(c[0], -c[1]); bx, by = px(gx, gy)
                sx, sy = settle_screen(f, centre, c[0], c[1], L)
                cxp, cyp = px(sx, sy)
                rows.append(f'c{c}: spot moves {math.hypot(bx-ax, by-ay):4.0f}px, centre moves ({cxp-960:+4.0f},{cyp-540:+4.0f})px')
            print(f'  {vn:34s} ' + ' | '.join(rows))
        # fixed point: a marker on the floor whose rest position is r (NDC, y down); where must the cursor be to sit on it
        L = M.LOOK
        for r in [(0.9, 0), (0.6, 0), (0, 0.85), (0, -0.85), (0.8, -0.7)]:
            world = M.ground_under(f, r[0], r[1])
            c = r
            for _ in range(60):
                x, y = settle_screen(f, world, c[0], c[1], L)
                c = (x, -y)
            print(f'  live: marker at rest {r} -> cursor must settle at ({c[0]:+.3f},{c[1]:+.3f}) NDC; travel short by '
                  f'{(abs(r[0])-abs(c[0]))*W/2:+.0f}px x, {(abs(r[1])-abs(c[1]))*H/2:+.0f}px y')
