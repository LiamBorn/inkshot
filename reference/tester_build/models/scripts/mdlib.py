# mdlib.py: low-poly helpers for the MODEL mock-ups (tester build plan MD1-MD7).
# Wraps tools/turntable.py (stage + materials) with my own primitives so the triangle count stays small and known,
# a per-frame turntable loop (for waving banners, pulsing glows), stats (size in studs, triangles) and FBX/OBJ export.
# 1 Blender unit = 1 Roblox stud. Front of every model faces -Y (towards the camera at frame 0).
import math, os, sys, json
import bpy, bmesh
from mathutils import Vector

TB = "/Users/liamsantos/Roblox Splatoon/reference/tester_build"
sys.path.insert(0, os.path.join(TB, "tools"))
import turntable as T  # noqa: E402

# colours are given in sRGB (the game's hex), converted to linear for Blender
ORANGE = (1.0, 0.62, 0.11)     # #ff9f1c  ally ink
BLUE = (0.18, 0.39, 1.0)       # #2f63ff  enemy ink
WHITE = (0.95, 0.95, 0.97)
LIGHT = (0.82, 0.84, 0.89)
GREY = (0.52, 0.55, 0.63)
DARK = (0.19, 0.2, 0.27)
NAVY = (0.08, 0.09, 0.16)
CYAN = (0.25, 0.9, 1.0)
BLACK = (0.03, 0.03, 0.05)


def lin(c):
    f = lambda x: x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    return tuple(f(x) for x in c)


_mats = {}
def mat(name, srgb, rough=0.38, metal=0.0, emit=0.0, alpha=1.0, coat=0.35, emit_color=None):
    if name in _mats: return _mats[name]
    m = T.mat(name, lin(srgb), rough=rough, metal=metal, emit=emit, alpha=alpha, coat=coat)
    if emit and emit_color:   # a deeper emission colour keeps orange glows orange instead of clipping to yellow
        m.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (*lin(emit_color), 1)
    if alpha < 1:
        try: m.use_transparency_overlap = False
        except Exception: pass
    _mats[name] = m; return m


PARTS = []          # every mesh part of the current model (exported + counted)
def reset_parts():
    PARTS.clear(); _mats.clear()


def _select_only(o):
    for x in bpy.context.selected_objects: x.select_set(False)
    o.select_set(True); bpy.context.view_layer.objects.active = o


def _finish(o, m, bevel=0.0, seg=2, smooth=True, angle=35, name=None):
    if name: o.name = name; o.data.name = name
    if m: o.data.materials.append(m)
    _select_only(o)
    if bevel:
        b = o.modifiers.new("Bevel", "BEVEL"); b.width = bevel; b.segments = seg; b.limit_method = "ANGLE"
        b.angle_limit = math.radians(40); b.harden_normals = False
    me = o.data   # smooth shading + sharp edges by angle written on the mesh (no Smooth-by-Angle node asset needed)
    me.polygons.foreach_set("use_smooth", [bool(smooth)] * len(me.polygons))
    if smooth:
        try: me.set_sharp_from_angle(angle=math.radians(angle))
        except Exception: pass
    me.update()
    PARTS.append(o); return o


def _from_bm(bm, name, loc=(0, 0, 0), rot=(0, 0, 0)):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.location = loc; o.rotation_euler = rot; return o


def lathe(profile, verts=32, loc=(0, 0, 0), m=None, closed=False, name="Lathe", bevel=0.0, smooth=True, angle=35, rot=(0, 0, 0), wobble=None):
    """Solid of revolution around local Z. profile = [(r, z), ...]; r == 0 makes a pole. wobble(theta, r, z) -> r scale."""
    bm = bmesh.new(); rings = []
    for (r, z) in profile:
        if r <= 1e-6:
            v = bm.verts.new((0, 0, z)); rings.append([v] * verts)
        else:
            ring = []
            for i in range(verts):
                a = 2 * math.pi * i / verts; rr = r * (wobble(a, r, z) if wobble else 1)
                ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
            rings.append(ring)
    n = len(profile); segs = n if closed else n - 1
    for k in range(segs):
        A, B = rings[k], rings[(k + 1) % n]
        for i in range(verts):
            j = (i + 1) % verts; q = []
            for v in (A[i], A[j], B[j], B[i]):
                if v not in q: q.append(v)
            if len(q) >= 3: bm.faces.new(q)
    return _finish(_from_bm(bm, name, loc, rot), m, bevel, 2, smooth, angle, name)


