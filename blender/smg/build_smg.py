"""Detailed source model of the cyan SMG (reference/smg_model/ref/sheet.png, "1. LEFT SIDE" view).

Run inside the open Blender:   python3 ../blaster/send_to_blender.py build_smg.py
The game mesh, textures and FBX are made from this source by make_smg.py (see reference/pistol_study/PLAN.md).

All numbers are pixels of the sheet's LEFT SIDE view: x along the gun (muzzle 37.5, butt 540), y down. Widths come
from the TOP DOWN view (drawn 1.05x larger). Barrel axis y = 245, tank axis y = 180.
The sheet's top view shows the feed pipe swinging to one side and a knob on one side of the rear sight; this model
keeps both sides identical (the build recipe needs exact left/right symmetry), so the pipe runs down the middle.
"""
import importlib
import math
import os
import sys

import bmesh
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "kit"))
import gunkit  # noqa: E402

importlib.reload(gunkit)

GUN_STUDS = 2.6  # the game's AK is 2.7 studs, the burst rifle 2.5, the pistol 1.9
k = gunkit.Kit("SMG", studs=GUN_STUDS, x_muzzle=37.5, x_butt=540, grip_xy=(370, 325))
AXB, AXT = 245, 180

# Colours sampled from the reference sheet (mid-lit faces).
DARK = k.material("Dark", (70, 76, 96), rough=0.6)
GREY = k.material("Grey", (200, 202, 212), rough=0.5)
CYAN = k.material("Cyan", (150, 222, 238), rough=0.35, kind="glow", rgb_deep=(40, 150, 215))
SHADOW = k.material("Shadow", (36, 39, 52), rough=0.8, kind="shadow")

rect = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]  # noqa: E731

# ================================================================================================= muzzle + front end
def muzzle():
    """Octagonal muzzle with a dark bore and a wedge vent pocket on each side."""
    sides, phase = 8, math.pi / 8
    bm = bmesh.new()
    x0, x1, xb = 37.5, 84, 70
    of = k._ring(bm, k.Y(x0), k.Z(AXB - 1), k.L(46), k.L(42), sides, phase)
    ob_ = k._ring(bm, k.Y(x1), k.Z(AXB - 1), k.L(46), k.L(42), sides, phase)
    inf = k._ring(bm, k.Y(x0), k.Z(AXB - 1), k.L(24), k.L(22), sides, phase)
    inb = k._ring(bm, k.Y(xb), k.Z(AXB - 1), k.L(24), k.L(22), sides, phase)
    k._bridge(bm, of, ob_)
    bm.faces.new(ob_)
    k._bridge(bm, inf, of)
    bore = [bm.faces.new((inf[i], inb[i], inb[(i + 1) % sides], inf[(i + 1) % sides])) for i in range(sides)]
    bore.append(bm.faces.new(inb))
    for f in bore:
        f.material_index = 1
    ob = k.finish("MuzzleBrake", bm, [DARK, SHADOW], "Shell", mods=False)
    for side in (1, -1):  # a wedge-shaped vent pocket sunk 4 px into each side (it stops short of the bore)
        k.cut(ob, k.prism("Vent_cut", [(50, 237.5), (77, 241.5), (77, 246.5), (50, 250.5)], 8, SHADOW, "Cutters",
                          xc_px=side * 21, mods=False))
    k.add_mods(ob, bevel_px=3.5, bevel_deg=50)  # chamfer the two ends only: the 8 sides stay crisp


muzzle()
k.loft("BarrelCore", [(81, AXB, 40), (212, AXB, 40)], DARK, sides=16, bevel_px=0)
k.loft("FrontCollarA", [(80, 244, 76), (103, 244, 76)], GREY, bevel_px=4.5)
k.loft("CollarGap", [(100, 245, 64), (109, 245, 64)], DARK, bevel_px=0)
cb = k.loft("FrontCollarB", [(106, 248, 74), (135, 248, 74)], GREY, mods=False)
k.slot("CollarWindow", [cb], rect(114, 233, 125, 262), 62, CYAN)
k.add_mods(cb, bevel_px=4.5)
hg = k.loft("Handguard", [(133, AXB, 65), (177, AXB, 65)], DARK, mods=False)
k.slot("HandguardStripUp", [hg], k.capsule(137, 163, 237.5, 7), 54, CYAN)  # 237.5, not 236.5: at 236.5 the
# strip's upper edge ran 0.4 px from one of the handguard's 32 facet lines and left junk in the fuse
k.slot("HandguardStripLow", [hg], k.capsule(137, 163, 258.5, 7), 54, CYAN)
k.add_mods(hg, bevel_px=5)
k.loft("RearRing", [(175, 250, 62), (203, 250, 62)], GREY, bevel_px=4.5)

