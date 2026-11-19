"""Detailed source model of the cyan drum grenade launcher (reference/grenade_launcher_model/ref/sheet.png, hero.png).

Run headless:                 Blender -b --factory-startup -P build_grenade_launcher.py
Run inside the open Blender:  python3 ../kit/send_to_blender.py build_grenade_launcher.py
The game mesh, textures and FBX are made from this source by make_grenade_launcher.py.

How the pictures were used. Every view on the sheet is in perspective and there is no earlier true sheet.
- Lengths and heights are pixels of the sheet's largest view ("4. BOTTOM UP", the left side): x along the gun, the
  muzzle's teeth at 90, the back of the stock at 730. Heights are measured from the drum's axis at y = 850.
- Despite its label that view looks down from about 8 degrees: the front ring's two bolts and its window are drawn
  7 to 10 px lower than they can be. A point `a` px out from the centre plane is drawn a x 0.14 lower, and that
  shift is taken off every height measured on the near side.
- Widths come from "3. TOP DOWN" (x 1.18). Round parts keep the diameter the side view gives them.
- The side views show TWO groups of canisters with a ring between them; the hero picture and the top view show
  one group and a shorter gun. The model follows the side view, where every number comes from.
- The side view has no foregrip; the hero picture and the front view do. The model has one.
- "2. BACK TO FRONT" has the minigun's tilted tank, cable and side canister behind the drum. That half is ignored.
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

GUN_STUDS = 3.0  # between the AK (2.7) and the RPG (3.3); the game's size list has no grenade launcher
k = gunkit.Kit("GrenadeLauncher", studs=GUN_STUDS, x_muzzle=90, x_butt=730, grip_xy=(646, 895))
U = k.u
AX = 850  # the axis of the barrel and the drum

# The family's colours (the same four as the minigun; the sheet's sampled values agree with them).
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
# An 8-sided block (103 tall, 90 wide, flat to flat) with a deep bore. Three cuts leave six short teeth round the
# mouth: one at each corner and one in the middle of the top and of the bottom. From the side that is an upper and a
# lower prong with a gap between; from above, three teeth. The teeth are 18 px long, as the side and top views show
# (the first build cut them 46 px deep and they read as a long fork).
crown = k.bored_loft("MuzzleCrown", [(90, AX, octa(103), octa(90)), (215, AX, octa(103), octa(90))], DARK,
                     bore_d=(octa(62), octa(54)), bore_depth=60, end="front", sides=8, mods=False)
for name, poly, width, xc in (("NotchSide_cut", rect(78, AX - 24, 108, AX + 24), 240, 0.0),
                              ("NotchTopL_cut", rect(78, AX - 80, 108, AX + 80), 14, 16.5),
                              ("NotchTopR_cut", rect(78, AX - 80, 108, AX + 80), 14, -16.5)):
    k.cut(crown, k.prism(name, poly, width, DARK, "Cutters", xc_px=xc, mods=False))
k.add_mods(crown, bevel_px=3.5 * U, bevel_deg=50)

# Grey collar round the muzzle, with a cyan window in each side.
collar = k.loft("Collar", [(140, AX, octa(128), octa(126)), (180, AX, octa(128), octa(126))], GREY, sides=8, mods=False)
# The collar is a ring, not a plug: without this hole its front face showed as a pale panel inside the bore. The
# hole's wall lies inside the muzzle block's own wall (between the 62 px bore and the 103 px outside), so it is hidden.
k.cut(collar, k.loft("CollarHole_cut", [(130, AX, octa(80), octa(70)), (190, AX, octa(80), octa(70))], SHADOW,
                     "Cutters", sides=8, mods=False))
k.slot("CollarWindow", [collar], vcapsule(164.5, AX - 13, AX + 13, 9), 118, CYAN)
k.add_mods(collar, bevel_px=4 * U, bevel_deg=50)
# Its arms run back along the muzzle's upper and lower corners. Each is one bar right across the gun; the middle
# of it is inside the muzzle block, so only the two ends show (from above: grey either side of a dark middle).
k.prism("ArmUpper", rect(158, AX - 48, 210, AX - 18), 122, GREY, bevel_px=3 * U)
k.prism("ArmLower", rect(158, AX + 18, 208, AX + 48), 122, GREY, bevel_px=3 * U)


def collar_bolts(side, tag):
    a, b = (57, 66) if side > 0 else (-66, -57)
    k.cyl_x(f"CollarBolt{tag}1", 178, AX - 34, 20, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)
    k.cyl_x(f"CollarBolt{tag}2", 177, AX + 34, 18, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)


sides(collar_bolts)
k.prism("SightBase", rect(183, AX - 73, 219, AX - 40), 40, DARK, bevel_px=3.5 * U)   # dark block on top
k.prism("MuzzleKeel", rect(184, AX + 40, 215, AX + 68), 40, DARK, bevel_px=3.5 * U)  # and one underneath

# ============================================================================================================= barrel
barrel = k.loft("Barrel", [(207, AX, octa(95), octa(86)), (312, AX, octa(95), octa(86))], DARK, sides=8, mods=False)
# The strip sits in the side flat (19.7 px above and below the axis), 10 px clear of its edges.
k.slot("BarrelStrip", [barrel], k.capsule(224, 292, AX + 2, 15), 78, CYAN)
k.add_mods(barrel, bevel_px=4 * U, bevel_deg=50)

# Foregrip (from the hero picture and the front view). 16 sides with a corner pointing out to each side, so the
# strip sits astride that corner line and the next lines are 7.3 px away.
fore = k.cyl_z("Foregrip", 255, AX + 34, AX + 99, 38, DARK, sides=16, mods=False)
k.slot("ForegripStrip", [fore], vcapsule(255, AX + 63, AX + 91, 7), 30, CYAN)
k.add_mods(fore, bevel_px=0)
k.cyl_z("ForegripCollar", 255, AX + 38, AX + 56, 46, GREY, sides=16, bevel_px=2.5 * U)
k.cyl_z("ForegripCap", 255, AX + 96, AX + 111, 50, GREY, sides=16, bevel_px=3 * U)

# =============================================================================================================== drum
# Front ring, with a window in each side and four bolts on the diagonals.
ring1 = k.loft("RingFront", [(305, AX, 146), (338, AX, 146)], GREY, mods=False)
# The ring's corner lines are 7.2 and 21.2 px from the axis; the window's end arcs (14 to 18.5 px) lie between.
k.slot("RingFrontWindow", [ring1], vcapsule(321.5, AX - 18.5, AX + 18.5, 9), 138, CYAN)
k.add_mods(ring1, bevel_px=4 * U)


def ring_bolts(side, tag):
    a, b = (46, 61) if side > 0 else (-61, -46)
    for j, yo in enumerate((-50.5, 50.5)):
        k.cyl_x(f"RingFrontBolt{tag}{j + 1}", 321.5, AX + yo, 18, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)
    a, b = (77, 87) if side > 0 else (-87, -77)
    k.cyl_x(f"RingMidBolt{tag}", 437.5, AX + 10, 18, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)
    a, b = (69, 79) if side > 0 else (-79, -69)
    k.cyl_x(f"RingRearBolt{tag}", 535.5, AX + 10, 18, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)


sides(ring_bolts)

# Eight canisters round a dark core, 52 px from the axis, running through the middle ring from the front ring to
# the rear ring. Each has a cyan band in the front group and one in the rear group. The bands are 3 px proud, so
# neighbours' bands run into each other and read as one cyan stripe, as in the pictures.
k.loft("DrumCore", [(326, AX, 88), (530, AX, 88)], SHADOW, sides=16, bevel_px=0)
for i in range(8):
    ang = math.radians(22.5 + 45 * i)
    across, yc = 52 * math.cos(ang), AX - 52 * math.sin(ang)
    k.loft(f"Canister{i + 1}", [(328, yc, 37), (528, yc, 37)], DARK, sides=16, bevel_px=0, xc_px=across)
    for tag, (x0, x1) in (("A", (369, 392)), ("B", (480, 500))):
        k.loft(f"CanBand{i + 1}{tag}", [(x0, yc, 43), (x1, yc, 43)], CYAN, sides=16, bevel_px=1.2 * U, xc_px=across)

# The cage round the front group: a grey bar over the top and one underneath. Each reaches 5 px into the core, so
# no sealed pocket is left between it and the two canisters it covers.
k.prism("CageTop", [(328, AX - 70), (343, AX - 87), (428, AX - 87), (428, AX - 38), (328, AX - 38)], 44, GREY,
        bevel_px=3.5 * U)
k.prism("CageBottom", [(328, AX + 38), (428, AX + 38), (428, AX + 83), (343, AX + 83), (328, AX + 68)], 44, GREY,
        bevel_px=3.5 * U)
k.prism("CageBottomRear", rect(448, AX + 38, 528, AX + 72), 44, GREY, bevel_px=3 * U)

# Middle ring (the biggest), with a dark block on top and a dark foot.
k.loft("RingMid", [(422, AX, 162), (453, AX, 162)], GREY, bevel_px=4 * U)
k.prism("RingMidTop", rect(418, AX - 96, 450, AX - 70), 40, DARK, bevel_px=3 * U)
k.prism("RingMidFoot", rect(427, AX + 70, 449, AX + 92), 40, DARK, bevel_px=3 * U)
k.prism("Post", rect(447, AX - 106, 465, AX - 72), 16, DARK, bevel_px=2.5 * U)

# The rear group's dark cover: it hides the top two canisters and cuts 4 px into the tops of the next two.
k.prism("TopCover", rect(448, AX - 78, 538, AX - 34), 114, DARK, bevel_px=3.5 * U)
k.prism("PipeSocket", rect(498, AX - 88, 523, AX - 62), 26, DARK, bevel_px=3 * U)

k.loft("RingRear", [(523, AX, 146), (548, AX, 146)], GREY, bevel_px=4 * U)
k.prism("RingRearFoot", rect(526, AX + 62, 545, AX + 80), 36, DARK, bevel_px=2.5 * U)

# =========================================================================================================== receiver
k.prism("Receiver", [(543, AX - 50), (640, AX - 50), (652, AX - 36), (652, AX + 2), (543, AX + 2)], 92, DARK,
        bevel_px=4 * U)
housing = k.prism("TriggerHousing", [(543, AX - 4), (632, AX - 4), (642, AX + 16), (624, AX + 56), (574, AX + 56),
                                     (552, AX + 48), (543, AX + 40)], 46, DARK, mods=False)
hole = [(591 + 14 * math.cos(math.radians(22.5 * i)), AX + 20 + 13 * math.sin(math.radians(22.5 * i))) for i in range(16)]
k.cut(housing, k.prism("TriggerHole_cut", hole, 200, SHADOW, "Cutters", mods=False))
k.add_mods(housing, bevel_px=3.5 * U)
# The trigger is nearly as wide as the housing (46), so it shows inside the hole from an angle too.
k.prism("Trigger", k.slab((594, AX + 2), (600, AX + 28), 9), 30, CYAN, bevel_px=1.5 * U)


def receiver_sides(side, tag):
    # a grey plate with pointed ends, and an 8-sided boss with a bolt where the stock's strut starts
    k.prism(f"SidePlate{tag}", [(552, AX - 15), (559, AX - 24), (599, AX - 24), (606, AX - 15), (599, AX - 6),
                                (559, AX - 6)], 8, GREY, xc_px=side * 46, bevel_px=2 * U)
    a, b = (40, 53) if side > 0 else (-53, -40)
    k.cyl_x(f"Boss{tag}", 630, AX - 27, 38, a, b, DARK, sides=8, bevel_px=2.5 * U)
    a, b = (50, 58) if side > 0 else (-58, -50)
    k.cyl_x(f"BossBolt{tag}", 630, AX - 27, 17, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)
    a, b = (20, 26.5) if side > 0 else (-26.5, -20)
    k.cyl_x(f"HousingBolt{tag}1", 565, AX + 21, 8, a, b, GREY, "Detail", sides=8, bevel_px=1 * U)
    k.cyl_x(f"HousingBolt{tag}2", 607, AX + 37, 8, a, b, GREY, "Detail", sides=8, bevel_px=1 * U)
    a, b = (17, 22.5) if side > 0 else (-22.5, -17)
    k.cyl_x(f"MountLight{tag}", 571, AX - 63, 12, a, b, CYAN, sides=12, bevel_px=1 * U)


sides(receiver_sides)

# Along the top: the tank's mount, a dark bar, a short cyan tube and the grey block the stock starts from.
k.prism("TankMount", rect(552, AX - 80, 592, AX - 46), 40, DARK, bevel_px=3 * U)
k.prism("TopBar", rect(588, AX - 67, 612, AX - 46), 30, DARK, bevel_px=2.5 * U)
k.loft("TopTube", [(606, AX - 53.5, 13), (646, AX - 53.5, 13)], CYAN, sides=12, bevel_px=0)
k.prism("StockBlock", [(642, AX - 67), (648, AX - 78), (668, AX - 78), (668, AX - 38), (660, AX - 32),
                       (642, AX - 32)], 38, GREY, bevel_px=3 * U)

# =============================================================================================================== tank
TY = AX - 101  # the tank's axis; it lies level along the top
k.loft("TankCapFront", [(542, TY, 50), (555, TY, 50)], DARK, sides=24, bevel_px=2 * U)
k.loft("TankBandFront", [(550, TY, 62), (570, TY, 62)], GREY, bevel_px=2.5 * U)
k.loft("Tank", [(565, TY, 54), (657, TY, 54)], CYAN, bevel_px=0)
k.loft("TankBandRear", [(652, TY, 62), (672, TY, 62)], GREY, bevel_px=2.5 * U)
k.loft("TankDome", [(667, TY, 54), (683, TY, 50), (692, TY, 34)], DARK, sides=24, bevel_px=2 * U)
k.sweep("Pipe", [(548, TY), (531, TY), (521.5, TY + 3), (514.5, TY + 9.5), (511, TY + 18.5), (510.5, TY + 27)], 17, CYAN,
        sides=12, bevel_px=0)
# A hollow dark arch over the tank, with a cyan plate on the outside of each leg.
ARCH = [(-32, AX - 105), (-32, AX - 142), (-26, AX - 148), (26, AX - 148), (32, AX - 142), (32, AX - 105),
        (18, AX - 105), (18, AX - 136), (-18, AX - 136), (-18, AX - 105)]
k.front_prism("TankArch", ARCH, 580, 607, DARK, bevel_px=3 * U)
sides(lambda side, tag: k.prism(f"ArchGlow{tag}", vcapsule(593.5, AX - 138, AX - 112, 8), 4, CYAN, xc_px=side * 32,
                                bevel_px=1.2 * U))

# ============================================================================================================== stock
k.prism("StockBar", [(662, AX - 59), (712, AX - 56), (712, AX - 36), (662, AX - 38)], 33, DARK, bevel_px=3 * U)
butt = k.prism("Butt", [(706, AX - 58), (724, AX - 58), (730, AX - 52), (730, AX + 22), (723, AX + 30), (712, AX + 30),
                        (705, AX + 22)], 50, DARK, mods=False)
k.slot("ButtStrip", [butt], vcapsule(717.5, AX - 36, AX + 4, 10), 42, CYAN)
k.add_mods(butt, bevel_px=3.5 * U)
k.prism("StockStrut", k.slab((636, AX - 22), (713, AX + 17), 17), 26, DARK, bevel_px=3 * U)

# =============================================================================================================== grip
# Leans back 27 degrees. G(t) is the point t px down its axis from the top, which is hidden in the receiver.
GD = (0.4472, 0.8944)
G = lambda t: (624 + GD[0] * t, AX + 4 + GD[1] * t)  # noqa: E731
grip = k.prism("PistolGrip", k.slab(G(0), G(79), 42), 40, DARK, mods=False)
k.slot("GripStrip", [grip], capsule2(G(38), G(62), 8), 32, CYAN)
k.add_mods(grip, bevel_px=4 * U)
k.prism("GripCap", k.slab(G(0), G(93.2), 48, a0=75), 46, GREY, bevel_px=3 * U)

# ================================================================================================ attachment points
k.empty("Grip", k.GX, k.GY)                                # palm on the pistol grip: the model's pivot
tip = k.empty("Muzzle", 84, AX, kind='SINGLE_ARROW')       # in front of the teeth
tip.rotation_euler = (math.radians(90), 0, 0)              # the arrow points out of the bore (-Y)
k.empty("SupportGrip", 255, AX + 77)                       # other hand, on the foregrip
k.empty("SightLine", 456, AX - 106, kind='PLAIN_AXES')     # top of the post

if "Cutters" in k.subs:
    bpy.data.collections.remove(k.subs.pop("Cutters"))
k.report()
