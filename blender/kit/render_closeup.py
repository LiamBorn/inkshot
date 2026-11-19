"""Render one close-up of a finished model, aimed at a spot given in reference-picture pixels. Read-only.

    Blender -b --factory-startup --disable-autoexec <model.blend> -P render_closeup.py -- \
        <ModelName> <manifest.json> <out.png> <x> <y> <dx> <dy> <dz> [distance_px] [textured|plain]

<x> <y>            the spot to look at, in the reference side view's pixels (the same numbers the build script uses)
<dx> <dy> <dz>     the direction from that spot toward the camera. +X is the gun's left side, -Y is toward the
                   muzzle, +Z is up: "1 -0.55 0.2" looks at the left side from a little in front and above;
                   "0.8 0.95 0.4" from behind; "0.75 -0.25 -0.75" from underneath
distance_px        how far back the camera sits, in reference pixels (default 250: about half a gun's length)
textured | plain   with the texture (default), or plain grey to judge shapes and chamfers

Use it in a review to look closely at four or five areas, and again after a fix from the same spot and direction
so the two pictures can be put side by side.
"""
import json
import sys

import bpy
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:]
name, manifest_path, out = a[0], a[1], a[2]
x, y = float(a[3]), float(a[4])
d = Vector((float(a[5]), float(a[6]), float(a[7]))).normalized()
dist_px = float(a[8]) if len(a) > 8 else 250.0
look = a[9] if len(a) > 9 else "textured"

ref = json.load(open(manifest_path))["reference_px"]
K = ref["metres_per_px"]
gx, gy = ref["grip_xy"]
scene = bpy.context.scene
target = Vector((0.0, (x - gx) * K, (gy - y) * K))

cam = bpy.data.cameras.new("closeup")
cam.lens = 50
cam.clip_start = 0.002
o = bpy.data.objects.new("closeup", cam)
scene.collection.objects.link(o)
o.location = target + d * dist_px * K
o.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
scene.camera = o

sun = bpy.data.lights.new("closeup_sun", 'SUN')
sun.energy = 2.2
sun.angle = 0.5
so = bpy.data.objects.new("closeup_sun", sun)
scene.collection.objects.link(so)
so.rotation_euler = (-(d + Vector((0.2, 0.0, 0.6))).normalized()).to_track_quat('-Z', 'Y').to_euler()
world = bpy.data.worlds.new("closeup_world")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.5, 0.5, 0.52, 1)
scene.world = world

if look == "plain":
    clay = bpy.data.materials.new("closeup_clay")
    clay.use_nodes = True
    bsdf = next(n for n in clay.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.55, 0.55, 0.57, 1)
    bsdf.inputs["Roughness"].default_value = 0.6
    bpy.context.view_layer.material_override = clay
for ob in scene.objects:
    if ob.type == 'EMPTY' or (ob.type == 'MESH' and ob.name != name):
        ob.hide_render = True

scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1300, 850, 100
scene.render.film_transparent = False
scene.view_settings.view_transform = 'Standard'
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
print("CLOSEUP", out)
