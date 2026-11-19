"""Detailed source model of the cyan rocket launcher (reference/launcher_model/ref/sheet.png and hero.png).

Run headless:                 Blender -b --factory-startup -P build_launcher.py
Run inside the open Blender:  python3 ../kit/send_to_blender.py build_launcher.py
The game mesh, textures and FBX are made from this source by make_launcher.py.

All numbers are pixels of the sheet's "1. LEFT SIDE" view: x along the gun (prong tips 51, bell rim 549), y down.
Tube axis y = 195, tank axis y = 126. Every view in the sheet is drawn in slight perspective and there is no
earlier true sheet of this design, so expect a few percent of error. The sheet's top view is drawn narrower than
the side view, so round parts take their diameter from the side view.
The sheet's "2. RIGHT SIDE" picture is the shotgun, not this launcher, so the right side mirrors the left.
"""
import importlib
import math
import os
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.environ.get("GAME_MODEL_KIT") or os.path.join(os.path.dirname(HERE), "kit"))
import gunkit  # noqa: E402

importlib.reload(gunkit)

GUN_STUDS = 3.3  # the game's InkRPG is 3.3 studs long
k = gunkit.Kit("Launcher", studs=GUN_STUDS, x_muzzle=51, x_butt=549, grip_xy=(372, 262))
U = k.u
AX, AT = 195, 126

# Colours sampled from the sheet and the hero picture (mid-lit faces).
DARK = k.material("Dark", (80, 81, 104), rough=0.6)
MID = k.material("Mid", (112, 116, 142), rough=0.55)      # the lighter panel on the housing
GREY = k.material("Grey", (200, 200, 208), rough=0.5)
CYAN = k.material("Cyan", (150, 222, 226), rough=0.35, kind="glow", rgb_deep=(52, 165, 192))
SHADOW = k.material("Shadow", (36, 37, 48), rough=0.8, kind="shadow")

rect = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]  # noqa: E731
octa = lambda flat: flat / math.cos(math.pi / 8)  # an 8-sided loft's height is corner to corner  # noqa: E731

# ===================================================================================================== muzzle + claws
# The mouth is three nested octagons: the grey collar, a grey liner tube that pokes out of it between the claws,
# and the dark bore, 86 px deep. Each hollow part has its own inner size, so no two walls share a surface. All are
# regular octagons, so their corner faces sit square to the diagonals and a claw can rest over each one.
collar = k.loft("MuzzleCollar", [(98, AX, octa(118)), (140, AX, octa(118))], GREY, sides=8, mods=False)
k.cut(collar, k.loft("Collar_cut", [(90, AX, octa(61)), (148, AX, octa(61))], SHADOW, "Cutters", sides=8, mods=False))
k.add_mods(collar, bevel_px=4.5 * U, bevel_deg=50)
k.bored_loft("MouthLiner", [(78, AX, octa(66)), (170, AX, octa(66))], GREY, bore_d=octa(52), bore_depth=86,
             end="front", sides=8, bevel_px=3 * U, bevel_deg=50)
# Four claws at the corners of the mouth: two show from the side, two from above. Each is built in the top
# position and turned 45 degrees onto a corner, so it faces the centre. They are chunky and blunt (18 px thick,
# 20 wide), and their inner faces stay 2 px or more outside the liner, so no claw cuts into the opening.
CLAW = [(57, AX - 58), (104, AX - 58), (104, AX - 35), (99, AX - 35), (82, AX - 40), (57, AX - 40), (52, AX - 44),
        (52, AX - 54)]
for tag, angle in (("TopL", 45), ("BottomL", 135), ("BottomR", 225), ("TopR", 315)):
    k.turn(k.prism(f"Claw{tag}", CLAW, 20, DARK, bevel_px=3 * U), angle, AX)
for side in (1, -1):
    tag = "L" if side > 0 else "R"
    # Grey tabs running back from the collar along each side, each with a bolt.
    k.prism(f"TabTop{tag}", [(134, 161), (166, 161), (170, 165), (170, 186), (166, 190), (134, 190)], 21, GREY,
            xc_px=side * 38.5, bevel_px=2.5 * U)
    k.prism(f"TabBottom{tag}", [(134, 221), (162, 221), (166, 225), (166, 246), (162, 250), (134, 250)], 21, GREY,
            xc_px=side * 38.5, bevel_px=2.5 * U)
    a, b = (46, 53) if side > 0 else (-53, -46)
    k.cyl_x(f"BoltTabTop{tag}", 150, 175.5, 18, a, b, GREY, "Detail", bevel_px=2.2 * U)
    k.cyl_x(f"BoltTabBottom{tag}", 148, 235.5, 18, a, b, GREY, "Detail", bevel_px=2.2 * U)
k.prism("TopBox", [(141, 131), (144, 128), (166, 128), (169, 131), (169, 162), (141, 162)], 30, DARK, bevel_px=3 * U)
k.prism("BottomBox", [(142, 228), (168, 228), (168, 253), (165, 256), (145, 256), (142, 253)], 30, DARK,
        bevel_px=3 * U)

