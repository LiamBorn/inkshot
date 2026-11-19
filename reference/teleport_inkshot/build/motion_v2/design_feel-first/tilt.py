"""Feel-first "Tilt" look for the Super Jump map (proposal, 2026-10-16). Pure-Python model of the proposed
MapCamera functions, built on ../tools/mapcam.py (the checked port of the live MapCamera).

The look:
  * one smoothed "look cursor" c^ (screen offset -1..1, y down) = the raw cursor through a 1st-order low-pass
    (Tau) and a critically damped spring per axis (OmegaX / OmegaY), sub-stepped at 1/240 s (exact updates);
  * the pose is a static function of c^ (like the clip, where the pose is a function of a smooth stick cursor):
      u      = (c^ - frame mid) / frame half      (the stage's rest on-screen box, per axis)
      v      = u / Reach, r = |v|, s = sat(r) / r   (radial saturation: direction kept, size eased)
      bank   = Sigma * Bank  * v.x * s            (tray tilt about the flat forward axis; right side sinks for x > 0)
      pitch  = Sigma * Pitch * v.y * s            (cursor low -> steeper)
      sat(r) = r * (1.5 - 0.5 r^2) for r <= 1, 1 beyond (C1, slope 1.5 at 0, flat at 1)
      anchor = c^ clamped to the frame (x Inset); pivot G = the floor point under the anchor in the REST pose
      camera = the rest rig rotated about G by R = rot(F, -bank) * rot(Rt, -pitch)
  * Sigma (<= 1) is a per-fit safety scale: the largest uniform scale of Bank/Pitch for which every stage-box
    corner stays inside +-Limit NDC for every c^ in the screen square (cached with the fit).
"""
import math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'tools'))
import mapcam as M  # noqa: E402

TILT = dict(
    Bank=math.radians(14.0),
    Pitch=math.radians(10.0),
    Reach=1.5,
    Inset=1.0,
    AnchorX=1.0,
    AnchorY=1.0,
    Tau=0.045,
    OmegaX=9.0,
    OmegaY=8.0,
    Limit=0.97,
)


def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def mul(a, s): return (a[0] * s, a[1] * s, a[2] * s)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def rot(axis, ang, v):
    """Rodrigues, right-hand rule (same as CFrame.fromAxisAngle)."""
    c, s = math.cos(ang), math.sin(ang)
    return add(add(mul(v, c), mul(cross(axis, v), s)), mul(axis, dot(axis, v) * (1 - c)))


class RCam:
    def __init__(self, pos, right, up, look):
        self.pos, self.right, self.up, self.look = pos, right, up, look


def rest_cam(f, orbit=0.0):
    cam, target = M.place(f['Center'], f['Down'], f['Distance'], f['Shift'], orbit, f['Pitch'])
    return RCam(cam.pos, cam.right, cam.up, cam.look), target


def project(rc, fov, aspect, p):
    v = sub(p, rc.pos)
    depth = dot(v, rc.look)
    if depth <= 1e-3:
        return 0.0, 0.0, False
    t = math.tan(math.radians(fov) / 2)
    return dot(v, rc.right) / depth / (t * aspect), dot(v, rc.up) / depth / t, True


def sat(v):
    if v >= 1:
        return 1.0
    if v <= -1:
        return -1.0
    return v * (1.5 - 0.5 * v * v)


def frame(f, st):
    """The stage box's rest on-screen box in look units (x right, y DOWN, -1..1): mid and half extents."""
    rc, _ = rest_cam(f)
    xs, ys = [], []
    for p in M.corners(st):
        x, y, _ = project(rc, f['Fov'], f['Aspect'], p)
        xs.append(x)
        ys.append(-y)
    return dict(MidX=(min(xs) + max(xs)) / 2, HalfX=(max(xs) - min(xs)) / 2,
                MidY=(min(ys) + max(ys)) / 2, HalfY=(max(ys) - min(ys)) / 2)


def shape(vx, vy):
    """Radial saturation: the tilt direction follows the cursor, its size eases in with sat(|v|) (C1, flat at 1)."""
    r = math.hypot(vx, vy)
    if r < 1e-9:
        return 1.5 * vx, 1.5 * vy
    s = sat(r) / r
    return vx * s, vy * s


def angles(fr, cx, cy, sigma=1.0, T=TILT):
    sx, sy = shape((cx - fr['MidX']) / fr['HalfX'] / T['Reach'], (cy - fr['MidY']) / fr['HalfY'] / T['Reach'])
    return sigma * T['Bank'] * sx, sigma * T['Pitch'] * sy


