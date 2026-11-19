"""Render preview pictures of a finished model file from four angles (side, front 3/4, rear 3/4, top).

    Blender -b --factory-startup <file.blend> -P render_preview.py -- <ModelName> <out_dir> <tag> [exposure] [samples]

Writes <out_dir>/<tag>_side.png, _front.png, _rear.png, _top.png with a transparent background. The file itself is
not changed or saved. Rendering uses Cycles on the CPU, so it works without a window.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

_args = sys.argv[sys.argv.index("--") + 1:]
name, out_dir, tag = _args[:3]
exposure = float(_args[3]) if len(_args) > 3 else 0.0  # stops; a plain light-grey model reads better about 1 stop down
samples = int(_args[4]) if len(_args) > 4 else 64
os.makedirs(out_dir, exist_ok=True)
scene = bpy.context.scene
ob = bpy.data.objects[name]
ws = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
lo = Vector([min(w[i] for w in ws) for i in range(3)])
hi = Vector([max(w[i] for w in ws) for i in range(3)])
centre = (lo + hi) / 2
length = max(hi - lo)


def camera(cam_name, eye_dir, ortho=None, lens=70, dist=None, roll_up=(0, 0, 1)):
    cam = bpy.data.cameras.new(cam_name)
    if ortho:
        cam.type = 'ORTHO'
        cam.ortho_scale = ortho
    else:
        cam.lens = lens
    cam.clip_start, cam.clip_end = 0.01, 100
    o = bpy.data.objects.new(cam_name, cam)
    scene.collection.objects.link(o)
    d = Vector(eye_dir).normalized()
    o.location = centre + d * (dist or length * 3)
    o.rotation_euler = (-d).to_track_quat('-Z', 'Y' if abs(d.z) < 0.99 else 'X').to_euler()
    return o


cams = {
    "side": camera("PV_side", (1, 0, 0), ortho=length * 1.18),
    "front": camera("PV_front", (1, -1.25, 0.5), lens=70, dist=length * 2.5),
    "rear": camera("PV_rear", (1, 1.15, 0.45), lens=70, dist=length * 2.5),
    "top": camera("PV_top", (0, 0, 1), ortho=length * 1.18),
}
cams["top"].rotation_euler = (0, 0, math.radians(90))  # muzzle to the left, like the side view


def sun(sun_name, energy, direction, angle=25):
    li = bpy.data.lights.new(sun_name, 'SUN')
    li.energy = energy
    li.angle = math.radians(angle)
    o = bpy.data.objects.new(sun_name, li)
    scene.collection.objects.link(o)
    o.rotation_euler = Vector(direction).normalized().to_track_quat('-Z', 'Y').to_euler()
    return o


sun("PV_key", 2.6, (-0.55, 0.45, -0.75))    # from the camera side, above and a little in front
sun("PV_fill", 0.9, (-0.6, -0.7, -0.2))
sun("PV_top", 0.8, (0.1, 0.0, -1.0), angle=40)
world = bpy.data.worlds.new("PV_world")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.43, 0.45, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
scene.world = world

scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = samples
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1400, 900, 100
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.view_settings.view_transform = 'Standard'
scene.view_settings.look = 'None'
scene.view_settings.exposure = exposure
for o in scene.objects:  # attachment markers are helpers, not part of the picture
    if o.type == 'EMPTY':
        o.hide_render = True

for view, cam in cams.items():
    scene.camera = cam
    scene.render.filepath = os.path.join(out_dir, f"{tag}_{view}.png")
    bpy.ops.render.render(write_still=True)
    print("PREVIEW", scene.render.filepath)
