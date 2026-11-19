"""Ink Sniper: an original concept, built as a low-poly source model.

Design language: the user's cream / black / blue ink-gun sheet (ref/design_ref_sheet.webp): cream armour plates over a
black frame, a black splat mark, blue ink blotches, a blue ink jug held by a black strap, ink dripping from the muzzle.
Modelling style: the user's low-poly picture (ref/style_ref_lowpoly.png): 8-sided tubes, hard facets, NO chamfers,
one flat colour per piece.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P build_ink_sniper.py

Coordinates are this file's own side-view drawing, in "pixels": x runs along the gun from the muzzle (0) to the butt
(1000), y runs DOWN, the bore is at y = 300, widths are across the gun. The gun is 3.4 studs long (the game's sniper).
"""
import importlib
import math
import os
import sys

import bmesh
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
_KITS = [os.environ.get("GAME_MODEL_KIT"), os.path.expanduser("~/.claude/skills/blender-game-model/scripts"),
         os.path.join(HERE, "..", "..", "..", "blender", "kit")]
sys.path.insert(0, next(p for p in _KITS if p and os.path.isfile(os.path.join(p, "gunkit.py"))))
import gunkit  # noqa: E402

importlib.reload(gunkit)

AX = 300.0          # bore axis (y)
SC = 198.0          # scope axis (y)
k = gunkit.Kit("InkSniper", studs=3.4, x_muzzle=0, x_butt=1000, grip_xy=(778, 404))

# Palette: sampled from the design sheet (cream plate, black frame, blue pipe, the jug's light and deep blue).
CREAM = k.material("Cream", (220, 201, 177), rough=0.65)
BLACK = k.material("Black", (38, 37, 42), rough=0.6)
BLUE = k.material("Blue", (8, 135, 235), rough=0.4)
INK = k.material("Ink", (60, 170, 245), rough=0.25, kind="glow", rgb_deep=(4, 112, 222))
GLASS = k.material("Glass", (150, 212, 250), rough=0.2)
SHADOW = k.material("Shadow", (16, 16, 20), rough=0.8, kind="shadow")

LOW = dict(mods=False)                      # low-poly: no chamfers, no bevel modifiers, on every part


def rect(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def tube(name, sections, mat, sides=8, **kw):
    return k.loft(name, sections, mat, sides=sides, **LOW, **kw)


def block(name, poly, width, mat, **kw):
    return k.prism(name, poly, width, mat, **LOW, **kw)


def both_sides(name, poly, mat, x_face, proud=2.5, sink=2.0):
    """A thin flat patch of colour on both sides of the gun: it stands `proud` px off a side face that is x_face px
    out from the centre plane, and is buried `sink` px into it."""
    w = proud + sink
    for tag, s in (("L", 1), ("R", -1)):
        k.prism(f"{name}{tag}", poly, w, mat, xc_px=s * (x_face - sink + w / 2), **LOW)


def stack(name, rings, mat, sides=8):
    """An upright faceted solid from level rings, top to bottom: (y, x_centre, length_along_gun, width_across).
    Used for the ink jug and the drip, which stand up and down instead of lying along the gun."""
    bm = bmesh.new()
    ph = math.pi / sides
    loops = []
    for y, xc, ln, w in rings:
        loops.append([bm.verts.new((math.cos(ph + 2 * math.pi * i / sides) * k.L(w) / 2 / math.cos(ph),
                                    k.Y(xc) + math.sin(ph + 2 * math.pi * i / sides) * k.L(ln) / 2 / math.cos(ph),
                                    k.Z(y))) for i in range(sides)])
    for a, b in zip(loops, loops[1:]):
        k._bridge(bm, a, b)
    bm.faces.new(loops[0])
    bm.faces.new(loops[-1])
    return k.finish(name, bm, [mat], "Shell", mods=False)


def blob(cx, cy, rx, ry=None, turn=0.0, seed=0, n=9):
    """A small uneven low-poly ink blotch outline: rx along the gun, ry up and down, turned `turn` degrees."""
    ry = rx if ry is None else ry
    wob = (1.0, 0.76, 1.06, 0.7, 0.96, 1.14, 0.8, 1.02, 0.72, 0.9, 1.1)
    t = math.radians(turn)
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        r = wob[(i * 3 + seed) % len(wob)]
        px, py = rx * r * math.cos(a), ry * r * math.sin(a)
        out.append((cx + px * math.cos(t) - py * math.sin(t), cy + px * math.sin(t) + py * math.cos(t)))
    return out


def splat(cx, cy, core, arms, dips=(0.84, 1.0, 0.8, 0.96, 0.86, 1.02, 0.82, 0.94)):
    """A low-poly ink splat outline: an uneven core with lobed arms of different lengths.
    arms = [(angle_deg, length, half_width_deg)]; angle 0 points to the butt, 90 points down."""
    arms = sorted(arms)
    pts = []
    for i, (a, ln, hw) in enumerate(arms):
        nxt_a, _, nxt_hw = arms[(i + 1) % len(arms)]
        if i == len(arms) - 1:
            nxt_a += 360
        neck, bulb = core + 0.35 * (ln - core), core + 0.78 * (ln - core)
        for da, rr in ((-hw, core), (-hw * 0.5, neck), (-hw * 0.92, bulb), (-hw * 0.4, ln), (hw * 0.45, ln * 0.97),
                       (hw * 0.92, bulb), (hw * 0.5, neck), (hw, core)):
            pts.append((a + da, rr))
        pts.append(((a + hw + nxt_a - nxt_hw) / 2, core * dips[i % len(dips)]))   # the valley between two arms
    return [(cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))) for a, r in pts]


