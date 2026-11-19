# Blender helpers for the tester-build MODEL mock-ups: a clean studio stage, toon-ish glossy materials, and a turntable
# render to numbered JPEGs (then tools/mp4 -> MP4). Run headless:
#   /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P <your_model_script.py> -- <outdir> [frames] [res%]
# In your script:
#   import sys, os; sys.path.insert(0, "<tester_build>/tools"); import turntable as T
#   T.stage(); m = T.mat("Ink", (1, 0.62, 0.11)); obj = T.box(...); T.render_turntable(outdir, frames=120)
# Units: 1 Blender metre = 1 Roblox stud here (so a 4-stud box is 4 units). Keep models under ~10k tris (Roblox mesh limits).
import math, os, sys
import bpy
from mathutils import Vector

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def stage(bg=(0.06, 0.07, 0.13), floor=True, floor_color=(0.13, 0.14, 0.22), engine="BLENDER_EEVEE_NEXT", res=(1920, 1080)):
    reset()
    sc = bpy.context.scene
    try: sc.render.engine = engine
    except Exception: sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.image_settings.file_format = "JPEG"; sc.render.image_settings.quality = 92
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
    bgn = w.node_tree.nodes["Background"]; bgn.inputs[0].default_value = (*bg, 1); bgn.inputs[1].default_value = 0.6
    try:
        sc.eevee.taa_render_samples = 32
        sc.eevee.use_shadows = True
    except Exception: pass
    # key / fill / rim
    def light(name, kind, loc, energy, color=(1, 1, 1), size=4):
        d = bpy.data.lights.new(name, kind); d.energy = energy; d.color = color
        if kind == "AREA": d.size = size
        o = bpy.data.objects.new(name, d); sc.collection.objects.link(o); o.location = loc
        o.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); return o
    light("Key", "AREA", (6, -7, 9), 1400, (1, 0.97, 0.92), 6)
    light("Fill", "AREA", (-8, -4, 5), 500, (0.75, 0.82, 1), 6)
    light("Rim", "AREA", (0, 9, 7), 900, (1, 1, 1), 5)
    if floor:
        bpy.ops.mesh.primitive_circle_add(vertices=96, radius=9, fill_type="NGON", location=(0, 0, 0))
        f = bpy.context.object; f.name = "Floor"; f.data.materials.append(mat("Floor", floor_color, rough=0.85))
    cam_d = bpy.data.cameras.new("Cam"); cam_d.lens = 50
    cam = bpy.data.objects.new("Cam", cam_d); sc.collection.objects.link(cam); sc.camera = cam
    return sc

def mat(name, color, rough=0.35, metal=0.0, emit=0.0, alpha=1.0, coat=0.3):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    for key in ("Coat Weight", "Clearcoat"):
        if key in b.inputs: b.inputs[key].default_value = coat; break
    if emit:
        for key in ("Emission Color", "Emission"):
            if key in b.inputs: b.inputs[key].default_value = (*color, 1); break
        if "Emission Strength" in b.inputs: b.inputs["Emission Strength"].default_value = emit
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        try: m.surface_render_method = "BLENDED"
        except Exception: m.blend_method = "BLEND"
    return m

def _finish(o, m, bevel=0.0, smooth=True, name=None):
    if name: o.name = name
    if m: o.data.materials.append(m)
    if bevel:
        mod = o.modifiers.new("Bevel", "BEVEL"); mod.width = bevel; mod.segments = 3
    if smooth:
        try: bpy.ops.object.shade_smooth()
        except Exception: pass
    return o

def box(size=(1, 1, 1), loc=(0, 0, 0), m=None, bevel=0.06, name=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot); o = bpy.context.object; o.scale = size
    bpy.ops.object.transform_apply(scale=True); return _finish(o, m, bevel, False, name)

def cyl(r=0.5, h=1, loc=(0, 0, 0), m=None, verts=48, bevel=0.04, name=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot); o = bpy.context.object
    return _finish(o, m, bevel, True, name)

def sphere(r=0.5, loc=(0, 0, 0), m=None, scale=(1, 1, 1), name=None, segs=48):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=segs // 2, radius=r, location=loc); o = bpy.context.object; o.scale = scale
    return _finish(o, m, 0, True, name)

def torus(R=1, r=0.2, loc=(0, 0, 0), m=None, name=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=64, minor_segments=16); o = bpy.context.object
    return _finish(o, m, 0, True, name)

def cone(r1=0.5, r2=0, h=1, loc=(0, 0, 0), m=None, name=None, rot=(0, 0, 0), verts=48):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=loc, rotation=rot); o = bpy.context.object
    return _finish(o, m, 0, True, name)

def text3d(s, loc=(0, 0, 0), size=0.5, m=None, extrude=0.05, rot=(math.radians(90), 0, 0), name=None):
    bpy.ops.object.text_add(location=loc, rotation=rot); o = bpy.context.object; o.data.body = s; o.data.size = size; o.data.extrude = extrude
    o.data.align_x = "CENTER"; o.data.align_y = "CENTER"
    if m: o.data.materials.append(m)
    if name: o.name = name
    return o

def group(name, objs):
    e = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(e)
    for o in objs: o.parent = e
    return e

def frame_camera(target=(0, 0, 1), dist=9, height=3.5, lens=50):
    cam = bpy.context.scene.camera; cam.data.lens = lens
    cam.location = (0, -dist, height)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    return cam

def render_turntable(outdir, root=None, frames=120, start_frame=0, turns=1.0, target=(0, 0, 1), dist=9, height=3.5, lens=50, res_pct=100, wobble=0.0):
    """Spins `root` (an object/empty; default: orbits the camera) a full turn over `frames` and writes f00000.jpg..."""
    sc = bpy.context.scene; sc.render.resolution_percentage = res_pct
    os.makedirs(outdir, exist_ok=True)
    cam = frame_camera(target, dist, height, lens)
    for i in range(frames):
        a = 2 * math.pi * turns * i / frames
        if root is not None:
            root.rotation_euler = (0, 0, a)
        else:
            cam.location = (math.sin(a) * dist, -math.cos(a) * dist, height + wobble * math.sin(a * 2))
            cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(outdir, f"f{start_frame + i:05d}.jpg")
        bpy.ops.render.render(write_still=True)
    return start_frame + frames

def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return a
