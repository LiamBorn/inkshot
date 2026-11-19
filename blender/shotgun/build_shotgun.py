"""Detailed source model of the cyan pump shotgun (reference/shotgun_model/ref/sheet.png and hero.png).

Run headless:                 Blender -b --factory-startup -P build_shotgun.py
Run inside the open Blender:  python3 ../kit/send_to_blender.py build_shotgun.py
The game mesh, textures and FBX are made from this source by make_shotgun.py.

Every view in the new sheet is drawn in perspective, so none of them can be measured directly. The same gun was
given earlier as a true side / top / front sheet (reference/blaster_model/gun_ref.png, 1672 x 941), so the numbers
here are pixels of THAT sheet's side view: x along the gun (muzzle 88, butt 1281), y down. Barrel axis y = 270,
pump axis y = 340, tank axis y = 147. Colours are sampled from the new pictures.
The new sheet's right side shows an ejection port and a lever that the left side does not have; the model keeps
both sides identical (the build rules need exact left/right symmetry), so those are left out.
"""
import importlib
import math
import os
import sys

import bmesh
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.environ.get("GAME_MODEL_KIT") or os.path.join(os.path.dirname(HERE), "kit"))
import gunkit  # noqa: E402

importlib.reload(gunkit)

GUN_STUDS = 2.5  # the game's InkShotgun is 2.5 studs long
k = gunkit.Kit("Shotgun", studs=GUN_STUDS, x_muzzle=88, x_butt=1281, grip_xy=(1020, 385))
U = k.u  # 1/500 of the gun's length in sheet pixels (2.39 px): chamfer sizes are written as multiples of it
AXB, AXP, AXT = 270, 340, 147

# Colours sampled from the new sheet and hero picture (mid-lit faces).
DARK = k.material("Dark", (80, 82, 104), rough=0.6)
GREY = k.material("Grey", (200, 200, 210), rough=0.5)
CYAN = k.material("Cyan", (160, 224, 233), rough=0.35, kind="glow", rgb_deep=(40, 148, 190))
SHADOW = k.material("Shadow", (38, 39, 52), rough=0.8, kind="shadow")

rect = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]  # noqa: E731

# ============================================================================================================ muzzle
def muzzle():
    """Octagonal muzzle with a dark bore and a wedge vent pocket on each side."""
    sides, phase = 8, math.pi / 8
    bm = bmesh.new()
    x0, x1, xb, yc = 88, 174, 150, AXB + 2
    of = k._ring(bm, k.Y(x0), k.Z(yc), k.L(100), k.L(100), sides, phase)
    ob_ = k._ring(bm, k.Y(x1), k.Z(yc), k.L(100), k.L(100), sides, phase)
    inf = k._ring(bm, k.Y(x0), k.Z(yc), k.L(54), k.L(54), sides, phase)
    inb = k._ring(bm, k.Y(xb), k.Z(yc), k.L(54), k.L(54), sides, phase)
    k._bridge(bm, of, ob_)
    bm.faces.new(ob_)
    k._bridge(bm, inf, of)
    bore = [bm.faces.new((inf[i], inb[i], inb[(i + 1) % sides], inf[(i + 1) % sides])) for i in range(sides)]
    bore.append(bm.faces.new(inb))
    for f in bore:
        f.material_index = 1
    ob = k.finish("MuzzleBrake", bm, [DARK, SHADOW], "Shell", mods=False)
    for side in (1, -1):  # blind pockets: they stop short of the bore
        k.cut(ob, k.prism("Vent_cut", [(112, yc - 15), (146, yc - 6), (146, yc + 6), (112, yc + 15)], 18, SHADOW,
                          "Cutters", xc_px=side * 46, mods=False))
    k.add_mods(ob, bevel_px=3.5 * U, bevel_deg=50)  # chamfer the two ends only: the 8 sides stay crisp


muzzle()
k.loft("MuzzleCollar", [(170, AXB - 2, 130), (222, AXB - 2, 130)], GREY, bevel_px=4.5 * U)
k.loft("MuzzleSpacer", [(219, AXB, 110), (235, AXB, 110)], DARK, bevel_px=0)
k.loft("MuzzleRing", [(232, AXB + 1, 118), (271, AXB + 1, 118)], CYAN, bevel_px=3 * U)

