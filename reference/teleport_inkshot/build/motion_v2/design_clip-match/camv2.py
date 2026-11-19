"""clip-match design: MapCamera port with the proposed v2 look (bank about the flat look axis, knee curve,
screen-linear pan, no zoom, pre-smoothed critically damped springs).  Builds on ../tools/mapcam.py (the checked port
of the live MapCamera).  Pure python3; run with `python3 -I`.

Sign conventions are the Luau ones:
  * cursor c = (x, y), -1..1 from the screen centre, y DOWN (MapCamera.lookTarget)
  * place(...) = CFrame.lookAt(eye, target); bank rotates the whole rig about the flat look axis through the target by
    CFrame.fromAxisAngle(flat, -bank)  (bank > 0 tips the RightVector up = camera swings left, looks right)
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'tools'))
import mapcam as M  # noqa: E402

PITCH = M.PITCH

# ---------------------------------------------------------------- proposed numbers (clip-match)
V2 = dict(
    Yaw=0.0,                    # no spin about the vertical (clip: psi constant to 0.24 deg)
    Bank=math.radians(17.4),    # tray tilt per unit cursor x (clip lattice fit 17.36 +- 0.20)
    Pitch=math.radians(13.0),   # tilt per unit cursor y, low = steeper (clip 13.6 / 12.7)
    Knee=0.7,                   # linear to |c| = 0.7 (the clip's cursor reach), eased to 0.85 at the edge
    PanX=0.09,                  # stage slides 0.09 of the cursor's screen x offset toward the middle (clip 4.6 %W / x)
    PanY=0.0,                   # no vertical slide (clip < 1 %W)
    Zoom=0.0,                   # clip: none
    SpringK=256.0, SpringC=32.0,  # omega 16, zeta 1
    Smooth=0.03,                # one-pole on the goal before the springs (s)
)
LIVE = dict(Yaw=math.radians(11), Bank=0.0, Pitch=math.radians(5), Knee=1.0, Pan=0.17, Zoom=0.04,
            SpringK=42.0, SpringC=12.0, Smooth=0.0, Live=True)


def curve(v, knee):
    """Response curve: linear to the knee, then eased (zero slope at |v| = 1) to knee + (1-knee)/2."""
    a = min(abs(v), 1.0)
    if knee < 1.0 and a > knee:
        u = (a - knee) / (1.0 - knee)
        a = knee + (1.0 - knee) / 2.0 * (1.0 - (1.0 - u) * (1.0 - u))
    return math.copysign(a, v) if v != 0 else 0.0


# ---------------------------------------------------------------- rotations (Rodrigues) on the Cam class of mapcam
def rot(v, axis, ang):
    ax = M.norm(axis); c, s = math.cos(ang), math.sin(ang)
    d = M.dot(ax, v); cr = M.cross(ax, v)
    return (v[0]*c + cr[0]*s + ax[0]*d*(1-c), v[1]*c + cr[1]*s + ax[1]*d*(1-c), v[2]*c + cr[2]*s + ax[2]*d*(1-c))


class Rig:
    """A camera with explicit right/up/look (may be rolled)."""
    def __init__(self, pos, right, up, look):
        self.pos, self.right, self.up, self.look = pos, right, up, look


def place(center, down, distance, shift, yaw, pitch, bank=0.0):
    cam, target = M.place(center, down, distance, shift, yaw, pitch)
    rig = Rig(cam.pos, cam.right, cam.up, cam.look)
    if bank != 0.0:
        flat = M.flat_unit(cam.look)
        # CFrame.fromAxisAngle(flat, -bank) about the target (Roblox is right-handed like this Rodrigues)
        ang = -bank
        rel = M.sub(rig.pos, target)
        rig = Rig(M.add(target, rot(rel, flat, ang)), rot(rig.right, flat, ang), rot(rig.up, flat, ang), rot(rig.look, flat, ang))
    return rig, target


def project(rig, fov, aspect, p):
    v = M.sub(p, rig.pos); depth = M.dot(v, rig.look)
    if depth <= 1e-3:
        return 0.0, 0.0, False
    t = math.tan(math.radians(fov) / 2)
    return M.dot(v, rig.right) / depth / (t * aspect), M.dot(v, rig.up) / depth / t, True


def rest_rig(f):
    return place(f['Center'], f['Down'], f['Distance'], f['Shift'], 0.0, f['Pitch'])


def ground_under(f, x, y):
    return M.ground_under(f, x, y)


# ---------------------------------------------------------------- goals
def look_goal(f, cx, cy, L):
    """LookPose goal for a cursor offset (x, y down).  Live = today's lookGoal; else the v2 one."""
    x, y = max(-1.0, min(1.0, cx)), max(-1.0, min(1.0, cy))
    if L.get('Live'):
        g = M.look_goal(f, x, y, dict(Yaw=L['Yaw'], Pitch=L['Pitch'], Pan=L['Pan'], Zoom=L['Zoom']))
        g['Bank'] = 0.0
        return g
    sx, sy = curve(x, L['Knee']), curve(y, L['Knee'])
    d = f['Down']; fwd = (-d[0], 0.0, -d[2]); right = (d[2], 0.0, -d[0])
    half = f['Distance'] * math.tan(math.radians(f['Fov']) / 2)  # studs per half screen height at the look point
    pan = M.add(M.mul(right, L['PanX'] * x * half * f['Aspect']), M.mul(fwd, -L['PanY'] * y * half / math.sin(f['Pitch'])))
    return dict(Yaw=-L['Yaw'] * sx, Bank=L['Bank'] * sx, Pitch=L['Pitch'] * sy, Pan=pan,
                Scale=1 - L['Zoom'] * min(1.0, math.hypot(x, y)))


