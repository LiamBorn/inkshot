"""Build the cyan blaster from the reference sheet (reference/blaster_model/gun_ref.png: side, top and front views).

Run it inside the open Blender with:  python3 send_to_blender.py build_blaster.py
(or headless: Blender -b -P build_blaster.py). Re-running replaces everything in the "Blaster" collection.

Sizes come from the reference's SIDE view, in its pixels (x = along the gun, y = down). P(x, y) turns a pixel into
world metres. Widths come from the TOP and FRONT views (the front view is drawn about 1.1x larger, so its numbers
are divided by 1.1).
- Scale: K makes the gun 3.0 studs long at 3.5 studs per metre (the game's AK is 2.7, sniper 3.4, see
  reference/arsenal/CHANGES.md).
- Axes: muzzle toward -Y (Blender's Front view looks down the barrel, like the reference's FRONT), up +Z. The SIDE
  view looks from +X.
- World origin: the palm on the grip (Roblox weapon models pivot on Grip).
"""
import math

import bmesh
import bpy
from mathutils import Vector

GUN_STUDS = 3.0
STUDS_PER_M = 3.5
MUZZLE_X, BUTT_X = 88, 1281
K = GUN_STUDS / STUDS_PER_M / (BUTT_X - MUZZLE_X)  # metres per reference pixel
GX, GY = 1020, 385  # palm point on the grip, in reference pixels

AXIS_B = 270  # barrel axis (px y)
AXIS_P = 340  # magazine tube / pump axis
AXIS_T = 147  # tank axis


def Yw(x):
    return (x - GX) * K


def Zw(y):
    return (GY - y) * K


def L(px):
    return px * K


# ----------------------------------------------------------------------------------------------------------- materials
def _lin(c):
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(name, rgb, rough, emit=0.0, spec=0.5, coat=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    col = (*[_lin(v) for v in rgb], 1.0)
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = spec
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Emission Color"].default_value = col
    b.inputs["Emission Strength"].default_value = emit
    m.diffuse_color = col  # Solid-view colour
    m.roughness = rough
    return m


# Colours sampled from the reference (median of the mid-lit faces), see reference/blaster_model/NOTES.md.
DARK = material("Blaster_Dark", (68, 66, 88), rough=0.55, spec=0.4)
GREY = material("Blaster_Grey", (200, 198, 210), rough=0.42)
GLOW = material("Blaster_Glow", (0, 214, 240), rough=0.45, emit=0.2, spec=0.15)
SHADOW = material("Blaster_Shadow", (30, 29, 36), rough=0.8, spec=0.2)

# ------------------------------------------------------------------------------------------------- scene + collection
scene = bpy.data.scenes.get("Blaster") or bpy.data.scenes.new("Blaster")
scene.unit_settings.system = 'METRIC'
for win in bpy.context.window_manager.windows:
    win.scene = scene
    break

COLL = bpy.data.collections.get("Blaster")
if COLL is None:
    COLL = bpy.data.collections.new("Blaster")
if COLL.name not in scene.collection.children:
    scene.collection.children.link(COLL)
for ob in list(COLL.all_objects):
    data = ob.data
    bpy.data.objects.remove(ob, do_unlink=True)
    if data is not None and data.users == 0 and isinstance(data, bpy.types.Mesh):
        bpy.data.meshes.remove(data)
for child in list(COLL.children):
    for ob in list(child.all_objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.collections.remove(child)

SUBS = {}


def sub(name):
    if name not in SUBS:
        c = bpy.data.collections.new(f"Blaster_{name}")
        COLL.children.link(c)
        SUBS[name] = c
    return SUBS[name]


# ---------------------------------------------------------------------------------------------------- object helpers
def finish(name, bm, mats, group, bevel_px=4.0, segments=3, sharp_deg=35.0, bevel_deg=30.0, mods=True):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    sub(group).objects.link(ob)
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(sharp_deg))
    if mods:
        add_mods(ob, bevel_px, segments, bevel_deg)
    return ob


def add_mods(ob, bevel_px=4.0, segments=3, bevel_deg=30.0):
    """Curved edges: an angle-limited Bevel rounds every hard edge (caps, octagon corners); Weighted Normal keeps the
    flat faces flat. Round parts use 16 sides, so their side edges (22.5 deg) stay smooth and are not bevelled."""
    if bevel_px:
        bev = ob.modifiers.new("Bevel", 'BEVEL')
        bev.width = L(bevel_px)
        bev.segments = segments
        bev.limit_method = 'ANGLE'
        bev.angle_limit = math.radians(bevel_deg)
        bev.profile = 0.5
        bev.miter_outer = 'MITER_ARC'
        bev.use_clamp_overlap = True
        bev.harden_normals = False
    wn = ob.modifiers.new("WeightedNormal", 'WEIGHTED_NORMAL')
    wn.keep_sharp = True
    wn.mode = 'FACE_AREA'
    return ob


def _ring(bm, y, zc, h, w, sides, phase, xc=0.0):
    return [bm.verts.new((xc + math.cos(phase + 2 * math.pi * i / sides) * w / 2, y,
                          zc + math.sin(phase + 2 * math.pi * i / sides) * h / 2)) for i in range(sides)]


def _bridge(bm, r0, r1):
    n = len(r0)
    for i in range(n):
        bm.faces.new((r0[i], r0[(i + 1) % n], r1[(i + 1) % n], r1[i]))


def loft(name, sections, mat, group, sides=16, bevel_px=4.0, xc_px=0.0, **kw):
    """Closed tube along Y. sections = [(x, yc, h, w)] in px; w defaults to h. Even `sides` -> flat top and sides."""
    bm = bmesh.new()
    phase = math.pi / sides
    rings = []
    for s in sections:
        x, yc, h = s[:3]
        w = s[3] if len(s) > 3 else h
        rings.append(_ring(bm, Yw(x), Zw(yc), L(h), L(w), sides, phase, L(xc_px)))
    for r0, r1 in zip(rings, rings[1:]):
        _bridge(bm, r0, r1)
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)


