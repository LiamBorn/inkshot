# build.py: builds the tester-build MODEL mock-ups (MD1-MD7), exports FBX/OBJ + stats, renders 45-frame turntables.
# Run (always under the blender lock):
#   tools/lock.sh blender /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P models/scripts/build.py -- <names|all> [full|check] [frames]
#   check: renders frames 0 and 8 to models/check/<name>_fNN.jpg;  full: 45 frames to models/frames/<name>/
import math, os, sys
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mdlib as L  # noqa: E402
from mdlib import ORANGE, BLUE, WHITE, LIGHT, GREY, DARK, NAVY, CYAN, BLACK  # noqa: E402

TAU = math.pi * 2


# ---------------- MD1 CTF flag + stand ----------------
def md1_flag():
    ink = L.mat("Ink", ORANGE, rough=0.3)
    inkGlow = L.mat("InkGlow", ORANGE, emit=1.5, emit_color=(1.0, 0.42, 0.03))
    zone = L.mat("ZoneInk", ORANGE, alpha=0.42, emit=0.5, rough=0.6, coat=0.0, emit_color=(1.0, 0.42, 0.03))
    cloth = L.mat("BannerInk", ORANGE, rough=0.55, coat=0.1)
    body = L.mat("Body", LIGHT, rough=0.35); white = L.mat("White", WHITE, rough=0.3); dark = L.mat("Trim", DARK, rough=0.4)
    # capture zone disc + its edge ring
    L.disc(5.2, 0.05, (0, 0, 0.025), zone, 64, "Zone_Disc")
    L.ring(5.25, 4.95, 0.09, (0, 0, 0.05), inkGlow, 64, "Ink_ZoneEdge")
    # round stand with a team ring
    L.lathe([(0, 0), (2.0, 0), (2.05, 0.08), (2.05, 0.34), (1.9, 0.42), (0, 0.42)], 48, (0, 0, 0), body, False, "Stand_Base")
    L.ring(1.92, 1.48, 0.14, (0, 0, 0.47), ink, 48, "Ink_StandRing")
    L.lathe([(0, 0.42), (1.45, 0.42), (1.3, 0.62), (0.75, 0.78), (0.42, 0.82), (0, 0.82)], 40, (0, 0, 0), white, False, "Stand_Dome")
    L.disc(0.3, 0.36, (0, 0, 0.98), dark, 20, "Stand_Socket")
    # pole + finial
    L.disc(0.13, 7.3, (0, 0, 0.82 + 3.65), body, 16, "Pole")
    L.sphere(0.3, (0, 0, 8.25), ink, segs=20, rings_=10, name="Ink_Finial")
    L.disc(0.19, 2.5, (0, 0, 6.55), white, 16, "Banner_Sleeve")
    # banner: 18 x 8 grid, bent with a travelling wave (animated per frame, loops over the turntable)
    g = L.grid(18, 8, "Ink_Banner"); g.data.materials.append(cloth)
    base = [(v.co.x, v.co.z) for v in g.data.vertices]
    Lx, Hz, x0, z0 = 3.7, 2.4, 0.17, 5.3

    def wave(phase):
        for v, (u, w) in zip(g.data.vertices, base):
            k = u ** 1.15
            y = 0.55 * k * math.sin(TAU * (u * 1.25) - phase) + 0.08 * k * math.sin(TAU * (w * 0.8) - phase * 1.3)
            x = x0 + Lx * u - 0.18 * k * (1 - math.cos(TAU * u * 1.25 - phase))
            z = z0 + Hz * w - 0.32 * u * u
            v.co = (x, y, z)
        g.data.update()
    wave(0.6)
    so = g.modifiers.new("Solidify", "SOLIDIFY"); so.thickness = 0.06; so.offset = 0
    L._finish(g, None, 0, 2, True, 60)
    return dict(target=(0, 0, 3.7), dist=35, height=11, per_frame=lambda i, u: wave(0.6 + TAU * 2 * u))


