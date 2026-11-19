"""Safety-first Look v2 model (pure Python, mirrors the proposed Luau in MapCamera).

Pose = REST pose (MapCamera.fit, pitch 55, FOV 30) rotated as a rigid rig about a pivot P:
  * pitch  : about the horizontal screen-right axis through P (+ = steeper; cursor low on the screen)
  * bank   : about the flat forward axis (-Down) through P (tray tilt, the clip's motion); x > 0 tips RightVector up
  * yaw    : about world up through P (0 in the proposal; kept as a knob)
P = rest look point + AnchorX * (lateral part of G - T) + AnchorY * (forward part of G - T),
G = the floor point under the (smoothed) cursor through the REST pose (MapCamera.groundUnder), T = rest look point.
Rotating the whole rig about P keeps P exactly where it was on screen; Anchor 1 = the spot under the cursor never moves.
Every look amount is multiplied by the fit's headroom factor (largest <= 1 keeping all 8 box corners inside SAFE NDC).
"""
import math, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'tools'))
import mapcam as M  # noqa: E402

Y = (0.0, 1.0, 0.0)


def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def mul(a, s): return (a[0] * s, a[1] * s, a[2] * s)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def norm(a):
    m = math.sqrt(dot(a, a)); return (a[0] / m, a[1] / m, a[2] / m)


def rot(v, axis, ang):
    """Rodrigues: v rotated by ang about unit axis (right-handed, like CFrame.fromAxisAngle)."""
    c, s = math.cos(ang), math.sin(ang)
    return add(add(mul(v, c), mul(cross(axis, v), s)), mul(axis, dot(axis, v) * (1 - c)))


class Rig:
    __slots__ = ('pos', 'R', 'U', 'L')

    def __init__(self, pos, R, U, L):
        self.pos, self.R, self.U, self.L = pos, R, U, L

    @staticmethod
    def look_at(eye, target):
        L = norm(sub(target, eye)); R = norm(cross(L, Y)); U = cross(R, L)
        return Rig(eye, R, U, L)

    def rotated(self, pivot, axis, ang):
        if ang == 0:
            return self
        return Rig(add(pivot, rot(sub(self.pos, pivot), axis, ang)), rot(self.R, axis, ang), rot(self.U, axis, ang), rot(self.L, axis, ang))


def project(rig, fov, aspect, p):
    v = sub(p, rig.pos); depth = dot(v, rig.L)
    if depth <= 1e-3:
        return 0.0, 0.0, False
    t = math.tan(math.radians(fov) / 2)
    return dot(v, rig.R) / depth / (t * aspect), dot(v, rig.U) / depth / t, True


def rest(fit, extra_pitch=0.0):
    cam, target = M.place(fit['Center'], fit['Down'], fit['Distance'], fit['Shift'], 0, fit['Pitch'] + extra_pitch)
    return Rig.look_at(cam.pos, target), target


def curve(u, soft):
    """Response curve on -1..1: u * (1 + soft - soft * u^2). g(1) = 1, g'(0) = 1 + soft, g'(1) = 1 - 2 soft."""
    u = max(-1.0, min(1.0, u))
    return u * (1 + soft - soft * u * u)


# --- the proposal (degrees / fractions) -------------------------------------------------------------------------
PROPOSAL = dict(
    Bank=15.0,       # tray tilt at a full sideways look (x = +-1): 18 deg/x near the middle (clip 17.4-18.2), 15 at the edge
    Yaw=0.0,         # no spin about the vertical (clip: 0)
    PitchDown=10.0,  # steeper at the bottom edge (y = +1): 55 -> 65 (the clip rests at 66-68)
    PitchUp=8.0,     # flatter at the top edge (y = -1): 55 -> 47
    Soft=0.2,        # g(u) = u (1.2 - 0.2 u^2): bank = 18 x - 3 x^3 (the clip's own cubic fit: 18.2 x - 2.5 x^3)
    AnchorX=0.0,     # pivot = the rest look point (anchoring costs headroom: see sweep_gain.py / eval notes)
    AnchorY=0.0,
    Settle=3.0,      # crane settle, now a pitch (steeper) instead of a one-way yaw; included in the headroom probe
    Safe=0.96,       # every box corner stays inside +-0.96 NDC at every cursor (headroom factor)
    Chase=0.12,      # and the floor spot under any on-stage cursor moves at most 0.12 NDC (65 px at 1080p)
)