# ================================================================================================ muzzle and barrel
k.bored_loft("MuzzleCap", [(0, AX, 70), (16, AX, 96), (62, AX, 96)], CREAM, bore_d=42, bore_depth=46, sides=8, **LOW)
tube("MuzzleRing", [(54, AX, 80), (108, AX, 80)], BLACK)
tube("MuzzleStep", [(104, AX, 66), (126, AX, 66)], BLACK)
tube("Barrel", [(98, AX, 54), (440, AX, 54)], BLACK)
tube("BarrelBand", [(212, AX, 74), (256, AX, 74)], CREAM)
tube("BarrelBandBlue", [(252, AX, 64), (272, AX, 64)], BLUE)

# Ink hanging from the muzzle: it pools in the mouth, runs down the face and ends in a bulb.
stack("InkDrip", [(311, 8, 18, 28), (324, 4, 16, 26), (342, 2, 14, 18), (362, 1, 12, 13), (378, 0, 19, 21),
                  (391, 0, 18, 20), (402, 0, 8, 9)], BLUE, sides=6)
both_sides("BlotchMuzzle", blob(38, 297, 11, 9, turn=20, seed=2), BLUE, 44.3)

# ================================================================================================ body
# One black core from the forend to the back of the receiver; its raised rear top is the scope rail.
block("Core", [(350, 288), (374, 262), (500, 262), (512, 250), (752, 250), (772, 268), (772, 348), (396, 348),
               (350, 318)], 58, BLACK)
# Cream armour plate on each side: a hexagonal front block with a tongue running back along the receiver.
block("Plate", [(360, 288), (382, 266), (548, 266), (566, 284), (700, 284), (724, 304), (724, 318), (612, 318),
                (588, 342), (406, 342), (360, 312)], 76, CREAM)
# The black splat mark on each plate, and blue ink blotches.
both_sides("Splat", splat(470, 304, 17, [(350, 50, 12), (35, 28, 18), (88, 34, 11), (140, 27, 19), (190, 44, 11),
                                        (238, 31, 16), (285, 33, 12), (318, 25, 14)]), BLACK, 38)
both_sides("SplatDotA", blob(536, 286, 6.5, 5.5, turn=30, seed=1, n=7), BLACK, 38)
both_sides("SplatDotB", blob(416, 329, 5.5, 4.5, turn=10, seed=4, n=6), BLACK, 38)
both_sides("SplatDotC", blob(552, 322, 4, seed=3, n=6), BLACK, 38)
both_sides("BlotchPlate", blob(668, 301, 15, 8, turn=12, seed=0), BLUE, 38)
both_sides("BlotchPlateB", blob(390, 284, 9, 7, turn=-35, seed=5), BLUE, 38)
# Blue bars let into the black receiver under the tongue.
both_sides("ReceiverBar", [(630, 325), (706, 325), (700, 337), (624, 337)], BLUE, 29)
# A bolt knob each side (the gun mirrors, so it is ambidextrous).
for tag, s in (("L", 1), ("R", -1)):
    k.cyl_x(f"BoltStem{tag}", 742, 297, 15, s * 24, s * 50, BLACK, sides=6, **LOW)
    k.cyl_x(f"BoltKnob{tag}", 742, 297, 25, s * 46, s * 62, CREAM, sides=8, **LOW)

# ================================================================================================ scope
k.bored_loft("ScopeBell", [(420, SC, 80), (468, SC, 80), (494, SC, 52)], BLACK, bore_d=62, bore_depth=14, sides=8,
             **LOW)
