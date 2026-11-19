# build_anim.py: blocky R15-style figure + keyframed move clips for the ANIM mock-up video (tester build plan AN1-AN7).
# The figure is a hierarchy of joint empties (root > pelvis > waist > neck / shoulders > elbows > hands, pelvis > hips >
# knees > ankles) with box parts parented under them (no armature). Every move is authored as parameter tracks
# (eased keys) -> a pose -> two-bone IK for arms and legs -> local transforms keyframed on every frame.
# Run headless under the blender lock (from reference/tester_build):
#   tools/lock.sh blender /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P anim/scripts/build_anim.py -- all
#   ... -- test <clip> <t1,t2,...> [res_pct] [samples]        quick stills -> anim/frames/_test/<clip>_<t>.jpg
#   ... -- track                                              rewrite anim/page/track.js only (no render)
#   ... -- all <clip,clip>                                    keyframe all, render only the listed clips
# Output (all): anim/frames/<clip>/f00000.jpg..., anim/anim.blend, anim/page/track.js (projected points per frame).
import bpy, math, os, sys, json, random
from mathutils import Vector, Matrix, Euler, Quaternion
from bpy_extras.object_utils import world_to_camera_view

HERE = os.path.dirname(os.path.abspath(__file__))
ANIM = os.path.dirname(HERE)
TB = os.path.dirname(ANIM)
sys.path.insert(0, os.path.join(TB, "tools"))
import turntable as T

FPS = 15
ARGS = T.args()
MODE = ARGS[0] if ARGS else "all"


def srgb(h):
    h = h.lstrip("#"); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def R3(e):  # (roll about X fwd, pitch about Y, yaw about Z) degrees -> 3x3 (Rz @ Ry @ Rx)
    return Euler((math.radians(e[0]), math.radians(e[1]), math.radians(e[2])), "XYZ").to_matrix()


def M4(pos, rot3=None, scale=None):
    m = (rot3 if rot3 is not None else Matrix.Identity(3)).to_4x4()
    if scale is not None:
        s = scale if isinstance(scale, (tuple, list, Vector)) else (scale, scale, scale)
        m = m @ Matrix.Diagonal((s[0], s[1], s[2], 1.0))
    m.translation = Vector(pos); return m


def V(*a): return Vector(a)
def clamp(x, a, b): return max(a, min(b, x))
def lerp(a, b, u): return a + (b - a) * u


# ---------------------------------------------------------------------------------------------------------- rig sizes
PELVIS = V(0, 0, 2.06)            # root space (hip line)
WAIST = V(0, 0, 0.42)             # pelvis space
NECK = V(0, 0, 1.6)               # waist (chest) space
SH = {"R": V(0, -1.3, 1.25), "L": V(0, 1.3, 1.25)}   # chest space
HIP = {"R": V(0, -0.47, 0), "L": V(0, 0.47, 0)}       # pelvis space
A1, A2 = 0.8, 0.95                # shoulder->elbow, elbow->hand centre
L1, L2 = 0.95, 0.81               # hip->knee, knee->ankle
FOOT_H = 0.3
TANK = V(-0.92, 0, 0.82)          # chest space
MAG_TOP = V(0.38, 0, 0.12)        # gun A space

# ---------------------------------------------------------------------------------------------------------- materials
MAT = {}
def build_materials():
    MAT["skin"] = T.mat("Skin", srgb("#d6ae86"), rough=0.55, coat=0.1)
    MAT["shirt"] = T.mat("Shirt", srgb("#eef0f6"), rough=0.6, coat=0.1)
    MAT["pants"] = T.mat("Pants", srgb("#5a6182"), rough=0.6, coat=0.1)
    MAT["shoe"] = T.mat("Shoe", srgb("#f4f4f4"), rough=0.5)
    MAT["strap"] = T.mat("Strap", srgb("#22253a"), rough=0.45)
    MAT["eye"] = T.mat("Eye", srgb("#15172a"), rough=0.3)
    MAT["ink"] = T.mat("Ink", srgb("#ff9f1c"), rough=0.22, emit=0.12, coat=0.6)   # (1.0, 0.62, 0.11) sRGB
    MAT["inkdeep"] = T.mat("InkDeep", srgb("#d9730b"), rough=0.3, emit=0.08)
    MAT["white"] = T.mat("White", srgb("#ffffff"), rough=0.35)
    MAT["gun"] = T.mat("GunDark", srgb("#2d3142"), rough=0.35, metal=0.2)
    MAT["gun2"] = T.mat("GunSteel", srgb("#566184"), rough=0.35, metal=0.2)
    MAT["stock"] = T.mat("Stock", srgb("#b4b9c8"), rough=0.4)
    MAT["brass"] = T.mat("Brass", srgb("#e0b44a"), rough=0.3, metal=0.6)
    MAT["blue"] = T.mat("EnemyInk", srgb("#2f63ff"), rough=0.2, emit=0.25, coat=0.6)
    MAT["pole"] = T.mat("Pole", srgb("#e9ebf2"), rough=0.4)
    MAT["dummy"] = T.mat("Dummy", srgb("#8c93ad"), rough=0.6)
    MAT["base"] = T.mat("Base", srgb("#2a2e44"), rough=0.6)


# ---------------------------------------------------------------------------------------------------------- objects
OBJ = {}      # keyed objects (joints + props)
PAR = {}
def joint(name, parent=None):
    e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e)
    e.empty_display_size = 0.15; e.rotation_mode = "QUATERNION"
    if parent:
        e.parent = OBJ[parent]; e.matrix_parent_inverse = Matrix.Identity(4)
    OBJ[name] = e; PAR[name] = parent; return e


def part(j, kind, m, off=(0, 0, 0), rot=(0, 0, 0), size=(1, 1, 1), r=0.5, h=1.0, bevel=0.05, scale=None, name=None):
    if kind == "box": o = T.box(size=size, m=MAT[m], bevel=bevel)
    elif kind == "cyl": o = T.cyl(r=r, h=h, m=MAT[m], verts=24, bevel=min(0.02, r * 0.3))
    else: o = T.sphere(r=r, m=MAT[m], segs=20)
    if scale: o.scale = scale
    o.parent = OBJ[j]; o.matrix_parent_inverse = Matrix.Identity(4)
    o.location = off; o.rotation_euler = tuple(math.radians(a) for a in rot)
    if name: o.name = name
    return o


def mag_parts(j):
    part(j, "box", "ink", off=(0.03, 0, -0.26), rot=(0, -12, 0), size=(0.26, 0.17, 0.52), bevel=0.04)
    part(j, "box", "gun", off=(0.085, 0, -0.52), rot=(0, -12, 0), size=(0.3, 0.2, 0.08), bevel=0.02)


def shell_parts(j):
    part(j, "cyl", "ink", off=(0, 0, 0), rot=(0, 90, 0), r=0.095, h=0.3)
    part(j, "cyl", "brass", off=(-0.16, 0, 0), rot=(0, 90, 0), r=0.1, h=0.06)


