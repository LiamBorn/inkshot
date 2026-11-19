"""Judge pass (motion v2 FINAL): numbers for DESIGN.md and the rewritten specs.
  1. lookRoom over 16 border cursors (+ the 5x5 chase guard) on the live maps and the spec matrix
  2. the final filter (k256 c32, Smooth 0.04) on the spec's spring checks
  3. the crane blend's roll: today (world-up lookAt), clip-match's up-vector lerp, and the final roll carry
python3 final_check.py > final_check.txt"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
CM = os.path.join(os.path.dirname(HERE), 'design_clip-match')
sys.path.insert(0, CM)
import numpy as np  # noqa: E402
from scipy.spatial.transform import Rotation as R, Slerp  # noqa: E402
import camv2 as C  # noqa: E402
import spec_check as SC  # noqa: E402
M = C.M

FINAL = dict(C.V2, SpringK=256.0, SpringC=32.0, Smooth=0.04)
HALF = [(-0.5, -1), (0.5, -1), (-0.5, 1), (0.5, 1), (-1, -0.5), (-1, 0.5), (1, -0.5), (1, 0.5)]
SIXTEEN = C.EIGHT + HALF


def inside16(f, st, L, turn, pan, limit=0.98):
    for c in SIXTEEN:
        g = C.scale_parts(C.look_goal(f, c[0], c[1], L), turn, pan)
        rig, _ = C.look_pose(f, g)
        e = C.extents(rig, f, st)
        if e is None or max(-e[0], e[1], -e[2], e[3]) > limit:
            return False
    return True


def room16(f, st, L, chase=64.0):
    pts = C.footprint(f, st)
    ok = lambda t, p: inside16(f, st, L, t, p) and C.chase1080(f, st, L, t, p, pts) <= chase  # noqa: E731
    if ok(1.0, 1.0):
        return 1.0, 1.0
    if not ok(1.0, 0.0):
        lo, hi = 0.0, 1.0
        for _ in range(10):
            mid = (lo + hi) / 2
            lo, hi = (mid, hi) if ok(mid, 0.0) else (lo, mid)
        return lo, 0.0
    lo, hi = 0.0, 1.0
    for _ in range(10):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if ok(1.0, mid) else (lo, mid)
    return 1.0, lo


def worst_border(f, st, L, turn, pan, orbit=0.0):
    w = 0.0
    for c in C.BORDER:
        g = C.scale_parts(C.look_goal(f, c[0], c[1], L), turn, pan)
        rig, _ = C.look_pose(f, g, orbit)
        e = C.extents(rig, f, st)
        w = max(w, -e[0], e[1], -e[2], e[3])
    return w


# ------------------------------------------------------------------ crane blend (Roblox CFrame semantics in numpy)
def look_at(eye, target, up=(0.0, 1.0, 0.0)):
    look = np.asarray(target, float) - np.asarray(eye, float); look /= np.linalg.norm(look)
    right = np.cross(look, up); right /= np.linalg.norm(right)
    upv = np.cross(right, look)
    return np.column_stack([right, upv, -look])  # columns: Right, Up, Back (= -Look)


def roll_of(m):
    look = -m[:, 2]
    flat = look_at((0, 0, 0), look)
    rel = flat.T @ m
    return math.atan2(rel[1, 0], rel[0, 0])


def rz(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.0]])


def slerp(a, b, t):
    return Slerp([0, 1], R.from_matrix([a, b]))([t]).as_matrix()[0]


def blend(g_pos, g_rot, s_pos, s_rot, s_look, t, mode):
    up = t + 0.35 * t * (1 - t)
    pos = np.array([g_pos[0] + (s_pos[0] - g_pos[0]) * t, g_pos[1] + (s_pos[1] - g_pos[1]) * up,
                    g_pos[2] + (s_pos[2] - g_pos[2]) * t])
    ahead = g_pos + (-g_rot[:, 2]) * 48
    look = ahead + (np.asarray(s_look) - ahead) * t
    if mode == 'today':
        rot = look_at(pos, look)
    elif mode == 'uplerp':
        rot = look_at(pos, look, (1 - t) * np.array([0, 1.0, 0]) + t * s_rot[:, 1])
    else:  # 'carry': world-up lookAt, then the stage pose's own roll x t about the look axis
        rot = look_at(pos, look) @ rz(roll_of(s_rot) * t)
    if t < 0.15:
        rot = slerp(g_rot, rot, t / 0.15)
    if t > 0.85:
        rot = slerp(rot, s_rot, (t - 0.85) / 0.15)
    return rot


def rig_matrix(rig):
    return np.column_stack([rig.right, rig.up, -np.asarray(rig.look)])


if __name__ == '__main__':
    print('== 1. lookRoom (16 border cursors, corners within 0.98 NDC; 5x5 floor chase <= 64 px at 1080p)')
    print('   live maps (both teams): room, worst corner over the 64-cursor border at orbit 0 / +3 deg')
    for name, st in M.STAGES.items():
        for sgn in (1, -1):
            row = []
            for a in (16 / 9, 19.5 / 9, 4 / 3, 21 / 9, 16 / 10, 1.0):
                down = (0, 0, st['Down'][2] * sgn); f = M.fit(st, down, a)
                t, p = room16(f, st, FINAL)
                row.append(f'{a:4.2f}: T{t:.2f} P{p:.2f} {worst_border(f, st, FINAL, t, p):.3f}/'
                           f'{worst_border(f, st, FINAL, t, p, math.radians(3)):.3f}')
            print(f'   {name:14s} {sgn:+d} ' + ' | '.join(row))
    print('   spec matrix (3 stages x 4 downs x 6 aspects):')
    mins = []
    for name, st in SC.STAGES.items():
        for d in SC.DOWNS:
            for a in SC.ASPECTS:
                f = M.fit(st, d, a)
                t, p = room16(f, st, FINAL)
                w16 = 0.0
                for c in SIXTEEN:
                    g = C.scale_parts(C.look_goal(f, c[0], c[1], FINAL), t, p)
                    e = C.extents(C.look_pose(f, g)[0], f, st)
                    w16 = max(w16, -e[0], e[1], -e[2], e[3])
                mins.append((t, p, w16, name, d, a))
    for name in SC.STAGES:
        rows = [r for r in mins if r[3] == name]
        print(f'     {name:9s} turn min {min(r[0] for r in rows):.3f}  pan min {min(r[1] for r in rows):.3f}  '
              f'worst corner over the 16 room cursors {max(r[2] for r in rows):.4f}')
    live_like = [r for r in mins if r[3] in ('Tidewater', 'TestArena') and r[4][0] == 0 and r[5] in (16 / 9, 19.5 / 9, 21 / 9, 4 / 3)]
    print(f'     Tidewater/TestArena +-Z at 16:9 19.5:9 21:9 4:3: all turn=pan=1? {all(r[0] == 1 and r[1] == 1 for r in live_like)}')
    print(f'     overall min turn {min(r[0] for r in mins):.3f}')

    print('\n== 2. springs (final k256 c32 Smooth 0.04): goal = lookGoal(Tidewater 16:9, (1, 0.5)); part of the bank done')
    st = SC.STAGES['Tidewater']; f = M.fit(st, (0, 0, 1), 16 / 9)
    goal = C.flat_goal(C.look_goal(f, 1, 0.5, FINAL)); gb = goal['Bank']
    print(f'   goal bank {math.degrees(gb):.2f} deg, pitch {math.degrees(goal["Pitch"]):.2f} deg, yaw {goal["Yaw"]}')

    def run(fps, seconds, state=None, g=goal):
        s = state or C.new_state()
        for _ in range(int(round(seconds * fps))):
            s = C.step_look(s, g, 1 / fps, FINAL)
        return s
    for tt in (1 / 60, 1 / 6, 1 / 3, 0.5):
        vals = {fps: run(fps, tt)['P']['Bank'] / gb for fps in (30, 60, 144) if abs(tt * fps - round(tt * fps)) < 1e-9}
        diff = abs(vals.get(30, vals[60]) - vals.get(144, vals[60])) * gb if 30 in vals and 144 in vals else float('nan')
        print(f'   t {tt:.4f}: ' + '  '.join(f'{k} fps {v:.4f}' for k, v in vals.items()) + f'   |30-144| {diff:.2e} rad')
    s = C.new_state(); peak = 0.0; t99 = None; tt = 0.0
    for i in range(120):
        s = C.step_look(s, goal, 1 / 60, FINAL); tt = (i + 1) / 60
        part = s['P']['Bank'] / gb; peak = max(peak, part)
        if t99 is None and part >= 0.99:
            t99 = tt
    print(f'   max part over 2 s at 60 fps {peak:.6f}; within 1 % at {t99:.3f} s')
    print(f'   5 s hitch (clamped 0.25 s): part {C.step_look(C.new_state(), goal, 5.0, FINAL)["P"]["Bank"] / gb:.4f}')
    rest = C.flat_goal(dict(Yaw=0.0, Bank=0.0, Pitch=0.0, Pan=(0.0, 0.0, 0.0), Scale=1.0))
    back = run(60, 1.0, run(60, 1.5), rest)
    print(f'   back to the middle after 1 s: bank part {back["P"]["Bank"] / gb:.5f}')

    print('\n== 3. crane blend roll (Tidewater 16:9, Down +Z; gameplay camera on the stage looking along +X, 90 deg off)')
    g_pos = np.array([20.0, 14.0, 60.0]); g_rot = look_at(g_pos, g_pos + np.array([50.0, -6.0, 0.0]))
    for label, cursor in (('unbanked (cursor centre)', (0.0, 0.0)), ('banked (cursor (1, 0))', (1.0, 0.0))):
        g = C.look_goal(f, cursor[0], cursor[1], FINAL)
        rig, target = C.look_pose(f, g)
        s_rot = rig_matrix(rig); s_pos = np.array(rig.pos); sr = roll_of(s_rot)
        print(f'   {label}: stage roll {math.degrees(sr):.2f} deg')
        for mode in ('today', 'uplerp', 'carry'):
            rolls, rates, prev = [], [], None
            es = np.linspace(0, 1, 421)
            for e in es:
                m = blend(g_pos, g_rot, s_pos, s_rot, target, e, mode) if e < 0.999 else s_rot
                r = math.degrees(roll_of(m)); rolls.append(r)
            # e follows MapCursor.ease (cubic in-out) over 0.42 s: roll rate per second of crane time
            k = np.linspace(0, 1, 421); ease = np.where(k < 0.5, 4 * k ** 3, 1 - (-2 * k + 2) ** 3 / 2)
            rr = np.interp(ease, es, rolls)
            rate = np.abs(np.gradient(rr, 0.42 / 420)).max()
            pick = {e: rolls[int(round(e * 420))] for e in (0.3, 0.5, 0.7, 0.85, 0.95)}
            print(f'     {mode:7s} roll at e ' + ' '.join(f'{e:.2f}:{v:6.2f}' for e, v in pick.items())
                  + f'   peak roll rate {rate:6.1f} deg/s')
