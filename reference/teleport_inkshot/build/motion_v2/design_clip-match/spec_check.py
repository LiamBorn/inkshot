"""clip-match: the numbers the rewritten MapDiorama specs would pin, computed on the spec's own stages / downs / aspects
(MapDiorama.spec STAGES Tidewater / TestArena / Wide, DOWNS +-Z +-X, ASPECTS 16:9 4:3 21:9 19.5:9 9:16 1:1).
python3 spec_check.py > spec_check.txt"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import camv2 as C  # noqa: E402
M = C.M

STAGES = {
    'Tidewater': dict(MinX=-100, MaxX=100, MinZ=-176, MaxZ=176, FloorY=0, RoofY=20),
    'TestArena': dict(MinX=-68, MaxX=68, MinZ=-100, MaxZ=100, FloorY=2, RoofY=24),
    'Wide': dict(MinX=-220, MaxX=220, MinZ=-60, MaxZ=60, FloorY=-4, RoofY=30),
}
DOWNS = [(0, 0, 1), (0, 0, -1), (1, 0, 0), (-1, 0, 0)]
ASPECTS = [16 / 9, 4 / 3, 21 / 9, 19.5 / 9, 9 / 16, 1.0]
CURSORS = [(0.8, 0), (-0.8, 0), (0, 0.8), (0, -0.8), (0.7, -0.6), (-0.9, 0.9)]
L = dict(C.V2, SpringK=400.0, SpringC=40.0, Smooth=0.03)


def step_run(goal, fps, seconds, state=None):
    st = state or C.new_state()
    for _ in range(int(round(seconds * fps))):
        st = C.step_look(st, goal, 1 / fps, L)
    return st


if __name__ == '__main__':
    print('== safety + room over the spec matrix (worst corner NDC over 8 border cursors x orbit 0/+3 deg; limit 0.98)')
    eight = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]
    worst_all = 0.0
    for name, st in STAGES.items():
        for d in DOWNS:
            for a in ASPECTS:
                f = M.fit(st, d, a)
                w = C.worst(f, st, L, orbits=(0.0, math.radians(3)), cursors=eight)
                wb = C.worst(f, st, L, orbits=(0.0, math.radians(3)))  # the full 64-cursor border
                room = C.look_room(f, st, L)
                m = max(w[0], -w[1], w[2]); mb = max(wb[0], -wb[1], wb[2])
                worst_all = max(worst_all, m)
                flag = '' if room >= 1 else '  <-- room < 1'
                if room < 1 or abs(m - mb) > 1e-6 or d == (0, 0, 1):
                    print(f'   {name:9s} down {d} aspect {a:5.3f}: |x| {w[0]:.3f} y {w[1]:+.3f}..{w[2]:+.3f} (64-cursor max '
                          f'{mb:.3f}) room {room:.3f}{flag}')
    print(f'   worst corner over the matrix (8 cursors): {worst_all:.3f}')
    print()
    print('== the 6 spec cursors at 16:9, every stage and down: settled offsets')
    agg = dict(spot=0.0, spot_px=0.0, turn_ok=True, tilt_ok=True, lookchg=0.0, centre=0.0, slide_err=0.0)
    for name, st in STAGES.items():
        for d in DOWNS:
            f = M.fit(st, d, 16 / 9)
            rest, restLook = C.rest_rig(f)
            for c in CURSORS:
                g = C.look_goal(f, c[0], c[1], L)
                rig, _ = C.look_pose(f, g)
                ground = M.ground_under(f, c[0], c[1])
                gx, gy, _ = C.project(rest, f['Fov'], f['Aspect'], ground)
                nx, ny, _ = C.project(rig, f['Fov'], f['Aspect'], ground)
                spot = math.hypot((nx - gx), (ny - gy))
                spot_px = math.hypot((nx - gx) * 960, (ny - gy) * 540)
                turn = M.dot(rig.look, rest.right)
                tilt = rest.look[1] - rig.look[1]
                if c[0] != 0 and math.copysign(1, turn) != math.copysign(1, c[0]):
                    agg['turn_ok'] = False
                if c[1] != 0 and math.copysign(1, tilt) != math.copysign(1, c[1]):
                    agg['tilt_ok'] = False
                ch = math.degrees(math.acos(max(-1, min(1, M.dot(rest.look, rig.look)))))
                cx, cy, _ = C.project(rig, f['Fov'], f['Aspect'], restLook)
                # the clip's slide: the rest look point sits -PanX * x of the half-width (x) after the look, before the bank
                slide_err = abs(cx - (-L['PanX'] * c[0]))
                agg['spot'] = max(agg['spot'], spot); agg['spot_px'] = max(agg['spot_px'], spot_px)
                agg['lookchg'] = max(agg['lookchg'], ch); agg['centre'] = max(agg['centre'], abs(cx), abs(cy))
                agg['slide_err'] = max(agg['slide_err'], slide_err)
    print('   ', {k: (round(v, 3) if isinstance(v, float) else v) for k, v in agg.items()})
    print('    (spot = NDC distance the ground point under the cursor moves once settled; centre = |NDC| of the rest look'
          ' point after the look; slide_err = |centre x - (-PanX x)|)')
    print()
    print('== springs: goal = lookGoal(Tidewater 16:9, (1, 0.5)); part of the bank done')
    f = M.fit(STAGES['Tidewater'], (0, 0, 1), 16 / 9)
    goal = C.flat_goal(C.look_goal(f, 1, 0.5, L))
    for tt in (0.05, 0.1, 0.15, 0.2, 0.25, 1 / 3, 0.5, 0.6, 1.0):
        a = step_run(goal, 30, tt)['P']['Bank'] / goal['Bank'] if round(tt * 30) == tt * 30 or True else None
        b = step_run(goal, 144, tt)['P']['Bank'] / goal['Bank']
        c60 = step_run(goal, 60, tt)['P']['Bank'] / goal['Bank']
        print(f'   t {tt:5.3f}: 30 fps {a:.4f}  60 fps {c60:.4f}  144 fps {b:.4f}   |30-144| {abs(a - b) * goal["Bank"]:.2e} rad')
    hitch = C.step_look(C.new_state(), goal, 5, L)['P']['Bank'] / goal['Bank']
    print(f'   5 s hitch (clamped 0.25 s): part {hitch:.4f}')
    mx = 0.0
    st = C.new_state()
    for _ in range(120):
        st = C.step_look(st, goal, 1 / 60, L)
        mx = max(mx, st['P']['Bank'] / goal['Bank'])
    print(f'   max part over 2 s at 60 fps (overshoot check): {mx:.6f}')
    back = st
    for _ in range(60):
        back = C.step_look(back, C.flat_goal(dict(Yaw=0.0, Bank=0.0, Pitch=0.0, Pan=(0, 0, 0), Scale=1.0)), 1 / 60, L)
    print(f'   back to the middle after 1 s: bank part {back["P"]["Bank"] / goal["Bank"]:.5f}')