def build_figure():
    joint("root"); joint("pelvis", "root"); joint("waist", "pelvis"); joint("neck", "waist")
    for s in "RL":
        joint("sh" + s, "waist"); joint("el" + s, "sh" + s); joint("ha" + s, "el" + s)
        joint("hip" + s, "pelvis"); joint("kn" + s, "hip" + s); joint("an" + s, "kn" + s)
    joint("tank", "waist")
    # torso
    part("pelvis", "box", "pants", off=(0, 0, 0.21), size=(0.9, 1.8, 0.44), bevel=0.06)
    part("pelvis", "box", "strap", off=(0, 0, 0.38), size=(0.93, 1.83, 0.1), bevel=0.02)
    part("waist", "box", "shirt", off=(0, 0, 0.8), size=(0.95, 1.8, 1.6), bevel=0.08)
    for y in (-0.5, 0.5):
        part("waist", "box", "strap", off=(0.485, y, 0.82), size=(0.04, 0.2, 1.52), bevel=0.01)
        part("waist", "box", "strap", off=(0.0, y, 1.615), size=(0.99, 0.2, 0.04), bevel=0.01)
        part("waist", "box", "strap", off=(-0.485, y, 0.82), size=(0.04, 0.2, 1.52), bevel=0.01)
    part("waist", "box", "strap", off=(0.49, 0, 0.42), size=(0.04, 1.2, 0.18), bevel=0.01)
    # head
    part("neck", "box", "skin", off=(0, 0, 0.6), size=(1.1, 1.18, 1.1), bevel=0.12)
    for y in (-0.24, 0.24):
        part("neck", "box", "eye", off=(0.555, y, 0.62), size=(0.04, 0.13, 0.25), bevel=0.015)
    part("neck", "box", "ink", off=(-0.04, 0, 1.12), size=(1.16, 1.24, 0.26), bevel=0.08)
    part("neck", "box", "ink", off=(-0.5, 0, 0.82), size=(0.2, 1.24, 0.72), bevel=0.06)
    # arms (bone along -Z from the joint)
    for s in "RL":
        part("sh" + s, "box", "skin", off=(0, 0, -0.24), size=(0.82, 0.82, 1.12), bevel=0.08)
        part("sh" + s, "box", "shirt", off=(0, 0, 0.1), size=(0.86, 0.86, 0.46), bevel=0.06)   # short sleeve
        part("el" + s, "box", "skin", off=(0, 0, -0.36), size=(0.76, 0.76, 0.76), bevel=0.07)
        part("ha" + s, "box", "skin", off=(0, 0, 0), size=(0.6, 0.6, 0.36), bevel=0.07)
        part("hip" + s, "box", "pants", off=(0, 0, -0.44), size=(0.86, 0.86, 1.04), bevel=0.07)
        part("kn" + s, "box", "pants", off=(0, 0, -0.4), size=(0.84, 0.84, 0.86), bevel=0.07)
        part("an" + s, "box", "shoe", off=(0.12, 0, -0.15), size=(1.08, 0.86, 0.3), bevel=0.07)
    # ink tank
    part("tank", "cyl", "ink", r=0.42, h=1.2)
    part("tank", "cyl", "gun", off=(0, 0, 0.66), r=0.35, h=0.14)
    part("tank", "cyl", "gun", off=(0, 0, -0.66), r=0.35, h=0.14)
    part("tank", "cyl", "gun", off=(0, 0, 0.8), r=0.1, h=0.2)
    for z in (-0.36, 0.36):
        part("tank", "cyl", "white", off=(0, 0, z), r=0.445, h=0.09)
    part("tank", "box", "white", off=(0.3, 0, 0.05), size=(0.12, 0.16, 1.0), bevel=0.02)


def build_guns():
    # Gun A: ink rifle. Origin = right-hand centre on the pistol grip; +X = muzzle, +Z = up.
    joint("gunA", "root")
    part("gunA", "box", "gun", off=(0.25, 0, 0.3), size=(1.15, 0.26, 0.36), bevel=0.05)
    part("gunA", "box", "ink", off=(0.3, 0, 0.42), size=(0.55, 0.28, 0.1), bevel=0.03)
    part("gunA", "box", "gun2", off=(0.95, 0, 0.27), size=(0.7, 0.24, 0.26), bevel=0.05)
    part("gunA", "cyl", "gun", off=(1.55, 0, 0.3), rot=(0, 90, 0), r=0.07, h=0.62)
    part("gunA", "box", "ink", off=(1.88, 0, 0.3), size=(0.12, 0.17, 0.17), bevel=0.03)
    part("gunA", "box", "gun", off=(-0.02, 0, 0.02), rot=(0, -15, 0), size=(0.2, 0.2, 0.42), bevel=0.04)
    part("gunA", "box", "stock", off=(-0.5, 0, 0.24), size=(0.6, 0.2, 0.3), bevel=0.05)
    part("gunA", "box", "gun", off=(-0.82, 0, 0.2), size=(0.08, 0.22, 0.44), bevel=0.02)
    part("gunA", "box", "gun", off=(0.2, 0, 0.53), size=(0.4, 0.08, 0.1), bevel=0.02)
    joint("magA", "gunA"); mag_parts("magA")
    # Gun B: ink shotgun (pump)
    joint("gunB", "root")
    part("gunB", "box", "gun2", off=(0.2, 0, 0.3), size=(0.85, 0.26, 0.38), bevel=0.05)
    part("gunB", "box", "ink", off=(0.2, 0, 0.42), size=(0.55, 0.28, 0.08), bevel=0.02)
    part("gunB", "cyl", "gun", off=(1.25, 0, 0.38), rot=(0, 90, 0), r=0.085, h=1.5)
    part("gunB", "cyl", "gun", off=(1.1, 0, 0.2), rot=(0, 90, 0), r=0.07, h=1.2)
    part("gunB", "box", "gun", off=(-0.02, 0, 0.02), rot=(0, -15, 0), size=(0.2, 0.2, 0.42), bevel=0.04)
    part("gunB", "box", "stock", off=(-0.5, 0, 0.22), size=(0.62, 0.2, 0.3), bevel=0.05)
    part("gunB", "box", "gun", off=(-0.83, 0, 0.2), size=(0.08, 0.22, 0.44), bevel=0.02)
    joint("pumpB", "gunB")
    part("pumpB", "box", "ink", off=(0, 0, 0), size=(0.5, 0.26, 0.22), bevel=0.05)
    for x in (-0.12, 0.0, 0.12):
        part("pumpB", "box", "inkdeep", off=(x, 0, 0), size=(0.04, 0.27, 0.23), bevel=0.0)
    # loose props
    joint("magHand", "root"); mag_parts("magHand")
    joint("magDrop", "root"); mag_parts("magDrop")
    joint("shellHand", "root"); shell_parts("shellHand")
    joint("shellEject", "root"); shell_parts("shellEject")


def build_props():
    # carried enemy flag: pole along local +Z, banner strips hang back along local -X
    joint("flag", "root")
    part("flag", "cyl", "pole", off=(0, 0, 1.7), r=0.08, h=5.4)
    part("flag", "sph", "blue", off=(0, 0, 4.48), r=0.17)
    for i in range(6):
        joint("fs%d" % i, "flag"); part("fs%d" % i, "box", "blue", size=(0.3, 0.06, 1.25), bevel=0.02)
    # training dummy (melee target)
    joint("dummy", "root")
    part("dummy", "cyl", "base", off=(0, 0, 0.08), r=0.75, h=0.16)
    part("dummy", "cyl", "dummy", off=(0, 0, 1.2), r=0.12, h=2.2)
    part("dummy", "box", "blue", off=(0, 0, 3.0), size=(0.8, 1.3, 1.5), bevel=0.15)
    part("dummy", "box", "blue", off=(0, 0, 4.25), size=(0.9, 0.9, 0.9), bevel=0.2)
    part("dummy", "box", "white", off=(0.41, 0, 3.05), size=(0.04, 0.6, 0.6), bevel=0.02)
    # flinch ink balls, splats on the shirt, droplets
    for i in range(3):
        joint("ball%d" % i, "root"); part("ball%d" % i, "sph", "blue", r=0.3)
        joint("splat%d" % i, "root"); part("splat%d" % i, "sph", "blue", r=0.4, scale=(1, 1, 0.22))
    for i in range(24):
        joint("drop%d" % i, "root"); part("drop%d" % i, "sph", "blue", r=0.1)