# ---------------- MD2 Jump pad ----------------
def md2_jumppad():
    body = L.mat("Body", LIGHT, rough=0.35); top = L.mat("Top", NAVY, rough=0.7, coat=0.0); white = L.mat("White", WHITE, rough=0.3)
    glowCore = L.mat("GlowCore", (0.1, 0.62, 0.78), emit=1.1, rough=0.9, coat=0.0, emit_color=(0.0, 0.78, 1.0)); arrow = L.mat("GlowArrow", CYAN, emit=2.6)
    L.lathe([(0, 0), (3.1, 0), (3.15, 0.1), (3.15, 0.36), (2.98, 0.56), (2.62, 0.58), (2.52, 0.44), (0, 0.44)], 48, (0, 0, 0), body, False, "Pad_Body")
    L.disc(2.53, 0.04, (0, 0, 0.45), top, 48, "Pad_Top")
    L.ring(1.28, 1.02, 0.16, (0, 0, 0.53), white, 40, "Core_Rim")
    L.disc(1.03, 0.2, (0, 0, 0.52), glowCore, 40, "Glow_Core")
    # chevron ring: 8 glowing chevrons pointing outward ("up and away")
    chev = [(-0.42, -0.42), (0.0, -0.08), (0.42, -0.42), (0.42, -0.1), (0.0, 0.3), (-0.42, -0.1)]
    for k in range(8):
        a = TAU * k / 8
        o = L.prism([(x, y) for x, y in chev], 0.07, (math.cos(a) * 1.92, math.sin(a) * 1.92, 0.5), arrow, (0, 0, a - math.pi / 2), f"Glow_Chevron{k + 1}")
    # two floating "up" chevron rings over the core (rise and fade, loop)
    shells = []   # launch rings: rise from the core, shrink and fade (3 per turn, staggered)
    for k in range(3):
        m = L.mat(f"GlowUp{k + 1}", CYAN, emit=2.5, alpha=0.8)
        s = L.torus(1.0, 0.07, (0, 0, 0.9 + k * 0.6), m, (0, 0, 0), 40, 8, f"Fx_LaunchRing{k + 1}")
        shells.append((s, m))

    def anim(i, u):
        for k, (s, m) in enumerate(shells):
            p = (u * 3 + k / 3) % 1.0
            s.location.z = 0.7 + p * 2.4
            sc = 1.05 - 0.4 * p; s.scale = (sc, sc, 1)
            a = math.sin(math.pi * min(1, p * 1.15)) if p < 0.87 else 0.0
            b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Alpha"].default_value = 0.9 * a
            b.inputs["Emission Strength"].default_value = 2.5 * a
        glowCore.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.1 + 0.3 * math.sin(TAU * 3 * u)
    anim(0, 0.0)
    return dict(target=(0, 0, 0.9), dist=16, height=7.4, per_frame=anim)


# ---------------- MD3 Team spawn pad ----------------
def md3_spawnpad():
    body = L.mat("Body", LIGHT, rough=0.35); inset = L.mat("Inset", (0.66, 0.69, 0.76), rough=0.6, coat=0.0)
    ink = L.mat("Ink", ORANGE, rough=0.45, coat=0.1); inkGlow = L.mat("InkGlow", (0.95, 0.5, 0.06), emit=0.55, emit_color=(1.0, 0.42, 0.03)); white = L.mat("White", WHITE, rough=0.3)
    L.lathe([(0, 0), (6.5, 0), (6.55, 0.08), (6.55, 0.36), (6.35, 0.52), (0, 0.52)], 64, (0, 0, 0), body, False, "Pad_Body")
    L.ring(6.1, 5.4, 0.1, (0, 0, 0.55), inkGlow, 64, "Ink_TeamRing")
    L.disc(5.1, 0.03, (0, 0, 0.53), inset, 64, "Pad_Inset")
    # inset arrows pointing out of the spawn (6 of them)
    arrowPts = [(-0.32, -0.9), (0.32, -0.9), (0.32, 0.15), (0.72, 0.15), (0.0, 0.95), (-0.72, 0.15), (-0.32, 0.15)]
    for k in range(6):
        a = TAU * k / 6 + TAU / 12
        L.prism(arrowPts, 0.06, (math.cos(a) * 3.35, math.sin(a) * 3.35, 0.55), ink, (0, 0, a - math.pi / 2), f"Ink_Arrow{k + 1}")
    L.ring(1.75, 1.45, 0.08, (0, 0, 0.56), white, 40, "Center_Rim")
    L.disc(1.42, 0.06, (0, 0, 0.55), ink, 40, "Ink_Center")
    return dict(target=(0, 0, -0.4), dist=38, height=24, shift_y=0.0)