def look_angles(P, cx, cy, scale):
    gx, gy = curve(cx, P['Soft']), curve(cy, P['Soft'])
    bank = math.radians(P['Bank']) * gx * scale
    yaw = math.radians(P['Yaw']) * gx * scale
    pitch = math.radians(P['PitchDown'] if gy >= 0 else P['PitchUp']) * gy * scale
    return bank, yaw, pitch


def pivot(fit, P, cx, cy):
    rig, target = rest(fit)
    if cx == 0 and cy == 0:
        return target
    g = M.ground_under(fit, max(-1, min(1, cx)), max(-1, min(1, cy)))
    if g is None:
        return target
    d = M.flat_unit(fit['Down']); fwd = mul(d, -1); right = (d[2], 0.0, -d[0])
    off = sub(g, target)
    return add(target, add(mul(right, dot(off, right) * P['AnchorX']), mul(fwd, dot(off, fwd) * P['AnchorY'])))


def pose(fit, P, cx, cy, scale=1.0, settle=0.0):
    """The rendered stage pose for a (smoothed) cursor (cx, cy) in -1..1, y down."""
    rig, target = rest(fit)
    bank, yaw, pitch = look_angles(P, cx, cy, scale)
    pitch += settle
    pv = pivot(fit, P, cx, cy)
    d = M.flat_unit(fit['Down']); fwd = mul(d, -1); right = (d[2], 0.0, -d[0])
    # pitch about the horizontal right axis: the sign that makes the look steeper for pitch > 0
    ps = 1 if rot(rig.L, right, 0.01)[1] < rig.L[1] else -1
    rig = rig.rotated(pv, right, ps * pitch)
    # bank about the flat forward axis: x > 0 tips RightVector up (+Y)
    bs = 1 if rot(rig.R, fwd, 0.01)[1] > rig.R[1] else -1
    rig = rig.rotated(pv, fwd, bs * bank)
    # yaw about world up: v1's sign (-Yaw x orbits so the view turns toward the cursor)
    rig = rig.rotated(pv, Y, -yaw)
    return rig, pv




def extents(rig, fit, stage):
    xs, ys = [], []
    for p in M.corners(stage):
        x, y, ok = project(rig, fit['Fov'], fit['Aspect'], p)
        if not ok:
            return None
        xs.append(x); ys.append(y)
    return min(xs), max(xs), min(ys), max(ys)


RING = sorted(set([(i / 8, -1.0) for i in range(-8, 9)] + [(i / 8, 1.0) for i in range(-8, 9)] +
                  [(-1.0, i / 8) for i in range(-8, 9)] + [(1.0, i / 8) for i in range(-8, 9)]))
GRID = [(i / 6, j / 6) for i in range(-6, 7) for j in range(-6, 7)]


def worst(fit, stage, P, scale, cursors=RING, settle=0.0):
    w = 0.0
    for c in cursors:
        rig, _ = pose(fit, P, c[0], c[1], scale, settle)
        e = extents(rig, fit, stage)
        if e is None:
            return 9.0
        w = max(w, -e[0], e[1], -e[2], e[3])
    return w


def headroom(fit, stage, P, steps=14, chase=True):
    """Largest scale in [0, 1] keeping every corner inside +-Safe NDC for every ring cursor (settle included) and the
    floor spot under every on-stage cursor (13 x 13 grid) within Chase NDC of it."""
    safe = P['Safe']
    settle = math.radians(P['Settle'])
    on = footprint_cursors(fit, stage, 9) if chase else []

    def ok(s):
        if worst(fit, stage, P, s, RING, settle * s) > safe or worst(fit, stage, P, s, RING, 0.0) > safe:
            return False
        return all(chase_px(fit, P, cx, cy, s, 2) <= P.get('Chase', 9) for cx, cy in on)  # height 2: px == y-NDC units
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