def build_floor():
    bpy.ops.mesh.primitive_plane_add(size=90, location=(0, 0, 0)); f = bpy.context.object; f.name = "Floor"
    m = bpy.data.materials.new("FloorM"); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links
    bsdf = N["Principled BSDF"]; out = N["Material Output"]
    bsdf.inputs["Roughness"].default_value = 0.85
    tc = N.new("ShaderNodeTexCoord"); mp = N.new("ShaderNodeMapping"); mp.name = "Scroll"
    mp.inputs["Location"].default_value = (0, 0, 0.25)
    ck = N.new("ShaderNodeTexChecker"); ck.inputs["Scale"].default_value = 0.5
    ck.inputs["Color1"].default_value = (*srgb("#252b44"), 1); ck.inputs["Color2"].default_value = (*srgb("#2e3553"), 1)
    L.new(tc.outputs["Object"], mp.inputs["Vector"]); L.new(mp.outputs["Vector"], ck.inputs["Vector"])
    L.new(ck.outputs["Color"], bsdf.inputs["Base Color"])
    ln = N.new("ShaderNodeVectorMath"); ln.operation = "LENGTH"; L.new(tc.outputs["Object"], ln.inputs[0])
    mr = N.new("ShaderNodeMapRange"); mr.inputs["From Min"].default_value = 6.0; mr.inputs["From Max"].default_value = 17.0
    L.new(ln.outputs["Value"], mr.inputs["Value"])
    em = N.new("ShaderNodeEmission"); em.inputs["Color"].default_value = (*BG, 1); em.inputs["Strength"].default_value = 1.0
    mix = N.new("ShaderNodeMixShader")
    L.new(mr.outputs["Result"], mix.inputs["Fac"]); L.new(bsdf.outputs["BSDF"], mix.inputs[1]); L.new(em.outputs["Emission"], mix.inputs[2])
    L.new(mix.outputs["Shader"], out.inputs["Surface"])
    f.data.materials.append(m)
    return mp


BG = srgb("#1a1e30")


# ---------------------------------------------------------------------------------------------------------- tracks
def ease(k, u):
    u = clamp(u, 0.0, 1.0)
    if k == "lin": return u
    if k == "in": return u * u * u
    if k == "in2": return u * u
    if k == "out": return 1 - (1 - u) ** 3
    if k == "snap": return 1 - (1 - u) ** 5
    if k == "back":
        s = 1.9; return 1 + (s + 1) * (u - 1) ** 3 + s * (u - 1) ** 2
    if k == "step": return 1.0 if u >= 1.0 else 0.0
    return u * u * (3 - 2 * u)   # io


def sample(keys, t):
    if t <= keys[0][0]: return keys[0][1], keys[0][1], 0.0
    for i in range(1, len(keys)):
        t1 = keys[i][0]
        if t <= t1:
            t0 = keys[i - 1][0]; u = (t - t0) / (t1 - t0) if t1 > t0 else 1.0
            return keys[i - 1][1], keys[i][1], ease(keys[i][2] if len(keys[i]) > 2 else "io", u)
    return keys[-1][1], keys[-1][1], 0.0


def mixv(a, b, u):
    if isinstance(a, (int, float)): return lerp(a, b, u)
    return tuple(lerp(x, y, u) for x, y in zip(a, b))


def steps(pairs):   # [(t, v), ...] -> keys that jump at each time
    return [(pairs[0][0], pairs[0][1])] + [(t, v, "step") for t, v in pairs[1:]]


DEF = dict(
    root_pos=(0, 0, 0), root_yaw=0.0,
    pelvis_off=(0, 0, 0), pelvis_rot=(0, 0, -10), waist_rot=(0, 4, -22), neck_rot=(0, -4, 30),
    gunA_space="chest", gunA_off=(0, 0, 0), gunA_rot=(0, 0, 0), gunA_vis=1.0,
    gunB_off=(0, 0, 0), gunB_rot=(0, 0, 0), gunB_vis=0.0, pump=0.0,
    handR="gripA", handL="foreA",
    poleR=(-0.25, -0.6, -1), poleL=(-0.3, 1, -0.8),
    footR=(-0.22, -0.6, 0), footL=(0.32, 0.55, 0), footR_p=0.0, footL_p=0.0, footR_yaw=-12.0, footL_yaw=8.0,
    kneeR=(1, -0.15, 0), kneeL=(1, 0.15, 0),
    tank_s=0.0, magA_on=1.0, magHand=0.0, shellHand=0.0, flag_vis=0.0, dummy_vis=0.0, dummy_tilt=0.0,
    scroll=0.0,
)
READY_RT = M4((0.6, -0.46, 3.25), R3((0, 6, 0)))   # rifle grip in root space at the ready pose
READY_CH = None                                    # same, in chest space (filled in after the default pose)
LOW_OFF, LOW_ROT = (-0.4, -0.5, -1.15), (-20, 68, -30)

CLIPS = []
class Clip:
    def __init__(s, name, dur, tracks=None, base=None, fn=None, yaw=0.0, cam=None, props=None):
        s.name, s.dur, s.tracks, s.base, s.fn, s.yaw, s.cam, s.props = name, dur, tracks or {}, base or {}, fn, yaw, cam or {}, props
        s.n = int(round(dur * FPS)); CLIPS.append(s)

    def params(s, t):
        p = dict(DEF); p.update(s.base); p["root_yaw"] = s.yaw
        for k, keys in s.tracks.items():
            a, b, u = sample(keys, t)
            if isinstance(a, str) or (isinstance(a, tuple) and a and isinstance(a[0], str)) or isinstance(b, str):
                p[k] = ("mix", a, b, u)
            else:
                p[k] = mixv(a, b, u)
        if s.fn: s.fn(t, p)
        return p


def add(p, k, v, w=1.0):
    p[k] = tuple(a + b * w for a, b in zip(p[k], v)) if not isinstance(p[k], (int, float)) else p[k] + v * w


def breathe(t, p, dur, amp=1.0):
    k = max(1, round(dur / 2.4)); s = math.sin(2 * math.pi * k * t / dur)
    add(p, "waist_rot", (0, 1.3 * s * amp, 0)); add(p, "pelvis_off", (0, 0, -0.012 * (1 + s) * amp))


# ---------------------------------------------------------------------------------------------------------- solver
def two_bone(S, Tg, la, lb, pole):
    d = Tg - S; dist = d.length
    if dist < 1e-6: d = V(0, 0, -1); dist = 1e-6
    dv = d / dist
    dc = clamp(dist, abs(la - lb) + 1e-3, la + lb - 1e-3)
    a = (la * la - lb * lb + dc * dc) / (2 * dc); h = math.sqrt(max(0.0, la * la - a * a))
    pp = pole - dv * pole.dot(dv)
    if pp.length < 1e-6: pp = dv.orthogonal()
    pp.normalize()
    E = S + dv * a + pp * h
    return E, S + dv * dc, dist - (la + lb)


def seg(A, B, n):
    z = A - B; z.normalize()
    x = n - z * n.dot(z)
    if x.length < 1e-6: x = z.orthogonal()
    x.normalize(); y = z.cross(x)
    return M4(A, Matrix((x, y, z)).transposed())


def hinge(S, E, T2, pole):
    n = (E - S).cross(T2 - E)
    if n.length < 1e-5: n = (T2 - S).cross(pole)
    if n.length < 1e-6: n = V(0, 1, 0)
    return n.normalized()