# ---------------- MD4 Base gate panel ----------------
def md4_gate():
    body = L.mat("Body", LIGHT, rough=0.35); white = L.mat("White", WHITE, rough=0.3)
    trim = L.mat("InkTrim", BLUE, emit=1.4, rough=0.3); ink = L.mat("Ink", BLUE, rough=0.3)
    glass = L.mat("FieldPanel", (0.45, 0.62, 1.0), alpha=0.28, emit=0.25, rough=0.1)
    lineM = L.mat("FieldLine", (0.55, 0.72, 1.0), alpha=0.7, emit=1.8)
    for sx in (-1, 1):
        L.box((1.8, 1.8, 0.5), (sx * 6.0, 0, 0.25), body, 0.08, 2, f"Post_Foot{'L' if sx < 0 else 'R'}")
        L.box((1.2, 1.2, 8.6), (sx * 6.0, 0, 4.8), white, 0.1, 2, f"Post_{'L' if sx < 0 else 'R'}")
        for sy in (-1, 1):
            L.box((0.36, 0.08, 7.0), (sx * 6.0, sy * 0.62, 4.7), trim, 0.03, 1, f"Ink_PostTrim{'L' if sx < 0 else 'R'}{'F' if sy < 0 else 'B'}")
    L.box((13.4, 1.3, 1.1), (0, 0, 9.4), white, 0.1, 2, "Beam")
    for sy in (-1, 1):
        L.box((11.2, 0.08, 0.3), (0, sy * 0.67, 9.4), trim, 0.03, 1, f"Ink_BeamTrim{'F' if sy < 0 else 'B'}")
        L.disc(0.62, 0.1, (0, sy * 0.72, 9.4), white, 32, f"Emblem_Rim{'F' if sy < 0 else 'B'}", 0, (math.pi / 2, 0, 0))
        L.disc(0.46, 0.12, (0, sy * 0.75, 9.4), ink, 32, f"Ink_Emblem{'F' if sy < 0 else 'B'}", 0, (math.pi / 2, 0, 0))
    L.box((10.8, 1.0, 0.36), (0, 0, 0.18), body, 0.06, 2, "Sill")
    L.box((10.8, 0.14, 8.3), (0, 0, 4.67), glass, 0.0, 1, "Field_Panel")
    lines = []
    for k in range(5):
        o = L.box((10.8, 0.18, 0.07), (0, 0, 1.0 + k * 1.6), lineM, 0.0, 1, f"Field_Line{k + 1}"); lines.append(o)

    def anim(i, u):
        for k, o in enumerate(lines):
            o.location.z = 0.55 + ((k / 5 + u * 2) % 1.0) * 8.1
    anim(0, 0.0)
    return dict(target=(0, 0, 4.6), dist=44, height=12, per_frame=anim, shift_x=0.0)