def disc(r, h, loc=(0, 0, 0), m=None, verts=32, name="Disc", bevel=0.0, rot=(0, 0, 0)):
    """Flat cylinder centred on loc (axis Z unless rot)."""
    return lathe([(0, -h / 2), (r, -h / 2), (r, h / 2), (0, h / 2)], verts, loc, m, False, name, bevel, True, 30, rot)


def ring(R, rin, h, loc=(0, 0, 0), m=None, verts=48, name="Ring", bevel=0.0, rot=(0, 0, 0)):
    return lathe([(rin, -h / 2), (R, -h / 2), (R, h / 2), (rin, h / 2)], verts, loc, m, True, name, bevel, True, 30, rot)


def sphere(r, loc=(0, 0, 0), m=None, scale=(1, 1, 1), segs=24, rings_=12, name="Sphere"):
    prof = [(r * math.sin(math.pi * k / rings_), -r * math.cos(math.pi * k / rings_)) for k in range(rings_ + 1)]
    prof[0] = (0, -r); prof[-1] = (0, r)
    o = lathe(prof, segs, loc, m, False, name, 0, True, 80)
    o.scale = scale; return o


def box(size, loc=(0, 0, 0), m=None, bevel=0.06, seg=2, name="Box", rot=(0, 0, 0)):
    sx, sy, sz = (s / 2 for s in size); bm = bmesh.new()
    vs = [bm.verts.new((x, y, z)) for x in (-sx, sx) for y in (-sy, sy) for z in (-sz, sz)]
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([vs[i] for i in f])
    return _finish(_from_bm(bm, name, loc, rot), m, bevel, seg, bool(bevel), 30, name)


def prism(pts, h, loc=(0, 0, 0), m=None, rot=(0, 0, 0), name="Prism", bevel=0.0):
    """2D polygon (x, y) extruded h along local Z, centred."""
    bm = bmesh.new()
    top = [bm.verts.new((x, y, h / 2)) for x, y in pts]; bot = [bm.verts.new((x, y, -h / 2)) for x, y in pts]
    bm.faces.new(top); bm.faces.new(list(reversed(bot)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n; bm.faces.new((bot[i], bot[j], top[j], top[i]))
    return _finish(_from_bm(bm, name, loc, rot), m, bevel, 1, bool(bevel), 30, name)


def fin(pts_xz, thick, angle, m=None, name="Fin", bevel=0.0):
    """A flat fin in the radial XZ plane (x = radius), rotated angle around Z."""
    o = prism([(x, z) for x, z in pts_xz], thick, (0, 0, 0), m, (math.pi / 2, 0, 0), name, bevel)
    o.rotation_euler = (math.pi / 2, 0, angle); return o


def torus(R, r, loc=(0, 0, 0), m=None, rot=(0, 0, 0), major=32, minor=10, name="Torus"):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=major, minor_segments=minor)
    o = bpy.context.object
    return _finish(o, m, 0, 2, True, 80, name)


def grid(nx, ny, name="Grid"):
    """A flat nx*ny vertex grid in XZ (y = 0), x in [0,1], z in [0,1]; returns (object, verts in row-major)."""
    bm = bmesh.new(); vs = [[bm.verts.new((i / (nx - 1), 0, j / (ny - 1))) for i in range(nx)] for j in range(ny)]
    for j in range(ny - 1):
        for i in range(nx - 1): bm.faces.new((vs[j][i], vs[j][i + 1], vs[j + 1][i + 1], vs[j + 1][i]))
    return _from_bm(bm, name)


# ---------- stats + export ----------
def tris(objs=None):
    dg = bpy.context.evaluated_depsgraph_get(); n = 0
    for o in (objs or PARTS):
        e = o.evaluated_get(dg); me = e.to_mesh(); me.calc_loop_triangles(); n += len(me.loop_triangles); e.to_mesh_clear()
    return n


def bounds(objs=None):
    dg = bpy.context.evaluated_depsgraph_get(); lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in (objs or PARTS):
        e = o.evaluated_get(dg); me = e.to_mesh(); mw = e.matrix_world
        for v in me.vertices:
            p = mw @ v.co; lo = Vector(map(min, lo, p)); hi = Vector(map(max, hi, p))
        e.to_mesh_clear()
    return lo, hi


def export(name, extra=None):
    out = os.path.join(TB, "models", "export"); os.makedirs(out, exist_ok=True)
    bpy.context.view_layer.update()
    for x in bpy.context.selected_objects: x.select_set(False)
    for o in PARTS: o.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(out, name + ".fbx"), use_selection=True, object_types={"MESH"},
                             use_mesh_modifiers=True, global_scale=1.0, apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS",
                             axis_forward="-Z", axis_up="Y", mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False)
    bpy.ops.wm.obj_export(filepath=os.path.join(out, name + ".obj"), export_selected_objects=True, apply_modifiers=True,
                          forward_axis="NEGATIVE_Z", up_axis="Y", global_scale=1.0, export_materials=True)
    lo, hi = bounds(); sz = hi - lo
    st = {"name": name, "size_studs": [round(sz.x, 1), round(sz.y, 1), round(sz.z, 1)], "tris": tris(), "parts": len(PARTS),
          "materials": sorted({s.material.name for o in PARTS for s in o.material_slots if s.material}),
          "export": "FBX + OBJ, scale 1 (1 Blender unit = 1 stud), Y up, -Z forward, modifiers applied, one material per part"}
    if extra: st.update(extra)
    with open(os.path.join(out, name + ".json"), "w") as f: json.dump(st, f, indent=1)
    print("STATS", json.dumps(st))
    return st