WARN = []
def solve(p, t=0.0, tag=""):
    W = {}
    W["root"] = M4(p["root_pos"], R3((0, 0, p["root_yaw"])))
    W["pelvis"] = W["root"] @ M4(PELVIS + V(*p["pelvis_off"]), R3(p["pelvis_rot"]))
    W["waist"] = W["pelvis"] @ M4(WAIST, R3(p["waist_rot"]))
    W["neck"] = W["waist"] @ M4(NECK, R3(p["neck_rot"]))
    for g in ("gunA", "gunB"):
        sp = p.get(g + "_space", "chest")
        base = (W["waist"] @ READY_CH) if sp == "chest" else (W["root"] @ READY_RT)
        off = M4(V(*p[g + "_off"]))
        if sp == "chest": W[g] = W["waist"] @ off @ READY_CH @ M4((0, 0, 0), R3(p[g + "_rot"]))
        else: W[g] = W["root"] @ off @ READY_RT @ M4((0, 0, 0), R3(p[g + "_rot"]))
    W["flag"] = W["waist"] @ FLAG_CH
    pts = {
        "gripA": W["gunA"] @ V(0, 0, 0), "foreA": W["gunA"] @ V(0.88, 0, -0.02), "magA": W["gunA"] @ V(0.42, 0, -0.45),
        "gripB": W["gunB"] @ V(0, 0, 0), "foreB": W["gunB"] @ V(0.95 - 0.3 * p["pump"], 0, -0.02),
    }
    def resolve(spec):
        if isinstance(spec, tuple) and spec and spec[0] == "mix":
            return resolve(spec[1]).lerp(resolve(spec[2]), spec[3])
        if isinstance(spec, str): return pts[spec]
        tag_, x, y, z = spec[0], spec[1], spec[2], spec[3]
        if tag_ == "c": return W["waist"] @ V(x, y, z)
        if tag_ == "r": return W["root"] @ V(x, y, z)
        if tag_ == "gA": return W["gunA"] @ V(x, y, z)
        if tag_ == "gB": return W["gunB"] @ V(x, y, z)
        if tag_ == "fl": return W["flag"] @ V(x, y, z)
        raise ValueError(spec)
    for s in "RL":
        S = W["waist"] @ SH[s]
        Tg = resolve(p["hand" + s])
        pole = W["waist"].to_3x3() @ V(*p["pole" + s])
        E, T2, miss = two_bone(S, Tg, A1, A2, pole)
        if miss > 0.06: WARN.append("%s t=%.2f hand%s short by %.2f" % (tag, t, s, miss))
        n = hinge(S, E, T2, pole)
        W["sh" + s] = seg(S, E, n); W["el" + s] = seg(E, T2, n); W["ha" + s] = M4(T2, W["el" + s].to_3x3())
        # legs
        Sh = W["pelvis"] @ HIP[s]
        foot = V(*p["foot" + s])
        A = W["root"] @ (foot + V(0, 0, FOOT_H))
        kp = W["root"].to_3x3() @ V(*p["knee" + s])
        E, T2, miss = two_bone(Sh, A, L1, L2, kp)
        if miss > 0.06: WARN.append("%s t=%.2f foot%s short by %.2f" % (tag, t, s, miss))
        n = hinge(Sh, E, T2, kp)
        W["hip" + s] = seg(Sh, E, n); W["kn" + s] = seg(E, T2, n)
        W["an" + s] = M4(T2 + (A - T2) * 0, W["root"].to_3x3() @ R3((0, p["foot" + s + "_p"], p["foot" + s + "_yaw"])))
    a = p["tank_s"]
    W["tank"] = W["waist"] @ M4(TANK, None, (1 + a, 1 + a, 1 - 1.4 * a))
    return W


def build_locals(p, W, extra):
    """Local (parent-space) matrices for every keyed object. extra: clip props {name: (world matrix, scale)}"""
    Lc = {}
    inv = lambda n: W[n].inverted()
    for n in ("pelvis", "waist", "neck", "shR", "elR", "haR", "shL", "elL", "haL", "hipR", "knR", "anR", "hipL", "knL", "anL", "tank"):
        Lc[n] = inv(PAR[n]) @ W[n] if n != "tank" else inv("waist") @ W["tank"]
    Lc["root"] = W["root"]
    rinv = W["root"].inverted()
    Lc["gunA"] = rinv @ W["gunA"] @ M4((0, 0, 0), None, max(1e-3, p["gunA_vis"]))
    Lc["gunB"] = rinv @ W["gunB"] @ M4((0, 0, 0), None, max(1e-3, p["gunB_vis"]))
    Lc["magA"] = M4(MAG_TOP, None, max(1e-3, p["magA_on"]))
    Lc["pumpB"] = M4((0.95 - 0.3 * p["pump"], 0, 0.2))
    Lc["flag"] = rinv @ W["flag"] @ M4((0, 0, 0), None, max(1e-3, p["flag_vis"]))
    for i in range(6): Lc["fs%d" % i] = extra.get("fs%d" % i, M4((0, 0, 0)))
    hidden = M4((0, -50, -50), None, 1e-3)
    for n in ["magHand", "magDrop", "shellHand", "shellEject", "dummy"] + ["ball%d" % i for i in range(3)] + \
             ["splat%d" % i for i in range(3)] + ["drop%d" % i for i in range(24)]:
        Lc[n] = (rinv @ extra[n]) if n in extra else hidden
    return Lc


# ---------------------------------------------------------------------------------------------------------- flag
def make_flag_ch():
    H = V(0.62, 0.95, 0.7)                    # left-hand grip point, chest space
    D = V(-0.62, 0.12, 0.9).normalized()      # pole axis: up and back over the left shoulder
    back = V(-1, 0, 0); X = (back - D * back.dot(D)).normalized(); Y = D.cross(X)
    return M4(H, Matrix((X, Y, D)).transposed())
FLAG_CH = make_flag_ch()


def flag_strips(t, dur):
    out = {}
    for i in range(6):
        u = (i + 1) / 6
        ph = 2 * math.pi * (2.0 * t / dur * round(dur * 1.0) - 0.22 * i)   # whole cycles per clip
        y = 0.2 * u ** 1.2 * math.sin(ph)
        ang = math.degrees(0.55 * u * math.cos(ph))
        out["fs%d" % i] = M4((0.2 + 0.29 * i, y, 3.75), R3((0, 0, ang)))
    return out


# ---------------------------------------------------------------------------------------------------------- physics props
def fall(p0, v0, t, g=-26.0, floor=0.1, bounce=0.28, spin0=(0, 0, 0)):
    """Deterministic drop with a bounce. Returns (position, spin angles)."""
    pos = V(*p0); vel = V(*v0); ang = V(0, 0, 0); sp = V(*spin0); dt = 1 / 120; tt = 0.0
    while tt < t:
        h = min(dt, t - tt); vel.z += g * h; pos += vel * h; ang += sp * h; tt += h
        if pos.z < floor:
            pos.z = floor
            if vel.z < -1.2: vel.z = -vel.z * bounce; vel.x *= 0.5; vel.y *= 0.5; sp *= 0.4
            else: vel = V(0, 0, 0); sp *= 0.0
    return pos, ang


def droplets(extra, t, t0, origin, base_dir, seed, first, n=6, life=0.55):
    rnd = random.Random(seed)
    for i in range(n):
        d = base_dir.normalized() * rnd.uniform(1.6, 3.2)
        side = d.orthogonal().normalized()
        v = d + side * rnd.uniform(-2.0, 2.0) + V(0, 0, rnd.uniform(1.5, 3.4))
        r = rnd.uniform(0.6, 1.15); tau = t - t0
        if 0 <= tau <= life:
            pos, _ = fall(origin, v, tau, g=-24, floor=0.05)
            s = r * (1 - (tau / life) ** 2)
            extra["drop%d" % (first + i)] = M4(pos, None, max(1e-3, s))


# ---------------------------------------------------------------------------------------------------------- clips
def blend_feet(p, key, a, b, u):
    p[key] = mixv(p[key] if a is None else a, b, u)


# AN1a: magazine reload ------------------------------------------------------------------------------------------
GRAB = ("gA", 0.42, 0, -0.45)
POUCH = ("c", 0.55, 0.95, -0.38)
def fn_reload(t, p):
    breathe(t, p, 3.0, 0.6)

def props_reload(clip, t, p, W):
    ex = {}
    Rg = W["gunA"].to_3x3()
    if p["magHand"] > 0.5:
        ex["magHand"] = M4(W["haL"].translation + Rg @ V(-0.04, 0, 0.57), Rg)
    tr = 1.12
    if t >= tr:
        p0 = clip.params(tr); W0 = solve(p0, tr)
        R0 = W0["gunA"].to_3x3(); start = W0["haL"].translation + R0 @ V(-0.04, 0, 0.57)
        pos, ang = fall(start, (0.9, 0.9, -0.6), t - tr, spin0=(0, 0, 0))
        spin = R3((0, min(110.0, 260 * (t - tr)), 25 * (t - tr)))
        s = 1.0 - ease("io", (t - 2.55) / 0.3) if t > 2.55 else 1.0
        ex["magDrop"] = M4(pos, spin @ R0, max(1e-3, s))
    return ex