# ---------------- MD5 Ink Tempest canister ----------------
def md5_canister():
    white = L.mat("Body", WHITE, rough=0.3); dark = L.mat("Cap", DARK, rough=0.4)
    ink = L.mat("Ink", ORANGE, rough=0.3); window = L.mat("InkWindow", ORANGE, emit=1.7, rough=0.2, emit_color=(1.0, 0.42, 0.03))
    L.lathe([(0, 0.28), (0.36, 0.28), (0.48, 0.36), (0.5, 0.48), (0.5, 0.56), (0, 0.56)], 32, (0, 0, 0), dark, False, "Cap_Bottom")
    L.disc(0.48, 1.0, (0, 0, 1.06), white, 32, "Body")
    L.disc(0.495, 0.56, (0, 0, 1.06), window, 32, "Glow_InkWindow")
    for z in (0.76, 1.36):
        L.ring(0.54, 0.44, 0.08, (0, 0, z), white, 32, f"Window_Band{1 if z < 1 else 2}")
    for k in range(4):
        a = TAU * k / 4 + TAU / 8
        L.box((0.08, 0.11, 0.62), (math.cos(a) * 0.505, math.sin(a) * 0.505, 1.06), white, 0.02, 1, f"Window_Rib{k + 1}", (0, 0, a))
    L.lathe([(0, 1.56), (0.5, 1.56), (0.5, 1.64), (0.42, 1.76), (0.2, 1.82), (0.17, 1.96), (0, 1.97)], 32, (0, 0, 0), dark, False, "Cap_Top")
    L.torus(0.13, 0.035, (0, 0, 2.08), ink, (math.pi / 2, 0, 0), 16, 6, "Ink_PullRing")
    for k in range(4):
        L.fin([(0.3, 0.72), (0.3, 0.1), (0.8, 0.0), (0.8, 0.22), (0.52, 0.6)], 0.07, TAU * k / 4, ink, f"Ink_Fin{k + 1}")

    def anim(i, u):
        window.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.7 + 0.4 * math.sin(TAU * 3 * u)
    return dict(target=(0, 0, 1.05), dist=9.0, height=3.4, per_frame=anim)


# ---------------- MD6 Practice dummy ----------------
def md6_dummy():
    white = L.mat("Body", WHITE, rough=0.35); base = L.mat("Base", DARK, rough=0.45); grey = L.mat("Spring", GREY, rough=0.3, metal=0.4)
    ink = L.mat("Ink", BLUE, rough=0.3)
    L.lathe([(0, 0), (1.55, 0), (1.6, 0.12), (1.45, 0.45), (0.95, 0.72), (0, 0.78)], 40, (0, 0, 0), base, False, "Base")
    L.disc(0.17, 0.9, (0, 0, 1.15), grey, 16, "Spring_Post")
    for k in range(4):
        L.torus(0.36, 0.08, (0, 0, 0.86 + k * 0.18), grey, (0, 0, 0), 16, 6, f"Spring{k + 1}")
    L.lathe([(0, 1.5), (0.55, 1.52), (0.92, 1.75), (1.04, 2.3), (1.02, 3.0), (0.88, 3.55), (0.55, 3.82), (0, 3.86)], 32, (0, 0, 0), white, False, "Torso")
    L.disc(0.26, 0.3, (0, 0, 3.92), white, 16, "Neck")
    L.sphere(0.66, (0, 0, 4.6), white, segs=24, rings_=12, name="Head")
    for sx in (-1, 1):
        L.disc(0.27, 0.62, (sx * 1.25, 0, 3.05), white, 16, f"Arm{'L' if sx < 0 else 'R'}", 0, (0, math.pi / 2, 0))
        L.sphere(0.3, (sx * 1.58, 0, 3.05), white, segs=16, rings_=8, name=f"Hand{'L' if sx < 0 else 'R'}")
    # bullseye front and back
    for sy, tag in ((-1, "F"), (1, "B")):
        # a target puck: back half buried in the torso, rings stepped forward so they never z-fight
        for r, front, depth, m, nm in ((0.8, 1.12, 0.5, ink, "Ring"), (0.56, 1.15, 0.1, white, "Gap"), (0.3, 1.18, 0.1, ink, "Eye")):
            L.disc(r, depth, (0, sy * (front - depth / 2), 2.55), m, 32, f"{'Ink_' if m is ink else ''}Target{nm}{tag}", 0, (math.pi / 2, 0, 0))
    L.torus(0.64, 0.07, (0, 0, 4.72), ink, (0, 0, 0), 24, 6, "Ink_Headband")
    return dict(target=(0, 0, 2.55), dist=19.5, height=5.4)