# ============================================================================================== barrel + front sight
k.loft("Barrel", [(268, AXB, 96), (532, AXB, 96)], DARK, sides=8, bevel_px=0)
k.prism("BarrelRail", rect(262, 204, 532, 230), 30, DARK, bevel_px=3 * U)
k.loft("FrontSightKnob", [(222, 168, 62), (278, 168, 62)], DARK, sides=24, bevel_px=5 * U)
k.loft("FrontSightDot", [(214, 168, 36), (226, 168, 36)], CYAN, sides=16, bevel_px=1.5 * U)
k.prism("FrontSightPost", [(232, 190), (270, 190), (292, 200), (328, 224), (328, 232), (232, 232)], 28, DARK,
        bevel_px=3 * U)
k.loft("BarrelClamp", [(526, 248, 100), (564, 248, 100)], DARK, bevel_px=4 * U)
k.loft("BarrelClampRing", [(562, 245, 102), (610, 245, 102)], GREY, bevel_px=4.5 * U)

# ==================================================================================== magazine tube + pump (wide, 160)
k.loft("MagTube", [(262, AXP, 68), (776, AXP, 68)], DARK, sides=16, bevel_px=4 * U)
k.loft("PumpCollarFront", [(305, AXP + 2, 100, 150), (350, AXP + 2, 100, 150)], GREY, bevel_px=4.5 * U)
ridges = [k.loft(f"PumpRidge{i + 1}", [(a, AXP - 1, 112, 160), (b, AXP - 1, 112, 160)], DARK, sides=8, mods=False)
          for i, (a, b) in enumerate([(352, 391), (394, 435), (438, 478), (481, 521), (524, 565)])]
# A solid core under the ridges, so the gaps between them are shallow grooves and not openings to the tube.
core = k.loft("PumpCore", [(351, AXP - 1, 104, 152), (566, AXP - 1, 104, 152)], DARK, sides=8, mods=False)
# One cyan strip sunk into the flat side of the core and all five ridges (ridge flats sit at X = +-74, core at +-70).
k.slot("PumpStrip", ridges + [core], k.capsule(372, 535, AXP, 20), 136, CYAN)
k.add_mods(core, bevel_px=0)
for r in ridges:
    k.add_mods(r, bevel_px=3.5 * U, bevel_deg=50)
k.loft("PumpCollarRear", [(563, AXP + 1, 106, 166), (612, AXP + 1, 106, 166)], GREY, bevel_px=4.5 * U)

# ============================================================================================================ receiver
recv = k.prism("Receiver", [(603, 205), (1040, 205), (1040, 342), (960, 347), (800, 347), (757, 340), (757, 312),
                            (603, 312)], 124, DARK, mods=False)
k.slot("ReceiverStrip", [recv], k.capsule(662, 932, 266, 32), 110, CYAN)
k.add_mods(recv, bevel_px=5 * U)
k.prism("ReceiverDeck", [(606, 214), (612, 191), (624, 186), (984, 186), (984, 214)], 66, DARK, bevel_px=3.5 * U)

# Grey side plates with two bolts each. Each plate is sunk 4 px into the receiver so no faces coincide.
PLATE = [(757, 298), (771, 287), (931, 287), (980, 246), (980, 192), (1015, 192), (1030, 210), (1030, 300),
         (992, 332), (808, 332), (806, 350), (795, 356), (766, 356), (757, 346)]
for side in (1, -1):
    tag = "L" if side > 0 else "R"
    k.prism(f"SidePlate{tag}", PLATE, 12, GREY, xc_px=side * 64, bevel_px=2.5 * U)
    for j, (bx, by) in enumerate([(790, 322), (996, 280)]):
        a, b = (66, 77) if side > 0 else (-77, -66)
        k.cyl_x(f"Bolt{tag}{j + 1}", bx, by, 30, a, b, GREY, "Detail", bevel_px=2.5 * U)