# Front sight: a hoop with a cyan lens, on a post, with a grey base and a dark block behind it.
k.prism("SightPost", [(92, 203), (98, 197), (122, 197), (124, 222), (90, 222)], 22, DARK, bevel_px=4)
k.prism("SightBaseGrey", [(122, 192), (144, 190), (146, 222), (120, 222)], 34, GREY, bevel_px=4)
k.prism("SightBlockDark", [(145, 191), (161, 191), (163, 222), (143, 222)], 30, DARK, bevel_px=4)
hoop = k.loft("FrontSightHoop", [(97, 176, 43), (121, 176, 43)], DARK, sides=24, mods=False)
k.cut(hoop, k.loft("Hoop_cut", [(90, 176, 26), (128, 176, 26)], SHADOW, "Cutters", sides=16, mods=False))
k.add_mods(hoop, bevel_px=4.5)
k.loft("FrontSightLens", [(100, 176, 28), (105, 176, 28)], CYAN, sides=16, bevel_px=0)

# ============================================================================================================== tank
k.loft("Tank", [(160, AXT, 14), (162, AXT, 30), (166, AXT, 44), (172, AXT, 56), (180, AXT, 63), (187, AXT, 64),
                (294, AXT, 64), (299, AXT, 58), (303, AXT, 46)], CYAN, bevel_px=0)
for name, x0, x1, sx in (("ClampFront", 178, 211, 190), ("ClampRear", 262, 297, 275.5)):
    c = k.loft(name, [(x0, AXT, 75), (x1, AXT, 75)], GREY, mods=False)
    k.slot(f"{name}Window", [c], rect(sx, 166, sx + 10, 195), 66.4, CYAN)
    k.add_mods(c, bevel_px=4.5)
k.prism("TankStrap", [(186, 139), (292, 139), (294, 150), (184, 150)], 28, DARK, bevel_px=3)
k.prism("CapBase", [(236, 134), (281, 134), (283, 142), (234, 142)], 30, DARK, bevel_px=3)
k.cyl_z("TankCap", 258.5, 125.5, 140, 36, DARK, bevel_px=4)
k.prism("TankCradle", [(205, 206), (296, 206), (300, 226), (203, 226)], 36, DARK, bevel_px=4)

# Feed pipe: out of the back of the tank, down in an S-bend, then straight back into the rear sight collar.
k.sweep("FeedPipe", [(294, 170), (303, 171), (309, 174), (314, 180), (318, 189), (321, 198), (325, 205), (331, 210),
                     (338, 211.5), (350, 211.5), (372, 211.5)], 11.5, CYAN)
k.prism("TopRail", rect(296, 183, 368, 196), 18, DARK, bevel_px=4)

# Rear sight: a short tube with a cyan band, on a neck, above a collar where the pipe enters.
tube = k.loft("RearSightTube", [(365, 156, 30), (399, 156, 30)], DARK, sides=24, mods=False)
band = k.loft("RearSightBand", [(378, 156, 33.5), (392, 156, 33.5)], CYAN, sides=24, mods=False)
k.cut(tube, k.loft("Tube_cut", [(360, 156, 16), (404, 156, 16)], SHADOW, "Cutters", sides=16, mods=False))
# The band is a sleeve: its own hole is wider than the tube's, so its inside is buried in the tube wall.
k.cut(band, k.loft("Band_cut", [(370, 156, 24), (400, 156, 24)], DARK, "Cutters", sides=24, mods=False))
k.add_mods(tube, bevel_px=5)
k.add_mods(band, bevel_px=2)
k.prism("RearSightNeck", [(376, 168), (396, 168), (398, 204), (374, 204)], 16, DARK, bevel_px=4)
k.loft("PipeCollar", [(368, 211, 26), (400, 211, 26)], DARK, sides=24, bevel_px=4)
k.loft("PipeCollarBand", [(378, 211, 29.5), (392, 211, 29.5)], CYAN, sides=24, bevel_px=2)
k.loft("RearStub", [(398, 202, 14), (419, 202, 14)], DARK, sides=16, bevel_px=3)