CLIP_RELOAD = Clip("reload", 3.0, fn=fn_reload, props=props_reload, tracks={
    "gunA_rot": [(0, (0, 0, 0)), (0.3, (0, 0, 0)), (0.55, (32, -12, 12)), (2.02, (32, -12, 12)), (2.1, (36, -22, 12), "out"),
                 (2.22, (32, -12, 12)), (2.6, (0, 0, 0)), (3.0, (0, 0, 0))],
    "gunA_off": [(0, (0, 0, 0)), (0.3, (0, 0, 0)), (0.55, (-0.12, 0.2, -0.2)), (2.05, (-0.12, 0.2, -0.2)), (2.12, (-0.12, 0.2, -0.13), "out"),
                 (2.24, (-0.12, 0.2, -0.2)), (2.6, (0, 0, 0)), (3.0, (0, 0, 0))],
    "handL": [(0, "foreA"), (0.32, "foreA"), (0.6, GRAB), (0.7, GRAB), (1.0, ("gA", 0.5, 0, -1.08), "out"),
              (1.12, ("gA", 0.56, 0.12, -1.2), "lin"), (1.45, POUCH), (1.58, POUCH), (1.92, ("gA", 0.46, 0, -0.95)),
              (2.04, GRAB, "out"), (2.12, ("gA", 0.4, 0, -0.36), "snap"), (2.24, GRAB), (2.58, "foreA"), (3.0, "foreA")],
    "magA_on": steps([(0, 1.0), (0.7, 0.0), (2.04, 1.0)]),
    "magHand": steps([(0, 0.0), (0.7, 1.0), (1.12, 0.0), (1.58, 1.0), (2.04, 0.0)]),
    "neck_rot": [(0, (0, -4, 30)), (0.45, (0, -4, 30)), (0.72, (0, 20, 50)), (1.95, (0, 20, 50)), (2.35, (0, -4, 30))],
    "waist_rot": [(0, (0, 4, -22)), (0.55, (0, 10, -22)), (2.25, (0, 10, -22)), (2.6, (0, 4, -22))],
})


# AN1b: pump reload -----------------------------------------------------------------------------------------------
def props_pump(clip, t, p, W):
    ex = {}
    Rg = W["gunB"].to_3x3()
    if p["shellHand"] > 0.5:
        ex["shellHand"] = M4(W["haL"].translation + Rg @ V(0.05, 0, 0.2), Rg)
    tr = 1.14
    if t >= tr:
        p0 = clip.params(tr); W0 = solve(p0, tr); R0 = W0["gunB"].to_3x3()
        start = W0["gunB"] @ V(0.25, -0.18, 0.42)
        pos, ang = fall(start, R0 @ V(-0.6, -2.4, 4.2), t - tr, g=-24, floor=0.1)
        s = 1.0 - ease("io", (t - 1.65) / 0.3) if t > 1.65 else 1.0
        ex["shellEject"] = M4(pos, R3((math.degrees(ang.x) + 700 * min(t - tr, 0.45), 0, 40)) @ R0, max(1e-3, s))
    return ex

def fn_pump(t, p):
    breathe(t, p, 2.0, 0.6)

CLIP_PUMP = Clip("pump", 2.0, fn=fn_pump, props=props_pump,
                 base=dict(gunA_vis=0.0, gunB_vis=1.0, handR="gripB", handL="foreB"), tracks={
    "gunB_rot": [(0, (0, 0, 0)), (0.22, (0, 0, 0)), (0.45, (34, -10, 10)), (0.95, (34, -10, 10)), (1.08, (0, -4, 0)),
                 (1.27, (0, -4, 0)), (1.33, (0, -12, 0), "out"), (1.6, (0, 0, 0)), (2.0, (0, 0, 0))],
    "gunB_off": [(0, (0, 0, 0)), (0.22, (0, 0, 0)), (0.45, (-0.1, 0.16, -0.16)), (0.95, (-0.1, 0.16, -0.16)), (1.1, (0, 0, 0)),
                 (1.27, (0, 0, 0)), (1.33, (-0.06, 0, 0.03), "out"), (1.6, (0, 0, 0))],
    "handL": [(0, "foreB"), (0.22, "foreB"), (0.5, POUCH), (0.56, POUCH), (0.78, ("gB", 0.32, 0, -0.34)),
              (0.85, ("gB", 0.3, 0, -0.2), "out"), (0.98, "foreB"), (2.0, "foreB")],
    "pump": [(0, 0.0), (1.02, 0.0), (1.14, 1.0, "snap"), (1.18, 1.0), (1.3, 0.0, "snap"), (2.0, 0.0)],
    "shellHand": steps([(0, 0.0), (0.56, 1.0), (0.85, 0.0)]),
    "neck_rot": [(0, (0, -4, 30)), (0.3, (0, -4, 30)), (0.55, (0, 18, 50)), (1.0, (0, 18, 50)), (1.3, (0, -4, 30))],
})


# AN2: weapon draw on switch ---------------------------------------------------------------------------------------
GUARD = ("c", 0.62, 0.45, 0.3)
CLIP_DRAW = Clip("draw", 2.4, fn=lambda t, p: breathe(t, p, 2.4, 0.5), tracks={
    "gunA_off": [(0, (0, 0, 0)), (0.15, (0, 0, 0)), (0.35, LOW_OFF, "in2"), (1.4, LOW_OFF), (2.0, (0, 0, 0), "back"), (2.4, (0, 0, 0))],
    "gunA_rot": [(0, (0, 0, 0)), (0.15, (0, 0, 0)), (0.35, LOW_ROT, "in2"), (1.4, LOW_ROT), (2.0, (0, 0, 0), "back"), (2.4, (0, 0, 0))],
    "gunB_off": [(0, LOW_OFF), (0.35, LOW_OFF), (0.95, (0, 0, 0), "back"), (1.2, (0, 0, 0)), (1.4, LOW_OFF, "in2"), (2.4, LOW_OFF)],
    "gunB_rot": [(0, LOW_ROT), (0.35, LOW_ROT), (0.95, (0, 0, 0), "back"), (1.2, (0, 0, 0)), (1.4, LOW_ROT, "in2"), (2.4, LOW_ROT)],
    "gunA_vis": steps([(0, 1.0), (0.35, 0.0), (1.4, 1.0)]),
    "gunB_vis": steps([(0, 0.0), (0.35, 1.0), (1.4, 0.0)]),
    "handR": steps([(0, "gripA"), (0.35, "gripB"), (1.4, "gripA")]),
    "handL": [(0, "foreA"), (0.15, "foreA"), (0.3, GUARD), (0.8, GUARD), (0.93, "foreB", "out"), (1.2, "foreB"),
              (1.33, GUARD), (1.85, GUARD), (1.98, "foreA", "out"), (2.4, "foreA")],
    "waist_rot": [(0, (0, 4, -22)), (0.15, (0, 4, -22)), (0.35, (0, 11, -30)), (0.85, (0, 4, -22)), (1.2, (0, 4, -22)),
                  (1.4, (0, 11, -30)), (1.9, (0, 4, -22))],
    "neck_rot": [(0, (0, -4, 30)), (0.15, (0, -4, 30)), (0.35, (0, 14, 20)), (0.8, (0, -4, 30)), (1.2, (0, -4, 30)),
                 (1.4, (0, 14, 20)), (1.85, (0, -4, 30))],
})