# ---------------- MD7 Goo form (decision preview for D22) ----------------
def md7_goo():
    goo = L.mat("GooInk", ORANGE, rough=0.16, coat=1.0)
    eyeW = L.mat("EyeWhite", WHITE, rough=0.2, coat=0.6); pupil = L.mat("Pupil", BLACK, rough=0.15, coat=1.0)
    hi = L.mat("Highlight", WHITE, emit=1.2)
    Hh, R = 2.45, 1.18

    def prof_r(t):  # t in [0, pi]: bottom -> top
        z = (1 - math.cos(t)) / 2
        return R * math.sin(t) * (1 - 0.5 * z ** 1.6) + (0.0 if t < math.pi * 0.5 else 0.0)

    def prof_z(t):
        z = (1 - math.cos(t)) / 2
        return Hh * (z * 0.82 if z < 0.5 else 0.41 + (z - 0.5) * 1.18)
    N = 22
    prof = [(prof_r(math.pi * k / N), prof_z(math.pi * k / N)) for k in range(N + 1)]
    prof[0] = (0, 0); prof[-1] = (0, prof[-1][1])
    body = L.lathe(prof, 40, (0, 0, 0), goo, False, "Ink_GooBody", 0, True, 80)

    def r_at(z):
        best = 0
        for k in range(N):
            (r1, z1), (r2, z2) = prof[k], prof[k + 1]
            if z1 <= z <= z2 and z2 > z1: best = r1 + (r2 - r1) * (z - z1) / (z2 - z1)
        return best
    parts = [body]
    ez = 1.32
    for sx in (-1, 1):
        x = sx * 0.4; rz = r_at(ez); y = -math.sqrt(max(rz * rz - x * x, 0.01)) + 0.06
        parts.append(L.sphere(0.3, (x, y, ez), eyeW, (0.82, 0.55, 1.12), 20, 10, f"Eye{'L' if sx < 0 else 'R'}"))
        parts.append(L.sphere(0.16, (x * 0.98, y - 0.13, ez - 0.02), pupil, (0.85, 0.55, 1.1), 16, 8, f"Pupil{'L' if sx < 0 else 'R'}"))
        parts.append(L.sphere(0.05, (x * 0.98 - 0.05, y - 0.21, ez + 0.08), hi, (1, 1, 1), 10, 5, f"Shine{'L' if sx < 0 else 'R'}"))
    # small goo puddle at the base (wavy edge)
    L.lathe([(0, 0.0), (1.32, 0.0), (1.28, 0.04), (0, 0.05)], 48, (0, 0, 0.002), goo, False, "Ink_Puddle", 0, True, 60,
            wobble=lambda a, r, z: 1 + 0.09 * math.sin(5 * a + 0.7) + 0.05 * math.sin(9 * a))
    squash = L.root("Squash")
    for p in parts: p.parent = squash

    def anim(i, u):
        s = math.sin(TAU * 2 * u)
        squash.scale = (1 - 0.03 * s, 1 - 0.03 * s, 1 + 0.05 * s)
    return dict(target=(0, 0, 1.15), dist=10.5, height=3.6, per_frame=anim, squash=squash)


MODELS = {"md1_flag": md1_flag, "md2_jumppad": md2_jumppad, "md3_spawnpad": md3_spawnpad, "md4_gate": md4_gate,
          "md5_canister": md5_canister, "md6_dummy": md6_dummy, "md7_goo": md7_goo}


def main():
    a = L.T.args()
    names = list(MODELS) if not a or a[0] == "all" else a[0].split(",")
    mode = a[1] if len(a) > 1 else "check"
    for name in names:
        L.reset_parts(); L.setup()
        cfg = MODELS[name]()
        st = L.export(name)
        rt = L.root("Root")
        for o in list(L.PARTS) + ([cfg["squash"]] if cfg.get("squash") else []):
            if o.parent is None: o.parent = rt
        kw = dict(target=cfg["target"], dist=cfg["dist"], height=cfg["height"], per_frame=cfg.get("per_frame"))
        for k in ("shift_x", "shift_y"):
            if k in cfg: kw[k] = cfg[k]
        if mode == "full":
            L.turntable(os.path.join(L.TB, "models", "frames", name), rt, 45, **kw)
        else:
            out = os.path.join(L.TB, "models", "check", name);
            L.turntable(out, rt, 45, only=[0, 8, 30], **kw)
        print("DONE", name, st["tris"], st["size_studs"])


main()