# ========================================================================================================== receiver
k.prism("Receiver", [(203, 228), (207, 224), (398, 224), (402, 228), (402, 270), (398, 274), (240, 274), (203, 268)],
        44, DARK, bevel_px=5)
k.prism("ReceiverTop", rect(176, 214, 300, 228), 28, DARK, bevel_px=4)
plate = k.prism("PlateBlock", [(280, 238), (301, 213), (398, 213), (403, 218), (403, 271), (399, 276), (284, 276),
                               (280, 271)], 52, GREY, mods=False)
k.slot("PlateStrip", [plate], k.capsule(296, 387, 249, 13), 46, CYAN)
k.add_mods(plate, bevel_px=4)
k.prism("Magwell", [(241, 264), (279, 264), (281, 296), (249, 300), (238, 290)], 40, DARK, bevel_px=5)
k.prism("LowerReceiver", rect(276, 268, 392, 288), 38, DARK, bevel_px=4)
k.prism("TriggerGuard", [(281, 283), (291, 283), (295, 312), (301, 318.5), (328, 318.5), (333, 313), (336, 300),
                         (345, 300), (343, 318), (334, 327.5), (296, 327.5), (286, 318)], 20, DARK, bevel_px=3.5)
k.prism("PistolGrip", [(332, 286), (392, 286), (397, 300), (404, 356), (402, 362), (374, 381), (366, 381), (354, 374),
                       (341, 318), (336, 300)], 40, DARK, bevel_px=5)

# Magazine: leans forward 22.6 degrees, with a cyan sleeve and a sunk cyan strip on each side.
MAG_TOP, MAG_END = (259, 286), (209, 406)
mag = k.prism("Magazine", k.slab(MAG_TOP, MAG_END, 35), 30, DARK, mods=False)
k.slot("MagStrip", [mag], k.slab(MAG_TOP, MAG_END, 8, 68, 106), 25, CYAN)
k.add_mods(mag, bevel_px=4)
k.prism("MagSleeve", k.slab(MAG_TOP, MAG_END, 43, 29, 59), 38, CYAN, bevel_px=4)

# ============================================================================================================= stock
# One piece: the joint, top bar, butt and diagonal strut, with the triangular opening cut out of it.
stock = k.prism("Stock", [(398, 206), (402, 204), (522, 204), (540, 222), (540, 301), (523, 318), (483, 318),
                          (422, 272), (398, 272)], 38, DARK, mods=False)
k.cut(stock, k.prism("StockHole_cut", [(444, 236), (504, 236), (504, 282.5)], 200, DARK, "Cutters", mods=False))
k.slot("StockStrip", [stock], k.slab((439, 263), (478, 293), 8), 32, CYAN)
k.add_mods(stock, bevel_px=5.5)
k.prism("StockBand", rect(482.5, 200.5, 507.5, 239.5), 44, CYAN, bevel_px=3.5)

# =========================================================================================================== details
for name, bx, by, x0, x1 in (("BoltReceiver", 267.5, 245, 20, 26.5), ("BoltMagwell", 260.5, 277, 18, 24.5),
                             ("BoltStock", 419, 240, 17, 23.5), ("BoltPlate", 381.5, 276.5, 17, 30.5)):
    for side in (1, -1):
        a, b = (x0, x1) if side > 0 else (-x1, -x0)
        k.cyl_x(f"{name}{'L' if side > 0 else 'R'}", bx, by, 15, a, b, GREY, "Detail", bevel_px=2.5, segments=1)
k.prism("Trigger", [(312, 284), (324, 284), (323, 296), (319, 305), (312, 311), (307, 312.5), (306, 309.5),
                    (311, 304), (314, 296)], 10, CYAN, "Detail", bevel_px=2, segments=1)

# ================================================================================================ attachment points
k.empty("Grip", k.GX, k.GY)                                 # palm: the model's pivot (world origin)
tip = k.empty("Muzzle", 36, AXB - 1, kind='SINGLE_ARROW')   # bore exit
tip.rotation_euler = (math.radians(90), 0, 0)               # the arrow points out of the barrel (-Y)
k.empty("SupportGrip", 156, 282)                            # left hand, under the handguard
k.empty("SightLine", 97, 176, kind='PLAIN_AXES')            # front sight lens

if "Cutters" in k.subs:
    bpy.data.collections.remove(k.subs.pop("Cutters"))
k.report()