# AN3: slide seen by other players ---------------------------------------------------------------------------------
def make_speed(dur, period=4.0):
    def v(t):
        if t < 0.2: return 0.0
        if t < 0.95: return 9.0 * ease("io", (t - 0.2) / 0.75)
        if t < 1.1: return lerp(9.0, 14.0, ease("out", (t - 0.95) / 0.15))
        if t < 1.85: return lerp(14.0, 2.5, ease("out", (t - 1.1) / 0.75))
        if t < 2.2: return lerp(2.5, 0.0, ease("io", (t - 1.85) / 0.35))
        return 0.0
    N = 3000; ts = [dur * i / N for i in range(N + 1)]; d = [0.0]
    for i in range(N): d.append(d[-1] + 0.5 * (v(ts[i]) + v(ts[i + 1])) * (dur / N))
    k = max(period, round(d[-1] / period) * period) / d[-1]
    return lambda t: k * d[min(N, int(round(t / dur * N)))]
SLIDE_D = make_speed(3.0)


def gait(phi, A, lift, side_y, foot_fwd=0.0):
    ph = phi % (2 * math.pi)
    x = A * math.cos(ph)
    z = 0.0 if ph < math.pi else lift * math.sin(ph - math.pi)
    return (x + foot_fwd, side_y, z)


def fn_slide(t, p):
    d = SLIDE_D(t); p["scroll"] = d
    A = 0.68; phi = math.pi * d / (2 * A) + math.pi * 0.5
    wr = clamp((t - 0.2) / 0.3, 0, 1) * (1 - clamp((t - 0.95) / 0.15, 0, 1))
    ws = ease("out", (t - 0.95) / 0.17) * (1 - ease("io", (t - 1.85) / 0.45))
    # run gait
    rR = gait(phi, A, 0.45, -0.5, 0.05); rL = gait(phi + math.pi, A, 0.45, 0.5, 0.05)
    stR, stL = DEF["footR"], DEF["footL"]
    fR = mixv(stR, rR, wr); fL = mixv(stL, rL, wr)
    slR, slL = (1.42, -0.42, 0.0), (-0.62, 0.42, 0.0)
    p["footR"] = mixv(fR, slR, ws); p["footL"] = mixv(fL, slL, ws)
    p["footR_p"] = lerp(0.0, -42.0, ws) + wr * 12 * math.sin(phi); p["footL_p"] = lerp(0.0, 70.0, ws) + wr * 12 * math.sin(phi + math.pi)
    p["footR_yaw"] = lerp(-12, 0, max(wr, ws)); p["footL_yaw"] = lerp(8, 0, max(wr, ws))
    p["kneeL"] = mixv(DEF["kneeL"], (0.6, 0.2, -1.0), ws)
    bob = abs(math.sin(phi)) * 0.12
    p["pelvis_off"] = mixv(mixv((0, 0, 0), (0.05, 0, -0.16 - bob), wr), (-0.12, 0, -1.05), ws)
    p["pelvis_rot"] = mixv(mixv((0, 0, -10), (0, 10, -6 + 6 * math.cos(phi)), wr), (0, -16, -8), ws)
    p["waist_rot"] = mixv(mixv((0, 4, -22), (0, 12, -20), wr), (0, -16, -18), ws)
    p["neck_rot"] = mixv(mixv((0, -4, 30), (0, -14, 26), wr), (0, 26, 26), ws)
    p["gunA_rot"] = mixv((0, 3 * math.sin(2 * phi) * wr, 0), (0, 20, 0), ws)
    p["gunA_off"] = mixv((0, 0, 0.04 * math.sin(2 * phi) * wr), (-0.05, 0.05, 0.05), ws)
    if t > 2.2: breathe(t, p, 3.0, 0.4 * clamp((t - 2.2) / 0.4, 0, 1))

CLIP_SLIDE = Clip("slide", 3.0, fn=fn_slide)


# AN4: flag carry ---------------------------------------------------------------------------------------------------
def fn_flag(t, p):
    d = 4.0 * t; p["scroll"] = d
    A = 0.75; phi = math.pi * d / (2 * A)
    p["footR"] = gait(phi, A, 0.3, -0.5); p["footL"] = gait(phi + math.pi, A, 0.3, 0.5)
    p["footR_p"] = 10 * math.sin(phi); p["footL_p"] = 10 * math.sin(phi + math.pi)
    p["footR_yaw"] = -4; p["footL_yaw"] = 4
    c = math.cos(phi)
    p["pelvis_off"] = (0, 0, -0.14 + 0.07 * abs(math.sin(phi)))
    p["pelvis_rot"] = (2.5 * c, 3, 7 * c)
    p["waist_rot"] = (-1.5 * c, 5, -5 * c)
    p["neck_rot"] = (0, -5, -2 * c)
    p["gunA_off"] = (-0.12 + 0.1 * math.sin(phi + math.pi), -0.5, -0.82 + 0.03 * abs(math.sin(phi)))

def props_flag(clip, t, p, W):
    return flag_strips(t, clip.dur)

CLIP_FLAG = Clip("flag", 3.0, fn=fn_flag, props=props_flag,
                 base=dict(gunA_space="root", gunA_off=(-0.12, -0.5, -0.82), gunA_rot=(0, 22, -4), flag_vis=1.0, handL=("fl", 0, 0, 0),
                           poleL=(-0.2, 1, -1), poleR=(-0.4, -1, -0.3)),
                 tracks={})


# AN5: directional flinch ------------------------------------------------------------------------------------------
HITS = [(0.35, "L"), (1.35, "F"), (2.35, "R")]
HIT_IMP = {"L": V(0.1, 0.93, 0.95), "F": V(0.49, 0.15, 0.95), "R": V(0.1, -0.93, 0.95)}
HIT_N = {"L": V(0, 1, 0), "F": V(1, 0, 0), "R": V(0, -1, 0)}
HIT_FROM = {"L": V(0, 1, 0), "F": V(1, 0, 0), "R": V(0, -1, 0)}   # root space, direction toward the shooter


def impulse(tau):
    if tau < 0: return 0.0
    if tau < 0.06: return ease("out", tau / 0.06)
    x = tau - 0.06
    return math.exp(-x / 0.13) * math.cos(2 * math.pi * x / 0.7)


def fn_flinch(t, p):
    breathe(t, p, 3.0, 0.5)
    for th, d in HITS:
        f = 1.35 * impulse(t - th)
        if f == 0: continue
        sg = 1 if d == "L" else -1
        if d == "F":
            add(p, "pelvis_off", (-0.16, 0, -0.06), f); add(p, "pelvis_rot", (0, -5, 0), f)
            add(p, "waist_rot", (0, -19, 0), f); add(p, "neck_rot", (0, 13, 0), f); add(p, "gunA_rot", (0, -10, 0), f)
        else:
            add(p, "pelvis_off", (0, -0.15 * sg, -0.06), f); add(p, "pelvis_rot", (6 * sg, 0, 0), f)
            add(p, "waist_rot", (15 * sg, 0, -12 * sg), f); add(p, "neck_rot", (-11 * sg, 0, 9 * sg), f)
            add(p, "gunA_rot", (0, -6, 9 * sg), f)


def props_flinch(clip, t, p, W):
    ex = {}
    for i, (th, d) in enumerate(HITS):
        p0 = clip.params(th); W0 = solve(p0, th)
        imp_w = W0["waist"] @ HIT_IMP[d]
        frm = W0["root"].to_3x3() @ HIT_FROM[d]
        start = imp_w + frm * 4.6 + V(0, 0, 0.7)
        if th - 0.24 <= t < th:
            u = (t - (th - 0.24)) / 0.24
            pos = start.lerp(imp_w, u) + V(0, 0, 0.35 * math.sin(math.pi * u))
            ex["ball%d" % i] = M4(pos)
        tau = t - th
        if 0 <= tau <= 0.95:
            if tau < 0.06: s = 1.2 * ease("out", tau / 0.06)
            elif tau < 0.14: s = lerp(1.2, 1.0, (tau - 0.06) / 0.08)
            elif tau < 0.6: s = 1.0
            else: s = 1.0 - ease("io", (tau - 0.6) / 0.35)
            n = HIT_N[d]; z = n; x = z.orthogonal().normalized(); y = z.cross(x)
            ex["splat%d" % i] = W["waist"] @ M4(HIT_IMP[d] + n * 0.02, Matrix((x, y, z)).transposed(), max(1e-3, s))
        droplets(ex, t, th, imp_w, frm, seed=11 + i, first=i * 6)
    return ex

