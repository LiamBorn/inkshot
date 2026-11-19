"""Detailed source model of the cyan sniper rifle (reference/sniper_model/ref/sheet.png and hero.png).

Run headless:                 Blender -b --factory-startup -P build_sniper.py
Run inside the open Blender:  python3 ../kit/send_to_blender.py build_sniper.py
The game mesh, textures and FBX are made from this source by make_sniper.py.

How the pictures were used.
- Sizes and positions come from the sheet's true left side view (its "4. BOTTOM UP" slot). A point at sheet pixel
  (x, y) is at  60 + (x - 88) * 0.7442  along the gun and  597 + (y - 821) * 0.7442  down, in this script's pixels:
  the muzzle brake's front is at 60, the butt pad's back at 540, the bore at y = 597.
  ref/sheet_side_in_model_px.png is that view redrawn in these pixels.
- The design (which parts, what style) follows the hero picture where the views disagree: the pistol grip is the
  hero's plain dark one with a bolt, not the side view's with a cyan strip and a grey cap.
- The first build measured the hero as if it were a flat side view. Its camera is above and behind, so everything
  toward the butt came out up to 30 px too low. The user's review ("looks a bit off") caught it; see NOTES.md.
- Widths come from the front and rear views where they show them, and are otherwise chosen to suit the heights.
  The right side mirrors the left (the rear view shows the cyan pipe on the right side too).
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

GUN_STUDS = 3.4  # the game's sniper length
k = gunkit.Kit("Sniper", studs=GUN_STUDS, x_muzzle=60, x_butt=540, grip_xy=(431, 657))
U = k.u
AX = 597  # the bore
SY = 550  # the scope's axis: it lies level, 47 px above the bore

# The family's colours, plus the blue-grey of the scope's glass (sampled from the sheet's front view).
DARK = k.material("Dark", (74, 76, 100), rough=0.6)
GREY = k.material("Grey", (202, 202, 212), rough=0.5)
CYAN = k.material("Cyan", (156, 222, 226), rough=0.35, kind="glow", rgb_deep=(56, 168, 198))
GLASS = k.material("Glass", (88, 118, 146), rough=0.2)
SHADOW = k.material("Shadow", (36, 37, 50), rough=0.8, kind="shadow")

rect = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]  # noqa: E731


def sides(fn):
    """Call fn(side, tag) for the left (+1, "L") and the right (-1, "R")."""
    for side, tag in ((1, "L"), (-1, "R")):
        fn(side, tag)


# ============================================================================================================= muzzle
# A round brake with chamfered ends, a shallow round bore and one square port right through it. 16 sides: its
# corner lines are 2.9 and 8.3 px above and below the bore, and the port's edges (4.1 px, plus a 1.2 px rim) lie
# between them. The port is 6 px behind the bore's floor, so it is a hole through solid metal, not through a tube.
brake = k.bored_loft("MuzzleBrake", [(60, AX, 25), (64, AX, 29.8), (87.5, AX, 29.8), (92.5, AX, 25)], DARK,
                     bore_d=13, bore_depth=5.5, end="front", sides=16, mods=False)
k.cut(brake, k.prism("BrakePort_cut", rect(71.5, AX - 4.1, 81.5, AX + 4.1), 80, SHADOW, "Cutters", mods=False))
k.add_mods(brake, bevel_px=1.5 * U)
k.loft("BrakeFlange", [(91, AX, 38.7), (106, AX, 38.7)], GREY, sides=24, bevel_px=3 * U)
# A cyan band sunk between two dark shoulders (all three are the same size in the picture; equal neighbours would
# share a surface, so the band is 1.25 px smaller).
k.loft("BrakeCollar", [(103, AX, 33.5), (115, AX, 33.5)], DARK, sides=24, bevel_px=2 * U)
k.loft("MuzzleBand", [(112.5, AX, 31), (127, AX, 31)], CYAN, sides=24, bevel_px=0)
k.loft("BarrelSleeve", [(124.5, AX, 33.5), (141, AX, 33.5), (146, AX, 26)], DARK, sides=24, bevel_px=1.2 * U)
k.loft("Barrel", [(143, AX, 24), (281, AX, 24)], DARK, sides=16, bevel_px=0)

# Front sight: a hoop (hollow from the front, a cyan lens at the back) on a dark mount, with a cyan stem in front.
FS = AX - 28.3
k.bored_loft("FrontSight", [(115, FS, 22.3), (134.5, FS, 22.3)], DARK, bore_d=13.5, bore_depth=7, end="front",
             sides=16, bevel_px=2 * U)
k.loft("FrontSightLens", [(132, FS, 14.5), (137.5, FS, 14.5)], CYAN, sides=12, bevel_px=1.2 * U)
k.prism("FrontSightMount", rect(127.5, AX - 23, 142, AX - 13), 12, DARK, bevel_px=2 * U)
k.prism("FrontSightStem", rect(120, AX - 20.5, 125, AX - 13.5), 4.5, CYAN, bevel_px=0)

# ============================================================================================================= forend
# A grey plate with a cyan strip and a dark belly. Its top (6 px below the bore) laps the lower third of the
# barrel, and it is wider than the barrel, so the barrel lies in it like a cradle. The plate's back end is 2.5 px
# behind the belly's, never in the same plane.
fore = k.prism("ForendPlate", [(200, AX + 12), (205, AX + 6), (299, AX + 6), (299, AX + 36.5), (218, AX + 27.5),
                               (204, AX + 27.5), (200, AX + 22)], 32, GREY, mods=False)
k.slot("ForendStrip", [fore], k.capsule(228, 271, AX + 16.8, 7.5), 24, CYAN)
k.add_mods(fore, bevel_px=2.5 * U)
k.prism("ForendBelly", [(221, AX + 25), (296.5, AX + 33.5), (296.5, AX + 44), (262, AX + 41), (225, AX + 30.5)], 26,
        DARK, bevel_px=2.5 * U)

# =========================================================================================================== receiver
# A fat cyan tube, a grey ring and a dark bolt housing in line, lying in a dark cradle rail. The rail is wider than
# the tube and hides its lower third, which is the dark band between the tube and the body in the side view.
k.loft("ActionCone", [(277, AX, 26), (291.5, AX - 1, 45)], DARK, sides=24, bevel_px=0)
k.loft("ActionTube", [(289, AX - 1, 46), (331, AX - 1, 46)], CYAN, sides=24, bevel_px=0)
k.loft("ActionGap", [(327, AX - 1, 42), (336, AX - 1, 42)], DARK, sides=24, bevel_px=0)
k.loft("ActionRing", [(332, AX - 1, 54), (349, AX - 1, 54)], GREY, sides=24, bevel_px=2.5 * U)
k.loft("BoltHousing", [(346, AX, 46), (404, AX, 46)], DARK, sides=24, bevel_px=3 * U)
k.prism("ReceiverRail", rect(287, AX + 5, 400, AX + 16), 50, DARK, bevel_px=2.5 * U)
# Two stepped blocks behind the housing. Their fronts are 2 px apart and both hidden in the housing's end.
k.prism("RearBlockA", rect(398, AX - 20, 413.5, AX - 7), 26, DARK, bevel_px=2.5 * U)
k.prism("RearBlockB", rect(400, AX - 11, 424, AX + 3.5), 24, DARK, bevel_px=2 * U)

# The body: 27 px tall with pointed ends, a cyan window and a row of small dark marks in the window's back half.
chassis = k.prism("Chassis", [(294.5, AX + 23), (300, AX + 12.5), (414, AX + 12.5), (418, AX + 25), (413, AX + 38),
                              (300.5, AX + 38)], 36, DARK, mods=False)
k.slot("ChassisWindow", [chassis], k.capsule(338.5, 394.5, AX + 23.5, 9), 28, CYAN)
k.add_mods(chassis, bevel_px=3 * U)
for i in range(5):
    # each stands 0.6 px proud of the window's floor (which is 28 px wide)
    k.prism(f"WindowMark{i + 1}", rect(365 + 6 * i, AX + 22, 367.8 + 6 * i, AX + 25), 29.2, SHADOW, bevel_px=0)
k.prism("Magazine", [(317, AX + 35), (359.5, AX + 35), (359.5, AX + 60.5), (317, AX + 50)], 22, DARK, bevel_px=2.5 * U)
k.prism("TriggerGuard", [(359, AX + 36), (364.5, AX + 36), (378.5, AX + 53.6), (412, AX + 53.6), (412, AX + 58.8),
                         (375.5, AX + 58.8), (359, AX + 40)], 10, DARK, bevel_px=1.5 * U)
k.prism("Trigger", [(388.5, AX + 36), (396.5, AX + 36), (394, AX + 48.5), (388, AX + 51.5)], 6, DARK, bevel_px=1.2 * U)


def receiver_sides(side, tag):
    # The cyan pipe: out of the grey ring, back along the housing, and down into the bracket's tongue.
    k.pipe(f"BoltPipe{tag}", [(340, AX - 13.8, side * 18), (351, AX - 13.8, side * 21.5), (385, AX - 13.8, side * 21.5),
                              (390.3, AX - 12.2, side * 22.5), (392.5, AX - 7.5, side * 23.5), (392.5, AX - 2, side * 23),
                              (392.5, AX + 5, side * 21)], 8.5, CYAN, sides=8)
    a, b = (13, 17.5) if side > 0 else (-17.5, -13)
    k.cyl_x(f"ForendBolt{tag}", 208, AX + 16.5, 9, a, b, GREY, "Detail", sides=10, bevel_px=1.2 * U)
    a, b = (15, 21) if side > 0 else (-21, -15)
    k.cyl_x(f"ChassisBolt{tag}", 303.5, AX + 23, 12, a, b, GREY, "Detail", sides=12, bevel_px=1.5 * U)
    a, b = (18, 24.5) if side > 0 else (-24.5, -18)
    k.cyl_x(f"BracketBolt{tag}", 426, AX + 16.4, 13, a, b, GREY, "Detail", sides=12, bevel_px=1.5 * U)
    a, b = (10, 16) if side > 0 else (-16, -10)
    k.cyl_x(f"GripBolt{tag}", 432, AX + 64, 12, a, b, GREY, "Detail", sides=12, bevel_px=1.5 * U)
    a, b = (11, 20) if side > 0 else (-20, -11)
    k.cyl_x(f"TurretKnob{tag}", 351.7, SY - 0.5, 13.5, a, b, GREY, "Detail", sides=12, bevel_px=1.5 * U)


sides(receiver_sides)

# Grey bracket: a six-sided plate round its bolt, and a tongue pointing forward along the receiver. The tongue is
# the widest thing there (54 px), so it shows over the housing and the rail as it does in the pictures; it is 1.2 px
# lower than the plate's top, so their tops are not in one plane.
# The plate is 3 px prouder than the body each side. (At 1 px proud its 1.4 px chamfer dipped below the body's
# surface and the join came out saw-toothed in the texture.)
k.prism("StockBracket", [(410, AX), (425.5, AX), (439.5, AX + 20.5), (431, AX + 32.5), (415, AX + 33.5), (408, AX + 25),
                         (404, AX + 9)], 42, GREY, bevel_px=1.5 * U)
k.prism("BracketTongue", [(377, AX + 1.2), (412, AX + 1.2), (412, AX + 8.5), (385, AX + 8.5)], 54, GREY,
        bevel_px=1.5 * U)

# A grey web joins the bracket to the comb's cap, so the stock is not left hanging off the receiver by its strut
# alone (the user asked for the gap there to be closed; the hero shows the grey running through, the sheet's side
# view shows a gap). It is 30 px wide, narrower than both plates, and each end is buried 4 px or more inside one.
k.prism("BracketWeb", [(421, AX + 5), (443, AX - 5.5), (454.5, AX + 14), (433.5, AX + 18.5)], 30, GREY, bevel_px=1.5 * U)

# Pistol grip: the hero's plain dark grip with one bolt, at the side view's height and rake. Its top is hidden in
# the bracket and the body.
k.prism("PistolGrip", [(404, AX + 25), (450, AX + 25), (455, AX + 79), (425.5, AX + 92.5), (417, AX + 89)], 26, DARK,
        bevel_px=3.5 * U)

# ============================================================================================================== stock
# The comb and the thin post behind the thumbhole are one piece, with the thumbhole's top rear corner rounded.
arc = [(491.6 + 10.9 * math.sin(math.radians(t)), AX + 39 - 23 * math.cos(math.radians(t))) for t in (72, 54, 36, 18, 0)]
k.prism("StockBody", [(441.5, AX - 8), (512, AX - 8), (512, AX + 65), (502.5, AX + 65), (502.5, AX + 39)] + arc
        + [(455, AX + 16)], 28, DARK, bevel_px=3 * U)
# A grey slanted cap on the comb's front end, 2.5 to 3 px proud of it all round (more than its chamfer).
k.prism("CombCap", [(435, AX - 10.5), (447.5, AX - 10.5), (461.5, AX + 18.5), (451, AX + 18.5)], 34, GREY,
        bevel_px=1.5 * U)
k.prism("CheekPad", [(462, AX - 5), (462, AX - 11.5), (470, AX - 17), (478, AX - 21.5), (486, AX - 24.5),
                     (494, AX - 26), (510.5, AX - 25.5), (510.5, AX - 5)], 24, CYAN, bevel_px=2 * U)
# Nearly level, 21 px thick; its ends are hidden in the grip and in the post.
k.prism("StockStrut", [(446, AX + 33.9), (506, AX + 44.9), (506, AX + 63.9), (446, AX + 57.3)], 22, GREY,
        bevel_px=2.5 * U)
plate = k.prism("ButtPlate", rect(508, AX - 19.3, 525, AX + 67.7), 34, CYAN, mods=False)
for j, (x0, y0) in enumerate(((512.3, AX + 44.5), (518, AX + 43.5))):  # two small dark dashes near the bottom
    k.slot(f"ButtDash{j + 1}", [plate], rect(x0, y0, x0 + 2.4, y0 + 7), 31, SHADOW)
k.add_mods(plate, bevel_px=2 * U)
# 1 px taller than the plate at each end, so their tops and bottoms are not in one plane.
k.prism("ButtPad", [(522.5, AX - 20.3), (534, AX - 20.3), (540, AX - 14.3), (540, AX + 62.7), (534, AX + 68.7),
                    (522.5, AX + 68.7)], 40, DARK, bevel_px=3.5 * U)

# ============================================================================================================== scope
# Level, sitting on the housing by a low base. The bell stays fat and then tapers. Its mouth is a cyan recess with
# a blue-grey lens standing on the floor: the lens is 7 px smaller than the recess, which leaves the cyan ring
# round the glass that the front view shows.
k.bored_loft("ScopeBell", [(229, SY, 47), (240, SY, 47)], DARK, bore_d=38, bore_depth=5, end="front", bore_mat=CYAN,
             sides=24, bevel_px=2 * U)
k.loft("ScopeLens", [(232.2, SY, 31), (237, SY, 31)], GLASS, sides=24, bevel_px=0)
k.loft("BellBand", [(237.5, SY, 51), (253.5, SY, 51)], CYAN, sides=24, bevel_px=1.5 * U)
k.loft("BellBody", [(251, SY, 47), (262, SY, 46), (273, SY, 44), (283, SY, 41.5), (292, SY, 38), (300, SY, 33.5),
                    (306, SY, 29), (311, SY, 26)], DARK, sides=24, bevel_px=0)
k.loft("ScopeTube", [(306, SY, 22.5), (400, SY, 22.5)], DARK, sides=24, bevel_px=0)
k.loft("ScopeRingFront", [(311.5, SY, 33), (325.5, SY, 33)], GREY, sides=24, bevel_px=2.5 * U)
k.loft("ScopeRingRear", [(374, SY, 33), (388, SY, 33)], GREY, sides=24, bevel_px=2.5 * U)
k.prism("Turret", rect(337, SY - 15, 366.5, SY + 15), 28, DARK, bevel_px=3 * U)
k.cyl_z("TurretTop", 351.7, SY - 27.5, SY - 11, 25, DARK, sides=16, bevel_px=2.5 * U)  # inside the block's outline
k.loft("Eyepiece", [(396, SY, 28.5), (414, SY, 28.5)], DARK, sides=24, bevel_px=2 * U)
k.loft("EyeBand", [(412, SY, 32.5), (422, SY, 32.5)], CYAN, sides=24, bevel_px=0)
k.bored_loft("EyeEnd", [(420, SY, 30.5), (435, SY, 30.5)], DARK, bore_d=21, bore_depth=5, end="back", sides=24,
             bevel_px=2 * U)
k.loft("EyeLens", [(427, SY, 24), (432.5, SY, 24)], GLASS, sides=24, bevel_px=0)
k.prism("ScopeBase", rect(320, SY + 10, 390, AX - 20), 18, DARK, bevel_px=2 * U)

# ================================================================================================ attachment points
k.empty("Grip", k.GX, k.GY)                                # palm on the pistol grip: the model's pivot
tip = k.empty("Muzzle", 55, AX, kind='SINGLE_ARROW')       # in front of the brake
tip.rotation_euler = (math.radians(90), 0, 0)              # the arrow points out of the bore (-Y)
k.empty("SupportGrip", 250, AX + 38)                       # other hand, under the forend
k.empty("SightLine", 437, SY, kind='PLAIN_AXES')           # the scope's eyepiece

if "Cutters" in k.subs:
    bpy.data.collections.remove(k.subs.pop("Cutters"))
k.report()