# ---------- stage + render ----------
def setup(samples=16, res_pct=67):
    sc = T.stage(bg=lin((0.11, 0.12, 0.2)), floor=False, res=(1920, 1080))
    sc.render.resolution_percentage = res_pct
    for o in sc.objects:          # round, softer lights: no hard square reflections on glossy flat parts
        if o.type == "LIGHT" and o.data.type == "AREA":
            o.data.shape = "DISK"; o.data.size = 7
    try: sc.eevee.taa_render_samples = samples
    except Exception: pass
    # floor: a round studio plate a little lighter than the backdrop
    bpy.ops.mesh.primitive_circle_add(vertices=96, radius=11, fill_type="NGON", location=(0, 0, -0.002))
    f = bpy.context.object; f.name = "Floor"; f.data.materials.append(T.mat("FloorM", lin((0.2, 0.21, 0.3)), rough=0.8, coat=0))
    # gentle bloom on emissive parts only (threshold 1)
    sc.use_nodes = True; nt = sc.node_tree
    rl = nt.nodes.get("Render Layers"); comp = nt.nodes.get("Composite")
    gl = nt.nodes.new("CompositorNodeGlare"); gl.glare_type = "BLOOM"
    for k, v in (("Threshold", 1.0), ("Strength", 0.55), ("Size", 0.55)):
        try: gl.inputs[k].default_value = v
        except Exception: pass
    nt.links.new(rl.outputs["Image"], gl.inputs["Image"]); nt.links.new(gl.outputs["Image"], comp.inputs["Image"])
    return sc


def root(name="Root"):
    e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e); return e


def parent_all(rt, objs=None):
    for o in (objs or PARTS):
        if o.parent is None: o.parent = rt


def turntable(outdir, rt, frames=45, target=(0, 0, 1), dist=10, height=4, lens=50, shift_x=-0.09, shift_y=-0.035, per_frame=None, only=None):
    """Spins rt one full turn over `frames` (camera fixed); per_frame(i, u) animates extras. only = frame indices to render."""
    sc = bpy.context.scene; os.makedirs(outdir, exist_ok=True)
    cam = T.frame_camera(target, dist, height, lens); cam.data.shift_x = shift_x; cam.data.shift_y = shift_y
    for i in range(frames):
        if only is not None and i not in only: continue
        u = i / frames
        rt.rotation_euler = (0, 0, 2 * math.pi * u)
        if per_frame: per_frame(i, u)
        bpy.context.view_layer.update()
        sc.render.filepath = os.path.join(outdir, f"f{i:05d}.jpg")
        bpy.ops.render.render(write_still=True)