def chase_px(fit, P, cx, cy, scale, height=1080):
    """Settled on-screen move (px) of the floor spot that was under cursor (cx, cy) at rest."""
    g = M.ground_under(fit, cx, cy)
    rig, _ = pose(fit, P, cx, cy, scale)
    x, y, _ = project(rig, fit['Fov'], fit['Aspect'], g)
    W = height * fit['Aspect']
    return math.hypot((x - cx) * W / 2, (-y - cy) * height / 2)


def look_change_deg(fit, P, cx, cy, scale):
    r0, _ = rest(fit)
    r1, _ = pose(fit, P, cx, cy, scale)
    return math.degrees(math.acos(max(-1, min(1, dot(r0.L, r1.L)))))


def wall_lean_deg(fit, P, cx, cy, scale):
    """Screen lean of a vertical edge at the look point (how much the walls tip), degrees."""
    r, _ = pose(fit, P, cx, cy, scale)
    _, t = rest(fit)
    x0, y0, _ = project(r, fit['Fov'], fit['Aspect'], t)
    x1, y1, _ = project(r, fit['Fov'], fit['Aspect'], add(t, (0, 10, 0)))
    W = fit['Aspect']
    return math.degrees(math.atan2((x1 - x0) * W, (y1 - y0)))


def floor_shear(fit, P, cx, cy, scale):
    """Image shear of the floor along screen x (dy/dx, both in px): the clip's k."""
    r, _ = pose(fit, P, cx, cy, scale)
    _, t = rest(fit)
    right = (M.flat_unit(fit['Down'])[2], 0.0, -M.flat_unit(fit['Down'])[0])
    x0, y0, _ = project(r, fit['Fov'], fit['Aspect'], t)
    x1, y1, _ = project(r, fit['Fov'], fit['Aspect'], add(t, mul(right, 20)))
    W = fit['Aspect']
    return ((y1 - y0)) / ((x1 - x0) * W)


SPEC_STAGES = {  # MapDiorama.spec STAGES
    'specTidewater': dict(MinX=-100, MaxX=100, MinZ=-176, MaxZ=176, FloorY=0, RoofY=20),
    'specTestArena': dict(MinX=-68, MaxX=68, MinZ=-100, MaxZ=100, FloorY=2, RoofY=24),
    'specWide': dict(MinX=-220, MaxX=220, MinZ=-60, MaxZ=60, FloorY=-4, RoofY=30),
}
SPEC_DOWNS = [(0, 0, 1), (0, 0, -1), (1, 0, 0), (-1, 0, 0)]
SPEC_ASPECTS = [16 / 9, 4 / 3, 21 / 9, 19.5 / 9, 9 / 16, 1.0]


def stage_cursors(fit, stage, n=13, margin=0.0):
    """Cursors (NDC, y down) whose REST floor point lies on the stage's XZ footprint (where markers can be)."""
    out = []
    for i in range(n):
        for j in range(n):
            cx, cy = -1 + 2 * i / (n - 1), -1 + 2 * j / (n - 1)
            g = M.ground_under(fit, cx, cy)
            if g is None:
                continue
            if stage['MinX'] - margin <= g[0] <= stage['MaxX'] + margin and stage['MinZ'] - margin <= g[2] <= stage['MaxZ'] + margin:
                out.append((cx, cy))
    return out


def stage_cursors_fine(fit, stage, n=41):
    return stage_cursors(fit, stage, n)


def footprint_cursors(fit, stage, n=9):
    """The rest-pose screen positions (cursor coords, y down) of an n x n grid of floor points over the stage's
    footprint (MapBounds X/Z at FloorY): exactly where a cursor sits to hover a marker standing there."""
    rig, _ = rest(fit)
    out = []
    for i in range(n):
        for j in range(n):
            p = (stage['MinX'] + (stage['MaxX'] - stage['MinX']) * i / (n - 1), stage['FloorY'],
                 stage['MinZ'] + (stage['MaxZ'] - stage['MinZ']) * j / (n - 1))
            x, y, ok = project(rig, fit['Fov'], fit['Aspect'], p)
            if ok and abs(x) <= 1 and abs(y) <= 1:
                out.append((x, -y))
    return out
