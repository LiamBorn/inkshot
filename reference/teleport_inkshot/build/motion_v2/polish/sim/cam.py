"""motion v2 polish: a CFrame-exact Python port of MapCamera (after/ = live 29477 / 1602042806) for the crane, flick
and pad studies.  Rotations are 3x3 matrices with columns Right, Up, Back (Roblox CFrame).  python3 -I."""
import math
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'tools'))
import mapcam as M  # noqa: E402  (fit is the checked port)

PITCH = math.radians(55)
FOV = 30.0
LOOK_AHEAD = 48.0
RISE = 0.35
OPEN_TIME, CLOSE_TIME = 0.42, 0.34
STEP, MAX_DT = 1 / 240, 0.25
V2 = dict(Bank=math.radians(17.4), Pitch=math.radians(13), Knee=0.7, Pan=0.09, SpringK=256.0, SpringC=32.0, Smooth=0.04)
CRANE = dict(Overshoot=math.radians(3), From=0.55, Settle=0.25, MaxDt=1 / 20)


# ------------------------------------------------------------------ CFrame
class CF:
    __slots__ = ('R', 'p')

    def __init__(self, R, p):
        self.R = np.asarray(R, float)
        self.p = np.asarray(p, float)

    @property
    def look(self):
        return -self.R[:, 2]

    @property
    def right(self):
        return self.R[:, 0]

    @property
    def up(self):
        return self.R[:, 1]

    def __mul__(self, o):
        return CF(self.R @ o.R, self.R @ o.p + self.p)

    def inv(self):
        return CF(self.R.T, -self.R.T @ self.p)

    def rot(self):
        return CF(self.R, np.zeros(3))


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def look_at(eye, target, up=(0.0, 1.0, 0.0)):
    z = -unit(np.subtract(target, eye))
    x = unit(np.cross(up, z))
    y = np.cross(z, x)
    return CF(np.column_stack([x, y, z]), eye)


def axis_angle(axis, ang):
    a = unit(axis)
    K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return CF(np.eye(3) + math.sin(ang) * K + (1 - math.cos(ang)) * K @ K, np.zeros(3))


def angles_xyz(rx, ry, rz):  # CFrame.Angles = Rx * Ry * Rz
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return CF(Rx @ Ry @ Rz, np.zeros(3))


def translate(p):
    return CF(np.eye(3), p)