tube("ScopeLensFront", [(427, SC, 56), (440, SC, 56)], GLASS)
tube("ScopeBellBand", [(446, SC, 88), (464, SC, 88)], CREAM)
tube("ScopeTube", [(486, SC, 52), (706, SC, 52)], BLACK)
k.bored_loft("ScopeEye", [(698, SC, 52), (716, SC, 68), (756, SC, 68)], BLACK, bore_d=50, bore_depth=12, end="back",
             sides=8, **LOW)
tube("ScopeLensRear", [(742, SC, 44), (750, SC, 44)], GLASS)
tube("ScopeEyeBand", [(722, SC, 76), (736, SC, 76)], BLUE)
for tag, x0 in (("A", 520), ("B", 646)):
    tube(f"ScopeRing{tag}", [(x0, SC, 64), (x0 + 28, SC, 64)], CREAM)
    block(f"ScopeMount{tag}", rect(x0 + 2, SC + 14, x0 + 26, 256), 36, BLACK)
block("ScopeTurretTop", rect(580, SC - 44, 614, SC - 16), 34, BLACK)
block("ScopeTurretCap", rect(585, SC - 52, 609, SC - 40), 24, CREAM)
for tag, s in (("L", 1), ("R", -1)):
    k.cyl_x(f"ScopeTurret{tag}", 597, SC, 30, s * 16, s * 40, BLACK, sides=8, **LOW)

# ================================================================================================ ink jug
# The magazine is a jug of ink under the body, leaning toward the muzzle, held by a black strap and a black foot.
stack("JugNeck", [(336, 613, 46, 40), (354, 610, 46, 40)], BLACK)
stack("JugGlass", [(348, 611, 62, 48), (368, 607, 90, 68), (402, 600, 92, 70)], GLASS)
stack("JugInk", [(396, 601, 92, 70), (448, 590, 94, 72), (468, 586, 76, 58)], INK)
stack("JugStrap", [(390, 603, 104, 82), (412, 598, 104, 82)], BLACK)
stack("JugFoot", [(458, 588, 98, 76), (482, 583, 88, 68)], BLACK)
block("JugHanger", [(640, 340), (668, 340), (660, 408), (634, 408)], 30, BLACK)
# The ink line: from the jug's neck forward under the forend and up into the barrel's blue band.
k.sweep("InkLine", [(600, 353), (424, 353), (392, 349), (322, 338), (262, 327)], 17, BLUE, sides=6, **LOW)

# ================================================================================================ trigger and grip
block("GuardFront", rect(664, 340, 676, 396), 20, BLACK)
block("GuardBottom", [(664, 384), (742, 384), (750, 398), (664, 398)], 20, BLACK)
block("Trigger", [(700, 342), (715, 342), (711, 368), (701, 383), (694, 377)], 12, BLUE)
block("GripFront", [(728, 338), (774, 338), (802, 468), (754, 468)], 46, CREAM)
block("GripBack", [(770, 338), (800, 338), (830, 468), (798, 468)], 52, BLACK)
block("GripFoot", [(748, 460), (830, 460), (836, 482), (752, 482)], 56, BLACK)
both_sides("BlotchGrip", blob(766, 418, 8, 12, turn=15, seed=6), BLUE, 23)

# ================================================================================================ stock
# A skeleton stock: black spine, cream cheek rest and butt, a cream strut back to the receiver, black butt pad.
block("StockSpine", [(764, 262), (980, 262), (980, 300), (810, 306), (764, 306)], 40, BLACK)
block("StockCheek", [(828, 244), (952, 244), (970, 266), (812, 266)], 50, CREAM)
both_sides("StockWedge", [(786, 270), (874, 270), (848, 297), (786, 297)], BLUE, 20)
both_sides("BlotchCheek", blob(892, 255, 13, 5.5, turn=4, seed=7), BLUE, 25)
block("StockButt", [(926, 257), (984, 257), (984, 410), (948, 410), (912, 374), (932, 304)], 56, CREAM)
block("StockPad", [(976, 242), (1000, 248), (1000, 412), (976, 418)], 64, BLACK)
block("StockStrut", k.slab((772, 332), (950, 394), 28, a0=-14), 44, CREAM)
# The black inner frame of the stock's window: a bar along the strut's upper edge, standing proud of it.
block("StockStrutLiner", k.slab((777.6, 316), (955.6, 378), 14, a0=-12, a1=170), 50, BLACK)
both_sides("BlotchButt", blob(956, 332, 10, 14, turn=-12, seed=8), BLUE, 28)

# ================================================================================================ attachment points
k.empty("Grip", k.GX, k.GY)
mz = k.empty("Muzzle", -8, AX)
mz.rotation_euler = (math.radians(90), 0, 0)
k.empty("SupportGrip", 470, 348)
k.empty("SightLine", 756, SC)
if "Cutters" in k.subs:
    bpy.data.collections.remove(k.subs.pop("Cutters"))
k.report()