CLIP_FLINCH = Clip("flinch", 3.0, fn=fn_flinch, props=props_flinch, yaw=-30.0)


# AN6: idle fidget (tank tap + gun check) --------------------------------------------------------------------------
TAP_OUT = ("c", -0.78, 0.98, 1.08)
TAP_IN = ("c", -0.88, 0.76, 1.0)
REL_OFF, REL_ROT = (0.0, 0.1, -0.24), (0, 12, 0)
def fn_fidget(t, p):
    breathe(t, p, 3.2, 1.0)
    a = 0.0
    for ti in (0.86, 1.02):
        x = t - ti
        if x > 0: a += 0.075 * math.exp(-x / 0.13) * math.sin(2 * math.pi * x / 0.2)
    p["tank_s"] = a

CLIP_FIDGET = Clip("fidget", 3.2, fn=fn_fidget, yaw=-129.0, tracks={
    "gunA_off": [(0, REL_OFF), (0.5, REL_OFF), (0.8, (0.06, -0.08, -0.42)), (1.2, (0.06, -0.08, -0.42)), (1.5, REL_OFF),
                 (1.6, REL_OFF), (1.9, (-0.18, 0.28, 0.12)), (2.75, (-0.18, 0.28, 0.12)), (3.05, REL_OFF), (3.2, REL_OFF)],
    "gunA_rot": [(0, REL_ROT), (0.5, REL_ROT), (0.8, (0, 28, -10)), (1.2, (0, 28, -10)), (1.5, REL_ROT), (1.6, REL_ROT),
                 (1.92, (-72, -6, 26)), (2.1, (-72, -6, 26)), (2.38, (42, -6, 26)), (2.55, (42, -6, 26)), (2.88, REL_ROT), (3.2, REL_ROT)],
    "handL": [(0, "foreA"), (0.5, "foreA"), (0.78, TAP_OUT), (0.86, TAP_IN, "out"), (0.94, TAP_OUT), (1.02, TAP_IN, "out"),
              (1.12, TAP_OUT), (1.48, "foreA"), (3.2, "foreA")],
    "neck_rot": [(0, (0, -2, 34)), (0.45, (0, -2, 34)), (0.75, (0, 10, 78)), (1.2, (0, 10, 78)), (1.5, (0, -2, 34)),
                 (1.62, (0, -2, 34)), (1.92, (-6, 20, 36)), (2.7, (-6, 20, 36)), (3.0, (0, -2, 34))],
    "waist_rot": [(0, (0, 3, -24)), (0.5, (0, 3, -24)), (0.8, (0, 0, -6)), (1.2, (0, 0, -6)), (1.5, (0, 3, -24)), (3.2, (0, 3, -24))],
    "poleL": [(0, (-0.3, 1, -0.8)), (0.5, (-0.3, 1, -0.8)), (0.75, (0.2, 1, 0.3)), (1.2, (0.2, 1, 0.3)), (1.45, (-0.3, 1, -0.8))],
})


# AN7: melee gun-butt swing -----------------------------------------------------------------------------------------
DUMMY_POS = V(2.35, -0.6, 0)
HIT_T = 0.8
def fn_melee(t, p):
    py, wy = p["pelvis_rot"][2], p["waist_rot"][2]
    pp, wp = p["pelvis_rot"][1], p["waist_rot"][1]
    p["neck_rot"] = (0, -(pp + wp) * 0.8, -(py + wy) * 0.85)

def props_melee(clip, t, p, W):
    ex = {}
    tau = t - HIT_T
    tilt = 0.0 if tau < 0 else 24 * math.exp(-tau / 0.32) * math.sin(2 * math.pi * tau / 0.62)
    ex["dummy"] = W["root"] @ M4(DUMMY_POS, R3((0, tilt, 0)))
    imp = W["root"] @ (DUMMY_POS + V(-0.42, -0.3, 4.4))
    droplets(ex, t, HIT_T, imp, W["root"].to_3x3() @ V(-0.6, -0.5, 0.2), seed=41, first=0, n=7, life=0.6)
    return ex

W_READY, P_READY = (0, 4, -22), (0, 0, -10)
# gun A in root space here: grip = READY grip (0.6, -0.46, 3.25) + off, total pitch = 6 + rot pitch. Overhead gun-butt
# smash in the side camera's plane: wind-up 0.40-0.65 s (gun raised over the right shoulder, stock cocked up-back), swing
# 0.65-0.80 s (stock over the top onto the dummy's head), follow-through to 1.2 s, recover by rolling the gun on round.
CLIP_MELEE = Clip("melee", 2.8, fn=fn_melee, props=props_melee, cam=dict(target=(1.0, -0.2, 2.65), alpha=-84, dist=15.0),
                  base=dict(gunA_space="root"), tracks={
    "waist_rot": [(0, W_READY), (0.4, W_READY), (0.65, (0, -12, -26)), (0.8, (0, 18, 4), "in2"), (1.2, (0, 22, 8), "out"),
                  (1.42, (0, 22, 8)), (2.2, W_READY), (2.8, W_READY)],
    "pelvis_rot": [(0, P_READY), (0.4, P_READY), (0.65, (0, -4, -12)), (0.8, (0, 6, 2), "in2"), (1.2, (0, 8, 4), "out"),
                   (1.42, (0, 8, 4)), (2.2, P_READY)],
    "pelvis_off": [(0, (0, 0, 0)), (0.4, (0, 0, 0)), (0.65, (-0.15, 0, -0.06)), (0.8, (0.3, 0, -0.2), "in2"),
                   (1.2, (0.36, 0, -0.26), "out"), (1.42, (0.36, 0, -0.26)), (2.2, (0, 0, 0))],
    "footL": [(0, DEF["footL"]), (0.6, DEF["footL"]), (0.71, (0.62, 0.55, 0.22)), (0.8, (0.9, 0.55, 0), "out"),
              (1.6, (0.9, 0.55, 0)), (1.85, (0.6, 0.55, 0.18)), (2.05, DEF["footL"])],
    "gunA_off": [(0, (0, 0, 0)), (0.4, (0, 0, 0)), (0.65, (-0.4, -0.54, 1.15)), (0.8, (0.6, -0.44, 1.2), "in2"),
                 (1.2, (0.65, -0.39, 0.78), "out"), (1.42, (0.65, -0.39, 0.78)), (2.2, (0, 0, 0))],
    "gunA_rot": [(0, (0, 0, 0)), (0.4, (0, 0, 0)), (0.65, (0, 54, 0)), (0.8, (0, 204, 0), "in2"), (1.2, (0, 226, 0), "out"),
                 (1.42, (0, 226, 0)), (2.2, (0, 360, 0)), (2.8, (0, 360, 0))],
    "handL": [(0, "foreA"), (0.42, "foreA"), (0.6, ("c", 0.62, 0.55, 0.42)), (1.6, ("c", 0.62, 0.55, 0.42)),
              (2.08, "foreA"), (2.8, "foreA")],
    "poleR": [(0, (-0.25, -0.6, -1)), (0.45, (-0.25, -0.6, -1)), (0.65, (-0.3, -1, -0.4)), (1.4, (-0.3, -1, -0.4)), (2.1, (-0.25, -0.6, -1))],
})


# ---------------------------------------------------------------------------------------------------------- camera
CAM_DEF = dict(target=(0.35, 0, 2.35), alpha=-72, dist=14.5, height=4.4, lens=35, shift_x=-0.1)
CAM_CLIP = {"flag": dict(target=(0.0, 0, 3.3), dist=15.5, height=5.0), "flinch": dict(target=(0.2, 0, 2.7)),
            "reload": dict(target=(0.6, -0.3, 2.95), dist=11.8), "pump": dict(target=(0.6, -0.3, 2.95), dist=11.8),
            "draw": dict(target=(0.5, -0.3, 2.85), dist=12.3), "fidget": dict(target=(0.2, 0, 2.7), dist=13.0)}


