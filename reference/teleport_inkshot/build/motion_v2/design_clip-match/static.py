"""clip-match: static checks of the proposed look (no time): screen safety and settled chase, live vs v2 variants.
python3 -I static.py  >  static.txt"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import camv2 as C  # noqa: E402
M = C.M

H = 1080
SNAP = 72


def px_of(nx, ny, W):
    return (nx + 1) / 2 * W, (1 - ny) / 2 * H


def stage_grid(f, st, n=9):
    """Ground points (FloorY) of the stage footprint, as world points, plus their rest NDC (x, y down)."""
    rig, _ = C.rest_rig(f)
    out = []
    for i in range(n):
        for j in range(n):
            x = st['MinX'] + (st['MaxX'] - st['MinX']) * (0.04 + 0.92 * i / (n - 1))
            z = st['MinZ'] + (st['MaxZ'] - st['MinZ']) * (0.04 + 0.92 * j / (n - 1))
            p = (x, st['FloorY'], z)
            nx, ny, ok = C.project(rig, f['Fov'], f['Aspect'], p)
            if ok:
                out.append((p, nx, -ny))
    return out


def settled_marker(f, L, world, cx, cy, room=1.0):
    g = C.scale_goal(C.look_goal(f, cx, cy, L), room)
    rig, _ = C.look_pose(f, g)
    nx, ny, _ = C.project(rig, f['Fov'], f['Aspect'], world)
    return nx, -ny


def chase(f, st, L, W, room=1.0):
    """Cursor parked on a marker's REST screen spot: how far (px) the marker sits from the cursor once settled; and
    how far the cursor must travel past/short of the rest spot to sit on the settled marker (fixed point)."""
    worst, worst_at, fp_worst = 0.0, None, 0.0
    for world, rx, ry in stage_grid(f, st):
        mx, my = settled_marker(f, L, world, rx, ry, room)
        ax, ay = px_of(rx, -ry, W); bx, by = px_of(mx, -my, W)
        d = math.hypot(bx - ax, by - ay)
        if d > worst:
            worst, worst_at = d, (round(rx, 2), round(ry, 2))
        c = (rx, ry)
        for _ in range(40):
            c = settled_marker(f, L, world, c[0], c[1], room)
        cx, cy = px_of(c[0], -c[1], W)
        fp_worst = max(fp_worst, math.hypot(cx - ax, cy - ay))
    return worst, worst_at, fp_worst


def centre_slide(f, L, W):
    _, centre = M.place(f['Center'], f['Down'], f['Distance'], f['Shift'], 0, f['Pitch'])
    out = []
    for c in [(1, 0), (0.7, 0), (0, 1), (0, -1)]:
        g = C.look_goal(f, c[0], c[1], L)
        rig, _ = C.look_pose(f, g)
        nx, ny, _ = C.project(rig, f['Fov'], f['Aspect'], centre)
        out.append((c, round(nx * W / 2), round(-ny * H / 2)))
    return out


def lookvec_change(f, L, c):
    rest, _ = C.rest_rig(f)
    g = C.look_goal(f, c[0], c[1], L)
    rig, _ = C.look_pose(f, g)
    return math.degrees(math.acos(max(-1, min(1, M.dot(rest.look, rig.look)))))


ASPECTS = [('16:9', 1920), ('19.5:9', 2340), ('4:3', 1440)]

if __name__ == '__main__':
    variants = [
        ('LIVE 11yaw/5/pan.17/zoom.04', C.LIVE),
        ('V2 bank17.4/pitch13/panX.09/panY0', C.V2),
        ('V2 panY .09', dict(C.V2, PanY=0.09)),
        ('V2 panY .05', dict(C.V2, PanY=0.05)),
        ('V2 panX 0', dict(C.V2, PanX=0.0)),
        ('V2 pitch 10', dict(C.V2, Pitch=math.radians(10))),
        ('V2 bank linear to 1 (knee 1)', dict(C.V2, Knee=1.0)),
        ('V2 as yaw (17.4 yaw, no bank)', dict(C.V2, Yaw=math.radians(17.4), Bank=0.0)),
    ]
    print('== response curve s(v) (knee 0.7): v, s, bank deg, pitch deg')
    for v in (0.1, 0.35, 0.5, 0.7, 0.8, 0.9, 0.96, 1.0):
        s = C.curve(v, 0.7)
        print(f'  {v:4.2f}  {s:.4f}  {17.4 * s:5.2f}  {13 * s:5.2f}')
    print()
    print('== screen safety: worst stage-box corner over the border cursors (NDC; limit 1), crane orbit 0 and +3 deg')
    for vn, L in variants:
        print(f'-- {vn}')
        for an, W in ASPECTS:
            for name, st in M.STAGES.items():
                for sgn in (1, -1):
                    down = (0, 0, st['Down'][2] * sgn)
                    f = M.fit(st, down, W / H)
                    w0 = C.worst(f, st, L, orbits=(0.0, math.radians(3), math.radians(-3)))
                    if w0 is None:
                        print(f'   {an:7s} {name:15s} down {down[2]:+d}: corner behind the lens'); continue
                    room = C.look_room(f, st, L) if not L.get('Live') else float('nan')
                    print(f'   {an:7s} {name:15s} down {down[2]:+d}: |x| {w0[0]:.3f}  y {w0[1]:+.3f}..{w0[2]:+.3f}  '
                          f'worst at {w0[3]}  room {room:.3f}')
    print()
    print(f'== settled chase at 1080p (cursor parked on a stage ground point, 9x9 grid; snap {SNAP} px): '
          'max px, where (rest NDC x, y-down), fixed-point travel max px')
    for vn, L in variants:
        rows = []
        for an, W in ASPECTS:
            for name, st in M.STAGES.items():
                f = M.fit(st, st['Down'], W / H)
                w, at, fp = chase(f, st, L, W)
                rows.append((an, name, w, at, fp))
        worst = max(r[2] for r in rows)
        print(f'-- {vn}: worst {worst:.0f} px')
        for an, name, w, at, fp in rows:
            print(f'   {an:7s} {name:15s} chase {w:5.1f} px at {at}  fixed-point {fp:5.1f} px')
    print()
    print('== stage centre slide on screen (px at 1080p, x right / y down) for cursors (1,0) (0.7,0) (0,1) (0,-1); Tidewater')
    st = M.STAGES['TidewaterPlaza']
    for vn, L in variants[:2]:
        for an, W in ASPECTS:
            f = M.fit(st, st['Down'], W / H)
            print(f'   {vn:36s} {an:7s}', centre_slide(f, L, W))
    print('   clip: -4.6 %W per unit x = -88 px at x=1, -62 px at x=0.7 (1920 wide); y < 1 %W')
    print()
    print('== look-vector change (deg) at the MapDiorama spec cursors (Tidewater 16:9); spec limit today 16')
    f = M.fit(st, st['Down'], 16 / 9)
    for vn, L in variants[:2]:
        print('   ', vn, [(c, round(lookvec_change(f, L, c), 1)) for c in
                         [(0.8, 0), (-0.8, 0), (0, 0.8), (0, -0.8), (0.7, -0.6), (-0.9, 0.9), (1, 1)]])
    print()
    print('== on-screen meaning of the bank at pitch 55 (orthographic): floor shear k = tan(g)cos(th), wall lean '
          'atan(tan(g)/cos(th)); clip at th 66.4')
    for x in (0.35, 0.7, 1.0):
        g = math.radians(17.4 * C.curve(x, 0.7))
        th = math.radians(55)
        gc = math.radians(17.4 * x); thc = math.radians(66.4)
        print(f'   x {x:4.2f}: v2 bank {math.degrees(g):5.2f}  shear {math.tan(g) * math.cos(th):.3f}  lean '
              f'{math.degrees(math.atan(math.tan(g) / math.cos(th))):4.1f} | clip (linear) bank {17.4 * x:5.2f} shear '
              f'{math.tan(gc) * math.cos(thc):.3f} lean {math.degrees(math.atan(math.tan(gc) / math.cos(thc))):4.1f}')
    print('   live yaw 11 at x=1: short edges rotate %.1f deg, long edges %.1f deg on screen, walls stay upright' % (
        math.degrees(math.atan(math.tan(math.radians(11)) * math.sin(math.radians(55)))),
        math.degrees(math.atan(math.tan(math.radians(11)) / math.sin(math.radians(55))))))