def look_pose(f, g, orbit=0.0, room=1.0):
    pan = M.mul(g['Pan'], 1.0)
    return place(M.add(f['Center'], pan), f['Down'], f['Distance'] * g['Scale'], f['Shift'],
                 g['Yaw'] + orbit, f['Pitch'] + g['Pitch'], g.get('Bank', 0.0))


def scale_goal(g, r):
    """The goal scaled by the per-fit room r (0..1): every offset times r."""
    return dict(Yaw=g['Yaw'] * r, Bank=g['Bank'] * r, Pitch=g['Pitch'] * r, Pan=M.mul(g['Pan'], r),
                Scale=1 - (1 - g['Scale']) * r)


# ---------------------------------------------------------------- springs (stepLook port, scalar per axis)
STEP = 1 / 240
MAX_DT = 0.25
KEYS = ('Yaw', 'Bank', 'Pitch', 'PanX', 'PanZ', 'Scale')


def flat_goal(g):
    return dict(Yaw=g['Yaw'], Bank=g.get('Bank', 0.0), Pitch=g['Pitch'], PanX=g['Pan'][0], PanZ=g['Pan'][2], Scale=g['Scale'])


def new_state(goal=None):
    rest = dict(Yaw=0.0, Bank=0.0, Pitch=0.0, PanX=0.0, PanZ=0.0, Scale=1.0)
    return dict(P=dict(rest), V={k: 0.0 for k in KEYS}, A=dict(rest))


def step_look(state, goal, dt, L):
    """Port of the proposed stepLook: goal -> one-pole aim (L.Smooth s) -> spring (k, c), 1/240 s sub-steps."""
    k, c, tau = L['SpringK'], L['SpringC'], L['Smooth']
    P, V, A = dict(state['P']), dict(state['V']), dict(state['A'])
    rem = min(max(dt if dt == dt else 0.0, 0.0), MAX_DT)
    while rem > 1e-7:
        h = min(rem, STEP)
        a = 1.0 - math.exp(-h / tau) if tau > 0 else 1.0
        for key in KEYS:
            A[key] += (goal[key] - A[key]) * a
            V[key] += (k * (A[key] - P[key]) - c * V[key]) * h
            P[key] += V[key] * h
        rem -= h
    return dict(P=P, V=V, A=A)


def pose_from_state(state):
    p = state['P']
    return dict(Yaw=p['Yaw'], Bank=p['Bank'], Pitch=p['Pitch'], Pan=(p['PanX'], 0.0, p['PanZ']), Scale=p['Scale'])


# ---------------------------------------------------------------- safety
BORDER = ([(i / 8, -1) for i in range(-8, 9)] + [(i / 8, 1) for i in range(-8, 9)] +
          [(-1, i / 8) for i in range(-7, 8)] + [(1, i / 8) for i in range(-7, 8)])


def extents(rig, f, st):
    xs, ys = [], []
    for p in M.corners(st):
        x, y, ok = project(rig, f['Fov'], f['Aspect'], p)
        if not ok:
            return None
        xs.append(x); ys.append(y)
    return min(xs), max(xs), min(ys), max(ys)


def worst(f, st, L, orbits=(0.0,), room=1.0, cursors=BORDER):
    """Worst corner extents over the border cursors (and crane orbits)."""
    wx, wb, wt = 0.0, 0.0, 0.0
    arg = None
    for o in orbits:
        for c in cursors:
            g = scale_goal(look_goal(f, c[0], c[1], L), room)
            rig, _ = look_pose(f, g, o)
            e = extents(rig, f, st)
            if e is None:
                return None
            m = max(-e[0], e[1], -e[2], e[3])
            if m > max(wx, -wb, wt):
                arg = (c, o)
            wx, wb, wt = max(wx, -e[0], e[1]), min(wb, e[2]), max(wt, e[3])
    return wx, wb, wt, arg