# =============================================================================================================== tube
# Ends that sit inside a ring go 4 px or more inside it, and a ring is never proud of its tube by exactly its own
# chamfer width: a chamfer edge that lands on another part's surface leaves junk in the fuse.
front = k.bored_loft("TubeFront", [(134, AX, octa(78)), (222, AX, octa(78))], DARK, bore_d=octa(58), bore_depth=34,
                     end="front", sides=8, mods=False)  # hollow behind the liner; ends before the strip's slot
mid = k.loft("TubeMid", [(220, AX, octa(73)), (268, AX, octa(73))], DARK, sides=8, mods=False)
k.slot("FrontStrip", [front, mid], k.capsule(173, 250, 200, 13), 66, CYAN)
for part in (front, mid):
    k.add_mods(part, bevel_px=3.5 * U, bevel_deg=50)  # chamfer the ends; the 8 sides stay crisp
k.loft("Ring1", [(263, AX, 84), (289, AX, 84)], GREY, bevel_px=4.5 * U)
k.prism("Housing", [(286, 153), (290, 149), (344, 149), (348, 153), (348, 222), (344, 226), (290, 226), (286, 222)],
        82, DARK, bevel_px=4.5 * U)
k.loft("Ring2", [(345, AX, 78), (363, AX, 78)], GREY, bevel_px=3 * U)      # two bands, as in the reference:
k.loft("Ring2b", [(361, AX, 70), (375, AX, 70)], GREY, bevel_px=2 * U)     # a wide one and a smaller one behind it
rear = k.loft("TubeRear", [(368, AX, octa(58)), (458, AX, octa(58))], DARK, sides=8, mods=False)
k.slot("RearStrip", [rear], k.capsule(392, 443, 197, 12), 50, CYAN)
k.add_mods(rear, bevel_px=3 * U, bevel_deg=50)
k.loft("Ring3", [(450, AX, 74), (473, AX, 74)], GREY, bevel_px=3.5 * U)
# Exhaust bell: a flared cone with a blind hole in the back, a cyan band and a dark rim.
k.bored_loft("Bell", [(470, AX, 54), (513, AX, 88), (527, AX, 102), (549, AX, 102)], DARK, bore_d=78, bore_depth=36,
             end="back", bevel_px=3.5 * U)
band = k.loft("BellBand", [(511, AX, 91), (528, AX, 106)], CYAN, mods=False)
k.cut(band, k.loft("BellBand_cut", [(505, AX, 84), (534, AX, 84)], DARK, "Cutters", mods=False))
k.add_mods(band, bevel_px=2 * U)

for side in (1, -1):
    tag = "L" if side > 0 else "R"
    k.prism(f"HousingPanel{tag}", rect(301, 179, 340, 214), 8, MID, xc_px=side * 42, bevel_px=2 * U)
    for name, bx, by, d, x0, x1 in (("BoltRing1", 277, 203, 11, 38, 45), ("BoltRing3", 465, 204, 10, 32, 39),
                                     ("BoltMount", 401, 158, 11, 11, 16), ("BoltGrip", 374, 275, 13, 13, 18)):
        a, b = (x0, x1) if side > 0 else (-x1, -x0)
        k.cyl_x(f"{name}{tag}", bx, by, d, a, b, GREY, "Detail", sides=12, bevel_px=1.5 * U)
    a, b = (11, 15.5) if side > 0 else (-15.5, -11)
    for j, (lx, lens) in enumerate(((301, CYAN), (319, DARK))):  # the reference has one cyan lens and one dark
        k.cyl_x(f"SightLens{j + 1}{tag}", lx, 136, 10, a, b, lens, "Detail", sides=12, bevel_px=1.2 * U)

# ============================================================================================ sights, pipe and tank
k.prism("SightBlock", [(291, 126), (294, 123), (327, 123), (330, 126), (330, 153), (291, 153)], 26, DARK,
        bevel_px=3 * U)
k.prism("FrontSightBlade", [(314, 91), (317, 88), (328, 88), (331, 91), (331, 127), (314, 127)], 8, DARK,
        bevel_px=2 * U)
k.prism("PipeBase", [(327, 141), (349, 137), (358, 145), (357, 153), (327, 153)], 20, DARK, bevel_px=2 * U)
k.sweep("FeedPipe", [(344, 147), (346, 137), (351, 128), (358, 124.5), (366, 123.5), (379, 124.5)], 16, CYAN,
        sides=12, bevel_px=1.5 * U)