def cyl_x(name, x, y, d, x0_px, x1_px, mat, group, sides=16, bevel_px=3.0, **kw):
    """Cylinder across the gun (axis X) at side-view pixel (x, y), from X = x0_px to x1_px."""
    bm = bmesh.new()
    rings = []
    for xx in (x0_px, x1_px):
        rings.append([bm.verts.new((L(xx), Yw(x) + math.cos(2 * math.pi * i / sides) * L(d) / 2,
                                    Zw(y) + math.sin(2 * math.pi * i / sides) * L(d) / 2)) for i in range(sides)])
    _bridge(bm, rings[0], rings[1])
    bm.faces.new(rings[0])
    bm.faces.new(rings[1])
    return finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)


def densify(poly, step):
    out = []
    n = len(poly)
    for i in range(n):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % n]
        segs = max(1, int(math.hypot(x1 - x0, y1 - y0) // step))
        for k in range(segs):
            t = k / segs
            out.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
    return out


def prism(name, poly, width_px, mat, group, xc_px=0.0, bevel_px=4.0, width_fn=None, **kw):
    """Side-view polygon (px) extruded across X. width_fn(x_px) -> width in px (tapers the part along its length)."""
    bm = bmesh.new()
    a, b = [], []
    for x, y in poly:
        w = width_fn(x) if width_fn else width_px
        a.append(bm.verts.new((L(xc_px) + L(w) / 2, Yw(x), Zw(y))))
        b.append(bm.verts.new((L(xc_px) - L(w) / 2, Yw(x), Zw(y))))
    n = len(poly)
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(n):
        bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    return finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)


def capsule(x0, x1, yc, h, n=10):
    r = h / 2
    pts = [(x1 - r + r * math.cos(-math.pi / 2 + math.pi * i / n), yc + r * math.sin(-math.pi / 2 + math.pi * i / n))
           for i in range(n + 1)]
    pts += [(x0 + r + r * math.cos(math.pi / 2 + math.pi * i / n), yc + r * math.sin(math.pi / 2 + math.pi * i / n))
            for i in range(n + 1)]
    return pts


def sweep(name, path_px, d_px, mat, group, sides=16, bevel_px=3.0, **kw):
    """Round pipe along a path in the gun's centre plane (X = 0)."""
    pts = [Vector((0.0, Yw(x), Zw(y))) for x, y in path_px]
    bm = bmesh.new()
    rings = []
    r = L(d_px) / 2
    e1 = Vector((1.0, 0.0, 0.0))
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        e2 = t.cross(e1).normalized()
        rings.append([bm.verts.new(p + r * (math.cos(2 * math.pi * k / sides) * e1 +
                                            math.sin(2 * math.pi * k / sides) * e2)) for k in range(sides)])
    for r0, r1 in zip(rings, rings[1:]):
        _bridge(bm, r0, r1)
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return finish(name, bm, [mat], group, bevel_px=bevel_px, **kw)


def apply_boolean(ob, cutter):
    """Cut `cutter` out of `ob` for real (the object must have no other modifiers yet)."""
    mod = ob.modifiers.new("Cut", 'BOOLEAN')
    mod.operation = 'DIFFERENCE'
    mod.solver = 'EXACT'
    mod.object = cutter
    mod.material_mode = 'TRANSFER'  # the cut walls take the cutter's material (Shadow)
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob],
                                   selected_editable_objects=[ob]):
        bpy.ops.object.modifier_apply(modifier=mod.name)
    ob.data.set_sharp_from_angle(angle=math.radians(35))
    ob.data.update()