def mat2quat(R):
    t = np.trace(R)
    if t > 0:
        s = math.sqrt(t + 1) * 2
        return np.array([0.25 * s, (R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s, (R[1, 0] - R[0, 1]) / s])
    i = int(np.argmax(np.diag(R)))
    if i == 0:
        s = math.sqrt(1 + R[0, 0] - R[1, 1] - R[2, 2]) * 2
        return np.array([(R[2, 1] - R[1, 2]) / s, 0.25 * s, (R[0, 1] + R[1, 0]) / s, (R[0, 2] + R[2, 0]) / s])
    if i == 1:
        s = math.sqrt(1 + R[1, 1] - R[0, 0] - R[2, 2]) * 2
        return np.array([(R[0, 2] - R[2, 0]) / s, (R[0, 1] + R[1, 0]) / s, 0.25 * s, (R[1, 2] + R[2, 1]) / s])
    s = math.sqrt(1 + R[2, 2] - R[0, 0] - R[1, 1]) * 2
    return np.array([(R[1, 0] - R[0, 1]) / s, (R[0, 2] + R[2, 0]) / s, (R[1, 2] + R[2, 1]) / s, 0.25 * s])


def quat2mat(q):
    w, x, y, z = q / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def lerp_cf(a, b, t):  # CFrame:Lerp: position linear, rotation slerp along the shortest arc
    qa, qb = mat2quat(a.R), mat2quat(b.R)
    d = float(np.dot(qa, qb))
    if d < 0:
        qb, d = -qb, -d
    if d > 0.9995:
        q = qa + (qb - qa) * t
    else:
        th = math.acos(min(1.0, d))
        q = (math.sin((1 - t) * th) * qa + math.sin(t * th) * qb) / math.sin(th)
    return CF(quat2mat(q), a.p + (b.p - a.p) * t)


def rot_angle(Ra, Rb):
    c = (np.trace(Ra.T @ Rb) - 1) / 2
    return math.acos(max(-1.0, min(1.0, c)))


def rot_vec(Ra, Rb):
    """World-frame rotation vector taking Ra to Rb (Rb = exp([w]) Ra)."""
    Rr = Rb @ Ra.T
    ang = math.acos(max(-1.0, min(1.0, (np.trace(Rr) - 1) / 2)))
    if ang < 1e-9:
        return np.zeros(3)
    if ang > math.pi - 1e-6:
        q = mat2quat(Rr)
        return unit(q[1:]) * ang
    w = np.array([Rr[2, 1] - Rr[1, 2], Rr[0, 2] - Rr[2, 0], Rr[1, 0] - Rr[0, 1]]) / (2 * math.sin(ang))
    return w * ang


# ------------------------------------------------------------------ MapCamera (V2)
def flat_unit(d):
    f = np.array([d[0], 0.0, d[2]])
    m = np.linalg.norm(f)
    return f / m if m > 1e-6 else np.array([0.0, 0.0, 1.0])


def place(center, down, distance, shift, yaw, pitch, bank=0.0):
    d = flat_unit(down)
    fwd = -d
    right = np.array([d[2], 0.0, -d[0]])
    target = np.asarray(center, float) + fwd * shift
    back = d * math.cos(yaw) + right * math.sin(yaw)
    eye = target + back * (math.cos(pitch) * distance) + np.array([0, 1.0, 0]) * (math.sin(pitch) * distance)
    cf = look_at(eye, target)
    if bank:
        cf = translate(target) * axis_angle(flat_unit(target - eye), -bank) * translate(-target) * cf
    return cf, target


def fit(stage, down, aspect):
    f = M.fit(stage, tuple(down), aspect)
    f['Center'] = np.array(f['Center'])
    f['Down'] = np.array(f['Down'])
    return f


def curve(v, knee=0.7):
    a = min(abs(v), 1.0)
    if knee < 1 and a > knee:
        u = (a - knee) / (1 - knee)
        a = knee + (1 - knee) / 2 * (1 - (1 - u) * (1 - u))
    return -a if v < 0 else a


def look_goal(f, c, room=(1.0, 1.0), L=V2):
    x, y = max(-1.0, min(1.0, c[0])), max(-1.0, min(1.0, c[1]))
    sx, sy = curve(x, L['Knee']), curve(y, L['Knee'])
    d = f['Down']
    half = f['Distance'] * math.tan(math.radians(f['Fov']) / 2) * f['Aspect']
    pan = np.array([d[2], 0.0, -d[0]]) * (L['Pan'] * x * half * room[1])
    return dict(Yaw=0.0, Bank=L['Bank'] * sx * room[0], Pitch=L['Pitch'] * sy * room[0], PanX=pan[0], PanZ=pan[2], Scale=1.0)


KEYS = ('Yaw', 'Bank', 'Pitch', 'PanX', 'PanZ', 'Scale')


def new_look():
    rest = dict(Yaw=0.0, Bank=0.0, Pitch=0.0, PanX=0.0, PanZ=0.0, Scale=1.0)
    return dict(P=dict(rest), V={k: 0.0 for k in KEYS}, A=dict(rest))


def step_look(state, goal, dt, k=256.0, c=32.0, tau=0.04):
    P, V, A = dict(state['P']), dict(state['V']), dict(state['A'])
    rem = min(max(dt, 0.0), MAX_DT)
    while rem > 1e-7:
        h = min(rem, STEP)
        f = 1 - math.exp(-h / tau) if tau > 0 else 1.0
        for key in KEYS:
            if tau > 0:
                A[key] += (goal[key] - A[key]) * f
            else:
                A[key] = goal[key]
            V[key] += (k * (A[key] - P[key]) - c * V[key]) * h
            P[key] += V[key] * h
        rem -= h
    return dict(P=P, V=V, A=A)


def look_pose(f, P, orbit=0.0):
    return place(f['Center'] + np.array([P['PanX'], 0.0, P['PanZ']]), f['Down'], f['Distance'] * P['Scale'], f['Shift'],
                 P['Yaw'] + orbit, PITCH + P['Pitch'], P['Bank'])


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def crane_orbit(k, since):
    if since is None:
        return CRANE['Overshoot'] * smooth(CRANE['From'], 1, k)
    return CRANE['Overshoot'] * (1 - smooth(0, CRANE['Settle'], since))


def ease(k):
    x = min(1.0, max(0.0, k))
    if x < 0.5:
        return 4 * x * x * x
    u = -2 * x + 2
    return 1 - u * u * u / 2


def roll_of(cf):
    look = cf.look
    if abs(look[1]) > 0.9999:
        return 0.0
    rel = look_at(np.zeros(3), look).inv() * cf.rot()
    rv = rel.right
    return math.atan2(rv[1], rv[0])


def blend_old(gameplay, stage_pose, stage_look, e):
    """after/ MapCamera.blend (V2 and V1: roll is 0 without a bank)."""
    t = min(1.0, max(0.0, e))
    if t <= 0:
        return gameplay
    if t >= 0.999:
        return stage_pose
    roll = roll_of(stage_pose)
    up = t + RISE * t * (1 - t)
    a, b = gameplay.p, stage_pose.p
    pos = np.array([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * up, a[2] + (b[2] - a[2]) * t])
    ahead = a + gameplay.look * LOOK_AHEAD
    look = ahead + (np.asarray(stage_look) - ahead) * t
    to = look - pos
    if math.hypot(to[0], to[2]) > 1e-3:
        rotation = look_at(pos, look).rot()
        if abs(roll) > 1e-6:
            rotation = rotation * angles_xyz(0, 0, roll * t)
    else:
        rotation = lerp_cf(gameplay.rot(), stage_pose.rot(), t)
    if t < 0.15:
        rotation = lerp_cf(gameplay.rot(), rotation, t / 0.15)
    if t > 0.85:
        rotation = lerp_cf(rotation, stage_pose.rot(), (t - 0.85) / 0.15)
    return CF(rotation.R, pos)


# ------------------------------------------------------------------ the candidate crane (V2 polish)
def ypr(cf):
    look = cf.look
    if math.hypot(look[0], look[2]) > 1e-6:
        yaw = math.atan2(-look[0], -look[2])
    else:
        u = cf.up
        s = 1.0 if look[1] < 0 else -1.0
        yaw = math.atan2(-u[0] * s, -u[2] * s)
    return yaw, math.asin(max(-1.0, min(1.0, look[1]))), roll_of(cf)


def wrap(a):
    return a - 2 * math.pi * math.floor((a + math.pi) / (2 * math.pi))


def uneased(e):
    if e < 0.5:
        return (e / 4) ** (1 / 3)
    return 1 - (2 * (1 - e)) ** (1 / 3) / 2


def weight(e, mode='smooth'):
    if mode == 'e':
        return e
    k = uneased(e)
    if mode == 'smooth':
        return k * k * (3 - 2 * k)
    if mode == 'smoother':
        return k * k * k * (k * (6 * k - 15) + 10)
    return k


def turn_of(gameplay, stage_pose, hint=None):
    yg = ypr(gameplay)[0]
    ys = ypr(stage_pose)[0]
    d = wrap(ys - yg)
    if hint is not None:
        d += 2 * math.pi * round((hint - d) / (2 * math.pi))
    return d


def blend_new(gameplay, stage_pose, stage_look, e, hint=None, mode='smooth'):
    t = min(1.0, max(0.0, e))
    if t <= 0:
        return gameplay, turn_of(gameplay, stage_pose)
    if t >= 1:
        return stage_pose, turn_of(gameplay, stage_pose)
    yg, pg, rg = ypr(gameplay)
    ys, ps, rs = ypr(stage_pose)
    d = turn_of(gameplay, stage_pose, hint)
    w = weight(t, mode)
    up = t + RISE * t * (1 - t)
    a, b = gameplay.p, stage_pose.p
    pos = np.array([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * up, a[2] + (b[2] - a[2]) * t])
    rot = angles_xyz(0, yg + d * w, 0) * angles_xyz(pg + (ps - pg) * w, 0, 0) * angles_xyz(0, 0, rg + (rs - rg) * w)
    return CF(rot.R, pos), d


def blend_slerp(gameplay, stage_pose, stage_look, e, hint=None, mode='e'):
    t = min(1.0, max(0.0, e))
    if t <= 0:
        return gameplay, None
    if t >= 1:
        return stage_pose, None
    up = t + RISE * t * (1 - t)
    a, b = gameplay.p, stage_pose.p
    pos = np.array([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * up, a[2] + (b[2] - a[2]) * t])
    r = lerp_cf(gameplay.rot(), stage_pose.rot(), weight(t, mode))
    return CF(r.R, pos), None


STAGES = {
    'Tidewater': dict(MinX=-100, MaxX=100, MinZ=-176, MaxZ=176, FloorY=0.0, RoofY=20.0),
    'TestArena': dict(MinX=-68, MaxX=68, MinZ=-100, MaxZ=100, FloorY=2.0, RoofY=24.0),
}
