"""Detailed source model of the cyan drum grenade launcher, as the user's 3D screenshots show it (2026-11-10).

Run headless:                 Blender -b --factory-startup -P build_grenade_launcher.py
Run inside the open Blender:  python3 ../kit/send_to_blender.py build_grenade_launcher.py
The game mesh, textures and FBX are made from this source by make_grenade_launcher.py.

Which pictures decide what. The user first sent a hero picture and a four-view sheet, then said to recreate the
model from screenshots of the design turning in a 3D viewer (reference/grenade_launcher_model/ref/tripo/). The
screenshots and the hero picture agree with each other and not with the sheet's side view, so they decide:
- ONE group of canisters between two rings (the sheet's side view has two groups), three rows showing on each side;
- a compact gun, 476 px long here against a 146 px front ring (the sheet's side view is 640 px long);
- a ribbed foregrip under the barrel (the sheet's side view has none).
Numbers are measured from the near-side screenshot (ref/tripo/shot_1218.png): it is turned only about 12 degrees
from a true side view and its camera is level. One model pixel is 2.15 of its pixels up and down and 2.10 along the
gun; anything on the near side sits 0.45 x (its distance out from the middle) of its pixels further back in the
picture, and that is taken off. x runs along the gun from the teeth at 82 to the back of the stock at 558; heights
are measured from the drum's axis at y = 850.

Second sheet (ref/sheet2.png, sent with "Remake the Model using the skill"). Its "3. TOP DOWN" slot holds a side
view stood on end (ref/sheet2_side.png is that view turned level). It shows the same design as the hero picture,
drawn about 1.7 times longer for its height than the hero and the 3D screenshots: even the grip's lean (38 degrees
there, 29 here) is what a sideways stretch gives. Its other views disagree with each other and with the hero (six
open chambers from the front, a solid stock with a cheek pad and a round pistol grip from behind, a far longer
barrel from below). So the hero's proportions stay, and the sheet's side view is used where it and the hero both
differ from the first rebuild: a taller collar (124 px, was 112), a taller butt (111 px, was 93) with a longer
strip and a lower strut, a longer and thicker pistol grip, a thicker foregrip and a bigger trigger opening. The
stock is also 26 px longer (the butt ends at x = 584, not 558): from the rear ring to the butt is 1.6 times the
muzzle-to-front-ring length in the hero picture and 1.5 in the sheet's side view, against 1.25 in the 3D
screenshots. The gun's scale is unchanged, so it is now 2.85 studs long instead of 2.7.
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

GUN_STUDS = 2.85  # between the AK (2.7) and the RPG (3.3); the game's size list has no grenade launcher
k = gunkit.Kit("GrenadeLauncher", studs=GUN_STUDS, x_muzzle=82, x_butt=584, grip_xy=(462, 893))
U = k.u
AX = 850  # the axis of the barrel and the drum

# The family's colours (the same four as the minigun).
DARK = k.material("Dark", (74, 76, 100), rough=0.6)
GREY = k.material("Grey", (202, 202, 212), rough=0.5)
CYAN = k.material("Cyan", (156, 222, 226), rough=0.35, kind="glow", rgb_deep=(56, 168, 198))
SHADOW = k.material("Shadow", (36, 37, 50), rough=0.8, kind="shadow")

rect = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]  # noqa: E731
octa = lambda flat: flat / math.cos(math.pi / 8)  # an 8-sided loft's size is corner to corner  # noqa: E731


def vcapsule(xc, y0, y1, w, n=6):
    """A rounded-end strip standing upright in the side view, from y0 (top) to y1 (bottom)."""
    r = w / 2
    pts = []
    for cy, start in ((y1 - r, 0), (y0 + r, 180)):
        for i in range(n + 1):
            a = math.radians(start + 180 * i / n)
            pts.append((xc + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def capsule2(p0, p1, w, n=6):
    """A rounded-end strip between two points (the centres of its end arcs), at any angle in the side view."""
    r, a = w / 2, math.atan2(p1[1] - p0[1], p1[0] - p0[0])
    pts = [(p1[0] + r * math.cos(a - math.pi / 2 + math.pi * i / n), p1[1] + r * math.sin(a - math.pi / 2 + math.pi * i / n))
           for i in range(n + 1)]
    pts += [(p0[0] + r * math.cos(a + math.pi / 2 + math.pi * i / n), p0[1] + r * math.sin(a + math.pi / 2 + math.pi * i / n))
            for i in range(n + 1)]
    return pts


def sides(fn):
    """Call fn(side, tag) for the left (+1, "L") and the right (-1, "R")."""
    for side, tag in ((1, "L"), (-1, "R")):
        fn(side, tag)


# ============================================================================================================= muzzle
# An 8-sided block (98 tall, 92 wide, flat to flat) with a bore. Three cuts leave six teeth round the mouth: one at
# each corner and one in the middle of the top and of the bottom, 23 px long. They stop at x = 105, 2 px in front of
# the collar. The bore is 37 px deep and ends at x = 119: the collar window's cyan floor crosses the gun at
# x = 122 to 130, and a deeper bore showed it as a cyan bar inside the mouth.
# The bore is 70 x 64 so that the side cut and the top cuts meet INSIDE it (their shared corner, 22 px out and
# 23 px up, is 1.6 px inside the bore). With a 60 x 54 bore they met in the wall, each left a floor in the same
# plane over a 5 px triangle there, and the fuse left 18 junk edges.
# (Never name this part "Muzzle": that name belongs to the attachment point.)
crown = k.bored_loft("MuzzleCrown", [(82, AX, octa(98), octa(92)), (150, AX, octa(98), octa(92))], DARK,
                     bore_d=(octa(70), octa(64)), bore_depth=37, end="front", sides=8, mods=False)
for name, poly, width, xc in (("NotchSide_cut", rect(70, AX - 23, 105, AX + 23), 240, 0.0),
                              ("NotchTopL_cut", rect(70, AX - 80, 105, AX + 80), 14, 15.0),
                              ("NotchTopR_cut", rect(70, AX - 80, 105, AX + 80), 14, -15.0)):
    k.cut(crown, k.prism(name, poly, width, DARK, "Cutters", xc_px=xc, mods=False))
k.add_mods(crown, bevel_px=3.5 * U, bevel_deg=50)

# Grey collar round the muzzle, with a cyan window in each side. It is a ring, not a plug: the hole's wall lies
# inside the muzzle block's own wall, so it is hidden and the bore stays open.
collar = k.loft("Collar", [(107, AX, octa(124), octa(118)), (138, AX, octa(124), octa(118))], GREY, sides=8, mods=False)
k.cut(collar, k.loft("CollarHole_cut", [(98, AX, octa(84), octa(78)), (146, AX, octa(84), octa(78))], SHADOW,
                     "Cutters", sides=8, mods=False))
k.slot("CollarWindow", [collar], vcapsule(126, AX - 12, AX + 12, 7), 110, CYAN)
k.add_mods(collar, bevel_px=4 * U, bevel_deg=50)
# Its arms run back along the upper and lower corners. Each is one bar right across the gun; the middle of it is
# inside the muzzle block and the barrel, so only the two ends show.
k.prism("ArmUpper", rect(124, AX - 44, 166, AX - 16), 112, GREY, bevel_px=3 * U)
k.prism("ArmLower", rect(124, AX + 16, 159, AX + 40), 112, GREY, bevel_px=3 * U)


def collar_bolts(side, tag):
    a, b = (52, 61) if side > 0 else (-61, -52)
    k.cyl_x(f"CollarBolt{tag}1", 143, AX - 30, 17, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)
    k.cyl_x(f"CollarBolt{tag}2", 141, AX + 28, 15, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)


sides(collar_bolts)
k.prism("SightBase", rect(150, AX - 67, 183, AX - 40), 36, DARK, bevel_px=3.5 * U)  # dark block on top

# ============================================================================================================= barrel
barrel = k.loft("Barrel", [(145, AX, octa(98), octa(90)), (232, AX, octa(98), octa(90))], DARK, sides=8, mods=False)
# The strip sits in the side flat (20 px above and below the axis), 11 px clear of its edges.
k.slot("BarrelStrip", [barrel], k.capsule(168, 214, AX + 1.5, 14), 82, CYAN)
k.add_mods(barrel, bevel_px=4 * U, bevel_deg=50)

# Foregrip: a round core with three ribs, a grey collar and a grey cap. The parts have 16 sides with a corner
# pointing out to each side, so the strip sits astride that corner line. Its rounded ends lie wholly inside the
# first and the last rib, 3.5 px from their end faces; the ribs and the core are cut by the one slot.
FX = 208
fore_parts = [k.cyl_z("ForegripCore", FX, AX + 34, AX + 108, 34, DARK, sides=16, mods=False)]
for j, (y0, y1) in enumerate(((54, 66), (70, 82), (86, 98))):
    fore_parts.append(k.cyl_z(f"ForegripRib{j + 1}", FX, AX + y0, AX + y1, 40, DARK, sides=16, mods=False))
k.slot("ForegripStrip", fore_parts, vcapsule(FX, AX + 57.5, AX + 94.5, 9), 32, CYAN)
k.add_mods(fore_parts[0], bevel_px=0)
for rib in fore_parts[1:]:
    k.add_mods(rib, bevel_px=1.5 * U)
k.cyl_z("ForegripCollar", FX, AX + 38, AX + 50, 46, GREY, sides=16, bevel_px=2.5 * U)
k.cyl_z("ForegripCap", FX, AX + 104, AX + 123, 50, GREY, sides=16, bevel_px=3 * U)

# =============================================================================================================== drum
# Front ring, with a window in each side and four bolts on the diagonals.
ring1 = k.loft("RingFront", [(224, AX, 146), (255, AX, 146)], GREY, mods=False)
# The ring's corner lines are 7.2 and 21.2 px from the axis; the window's end arcs (9.2 to 13 px) lie between.
k.slot("RingFrontWindow", [ring1], vcapsule(239.5, AX - 13, AX + 13, 7.5), 138, CYAN)
k.add_mods(ring1, bevel_px=4 * U)


def ring_bolts(side, tag):
    a, b = (50, 64) if side > 0 else (-64, -50)
    for j, yo in enumerate((-46, 46)):
        k.cyl_x(f"RingFrontBolt{tag}{j + 1}", 239.5, AX + yo, 17, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)
    a, b = (76, 87) if side > 0 else (-87, -76)
    k.cyl_x(f"RingRearBolt{tag}", 340.5, AX + 14, 18, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)


sides(ring_bolts)

# Eight canisters round a dark core, 48 px from the axis, one of them facing straight out to each side: from the
# side that is three full rows, as in the screenshots. Each has a cyan band 3 px proud, so neighbours' bands run
# into each other and read as one stripe.
k.loft("DrumCore", [(248, AX, 80), (334, AX, 80)], SHADOW, sides=16, bevel_px=0)
for i in range(8):
    ang = math.radians(45 * i)
    across, yc = 48 * math.cos(ang), AX - 48 * math.sin(ang)
    k.loft(f"Canister{i + 1}", [(250, yc, 34), (332, yc, 34)], DARK, sides=16, bevel_px=0, xc_px=across)
    k.loft(f"CanBand{i + 1}", [(288, yc, 40), (309, yc, 40)], CYAN, sides=16, bevel_px=1.2 * U, xc_px=across)

# A dark rail over the top of the drum and a grey bar underneath, ring to ring. Each reaches 4 px into the core,
# so no sealed pocket is left under it.
k.prism("TopRail", [(240, AX - 70), (250, AX - 79), (340, AX - 79), (340, AX - 36), (240, AX - 36)], 40, DARK,
        bevel_px=3.5 * U)
k.prism("CageBottom", rect(240, AX + 36, 340, AX + 70), 40, GREY, bevel_px=3 * U)
k.prism("Post", rect(270, AX - 112, 289, AX - 74), 16, DARK, bevel_px=2.5 * U)
k.prism("PostGlow", rect(287, AX - 107, 291.5, AX - 86), 6, CYAN, bevel_px=1 * U)  # cyan strip up its back
k.prism("PipeSocket", rect(322, AX - 92, 350, AX - 70), 30, DARK, bevel_px=3 * U)

# Rear ring (the bigger one), with a dark foot.
k.loft("RingRear", [(327, AX, 162), (354, AX, 162)], GREY, bevel_px=4 * U)
k.prism("RingRearFoot", rect(331, AX + 70, 351, AX + 88), 36, DARK, bevel_px=2.5 * U)

# =========================================================================================================== receiver
k.prism("Receiver", [(346, AX - 53), (470, AX - 53), (486, AX - 38), (486, AX + 2), (346, AX + 2)], 92, DARK,
        bevel_px=4 * U)
housing = k.prism("TriggerHousing", [(346, AX - 2), (440, AX - 2), (446, AX + 14), (432, AX + 50), (382, AX + 50),
                                     (374, AX + 64), (346, AX + 64)], 46, DARK, mods=False)
hole = [(405 + 15 * math.cos(math.radians(22.5 * i)), AX + 21 + 14 * math.sin(math.radians(22.5 * i))) for i in range(16)]
k.cut(housing, k.prism("TriggerHole_cut", hole, 200, SHADOW, "Cutters", mods=False))
k.add_mods(housing, bevel_px=3.5 * U)
# The trigger is nearly as wide as the housing, so it shows inside the hole from an angle too.
k.prism("Trigger", k.slab((404, AX + 2), (409, AX + 32), 13), 30, CYAN, bevel_px=1.5 * U)


def receiver_sides(side, tag):
    # a grey plate with pointed ends, and an 8-sided boss with a bolt where the stock's strut starts
    k.prism(f"SidePlate{tag}", [(362, AX - 14), (369, AX - 24), (414, AX - 24), (421, AX - 14), (414, AX - 4),
                                (369, AX - 4)], 8, GREY, xc_px=side * 46, bevel_px=2 * U)
    a, b = (40, 53) if side > 0 else (-53, -40)
    k.cyl_x(f"Boss{tag}", 447, AX - 26.5, 37, a, b, DARK, sides=8, bevel_px=2.5 * U)
    a, b = (50, 58) if side > 0 else (-58, -50)
    k.cyl_x(f"BossBolt{tag}", 447, AX - 26.5, 18, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)
    a, b = (20, 26.5) if side > 0 else (-26.5, -20)
    k.cyl_x(f"HousingBolt{tag}1", 380.5, AX + 20, 7, a, b, GREY, "Detail", sides=8, bevel_px=1 * U)
    k.cyl_x(f"HousingBolt{tag}2", 424.5, AX + 36, 7, a, b, GREY, "Detail", sides=8, bevel_px=1 * U)
    a, b = (17, 22.5) if side > 0 else (-22.5, -17)
    k.cyl_x(f"MountLight{tag}", 393, AX - 65, 14, a, b, CYAN, sides=12, bevel_px=1 * U)


sides(receiver_sides)

# Along the top: the tank's mount, a dark bar, a short cyan tube and the grey block the stock starts from.
k.prism("TankMount", rect(372, AX - 82, 414, AX - 48), 40, DARK, bevel_px=3 * U)
k.prism("TopBar", rect(410, AX - 72, 434, AX - 48), 30, DARK, bevel_px=2.5 * U)
k.loft("TopTube", [(430, AX - 57, 12), (484, AX - 57, 12)], CYAN, sides=12, bevel_px=0)
k.prism("StockBlock", [(478, AX - 66), (484, AX - 76), (504, AX - 76), (504, AX - 44), (496, AX - 38),
                       (478, AX - 38)], 36, GREY, bevel_px=3 * U)

# =============================================================================================================== tank
TY = AX - 106  # the tank's axis; it lies level along the top
k.loft("TankCapFront", [(360, TY, 50), (369, TY, 50)], DARK, sides=24, bevel_px=2 * U)
k.loft("TankBandFront", [(365, TY, 67), (389, TY, 67)], GREY, bevel_px=2.5 * U)
k.loft("Tank", [(384, TY, 56), (483, TY, 56)], CYAN, bevel_px=0)
k.loft("TankBandRear", [(478, TY, 67), (502, TY, 67)], GREY, bevel_px=2.5 * U)
k.loft("TankDome", [(497, TY, 56), (513, TY, 52), (523, TY, 34)], DARK, sides=24, bevel_px=2 * U)
k.sweep("Pipe", [(336, AX - 76), (336, AX - 97), (339.5, AX - 106), (346.5, AX - 111), (356, AX - 112.5),
                 (372, AX - 112.5)], 18, CYAN, sides=12, bevel_px=0)
# A dark saddle block over the tank, with a cyan plate on each side.
k.front_prism("TankSaddle", [(-32, AX - 112), (-32, AX - 150), (-26, AX - 156), (26, AX - 156), (32, AX - 150),
                             (32, AX - 112)], 404, 438, DARK, bevel_px=3 * U)
sides(lambda side, tag: k.prism(f"SaddleGlow{tag}", vcapsule(421, AX - 148, AX - 124, 8), 4, CYAN, xc_px=side * 32,
                                bevel_px=1.2 * U))

# ============================================================================================================== stock
k.prism("StockBar", [(498, AX - 60), (566, AX - 58), (566, AX - 42), (498, AX - 44)], 30, DARK, bevel_px=3 * U)
butt = k.prism("Butt", [(557, AX - 63), (578, AX - 63), (584, AX - 57), (584, AX + 40), (577, AX + 48), (563, AX + 48),
                        (555, AX + 40)], 46, DARK, mods=False)
k.slot("ButtStrip", [butt], vcapsule(569.5, AX - 38, AX + 24, 10), 38, CYAN)
k.add_mods(butt, bevel_px=3.5 * U)
k.prism("StockStrut", k.slab((452, AX - 16), (564, AX + 30), 16), 24, DARK, bevel_px=3 * U)

# =============================================================================================================== grip
# Leans back 28.6 degrees. G(t) is the point t px down its axis from the top, which is hidden in the receiver.
GD = (0.479, 0.878)
G = lambda t: (443 + GD[0] * t, AX + 8 + GD[1] * t)  # noqa: E731
# 46 px thick and 40 wide, with a 56 px cap: the hero picture's grips are chunkier than the 3D screenshots'.
grip = k.prism("PistolGrip", k.slab(G(0), G(78), 46), 40, DARK, mods=False)
k.slot("GripStrip", [grip], capsule2(G(30), G(62), 9), 32, CYAN)
k.add_mods(grip, bevel_px=4 * U)
k.prism("GripCap", k.slab(G(0), G(96), 56, a0=74), 46, GREY, bevel_px=3 * U)

# ================================================================================================ attachment points
k.empty("Grip", k.GX, k.GY)                                # palm on the pistol grip: the model's pivot
tip = k.empty("Muzzle", 76, AX, kind='SINGLE_ARROW')       # in front of the teeth
tip.rotation_euler = (math.radians(90), 0, 0)              # the arrow points out of the bore (-Y)
k.empty("SupportGrip", FX, AX + 76)                        # other hand, on the foregrip
k.empty("SightLine", 279.5, AX - 112, kind='PLAIN_AXES')   # top of the post

if "Cutters" in k.subs:
    bpy.data.collections.remove(k.subs.pop("Cutters"))
k.report()
