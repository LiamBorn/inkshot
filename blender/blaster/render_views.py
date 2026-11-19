"""Render the blaster the way the reference sheet shows it, so the two can be laid over each other.

    python3 send_to_blender.py render_views.py [views=side,top,front,hero] [samples=32]

SIDE / TOP / FRONT use orthographic cameras with the reference's own pixel mapping (1672 x 941, the same K metres
per pixel as build_blaster.py), so reference/blaster_model/gun_ref.png and renders/<view>.png line up pixel for pixel
(the reference draws FRONT about 1.1x larger, and so does the front camera). Renders have a transparent background;
compare_views.py puts them on the reference grey. HERO is a 3/4 perspective shot.
Cameras and lights live in the "Blaster_Render" collection, so they are never exported with the gun.
"""
import math
import os

import bpy
from mathutils import Euler, Vector

K = 3.0 / 3.5 / (1281 - 88)
GX, GY = 1020, 385
W, H = 1672, 941
AXIS_B = 270
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
                   "reference", "blaster_model", "renders")
os.makedirs(OUT, exist_ok=True)

scene = bpy.data.scenes["Blaster"]
views = [v for v in ARGS.get("views", "side,top,front,hero").split(",") if v]  # noqa: F821 (ARGS from the sender)
samples = int(ARGS.get("samples", 32))  # noqa: F821

coll = bpy.data.collections.get("Blaster_Render")
if coll is None:
    coll = bpy.data.collections.new("Blaster_Render")
    scene.collection.children.link(coll)


def obj(name, data):
    ob = bpy.data.objects.get(name)
    if ob is None:
        ob = bpy.data.objects.new(name, data)
        coll.objects.link(ob)
    return ob


def camera(name, ortho_scale=None, lens=50):
    cam = bpy.data.cameras.get(name) or bpy.data.cameras.new(name)
    if ortho_scale:
        cam.type = 'ORTHO'
        cam.ortho_scale = ortho_scale
    else:
        cam.type = 'PERSP'
        cam.lens = lens
    cam.clip_start, cam.clip_end = 0.01, 20
    cam.sensor_fit = 'HORIZONTAL'
    return obj(name, cam)


def sun(name, strength, rot_deg, angle_deg=12):
    li = bpy.data.lights.get(name) or bpy.data.lights.new(name, 'SUN')
    li.energy = strength
    li.angle = math.radians(angle_deg)
    ob = obj(name, li)
    ob.rotation_euler = Euler([math.radians(a) for a in rot_deg])
    return ob


# Pixel (u, v) of the reference image <-> world. Side: right = +Y, up = +Z. Top: right = +Y, up = -X.
# Front: right = +X, up = +Z, drawn 1.1x larger, muzzle centre at (1485, 400).
cams = {}
c = camera("Cam_Side", W * K)
c.location = (2.0, (W / 2 - GX) * K, (GY - H / 2) * K)
c.rotation_euler = (math.radians(90), 0, math.radians(90))
cams["side"] = c
c = camera("Cam_Top", W * K)
c.location = (-(692 - H / 2) * K, (W / 2 - GX) * K, 2.0)
c.rotation_euler = (0, 0, math.radians(90))
cams["top"] = c
kf = K / 1.1
c = camera("Cam_Front", W * kf)
c.location = ((W / 2 - 1485) * kf, -2.0, (GY - AXIS_B) * K - (H / 2 - 400) * kf)
c.rotation_euler = (math.radians(90), 0, 0)
cams["front"] = c
c = camera("Cam_Hero", lens=60)
target = Vector((0.0, -0.33, 0.06))
c.location = Vector((1.15, -1.25, 0.55))
c.rotation_euler = (target - c.location).to_track_quat('-Z', 'Y').to_euler()
cams["hero"] = c

# Lights: soft key from straight above, one fill along each camera (only that view's fill renders), a cool rim.
key = sun("Key", 1.2, (0, 0, 0), angle_deg=20)
fills = {
    "side": sun("Fill_Side", 1.0, (0, 55, 0)),         # from +X and 35 deg above: lights the side the camera sees
    "top": sun("Fill_Top", 0.3, (0, 0, 0)),
    "front": sun("Fill_Front", 1.0, (55, 0, 0)),       # from -Y and above: lights the muzzle end
    "hero": sun("Fill_Hero", 0.7, (62, 0, 132)),
}
rim = sun("Rim_Hero", 0.6, (-55, 0, 25), angle_deg=5)

# Soft studio dome: bright above, dimmer at the horizon, a little bounce from below (the camera never sees it,
# the film is transparent).
world = bpy.data.worlds.get("Blaster_World") or bpy.data.worlds.new("Blaster_World")
world.use_nodes = True
nt = world.node_tree
for n in list(nt.nodes):
    if n.type not in ('BACKGROUND', 'OUTPUT_WORLD'):
        nt.nodes.remove(n)
bg = nt.nodes.get("Background")
tc = nt.nodes.new("ShaderNodeTexCoord")
sep = nt.nodes.new("ShaderNodeSeparateXYZ")
ramp = nt.nodes.new("ShaderNodeValToRGB")
nt.links.new(tc.outputs["Generated"], sep.inputs[0])
mr = nt.nodes.new("ShaderNodeMapRange")
mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -1.0, 1.0
nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
nt.links.new(mr.outputs["Result"], ramp.inputs["Fac"])
els = ramp.color_ramp.elements
els[0].position, els[0].color = 0.0, (0.16, 0.16, 0.17, 1)
els[1].position, els[1].color = 1.0, (0.55, 0.55, 0.56, 1)
mid = els.new(0.5)
mid.color = (0.30, 0.30, 0.31, 1)
nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 1.0
scene.world = world

r = scene.render
for engine in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
    try:
        r.engine = engine
        break
    except TypeError:
        continue
scene.eevee.taa_render_samples = samples
try:
    scene.eevee.use_shadows = True
    scene.eevee.use_raytracing = True
except AttributeError:
    pass
r.resolution_x, r.resolution_y, r.resolution_percentage = W, H, 100
r.film_transparent = True
r.image_settings.file_format = 'PNG'
r.image_settings.color_mode = 'RGBA'
scene.view_settings.view_transform = 'Standard'
scene.view_settings.look = 'None'
scene.view_settings.exposure = 0.0
scene.view_settings.gamma = 1.0

done = []
for v in views:
    for name, f in fills.items():
        f.hide_render = name != v
    rim.hide_render = v != "hero"
    scene.camera = cams[v]
    if v == "hero":
        r.resolution_x, r.resolution_y = 1600, 1000
    else:
        r.resolution_x, r.resolution_y = W, H
    r.filepath = os.path.join(OUT, f"{v}.png")
    bpy.ops.render.render(write_still=True, scene=scene.name)
    done.append(r.filepath)
for f in fills.values():
    f.hide_render = False
rim.hide_render = False
scene.camera = cams["side"]
print("rendered:", done)