# ======================================================================================================== THE MUZZLE
# Octagonal muzzle brake (x 88-173, d 100) with an octagonal bore (d 54, 62 px deep) and a wedge vent on each side.
def muzzle():
    sides, phase = 8, math.pi / 8
    bm = bmesh.new()
    x0, x1, xb = 88, 173, 150
    yc = AXIS_B + 2
    of = _ring(bm, Yw(x0), Zw(yc), L(100), L(100), sides, phase)
    ob_ = _ring(bm, Yw(x1), Zw(yc), L(100), L(100), sides, phase)
    inf = _ring(bm, Yw(x0), Zw(yc), L(54), L(54), sides, phase)
    inb = _ring(bm, Yw(xb), Zw(yc), L(54), L(54), sides, phase)
    _bridge(bm, of, ob_)
    bm.faces.new(ob_)
    _bridge(bm, inf, of)            # front face (annulus)
    bore = []
    for i in range(sides):          # bore wall
        bore.append(bm.faces.new((inf[i], inb[i], inb[(i + 1) % sides], inf[(i + 1) % sides])))
    bore.append(bm.faces.new(inb))  # bore bottom
    for f in bore:
        f.material_index = 1
    ob = finish("MuzzleBrake", bm, [DARK, SHADOW], "Dark", mods=False)

    # Wedge vents: tall end toward the tip (reference: x 113-147, 32 px tall at the front, 14 at the back).
    for side in (1, -1):
        poly = [(112, yc - 16), (147, yc - 7), (147, yc + 7), (112, yc + 16)]
        cut = prism(f"VentCutter{side}", poly, 52, SHADOW, "Cutters", xc_px=side * 47, mods=False)
        apply_boolean(ob, cut)
        bpy.data.objects.remove(cut, do_unlink=True)
    add_mods(ob, bevel_px=6.0)
    return ob


muzzle()
loft("MuzzleCollar", [(172, AXIS_B - 2, 130), (222, AXIS_B - 2, 130)], GREY, "Grey", bevel_px=9)
loft("MuzzleSpacer", [(220, AXIS_B, 110), (234, AXIS_B, 110)], DARK, "Dark", bevel_px=2)
loft("MuzzleRing", [(232, AXIS_B + 1, 118), (271, AXIS_B + 1, 118)], GLOW, "Glow", bevel_px=5)

# ============================================================================================== BARREL + FRONT SIGHT
loft("Barrel", [(268, AXIS_B, 96), (530, AXIS_B, 96)], DARK, "Dark", sides=8, bevel_px=7)
prism("BarrelRail", [(262, 204), (530, 204), (530, 228), (262, 228)], 30, DARK, "Dark", bevel_px=4)
loft("FrontSight", [(222, 168, 62), (278, 168, 62)], DARK, "Dark", bevel_px=7)
loft("FrontSightDot", [(214, 168, 36), (226, 168, 36)], GLOW, "Glow", bevel_px=3)
prism("FrontSightPost", [(232, 190), (270, 190), (292, 200), (328, 224), (328, 230), (232, 230)], 28, DARK, "Dark",
      bevel_px=4)
loft("BarrelClamp", [(526, 248, 100), (563, 248, 100)], DARK, "Dark", bevel_px=4)
loft("BarrelClampRing", [(562, 245, 102), (610, 245, 102)], GREY, "Grey", bevel_px=6)