def anchor(fr, cx, cy, T=TILT):
    ax = min(max(cx, fr['MidX'] - T['Inset'] * fr['HalfX']), fr['MidX'] + T['Inset'] * fr['HalfX'])
    ay = min(max(cy, fr['MidY'] - T['Inset'] * fr['HalfY']), fr['MidY'] + T['Inset'] * fr['HalfY'])
    return fr['MidX'] + (ax - fr['MidX']) * T['AnchorX'], fr['MidY'] + (ay - fr['MidY']) * T['AnchorY']


def ground_under(f, x, y):
    return M.ground_under(f, x, y)


def tilt_pose(f, fr, cx, cy, sigma=1.0, T=TILT, orbit=0.0, bank_pitch=None, anchor_xy=None):
    """The posed camera for look cursor (cx, cy) (or explicit angles / anchor)."""
    bank, pitch = bank_pitch if bank_pitch is not None else angles(fr, cx, cy, sigma, T)
    ax, ay = anchor_xy if anchor_xy is not None else anchor(fr, cx, cy, T)
    rc, look = rest_cam(f, orbit)
    G = ground_under(f, ax, ay)
    if G is None:
        G = look
    d = M.flat_unit(f['Down'])
    F = (-d[0], 0.0, -d[2])
    Rt = cross(F, (0.0, 1.0, 0.0))

    def R(v):
        return rot(F, -bank, rot(Rt, -pitch, v))
    pos = add(G, R(sub(rc.pos, G)))
    return RCam(pos, R(rc.right), R(rc.up), R(rc.look)), add(G, R(sub(look, G)))


def extents(rc, f, st):
    xs, ys = [], []
    for p in M.corners(st):
        x, y, ok = project(rc, f['Fov'], f['Aspect'], p)
        if not ok:
            return None
        xs.append(x)
        ys.append(y)
    return min(xs), max(xs), min(ys), max(ys)


GRID = [i / 8 for i in range(-8, 9)]


def worst_over_screen(f, st, fr, sigma, T=TILT, grid=GRID):
    """Worst stage-box extents (NDC, y up) over look cursors on a 17x17 grid of the whole screen square."""
    wx, wb, wt = 0.0, 0.0, 0.0
    arg = {}
    for cx in grid:
        for cy in grid:
            rc, _ = tilt_pose(f, fr, cx, cy, sigma, T)
            e = extents(rc, f, st)
            if e is None:
                return None
            if max(-e[0], e[1]) > wx:
                wx, arg['x'] = max(-e[0], e[1]), (cx, cy)
            if e[2] < wb:
                wb, arg['b'] = e[2], (cx, cy)
            if e[3] > wt:
                wt, arg['t'] = e[3], (cx, cy)
    return wx, wb, wt, arg


def safety_sigma(f, st, fr, T=TILT, steps=10):
    """Largest sigma in (0, 1] keeping every corner inside +-Limit for the screen-square look cursors (coarse
    9x9 grid, as the Luau would cache per fit). Bisection."""
    grid = [i / 4 for i in range(-4, 5)]
    lim = T['Limit']

    def ok(s):
        w = worst_over_screen(f, st, fr, s, T, grid)
        return w is not None and w[0] <= lim and w[1] >= -lim and w[2] <= lim
    if ok(1.0):
        return 1.0
    lo, hi = 0.0, 1.0
    for _ in range(steps):
        mid = (lo + hi) / 2
        if ok(mid):
            lo = mid
        else:
            hi = mid
    return lo


# ---------------------------------------------------------------------------------------------- time response
STEP = 1 / 240


def new_state():
    return dict(L=[0.0, 0.0], P=[0.0, 0.0], V=[0.0, 0.0])


def step_look(state, target, dt, T=TILT):
    """Low-pass (Tau) then critically damped spring (OmegaX / OmegaY) per axis, exact updates per 1/240 s sub-step
    (dt capped at 0.25 s). Mirrors the proposed MapCamera.stepLook."""
    L, P, V = list(state['L']), list(state['P']), list(state['V'])
    remaining = min(max(dt, 0.0), 0.25)
    om = (T['OmegaX'], T['OmegaY'])
    while remaining > 1e-9:
        h = min(remaining, STEP)
        a = 1 - math.exp(-h / T['Tau']) if T['Tau'] > 0 else 1.0
        for i in range(2):
            L[i] += (target[i] - L[i]) * a
            w = om[i]
            x0 = P[i] - L[i]
            v0 = V[i]
            e = math.exp(-w * h)
            b = v0 + w * x0
            P[i] = L[i] + (x0 + b * h) * e
            V[i] = (v0 - w * b * h) * e
        remaining -= h
    return dict(L=L, P=P, V=V)