def set_camera(cam, clip):
    c = dict(CAM_DEF); c.update(CAM_CLIP.get(clip.name, {})); c.update(clip.cam)
    tg = V(*c["target"]); a = math.radians(c["alpha"])
    cam.location = (tg.x + c["dist"] * math.cos(a), tg.y + c["dist"] * math.sin(a), c["height"])
    cam.rotation_mode = "XYZ"
    cam.rotation_euler = (tg - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = c["lens"]; cam.data.shift_x = c["shift_x"]


# ---------------------------------------------------------------------------------------------------------- frame eval
def frame_locals(clip, t):
    p = clip.params(t)
    W = solve(p, t, clip.name)
    extra = clip.props(clip, t, p, W) if clip.props else {}
    return p, W, build_locals(p, W, extra), extra


def apply_locals(Lc):
    for n, m in Lc.items():
        o = OBJ[n]; loc, rot, sca = m.decompose()
        o.location = loc; o.rotation_quaternion = rot; o.scale = sca


def key_locals(Lc, f, prevq):
    for n, m in Lc.items():
        o = OBJ[n]; loc, rot, sca = m.decompose()
        q = prevq.get(n)
        if q is not None and q.dot(rot) < 0: rot = -rot
        prevq[n] = rot
        o.location = loc; o.rotation_quaternion = rot; o.scale = sca
        o.keyframe_insert("location", frame=f); o.keyframe_insert("rotation_quaternion", frame=f); o.keyframe_insert("scale", frame=f)


def project(sc, cam, pt):
    v = world_to_camera_view(sc, cam, pt)
    return [round(v.x * 1920, 1), round((1 - v.y) * 1080, 1)]


def track_points(sc, cam, clip, t, p, W, extra):
    pts = {"head": W["neck"] @ V(0, 0, 0.6), "chest": W["waist"] @ V(0.3, 0, 0.9),
           "handL": W["haL"].translation, "handR": W["haR"].translation,
           "butt": W["gunA"] @ V(-0.86, 0, 0.2), "muzzle": W["gunA"] @ V(1.9, 0, 0.3),
           "muzzleB": W["gunB"] @ V(2.0, 0, 0.38), "footR": W["anR"].translation, "footL": W["anL"].translation}
    if clip.name == "melee": pts["dummy"] = W["root"] @ (DUMMY_POS + V(0, 0, 4.25))
    return {k: project(sc, cam, v) for k, v in pts.items()}


# ---------------------------------------------------------------------------------------------------------- main
def main():
    global READY_CH
    sc = T.stage(bg=BG, floor=False, res=(1280, 720))
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    sc.render.resolution_percentage = 100
    sc.render.fps = FPS
    sc.render.image_settings.quality = 90
    try: sc.eevee.taa_render_samples = 16
    except Exception: pass
    for k, v in (("shadow_ray_count", 3), ("shadow_step_count", 8)):
        try: setattr(sc.eevee, k, v)
        except Exception as e: print("eevee", k, e)
    for ln, sz in (("Key", 2.5), ("Fill", 3.5), ("Rim", 2.5)):
        if ln in bpy.data.lights: bpy.data.lights[ln].size = sz
    build_materials(); build_figure(); build_guns(); build_props(); scroll = build_floor()
    cam = sc.camera
    # ready gun in chest space from the default pose
    p0 = dict(DEF)
    Wr = M4(p0["root_pos"], R3((0, 0, 0)))
    Wp = Wr @ M4(PELVIS, R3(p0["pelvis_rot"])); Ww = Wp @ M4(WAIST, R3(p0["waist_rot"]))
    READY_CH = Ww.inverted() @ READY_RT

    if MODE == "test":
        name = ARGS[1]; times = [float(x) for x in ARGS[2].split(",")]
        pct = int(ARGS[3]) if len(ARGS) > 3 else 50; smp = int(ARGS[4]) if len(ARGS) > 4 else 4
        sc.render.resolution_percentage = pct
        try: sc.eevee.taa_render_samples = smp
        except Exception: pass
        out = os.path.join(ANIM, "frames", "_test"); os.makedirs(out, exist_ok=True)
        clips = [c for c in CLIPS if c.name == name or name == "every"]
        for clip in clips:
            set_camera(cam, clip)
            for t in times:
                if t > clip.dur: continue
                p, W, Lc, extra = frame_locals(clip, t)
                apply_locals(Lc)
                scroll.inputs["Location"].default_value = (p["scroll"], 0, 0.25)
                bpy.context.view_layer.update()
                sc.render.filepath = os.path.join(out, "%s_%.2f.jpg" % (clip.name, t))
                import time as _tm; t0 = _tm.time()
                bpy.ops.render.render(write_still=True)
                print("RENDER %s %.2f took %.1fs" % (clip.name, t, _tm.time() - t0))
        print("WARN", len(WARN)); [print(w) for w in WARN[:40]]
        return

    # full: keyframe every clip on its own frame range, save the .blend, render every frame, write projected tracks
    starts = {}; f0 = 0; prevq = {}
    track = {}
    for clip in CLIPS:
        starts[clip.name] = f0
        set_camera(cam, clip)
        cam.keyframe_insert("location", frame=f0); cam.keyframe_insert("rotation_euler", frame=f0)
        cam.data.keyframe_insert("shift_x", frame=f0); cam.data.keyframe_insert("lens", frame=f0)
        bpy.context.view_layer.update()
        frames = []
        for i in range(clip.n):
            t = i / FPS
            p, W, Lc, extra = frame_locals(clip, t)
            key_locals(Lc, f0 + i, prevq)
            scroll.inputs["Location"].default_value = (p["scroll"], 0, 0.25)
            scroll.inputs["Location"].keyframe_insert("default_value", frame=f0 + i)
            frames.append(track_points(sc, cam, clip, t, p, W, extra))
        track[clip.name] = {"n": clip.n, "dur": clip.dur, "fps": FPS, "frames": frames}
        if clip.name == "melee":   # 60 Hz gun-butt path for the swing streak overlay
            fine = []
            for k in range(int(clip.dur * 60) + 1):
                tt = k / 60; pp = clip.params(tt); WW = solve(pp, tt, "fine")
                fine.append(project(sc, cam, WW["gunA"] @ V(-0.86, 0, 0.2)))
            track[clip.name]["fine"] = {"dt": 1 / 60, "butt": fine}
        f0 += clip.n + 5
    # constant interpolation keeps the camera from drifting between clip ranges
    for ob in [cam, cam.data]:
        if ob.animation_data and ob.animation_data.action:
            try:
                for fc in ob.animation_data.action.fcurves:
                    for kp in fc.keyframe_points: kp.interpolation = "CONSTANT"
            except Exception as e: print("interp", e)
    sc.frame_start, sc.frame_end = 0, f0
    with open(os.path.join(ANIM, "page", "track.js"), "w") as fh:
        fh.write("// written by anim/scripts/build_anim.py: projected (1920x1080) points per clip frame\nexport default ")
        json.dump(track, fh, separators=(",", ":")); fh.write(";\n")
    if MODE == "track":
        print("track only"); return
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ANIM, "anim.blend"))
    print("WARN", len(WARN)); [print(w) for w in WARN[:60]]
    only = ARGS[1].split(",") if len(ARGS) > 1 and ARGS[1] != "-" else None
    for clip in CLIPS:
        if only and clip.name not in only: continue
        out = os.path.join(ANIM, "frames", clip.name); os.makedirs(out, exist_ok=True)
        for i in range(clip.n):
            sc.frame_set(starts[clip.name] + i)
            sc.render.filepath = os.path.join(out, "f%05d.jpg" % i)
            bpy.ops.render.render(write_still=True)
        print("rendered", clip.name, clip.n)


main()
