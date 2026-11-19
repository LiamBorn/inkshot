"""Detailed source model of the cyan minigun (reference/minigun_model/ref/sheet.png and hero.png).

Run headless:                 Blender -b --factory-startup -P build_minigun.py
Run inside the open Blender:  python3 ../kit/send_to_blender.py build_minigun.py
The game mesh, textures and FBX are made from this source by make_minigun.py.

How the pictures were used. Every view on the sheet is in perspective and there is no earlier true sheet.
- Lengths are pixels of the sheet's largest view ("4. BOTTOM UP", the left side): x along the gun, barrel tips at
  78, back of the handle at 732. Heights are measured from a straight axis at y = 840 in that view.
- Despite its label that view looks down from about 10 degrees: the strip along the middle of the side canister
  and the yoke's two bolts are both drawn 12 to 13 px lower than they can be. A point `a` px out from the centre
  plane is drawn a x sin(10 deg) lower, and that shift is taken off every height measured on the near side.
- Widths come from "3. TOP DOWN" (multiply its pixels by 1.21 to get this view's pixels).
- The barrel layout comes from "1. FRONT TO BACK": six barrels in a hexagon round a centre shaft (multiply its
  pixels by 0.756). Heights of parts further back are NOT taken from it: it draws the carry handle 96 px tall, both
  side views 127.
- The top view shows a ribbed canister on BOTH sides; the front view shows one, and "2. BACK TO FRONT" shows a
  different upright cylinder on the right. The model has two matching canisters (the build rules need exact
  left/right symmetry).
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

GUN_STUDS = 3.6  # a heavy weapon: a little longer than the sniper (3.4) and the RPG (3.3)
k = gunkit.Kit("Minigun", studs=GUN_STUDS, x_muzzle=78, x_butt=732, grip_xy=(706, 762))
U = k.u
AX = 840  # the barrel axis

# Colours sampled from the sheet and the hero picture (mid-lit faces).
DARK = k.material("Dark", (74, 76, 100), rough=0.6)
GREY = k.material("Grey", (202, 202, 212), rough=0.5)
CYAN = k.material("Cyan", (156, 222, 226), rough=0.35, kind="glow", rgb_deep=(56, 168, 198))
SHADOW = k.material("Shadow", (36, 37, 50), rough=0.8, kind="shadow")

rect = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]  # noqa: E731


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


def arc_plate(r_in, r_out, a0, a1, side, steps=8):
    """Front-view outline of a curved plate hugging a drum, from a0 to a1 degrees above the horizontal."""
    outer = [(side * r_out * math.cos(math.radians(a0 + (a1 - a0) * i / steps)),
              AX - r_out * math.sin(math.radians(a0 + (a1 - a0) * i / steps))) for i in range(steps + 1)]
    inner = [(side * r_in * math.cos(math.radians(a1 - (a1 - a0) * i / steps)),
              AX - r_in * math.sin(math.radians(a1 - (a1 - a0) * i / steps))) for i in range(steps + 1)]
    return outer + inner


# ============================================================================================================ barrels
# Six barrels in a hexagon (34 px from the axis) round a centre shaft, each with a fat tip and a cyan lens. Behind
# the mid band they wear light grey sleeves. Hidden ends go 4 px or more inside the disc that hides them.
R_HEX = 34
for i, ang in enumerate((90, 30, -30, -90, -150, 150)):
    across, yc = R_HEX * math.cos(math.radians(ang)), AX - R_HEX * math.sin(math.radians(ang))
    k.loft(f"Barrel{i + 1}", [(84, yc, 21), (346, yc, 21)], DARK, sides=12, bevel_px=0, xc_px=across)
    k.loft(f"BarrelTip{i + 1}", [(78, yc, 25), (115, yc, 25)], DARK, sides=16, bevel_px=2 * U, xc_px=across)
    k.loft(f"BarrelLens{i + 1}", [(75.5, yc, 15), (83, yc, 15)], CYAN, sides=12, bevel_px=1.5 * U, xc_px=across)
    k.loft(f"Sleeve{i + 1}", [(335, yc, 27), (418, yc, 27)], GREY, sides=12, bevel_px=0, xc_px=across)
k.loft("CentreShaft", [(100, AX, 30), (420, AX, 30)], DARK, sides=16, bevel_px=0)
k.loft("CentreNose", [(96, AX, 36), (115, AX, 36)], DARK, sides=16, bevel_px=2 * U)
k.loft("CentreLens", [(93, AX, 25), (101, AX, 25)], CYAN, sides=16, bevel_px=2 * U)

# Front disc: a grey rim round a dark recessed face that the barrels pass through.
k.bored_loft("FrontDisc", [(103, AX, 127), (130, AX, 127)], GREY, bore_d=98, bore_depth=7, end="front", bore_mat=DARK,
             bevel_px=4 * U)
# Second disc, with a flat bolted strap down each side (from the front its four bolts stand out past the rim at
# about 32 degrees above and below the middle).
k.loft("SecondDisc", [(163, AX, 116), (190, AX, 116)], GREY, bevel_px=4 * U)
for side in (1, -1):
    tag = "L" if side > 0 else "R"
    # 30 to 60 px out: the inner face stays inside the disc even at the strap's ends, where the rim is 38 px out
    k.prism(f"DiscStrap{tag}", rect(167, AX - 44, 188, AX + 44), 30, GREY, xc_px=side * 45, bevel_px=3 * U)
    for j, yo in enumerate((-30, 30)):
        a, b = (56, 65) if side > 0 else (-65, -56)
        k.cyl_x(f"DiscBolt{tag}{j + 1}", 177.5, AX + yo, 15, a, b, GREY, "Detail", sides=12, bevel_px=1.5 * U)

# Mid band: a grey ring, then a dark ring with four cyan capsule windows: one on each side, one on top and one
# underneath (enlarged, the sheet and the hero both show one window facing the side and one at each edge).
k.loft("MidBandFront", [(302, AX, 97), (318, AX, 97)], GREY, bevel_px=2.5 * U)
band = k.loft("MidBand", [(315, AX, 106), (341, AX, 106)], DARK, mods=False)
for ang in (0, 90, 180, 270):
    # Drawn as the side window and turned to its place. Its ends are 22.4 px from the middle: the band's corner
    # lines are 15.4 and 25.0 px out, and both the end arc and its fine rim chamfer stay 2.5 px clear of them.
    # The cutter goes 11 px deep, so the round cyan core is what shows at the ends, not the cutter's flat floor.
    k.cut(band, k.turn(k.prism("Window_cut", vcapsule(328, AX - 22.4, AX + 22.4, 9), 22, SHADOW, "Cutters", mods=False,
                               xc_px=53), ang, AX))
k.add_mods(band, bevel_px=2 * U)
k.loft("MidBandGlow", [(319, AX, 99), (337, AX, 99)], CYAN, bevel_px=0)

# =============================================================================================================== yoke
# A dark ring in front, then the grey frame: a drum with a flat strap down each side. The strap carries two bolts
# and a cyan strip, runs up into the carry handle's leg and down into the foot, so from the front the frame has
# flat sides that slope in to the foot, as in "1. FRONT TO BACK". Every part's front and back faces are 2 to 3 px
# from its neighbours' (drum 416-454, foot 418-452, strap 420-450, handle 423-447), never in the same plane.
YX = 435  # the middle of the yoke along the gun
k.loft("YokeFront", [(405, AX, 136), (420, AX, 136)], DARK, bevel_px=3 * U)
k.loft("Yoke", [(416, AX, 150), (454, AX, 150)], GREY, bevel_px=4.5 * U)
# Front-view outline of the left strap. The flat outer face is 81 px out (the drum's rim is 75). The inner points
# are all inside the drum, the top end is inside the handle's leg and the bottom end inside the foot.
STRAP = [(56, AX - 76), (81, AX - 54), (81, AX + 54), (38, AX + 84), (40, AX + 52), (62, AX + 30), (62, AX - 30),
         (50, AX - 50)]
straps = [k.front_prism(f"YokeStrap{'L' if side > 0 else 'R'}", [(side * a, y) for a, y in STRAP], 420, 450, GREY,
                        mods=False) for side in (1, -1)]
# The slot's floor is 77 px out: 4 px below the strap's face and 2 px clear of the drum's rim.
k.slot("YokeStrip", straps, vcapsule(YX, AX - 25, AX + 25, 10), 154, CYAN)
for strap in straps:
    k.add_mods(strap, bevel_px=3.5 * U)
k.front_prism("YokeFoot", [(-44, AX + 56), (44, AX + 56), (44, AX + 90), (36, AX + 99), (-36, AX + 99), (-44, AX + 90)],
              418, 452, GREY, bevel_px=3.5 * U)
k.prism("YokeLug", rect(450, AX - 78, 472, AX - 52), 44, GREY, bevel_px=3 * U)  # grey tab behind the frame's top
# Carry handle: one arch drawn from the front, standing on the yoke. Its top is 125 px above the axis (both side
# views say 127 to 130; the front view, where it is furthest from the camera, says less). A grey cap sits over the
# top bar with a cyan light bar on it, and each leg has a cyan plate on its outer face.
ARCH = [(-64, AX - 45), (-64, AX - 113), (-52, AX - 125), (52, AX - 125), (64, AX - 113), (64, AX - 45),
        (46, AX - 45), (46, AX - 109), (-46, AX - 109), (-46, AX - 45)]
k.front_prism("HandleArch", ARCH, 423, 447, DARK, bevel_px=3.5 * U)
CAP = [(-67, AX - 104), (-67, AX - 114.2), (-53.2, AX - 128), (53.2, AX - 128), (67, AX - 114.2), (67, AX - 104),
       (52, AX - 104), (52, AX - 117), (-52, AX - 117), (-52, AX - 104)]  # 3 px proud; the notch is inside the arch
k.front_prism("ArchCap", CAP, 426, 444, GREY, bevel_px=2.5 * U)
k.prism("ArchLight", rect(429, AX - 130.5, 441, AX - 124), 62, CYAN, bevel_px=1.5 * U)
for side in (1, -1):
    tag = "L" if side > 0 else "R"
    # between the cap's lower edge (104 above the axis) and where the strap meets the leg (69 above)
    k.prism(f"ArchGlow{tag}", vcapsule(YX, AX - 99, AX - 75, 9), 5, CYAN, xc_px=side * 64, bevel_px=1.2 * U)
    for j, yo in enumerate((-40, 40)):
        a, b = (77, 86) if side > 0 else (-86, -77)  # on the strap's flat face
        k.cyl_x(f"YokeBolt{tag}{j + 1}", YX, AX + yo, 17, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)

# =========================================================================================================== receiver
k.loft("ReceiverNeck", [(443, AX, 114), (482, AX, 114)], DARK, bevel_px=0)
recv = k.loft("Receiver", [(478, AX, 126), (604, AX, 126)], DARK, mods=False)
# y -15.5 to +10.5: the drum's facet lines are 6.2 and 18.3 px above and below the axis. The strip's top, plus its
# 1.6 px rim chamfer, stops 1.2 px short of the upper line (at -17 the rim grazed it and left junk along the whole
# line), and the bottom stays 2 px above the canister ribs.
k.slot("ReceiverStrip", [recv], vcapsule(530, AX - 15.5, AX + 10.5, 12), 115, CYAN)
k.add_mods(recv, bevel_px=3 * U)
k.loft("ReceiverRing", [(598, AX, 136), (624, AX, 136)], GREY, bevel_px=3 * U)
k.loft("ReceiverRear", [(620, AX, 116), (652, AX, 116), (661, AX, 96)], DARK, bevel_px=3 * U)
for side in (1, -1):
    tag = "L" if side > 0 else "R"
    k.front_prism(f"ReceiverPanel{tag}", arc_plate(58, 67, 20, 62, side), 544, 592, GREY, bevel_px=2 * U)
    # The tab runs from 34 to 54 degrees up the drum. Its top end is on the drum facet that faces mostly upward, so the
    # texture sees that end from above, with the tab's end face and chamfer between the grey and the dark. Ending at
    # 44 degrees put it on the facet that faces exactly 45 degrees: the side-on texture piece then had the dark drum
    # and the grey tab 0.6 of a texture pixel apart, and a dark band bled across the tab's face.
    k.front_prism(f"ReceiverTab{tag}", arc_plate(58, 67, 34, 54, side, steps=4), 519, 539, GREY, bevel_px=2 * U)
# On top: the socket the front pipe drops into, with a low block either side of it carrying a cyan light. (The sheet
# shows one block, beside the pipe; the model has a matching pair so both sides stay the same.) The blocks reach
# 2 px into the socket, stop 4 px short of the tank's arm, and their outer faces (33 px out) leave a 5 px groove of
# drum between them and the grey tabs.
k.prism("PipeSocket", rect(484, AX - 100, 510, AX - 50), 26, DARK, bevel_px=3 * U)
for side in (1, -1):
    tag = "L" if side > 0 else "R"
    k.prism(f"SightBlock{tag}", rect(500, AX - 78, 528, AX - 44), 22, DARK, xc_px=side * 22, bevel_px=3 * U)
    k.prism(f"SightLight{tag}", rect(506, AX - 80.5, 522, AX - 75.5), 11, CYAN, xc_px=side * 22, bevel_px=1.5 * U)

# ============================================================================================================== tank
# The tank sits above the receiver, tilted 19 degrees with its front end high. Its parts are built along its own
# axis: tp(t) is the point t px along it from the middle (negative toward the muzzle).
TC, TU = (586, AX - 110), (math.cos(math.radians(19)), math.sin(math.radians(19)))
TN = (-TU[1], TU[0])
tp = lambda t, s=0.0: (TC[0] + TU[0] * t + TN[0] * s, TC[1] + TU[1] * t + TN[1] * s)  # noqa: E731
k.sweep("TankCapFront", [tp(-60), tp(-48)], 52, DARK, sides=24, bevel_px=2 * U)
k.sweep("Tank", [tp(-34), tp(34)], 62, CYAN, sides=32, bevel_px=0)  # each end 6 px inside its band
k.sweep("TankCapRear", [tp(48), tp(60)], 52, DARK, sides=24, bevel_px=2 * U)
for name, t in (("TankBandFront", -40), ("TankBandRear", 40)):
    b = k.sweep(name, [tp(t - 12), tp(t + 12)], 72, GREY, sides=32, mods=False)
    # A window with its corners cut, not a capsule: the band's corner lines are 7.0 and 13.8 px from the middle, and
    # an end arc has to cross one of them, which left 24 junk edges per band. The cut corners (9 to 11 px out) sit
    # between the two lines, 2 px or more from both.
    win = [tp(t - 4.5, -9), tp(t - 2.5, -11), tp(t + 2.5, -11), tp(t + 4.5, -9),
           tp(t + 4.5, 9), tp(t + 2.5, 11), tp(t - 2.5, 11), tp(t - 4.5, 9)]
    k.slot(f"{name}Window", [b], win, 62, CYAN)
    k.add_mods(b, bevel_px=2.5 * U)
# A dark arm from under the front band down to the receiver, landing at 45 degrees (the sheet's arm runs
# further back at a shallow angle; a shallow landing leaves a long sliver where the two round parts meet).
k.sweep("TankArm", [(533, AX - 97), (536, AX - 83), (544, AX - 72), (556, AX - 63), (566, AX - 53)], 14, DARK,
        sides=12, bevel_px=0)
# The rear band sinks a few px into the receiver's grey ring, and the two round surfaces meet at a shallow angle in a
# lens up to 21 px either side of the middle. The saddle is 52 px wide so that whole lens is inside it (at 28 px
# wide its side faces ran through the lens and the fuse left 30 junk edges there). Its front face is 4 px ahead of
# the ring's and 7 px ahead of the band's lowest corner; its underside is 7 px inside the receiver.
k.prism("TankSaddleRear", [(594, AX - 84), (621, AX - 78), (621, AX - 50), (594, AX - 50)], 52, DARK, bevel_px=2.5 * U)
k.sweep("PipeFront", [tp(-56), (519, AX - 133), (508, AX - 132), (500.5, AX - 125), (497, AX - 114), (497, AX - 95)], 17,
        CYAN, sides=12, bevel_px=0)
k.sweep("PipeRear", [tp(56), (656, AX - 84), (671, AX - 71), (681, AX - 54), (686, AX - 38)], 17, CYAN, sides=12,
        bevel_px=0)

# ======================================================================================================= rear handle
k.prism("HandleBar", rect(646, AX - 46, 732, AX - 25), 28, DARK, bevel_px=3.5 * U)
k.prism("HandleGrip", [(690, AX - 40), (726, AX - 40), (713, AX - 92), (721, AX - 111), (703, AX - 129), (677, AX - 116),
                       (668, AX - 103), (686, AX - 90)], 26, DARK, bevel_px=4 * U)
k.prism("HandleLight", k.slab((683, AX - 119.5), (699, AX - 127.5), 5), 14, CYAN, bevel_px=1.2 * U)
k.prism("HandleBlock", rect(650, AX - 27, 692, AX + 12), 40, DARK, bevel_px=3.5 * U)
k.prism("HandleFin", [(698, AX - 27), (731, AX - 27), (728, AX - 2), (712, AX - 10)], 12, DARK, bevel_px=2 * U)

# ========================================================================================================== canisters
# One on each side, low: 68 px out from the centre plane and 45 px below the axis.
CY = AX + 45
cores, ribs = [], []
for side in (1, -1):
    tag = "L" if side > 0 else "R"
    off = side * 68
    cores.append(k.loft(f"CanCore{tag}", [(486, CY, 56), (648, CY, 56)], DARK, sides=16, xc_px=off, phase_deg=0,
                        mods=False))
    ribs += [k.loft(f"CanRib{tag}{j + 1}", [(a, CY, 64), (b, CY, 64)], GREY, sides=16, xc_px=off, phase_deg=0,
                    mods=False)
             for j, (a, b) in enumerate(((528, 550), (562, 580), (592, 614)))]
    k.loft(f"CanNose{tag}", [(478, CY, 54), (501, CY, 54)], GREY, sides=8, bevel_px=3 * U, xc_px=off)
    k.loft(f"CanCap{tag}", [(642, CY, 48), (656, CY, 48)], DARK, sides=24, bevel_px=2.5 * U, xc_px=off)
    k.loft(f"CanNub{tag}", [(652, CY, 15), (663, CY, 15)], DARK, sides=12, bevel_px=1.2 * U, xc_px=off)
    # Cable from the canister's nub up and in to the block under the handle.
    k.pipe(f"Cable{tag}", [(658, CY, off), (673, CY, off), (685, CY - 7, side * 66), (693, CY - 23, side * 56),
                           (695, CY - 41, side * 40), (689, CY - 53, side * 26), (680, CY - 56, side * 16)], 10, DARK)
    a, b = (17, 25) if side > 0 else (-25, -17)
    k.cyl_x(f"HandleBolt{tag}", 664, AX - 6, 22, a, b, GREY, "Detail", sides=12, bevel_px=2 * U)
# One cyan strip along the outside of each canister, cut in a single pass: the slot runs right across the gun and
# its floor (184 px wide) fills it back in everywhere except the outer 4 to 8 px of each canister. The strip's
# rounded ends sit wholly inside the first and last rib. The canisters have 16 sides with a corner pointing out to
# the side (phase_deg=0): the strip sits astride that corner line, and its edges and their fine rim chamfer are
# 4 px from the next line. With a flat facing out, the rim ran 0.2 px from a facet line all the way along.
k.slot("CanStrip", ribs + cores, k.capsule(538, 604, CY, 9), 184, CYAN)
for core in cores:
    k.add_mods(core, bevel_px=0)
for rib in ribs:
    k.add_mods(rib, bevel_px=2 * U)

# ================================================================================================ attachment points
k.empty("Grip", k.GX, k.GY)                                # palm on the rear handle: the model's pivot
tip = k.empty("Muzzle", 72, AX, kind='SINGLE_ARROW')       # in front of the barrel tips
tip.rotation_euler = (math.radians(90), 0, 0)              # the arrow points out of the barrels (-Y)
k.empty("SupportGrip", YX, AX - 117)                       # other hand, on the carry handle's top bar
k.empty("SightLine", 514, AX - 80, kind='PLAIN_AXES')      # between the two lights on top of the receiver

if "Cutters" in k.subs:
    bpy.data.collections.remove(k.subs.pop("Cutters"))
k.report()
