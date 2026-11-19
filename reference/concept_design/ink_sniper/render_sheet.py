"""Render the pictures for the Ink Sniper concept sheet from the finished model file.

    Blender -b --factory-startup --disable-autoexec ink_sniper.blend -P render_sheet.py -- <out_dir> [samples]

Writes, with transparent backgrounds:
  hero.png                                    three-quarter view from the front left
  left.png right.png top.png bottom.png       TRUE flat views (no perspective), all at the same scale
  front.png back.png                          TRUE flat views at that same scale
  d_muzzle.png d_scope.png d_jug.png d_stock.png   close-ups
The file is not changed or saved. Cycles on the CPU, so no window is needed.
"""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

_a = sys.argv[sys.argv.index("--") + 1:]
out_dir = _a[0]
samples = int(_a[1]) if len(_a) > 1 else 64
only = set(_a[2].split(",")) if len(_a) > 2 else None
os.makedirs(out_dir, exist_ok=True)
NAME = "InkSniper"
HERE = os.path.dirname(os.path.abspath(__file__))
man = json.load(open(os.path.join(HERE, "export", "manifest.json")))["reference_px"]
K, (GX, GY) = man["metres_per_px"], man["grip_xy"]
PX_PER_M = 1500.0                      # every flat view is rendered at this scale

scene = bpy.context.scene
ob = bpy.data.objects[NAME]
ws = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
lo = Vector([min(w[i] for w in ws) for i in range(3)])
hi = Vector([max(w[i] for w in ws) for i in range(3)])
centre = (lo + hi) / 2
length = max(hi - lo)


def P(x, y, across=0.0):
    """A point given in the build script's side-view pixels."""
    return Vector((across * K, (x - GX) * K, (GY - y) * K))


def cam(name, right, up, pos, ortho_px=None, lens=None):
    c = bpy.data.cameras.new(name)
    c.clip_start, c.clip_end = 0.005, 50
    if ortho_px:
        c.type = 'ORTHO'
        c.ortho_scale = max(ortho_px) / PX_PER_M
    else:
        c.lens = lens
    o = bpy.data.objects.new(name, c)
    scene.collection.objects.link(o)
    r, u = Vector(right).normalized(), Vector(up).normalized()
    b = r.cross(u)                                   # the camera looks along -b
    m = Matrix((r, u, b)).transposed().to_4x4()
    m.translation = Vector(pos)
    o.matrix_world = m
    return o


def look(name, eye_dir, target, dist, lens):
    d = Vector(eye_dir).normalized()
    fwd = -d
    r = fwd.cross(Vector((0, 0, 1))).normalized()
    u = r.cross(fwd).normalized()
    return cam(name, r, u, Vector(target) + d * dist, lens=lens)


SIDE, TOP, END = (1600, 640), (1600, 320), (480, 640)
shots = {
    "left": (cam("C_left", (0, 1, 0), (0, 0, 1), centre + Vector((3, 0, 0)), SIDE), SIDE),
    "right": (cam("C_right", (0, -1, 0), (0, 0, 1), centre + Vector((-3, 0, 0)), SIDE), SIDE),
    "top": (cam("C_top", (0, 1, 0), (-1, 0, 0), centre + Vector((0, 0, 3)), TOP), TOP),
    "bottom": (cam("C_bottom", (0, 1, 0), (1, 0, 0), centre + Vector((0, 0, -3)), TOP), TOP),
    "front": (cam("C_front", (1, 0, 0), (0, 0, 1), centre + Vector((0, -3, 0)), END), END),
    "back": (cam("C_back", (-1, 0, 0), (0, 0, 1), centre + Vector((0, 3, 0)), END), END),
    "hero": (look("C_hero", (1.0, -1.05, 0.42), centre + Vector((0, -0.03, -0.01)), length * 1.75, 50), (1800, 1200)),
    "d_muzzle": (look("C_dm", (0.9, -1.0, 0.25), P(60, 322), 0.62, 85), (800, 600)),
    "d_scope": (look("C_ds", (1.0, -0.8, 0.45), P(590, 205), 0.95, 85), (800, 600)),
    "d_jug": (look("C_dj", (1.0, -0.55, 0.05), P(640, 400), 0.72, 85), (800, 600)),
    "d_stock": (look("C_dk", (1.0, 0.85, 0.3), P(880, 320), 0.85, 85), (800, 600)),
}


def sun(name, energy, direction, angle=25):
    li = bpy.data.lights.new(name, 'SUN')
    li.energy = energy
    li.angle = math.radians(angle)
    o = bpy.data.objects.new(name, li)
    scene.collection.objects.link(o)
    o.rotation_euler = Vector(direction).normalized().to_track_quat('-Z', 'Y').to_euler()
    return o


# Lights for a picture taken from the gun's LEFT; mirrored for the right-side and back views so both sides read alike.
rig = {"L": [sun("S_keyL", 2.7, (-0.55, 0.45, -0.75)), sun("S_fillL", 1.0, (-0.6, -0.7, -0.2))],
       "R": [sun("S_keyR", 2.7, (0.55, -0.45, -0.75)), sun("S_fillR", 1.0, (0.6, 0.7, -0.2))],
       "U": [sun("S_keyU", 2.4, (0.2, 0.3, 1.0)), sun("S_fillU", 1.0, (-0.5, -0.4, 0.4))]}
sun("S_top", 0.8, (0.1, 0.0, -1.0), angle=40)
side_of = {"right": "R", "back": "R", "bottom": "U"}

world = bpy.data.worlds.new("W")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.5, 0.5, 0.52, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.95
scene.world = world
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = samples
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.view_settings.view_transform = 'Standard'
scene.view_settings.look = 'None'
for o in scene.objects:
    if o.type == 'EMPTY':
        o.hide_render = True

for view, (c, (w, h)) in shots.items():
    if only and view not in only:
        continue
    use = side_of.get(view, "L")
    for key, lights in rig.items():
        for li in lights:
            li.hide_render = key != use
    scene.camera = c
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.filepath = os.path.join(out_dir, f"{view}.png")
    bpy.ops.render.render(write_still=True)
    print("SHEET", scene.render.filepath)