# ==================================================================================== MAGAZINE TUBE + PUMP (wide, 160)
loft("MagTube", [(262, AXIS_P, 68), (776, AXIS_P, 68)], DARK, "Dark", bevel_px=7)
loft("PumpCollarFront", [(305, AXIS_P + 2, 100, 150), (350, AXIS_P + 2, 100, 150)], GREY, "Grey", bevel_px=6)
for i, (a, b) in enumerate([(352, 391), (394, 435), (438, 478), (481, 521), (524, 565)]):
    loft(f"PumpGrip{i + 1}", [(a, AXIS_P - 1, 112, 160), (b, AXIS_P - 1, 112, 160)], DARK, "Dark", sides=8,
         bevel_px=8)
loft("PumpCollarRear", [(565, AXIS_P + 1, 106, 166), (612, AXIS_P + 1, 106, 166)], GREY, "Grey", bevel_px=6)
# Glow strip on both flat sides of the pump (octagon flats sit at X = +-80 * cos 22.5 = 74), in a dark recess.
prism("PumpStripRecess", capsule(367, 540, AXIS_P, 30), 150, SHADOW, "Shadow", bevel_px=2)
prism("PumpStrip", capsule(372, 535, AXIS_P, 20), 153, GLOW, "Glow", bevel_px=2.5)

# ============================================================================================================ RECEIVER
prism("Receiver", [(603, 205), (1040, 205), (1040, 342), (960, 347), (800, 347), (757, 340), (757, 312), (603, 312)],
      124, DARK, "Dark", bevel_px=8)
prism("ReceiverDeck", [(606, 206), (612, 191), (624, 186), (984, 186), (984, 206)], 66, DARK, "Dark", bevel_px=4)
prism("ReceiverStripRecess", capsule(655, 939, 266, 44), 126, SHADOW, "Shadow", bevel_px=2)
prism("ReceiverStrip", capsule(662, 932, 266, 32), 129, GLOW, "Glow", bevel_px=2.5)

# Side plates (both sides) + bolts.
PLATE = [(757, 298), (771, 287), (931, 287), (980, 246), (980, 192), (1015, 192), (1030, 210), (1030, 300),
         (992, 332), (808, 332), (806, 350), (795, 356), (766, 356), (757, 346)]
for side in (1, -1):
    tag = "R" if side > 0 else "L"
    prism(f"SidePlate{tag}", PLATE, 8, GREY, "Grey", xc_px=side * 66, bevel_px=2.5)
    for j, (bx, by) in enumerate([(790, 322), (996, 280)]):
        x0, x1 = (68, 76) if side > 0 else (-76, -68)
        cyl_x(f"Bolt{tag}{j + 1}", bx, by, 30, x0, x1, GREY, "Grey", bevel_px=3, segments=4)

# ========================================================================================================== THE TANK
loft("TankFrontCap", [(720, AXIS_T, 64), (728, AXIS_T, 86), (788, AXIS_T, 88)], DARK, "Dark", bevel_px=5)
loft("Tank", [(786, AXIS_T, 106), (939, AXIS_T, 106)], GLOW, "Glow", bevel_px=6)
loft("TankRing", [(936, AXIS_T, 100), (956, AXIS_T, 100)], DARK, "Dark", bevel_px=2)
loft("TankBand", [(952, AXIS_T, 122), (998, AXIS_T, 122)], GREY, "Grey", bevel_px=6)
loft("TankRearCap", [(994, AXIS_T, 106), (1030, AXIS_T, 106), (1042, AXIS_T, 84)], DARK, "Dark", bevel_px=5)
prism("TankMount", [(778, 207), (790, 190), (850, 190), (862, 207)], 76, DARK, "Dark", bevel_px=4)
# Feed pipe: up out of the receiver deck, a 34 px elbow, then into the tank's front cap.
_pipe = [(652, 212), (652, 196)]
_pipe += [(686 - 34 * math.cos(t), 184 - 34 * math.sin(t))
          for t in [k * (math.pi / 2) / 10 for k in range(11)]]
_pipe += [(705, 150), (736, 150)]
sweep("FeedPipe", _pipe, 36, GLOW, "Glow", bevel_px=3)

# Rear sight: a bracket behind the tank with a dial across the gun, glow dots on both ends.
prism("RearSightBracket", [(1026, 122), (1050, 117), (1078, 126), (1096, 146), (1100, 206), (1030, 206)], 44, DARK,
      "Dark", bevel_px=6)
