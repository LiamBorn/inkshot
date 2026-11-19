"""Pure-Python port of MapController.MapCamera (live 17912 / 2422970010, 2026-10-16) for fit / orbit-limit studies.
Same maths as the Luau: place / project / fit / groundUnder / lookGoal / lookPose. Cross-checked against Studio
(Tidewater 16:9: Distance 763, Shift -17.6, current full-look worst y -1.188)."""
import math

PITCH = math.radians(55)
FOV = 30.0
FIT_X, FIT_BOTTOM, FIT_TOP = 0.92, -0.72, 0.74
DMIN, DMAX, BISECT, PASSES = 20.0, 8000.0, 28, 4
LOOK = dict(Yaw=math.radians(11), Pitch=math.radians(5), Pan=0.17, Zoom=0.04)

def add(a, b): return (a[0]+b[0], a[1]+b[1], a[2]+b[2])
def sub(a, b): return (a[0]-b[0], a[1]-b[1], a[2]-b[2])
def mul(a, s): return (a[0]*s, a[1]*s, a[2]*s)
def dot(a, b): return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def cross(a, b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def norm(a):
    m = math.sqrt(dot(a, a)); return (a[0]/m, a[1]/m, a[2]/m)

def flat_unit(d):
    f = (d[0], 0.0, d[2]); m = math.hypot(f[0], f[2])
    return (f[0]/m, 0.0, f[2]/m) if m > 1e-6 else (0.0, 0.0, 1.0)

class Cam:
    def __init__(self, eye, target):
        self.pos = eye
        self.look = norm(sub(target, eye))
        self.right = norm(cross(self.look, (0.0, 1.0, 0.0)))
        self.up = cross(self.right, self.look)

def place(center, down, distance, shift, yaw, pitch):
    d = flat_unit(down); fwd = mul(d, -1); right = (d[2], 0.0, -d[0])
    target = add(center, mul(fwd, shift))
    back = add(mul(d, math.cos(yaw)), mul(right, math.sin(yaw)))
    eye = add(add(target, mul(back, math.cos(pitch)*distance)), (0.0, math.sin(pitch)*distance, 0.0))
    return Cam(eye, target), target

def project(cam, fov, aspect, p):
    v = sub(p, cam.pos); depth = dot(v, cam.look)
    if depth <= 1e-3: return 0.0, 0.0, False
    t = math.tan(math.radians(fov)/2)
    return dot(v, cam.right)/depth/(t*aspect), dot(v, cam.up)/depth/t, True

def corners(st):
    return [(x, y, z) for x in (st['MinX'], st['MaxX']) for z in (st['MinZ'], st['MaxZ']) for y in (st['FloorY'], st['RoofY'])]

def _fits(cam, fov, aspect, pts):
    for p in pts:
        x, y, ok = project(cam, fov, aspect, p)
        if not ok or x < -FIT_X or x > FIT_X or y < FIT_BOTTOM or y > FIT_TOP: return False
    return True

def fit(st, down, aspect, fov=FOV, pitch=None, fit_x=None):
    global FIT_X
    pitch = PITCH if pitch is None else pitch
    old = FIT_X
    if fit_x is not None: FIT_X = fit_x
    d = flat_unit(down)
    center = ((st['MinX']+st['MaxX'])/2, st['FloorY'], (st['MinZ']+st['MaxZ'])/2)
    pts = corners(st); shift = 0.0; distance = DMAX
    for _ in range(PASSES):
        lo, hi = DMIN, DMAX
        for _ in range(BISECT):
            mid = (lo+hi)/2
            cam, _t = place(center, d, mid, shift, 0, pitch)
            if _fits(cam, fov, aspect, pts): hi = mid
            else: lo = mid
        distance = hi
        cam, _t = place(center, d, distance, shift, 0, pitch)
        ys = [project(cam, fov, aspect, p)[1] for p in pts]
        off = (FIT_BOTTOM+FIT_TOP)/2 - (min(ys)+max(ys))/2
        shift -= off*distance*math.tan(math.radians(fov)/2)/math.sin(pitch)
    FIT_X = old
    return dict(Center=center, Down=d, Distance=distance, Shift=shift, Aspect=aspect, Fov=fov, Pitch=pitch)

def ground_under(f, x, y):
    cam, _ = place(f['Center'], f['Down'], f['Distance'], f['Shift'], 0, f['Pitch'])
    t = math.tan(math.radians(f['Fov'])/2)
    dv = add(add(mul(cam.right, x*t*f['Aspect']), mul(cam.up, -y*t)), cam.look)
    if dv[1] > -1e-4: return None
    s = (f['Center'][1]-cam.pos[1])/dv[1]
    return add(cam.pos, mul(dv, s))

def look_goal(f, cx, cy, L=LOOK):
    x, y = max(-1, min(1, cx)), max(-1, min(1, cy))
    pan = (0.0, 0.0, 0.0)
    if x != 0 or y != 0:
        g = ground_under(f, x, y)
        if g is not None:
            _, target = place(f['Center'], f['Down'], f['Distance'], f['Shift'], 0, f['Pitch'])
            s = mul(sub(g, target), L['Pan']); pan = (s[0], 0.0, s[2])
    return dict(Yaw=-L['Yaw']*x, Pitch=L['Pitch']*y, Pan=pan, Scale=1-L['Zoom']*min(1, math.hypot(x, y)))

def look_pose(f, lk, orbit=0.0):
    return place(add(f['Center'], lk['Pan']), f['Down'], f['Distance']*lk['Scale'], f['Shift'], lk['Yaw']+orbit, f['Pitch']+lk['Pitch'])

def extents(cam, f, st):
    xs, ys = [], []
    for p in corners(st):
        x, y, ok = project(cam, f['Fov'], f['Aspect'], p)
        if not ok: return None
        xs.append(x); ys.append(y)
    return min(xs), max(xs), min(ys), max(ys)

# live stage boxes (ServerStorage.Maps, MapQuery.getBounds + heightRange of geometry/spawn tops), team-1 Down
STAGES = {
    'TidewaterPlaza': dict(MinX=-100, MaxX=100, MinZ=-176, MaxZ=176, FloorY=0.0, RoofY=20.0, Down=(0, 0, -1)),
    'TestArena': dict(MinX=-68, MaxX=68, MinZ=-100, MaxZ=100, FloorY=1.0, RoofY=24.0, Down=(0, 0, -1)),
    'TestingMap': dict(MinX=-609.2, MaxX=-337.0, MinZ=-180.7, MaxZ=297.9, FloorY=128.4, RoofY=179.3, Down=(0, 0, 1)),
}
ASPECTS = [('16:9', 16/9), ('19.5:9', 19.5/9), ('4:3', 4/3)]