# ============================================================================================================== tank
k.loft("TankFrontCap", [(720, AXT, 64), (728, AXT, 86), (788, AXT, 88)], DARK, bevel_px=3 * U)
k.loft("Tank", [(786, AXT, 106), (939, AXT, 106)], CYAN, bevel_px=4 * U)
k.loft("TankRing", [(936, AXT, 100), (956, AXT, 100)], DARK, bevel_px=0)
k.loft("TankBand", [(952, AXT, 122), (998, AXT, 122)], GREY, bevel_px=4.5 * U)
k.loft("TankRearCap", [(994, AXT, 106), (1030, AXT, 106), (1042, AXT, 84)], DARK, bevel_px=3 * U)
k.prism("TankMount", [(778, 212), (790, 190), (850, 190), (862, 212)], 76, DARK, bevel_px=3 * U)
# Feed pipe: up out of the receiver deck, round a 34 px elbow, into the tank's front cap.
pipe = [(652, 214), (652, 196)]
pipe += [(686 - 34 * math.cos(t), 184 - 34 * math.sin(t)) for t in [i * (math.pi / 2) / 10 for i in range(11)]]
pipe += [(705, 150), (738, 150)]
k.sweep("FeedPipe", pipe, 36, CYAN, sides=16, bevel_px=2 * U)

# Rear sight: a bracket behind the tank with a dial across the gun and a cyan lens on each end.
k.prism("RearSightBracket", [(1026, 122), (1050, 117), (1078, 126), (1096, 146), (1100, 212), (1030, 212)], 44, DARK,
        bevel_px=4 * U)
k.cyl_x("RearSightDial", 1072, 160, 46, -34, 34, DARK, sides=24, bevel_px=3.5 * U)
for side in (1, -1):
    a, b = (31, 37.5) if side > 0 else (-37.5, -31)
    k.cyl_x(f"RearSightLens{'L' if side > 0 else 'R'}", 1072, 160, 26, a, b, CYAN, sides=16, bevel_px=1.2 * U)

# ======================================================================================= trigger, guard, grip, stock
k.prism("TriggerGuard", [(790, 338), (855, 338), (870, 386), (880, 393), (950, 393), (968, 380), (972, 345),
                         (992, 345), (992, 392), (952, 412), (850, 412), (835, 402), (800, 346)], 24, DARK,
        bevel_px=3 * U)
k.prism("Trigger", [(912, 342), (932, 342), (934, 354), (929, 367), (918, 378), (903, 382), (899, 378), (910, 368),
                    (915, 356), (913, 347)], 12, DARK, "Detail", bevel_px=1.5 * U)
k.prism("PistolGrip", [(966, 340), (1038, 340), (1062, 372), (1088, 406), (1102, 428), (1100, 447), (1060, 478),
                       (1030, 492), (1008, 492), (998, 478), (990, 440), (977, 384)], 62, DARK, bevel_px=5 * U)
# The stock narrows behind the receiver and flares toward the butt (widths from the earlier sheet's top view).
k.box_loft("Stock", [(1032, 272.5, 139, 112), (1080, 284, 154, 96), (1140, 299.5, 175, 94), (1204, 315.5, 197, 124)],
           DARK, bevel_px=5 * U)
k.prism("ButtBand", [(1196, 214), (1240, 212), (1240, 431), (1222, 430), (1206, 422), (1198, 410)], 134, CYAN,
        bevel_px=3.5 * U)
k.prism("ButtPlate", [(1238, 209), (1268, 210), (1280, 226), (1281, 424), (1270, 434), (1238, 434)], 140, DARK,
        bevel_px=5 * U)

# ================================================================================================ attachment points
k.empty("Grip", k.GX, k.GY)                                 # palm: the model's pivot (world origin)
tip = k.empty("Muzzle", 84, AXB + 2, kind='SINGLE_ARROW')   # bore exit
tip.rotation_euler = (math.radians(90), 0, 0)               # the arrow points out of the barrel (-Y)
k.empty("SupportGrip", 458, 400)                            # left hand, under the pump
k.empty("SightLine", 214, 168, kind='PLAIN_AXES')           # front sight dot

if "Cutters" in k.subs:
    bpy.data.collections.remove(k.subs.pop("Cutters"))
k.report()