cyl_x("RearSightDial", 1072, 160, 46, -34, 34, DARK, "Dark", bevel_px=4)
for side in (1, -1):
    x0, x1 = (33, 37) if side > 0 else (-37, -33)
    cyl_x(f"RearSightDot{'R' if side > 0 else 'L'}", 1072, 160, 26, x0, x1, GLOW, "Glow", bevel_px=1.5)

# ======================================================================================= TRIGGER, GUARD, GRIP, STOCK
prism("TriggerGuard", [(790, 338), (855, 338), (870, 386), (880, 393), (950, 393), (968, 380), (972, 345), (992, 345),
                       (992, 392), (952, 412), (850, 412), (835, 402), (800, 346)], 24, DARK, "Dark", bevel_px=4)
prism("Trigger", [(912, 342), (932, 342), (934, 354), (929, 367), (918, 378), (903, 382), (899, 378), (910, 368),
                  (915, 356), (913, 347)], 12, DARK, "Dark", bevel_px=2.5)
prism("PistolGrip", [(966, 340), (1038, 340), (1062, 372), (1088, 406), (1102, 428), (1100, 447), (1060, 478), (1030, 492),
               (1008, 492), (998, 478), (990, 440), (977, 384)], 62, DARK, "Dark", bevel_px=9)


def stock_width(x):
    # Top view: ~112 where it leaves the receiver, a ~90 neck, flaring to 124 at the butt band.
    pts = [(1030, 112), (1080, 94), (1140, 92), (1202, 124)]
    if x <= pts[0][0]:
        return pts[0][1]
    for (xa, wa), (xb, wb) in zip(pts, pts[1:]):
        if x <= xb:
            return wa + (wb - wa) * (x - xa) / (xb - xa)
    return pts[-1][1]


prism("Stock", densify([(1034, 203), (1202, 217), (1202, 414), (1064, 354), (1040, 342)], 12), 100, DARK, "Dark",
      bevel_px=11, width_fn=stock_width)
prism("ButtBand", [(1196, 214), (1240, 212), (1240, 431), (1222, 430), (1206, 422), (1198, 410)], 134, GLOW, "Glow",
      bevel_px=6)
prism("ButtPlate", [(1238, 209), (1268, 210), (1280, 226), (1281, 424), (1270, 434), (1238, 434)], 140, DARK, "Dark",
      bevel_px=7)

# ==================================================================================== attachment points for the game
def empty(name, x, y, xw=0.0, size_px=24, kind='ARROWS'):
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = kind
    e.empty_display_size = L(size_px)
    e.location = (L(xw), Yw(x), Zw(y))
    sub("Attachments").objects.link(e)
    return e


# Names match what the game reads (WeaponModels: Grip pivot, Grip.Muzzle). No mesh may share these names.
empty("Grip", GX, GY)                                          # palm: the model's pivot (world origin)
tip = empty("Muzzle", 84, AXIS_B + 2, kind='SINGLE_ARROW')     # bore exit, for shots and the muzzle VFX
tip.rotation_euler = (math.radians(90), 0, 0)                  # arrow (+Z) points out of the barrel, -Y
empty("SupportGrip", 458, 396)                                 # left hand under the pump
empty("SightLine", 214, 168, kind='PLAIN_AXES')                # front sight dot, for aim-down-sights lines

# ================================================================================================================ report
dg = bpy.context.evaluated_depsgraph_get()
dg.update()
tris = {}
for ob in COLL.all_objects:
    if ob.type != 'MESH':
        continue
    ev = ob.evaluated_get(dg)
    me = ev.to_mesh()
    me.calc_loop_triangles()
    for t in me.loop_triangles:
        mname = ob.material_slots[t.material_index].material.name if ob.material_slots else "?"
        tris[mname] = tris.get(mname, 0) + 1
    ev.to_mesh_clear()
mins = Vector((1e9,) * 3)
maxs = Vector((-1e9,) * 3)
for ob in COLL.all_objects:
    if ob.type == 'MESH':
        for c in ob.bound_box:
            w = ob.matrix_world @ Vector(c)
            mins = Vector(map(min, mins, w))
            maxs = Vector(map(max, maxs, w))
size = maxs - mins
print("objects:", sum(1 for o in COLL.all_objects if o.type == 'MESH'), "| tris by material:", tris,
      "| total", sum(tris.values()))
print("size (m): %.3f x %.3f x %.3f  -> studs %.2f long" % (size.x, size.y, size.z, size.y * STUDS_PER_M))