LIMIT = 0.98  # NDC every stage-box corner must stay inside


def look_room(f, st, L, orbit=math.radians(3), limit=LIMIT):
    """Largest r in 0..1 (bisection, 12 steps) so the scaled look keeps every corner within +-limit."""
    def ok(r):
        w = worst(f, st, L, orbits=(0.0, orbit), room=r)
        return w is not None and max(w[0], -w[1], w[2]) <= limit
    if ok(1.0):
        return 1.0
    lo, hi = 0.0, 1.0
    for _ in range(12):
        mid = (lo + hi) / 2
        if ok(mid):
            lo = mid
        else:
            hi = mid
    return lo


# ---------------------------------------------------------------- proposed guard: MapCamera.lookRoom (two-stage)
EIGHT = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]
ROOM_LIMIT = 0.98
ROOM_STEPS = 10


def scale_parts(g, turn, pan):
    return dict(Yaw=g['Yaw'] * turn, Bank=g['Bank'] * turn, Pitch=g['Pitch'] * turn, Pan=M.mul(g['Pan'], pan),
                Scale=g['Scale'])


def _inside(f, st, L, turn, pan, limit):
    for c in EIGHT:
        g = scale_parts(look_goal(f, c[0], c[1], L), turn, pan)
        rig, _ = look_pose(f, g)
        e = extents(rig, f, st)
        if e is None or max(-e[0], e[1], -e[2], e[3]) > limit:
            return False
    return True


def look_room2(f, st, L, limit=ROOM_LIMIT):
    """(turn, pan) in 0..1: the turn (bank / pitch / yaw) is kept first (bisection with no pan), then the slide gets
    what room is left (bisection with that turn).  One _inside call (8 cursors x 8 corners) when everything fits."""
    if _inside(f, st, L, 1.0, 1.0, limit):
        return 1.0, 1.0
    turn = 1.0
    if not _inside(f, st, L, 1.0, 0.0, limit):
        lo, hi = 0.0, 1.0
        for _ in range(ROOM_STEPS):
            mid = (lo + hi) / 2
            if _inside(f, st, L, mid, 0.0, limit):
                lo = mid
            else:
                hi = mid
        return lo, 0.0
    lo, hi = 0.0, 1.0
    for _ in range(ROOM_STEPS):
        mid = (lo + hi) / 2
        if _inside(f, st, L, turn, mid, limit):
            lo = mid
        else:
            hi = mid
    return turn, lo


# ---------------------------------------------------------------- chase-aware turn room (option evaluated)
CHASE_LIMIT_1080 = 64.0  # px at 1080p (the hover snap radius is 72 px x pixelScale)


def footprint(f, st, n=5):
    rig, _ = rest_rig(f)
    out = []
    for i in range(n):
        for j in range(n):
            x = st['MinX'] + (st['MaxX'] - st['MinX']) * (0.05 + 0.9 * i / (n - 1))
            z = st['MinZ'] + (st['MaxZ'] - st['MinZ']) * (0.05 + 0.9 * j / (n - 1))
            p = (x, st['FloorY'], z)
            nx, ny, ok = project(rig, f['Fov'], f['Aspect'], p)
            if ok:
                out.append((p, nx, -ny))
    return out


def chase1080(f, st, L, turn, pan, pts=None):
    worst = 0.0
    for p, rx, ry in (pts or footprint(f, st)):
        g = scale_parts(look_goal(f, rx, ry, L), turn, pan)
        rig, _ = look_pose(f, g)
        nx, ny, _ = project(rig, f['Fov'], f['Aspect'], p)
        worst = max(worst, 540 * math.hypot((nx - rx) * f['Aspect'], (-ny - ry)))
    return worst


def look_room3(f, st, L, limit=ROOM_LIMIT, chase=CHASE_LIMIT_1080):
    pts = footprint(f, st)
    def ok(turn, pan):
        return _inside(f, st, L, turn, pan, limit) and chase1080(f, st, L, turn, pan, pts) <= chase
    if ok(1.0, 1.0):
        return 1.0, 1.0
    if not ok(1.0, 0.0):
        lo, hi = 0.0, 1.0
        for _ in range(ROOM_STEPS):
            mid = (lo + hi) / 2
            if ok(mid, 0.0):
                lo = mid
            else:
                hi = mid
        return lo, 0.0
    lo, hi = 0.0, 1.0
    for _ in range(ROOM_STEPS):
        mid = (lo + hi) / 2
        if ok(1.0, mid):
            lo = mid
        else:
            hi = mid
    return 1.0, lo