k.loft("TankFrontCap", [(373, AT, 28), (377, AT, 38), (386, AT, 38)], DARK, bevel_px=2 * U)
k.loft("TankBandFront", [(383, AT, 52), (402, AT, 52)], GREY, bevel_px=2.5 * U)
k.loft("Tank", [(399, AT, 46), (457, AT, 46)], CYAN, bevel_px=0)
k.loft("TankBandRear", [(454, AT, 54), (476, AT, 54)], GREY, bevel_px=2.5 * U)
k.loft("TankRearCap", [(473, AT, 46), (484, AT, 46), (488, AT, 38)], DARK, bevel_px=2 * U)
k.prism("TankMount", [(385, 172), (389, 147), (413, 147), (417, 172)], 26, DARK, bevel_px=2.5 * U)
# Rear sight: a hoop with a cyan lens, standing on the tank's front band.
k.prism("RearSightBase", rect(393, 88, 418, 104), 18, DARK, bevel_px=2 * U)
loop = k.loft("RearSightLoop", [(397, 74, 32), (416, 74, 32)], DARK, sides=24, mods=False)
k.cut(loop, k.loft("Loop_cut", [(392, 74, 18), (421, 74, 18)], SHADOW, "Cutters", sides=16, mods=False))
k.add_mods(loop, bevel_px=4 * U)
k.loft("RearSightLens", [(395.5, 74, 22), (404, 74, 22)], CYAN, sides=16, bevel_px=0)  # 1.5 px proud of the front face

# ============================================================================================================== grips
# Foregrip: a round grip that leans 6 degrees, built along its own axis from the tube down to its foot.
G0, G1 = (237.5, 231), (227.3, 322)
GLEN = math.hypot(G1[0] - G0[0], G1[1] - G0[1])
gp = lambda t: (G0[0] + (G1[0] - G0[0]) * t / GLEN, G0[1] + (G1[1] - G0[1]) * t / GLEN)  # noqa: E731


def lean_capsule(t0, t1, w, n=6):
    """A rounded-end strip outline along the foregrip's leaning axis, from distance t0 to t1 down it."""
    ux, uy = (G1[0] - G0[0]) / GLEN, (G1[1] - G0[1]) / GLEN
    r = w / 2
    pts = []
    for c, start in ((gp(t1 - r), -90), (gp(t0 + r), 90)):
        for i in range(n + 1):
            a = math.radians(start + 180 * i / n)
            pts.append((c[0] + r * (math.cos(a) * ux - math.sin(a) * uy), c[1] + r * (math.cos(a) * uy + math.sin(a) * ux)))
    return pts


k.sweep("ForegripCollar", [gp(0), gp(15)], 48, GREY, sides=24, bevel_px=3.5 * U)
# Four ribs over a solid core (which shows in the 3 px grooves), with the cyan strip sunk across all of them.
core = k.sweep("ForegripCore", [gp(12), gp(74)], 38, DARK, sides=32, mods=False)
ribs = [k.sweep(f"ForegripRib{i + 1}", [gp(a), gp(b)], 43, DARK, sides=32, mods=False)
        for i, (a, b) in enumerate(((17, 30), (33, 43), (46, 56), (58.5, 70)))]
# The strip's rounded ends sit wholly inside the first and last rib, 3 px clear of their end faces. An end that
# straddles a rib's edge, or a slot floor that ends level with one, leaves junk in the fuse. The ribs have 32
# sides, not 24: with 24, one facet line of the rib ran through a corner of the strip's rounded end.
k.slot("ForegripStrip", ribs + [core], lean_capsule(21, 66, 13), 34, CYAN)
k.add_mods(core, bevel_px=0)
for rib in ribs:
    k.add_mods(rib, bevel_px=1.8 * U)
k.sweep("ForegripCap", [gp(72), gp(88)], 50, GREY, sides=24, bevel_px=3.5 * U)
k.sweep("ForegripFoot", [gp(86), gp(92)], 42, DARK, sides=24, bevel_px=2 * U)

k.prism("TriggerGuard", [(297, 220), (309, 220), (322, 254), (328, 258), (354, 258), (354, 267), (325, 267),
                         (314, 260), (300, 226)], 16, DARK, bevel_px=2.5 * U)
k.prism("Trigger", [(322, 222), (336, 222), (336, 246), (332, 254), (326, 258), (321, 258), (326, 250), (327, 243)],
        8, CYAN, "Detail", bevel_px=1.5 * U)
k.prism("PistolGrip", [(344, 222), (370, 222), (398, 280), (397, 288), (368, 306), (360, 303), (356, 292),
                       (348, 246)], 30, DARK, bevel_px=4.5 * U)

# ================================================================================================ attachment points
k.empty("Grip", k.GX, k.GY)                                # palm: the model's pivot (world origin)
tip = k.empty("Muzzle", 50, AX, kind='SINGLE_ARROW')       # in front of the mouth, between the claws
tip.rotation_euler = (math.radians(90), 0, 0)              # the arrow points out of the tube (-Y)
k.empty("SupportGrip", 232, 276)                           # other hand, on the foregrip
k.empty("SightLine", 322, 88, kind='PLAIN_AXES')           # top of the front sight blade
back = k.empty("Backblast", 552, AX, kind='SINGLE_ARROW')  # behind the bell, for exhaust effects
back.rotation_euler = (math.radians(-90), 0, 0)            # the arrow points out of the back (+Y)

if "Cutters" in k.subs:
    bpy.data.collections.remove(k.subs.pop("Cutters"))
k.report()
