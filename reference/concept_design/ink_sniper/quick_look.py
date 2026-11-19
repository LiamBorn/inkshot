"""Quick look at a build's SOURCE parts (seconds, low quality): side, top, front and a three-quarter view.

    Blender -b --factory-startup -P quick_look.py -- <build_script.py> <out_dir> [tag]
"""
import math, os, runpy, sys
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
build, out_dir = args[:2]
tag = args[2] if len(args) > 2 else "look"
ns = runpy.run_path(build)
k = ns["k"]
os.makedirs(out_dir, exist_ok=True)
scene = bpy.context.scene
obs = [o for g in ("Shell", "Detail") for o in k.sub(g).objects if o.type == 'MESH']
ws = [o.matrix_world @ Vector(c) for o in obs for c in o.bound_box]
lo = Vector([min(w[i] for w in ws) for i in range(3)]); hi = Vector([max(w[i] for w in ws) for i in range(3)])
centre = (lo + hi) / 2; length = max(hi - lo)

def cam(name, d, ortho=None, lens=70, dist=None):
    c = bpy.data.cameras.new(name)
    if ortho: c.type = 'ORTHO'; c.ortho_scale = ortho
    else: c.lens = lens
    c.clip_start, c.clip_end = 0.01, 100
    o = bpy.data.objects.new(name, c); scene.collection.objects.link(o)
    d = Vector(d).normalized(); o.location = centre + d * (dist or length * 3)
    o.rotation_euler = (-d).to_track_quat('-Z', 'Y' if abs(d.z) < 0.99 else 'X').to_euler()
    return o

cams = {"side": cam("c_side", (1, 0, 0), ortho=length * 1.1), "top": cam("c_top", (0, 0, 1), ortho=length * 1.1),
        "front": cam("c_front", (0, -1, 0), ortho=length * 0.5), "hero": cam("c_hero", (1, -1.15, 0.45), lens=70, dist=length * 2.4),
        "rear": cam("c_rear", (1, 1.2, 0.4), lens=70, dist=length * 2.4)}
cams["top"].rotation_euler = (0, 0, math.radians(90))
for nm, en, d in (("key", 3.0, (-0.55, 0.45, -0.75)), ("fill", 1.2, (-0.6, -0.7, -0.2)), ("top", 0.9, (0.1, 0, -1))):
    li = bpy.data.lights.new(nm, 'SUN'); li.energy = en; li.angle = math.radians(25)
    o = bpy.data.objects.new(nm, li); scene.collection.objects.link(o)
    o.rotation_euler = Vector(d).normalized().to_track_quat('-Z', 'Y').to_euler()
w = bpy.data.worlds.new("w"); w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.5, 0.5, 0.52, 1)
w.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
scene.world = w
scene.render.engine = 'CYCLES'; scene.cycles.device = 'CPU'; scene.cycles.samples = 12; scene.cycles.use_denoising = True
scene.render.film_transparent = False
scene.render.resolution_x, scene.render.resolution_y = 1400, 800
scene.view_settings.view_transform = 'Standard'
for o in scene.objects:
    if o.type == 'EMPTY': o.hide_render = True
for v, c in cams.items():
    if v == "front": scene.render.resolution_x, scene.render.resolution_y = 800, 800
    else: scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    scene.camera = c; scene.render.filepath = os.path.join(out_dir, f"{tag}_{v}.png")
    bpy.ops.render.render(write_still=True); print("LOOK", scene.render.filepath)
