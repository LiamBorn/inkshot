"""Save the .blend and export the blaster for Roblox Studio (run after build_blaster.py).

    python3 send_to_blender.py export_blaster.py

Writes into blender/blaster/:
- blaster.blend                the whole scene (build, render cameras and lights)
- export/Blaster.fbx           one mesh per colour: Blaster_Dark, Blaster_Grey, Blaster_Glow, Blaster_Shadow.
                               Bevels and weighted normals baked in, triangulated, scaled to studs, barrel along -Z,
                               pivot on the palm. Import with File > Import 3D, default settings (Scale Unit = Studs).
- export/manifest.json         studs per metre, triangle counts, colours and the attachment points in Roblox space
                               (relative to the palm), for the Grip part's Muzzle / SupportGrip / SightLine.
Same FBX settings as the Tidewater pipeline (blender/tidewater_export.py).
"""
import json
import math
import os

import bpy
from mathutils import Matrix

STUDS_PER_M = 3.5
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "export")
os.makedirs(OUT, exist_ok=True)

scene = bpy.data.scenes["Blaster"]
src = bpy.data.collections["Blaster"]
dg = bpy.context.evaluated_depsgraph_get()
dg.update()

exp = bpy.data.collections.get("Blaster_Export")
if exp is not None:
    for ob in list(exp.objects):
        me = ob.data
        bpy.data.objects.remove(ob, do_unlink=True)
        if me is not None and me.users == 0:
            bpy.data.meshes.remove(me)
else:
    exp = bpy.data.collections.new("Blaster_Export")
    scene.collection.children.link(exp)

# Studs, then 180 deg about Z: the muzzle goes to +Y, which FBX (forward -Z) turns into Roblox -Z.
to_roblox = Matrix.Rotation(math.pi, 4, 'Z') @ Matrix.Scale(STUDS_PER_M, 4)

groups = {}
for ob in list(src.all_objects):  # a plain list: adding/removing data while walking all_objects crashes Blender
    if ob.type != 'MESH':
        continue
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    me.transform(to_roblox @ ob.matrix_world)
    names = [m.name for m in me.materials]
    if len(set(names)) == 1:
        groups.setdefault(names[0], []).append(me)
        continue
    # Multi-material part (the muzzle and its bore): split it per material, keeping its normals.
    import bmesh
    for idx, mname in enumerate(names):
        part = me.copy()
        bm = bmesh.new()
        bm.from_mesh(part)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != idx], context='FACES')
        for f in bm.faces:
            f.material_index = 0
        bm.to_mesh(part)
        bm.free()
        part.materials.clear()
        part.materials.append(bpy.data.materials[mname])
        groups.setdefault(mname, []).append(part)
    bpy.data.meshes.remove(me)

made = []
for mname, meshes in sorted(groups.items()):
    obs = []
    for i, me in enumerate(meshes):
        o = bpy.data.objects.new(f"{mname}_{i}", me)
        exp.objects.link(o)
        obs.append(o)
    with bpy.context.temp_override(active_object=obs[0], object=obs[0], selected_objects=obs,
                                   selected_editable_objects=obs):
        if len(obs) > 1:
            bpy.ops.object.join()
    joined = obs[0]
    joined.name = mname
    joined.data.name = mname
    made.append(joined)

tris = {}
for o in made:
    o.data.calc_loop_triangles()
    tris[o.name] = len(o.data.loop_triangles)
    assert tris[o.name] <= 20000, f"{o.name} has {tris[o.name]} triangles (Roblox limit 20k)"

fbx = os.path.join(OUT, "Blaster.fbx")
with bpy.context.temp_override(selected_objects=made, active_object=made[0]):
    bpy.ops.export_scene.fbx(
        filepath=fbx, use_selection=True, object_types={'MESH'},
        apply_scale_options='FBX_SCALE_UNITS', global_scale=1.0, apply_unit_scale=True,
        axis_forward='-Z', axis_up='Y', bake_space_transform=True,
        use_mesh_modifiers=True, mesh_smooth_type='OFF', use_triangles=True, use_custom_props=False,
        add_leaf_bones=False, path_mode='AUTO')


def roblox_pos(name):
    """Blender (x, y, z) metres -> Roblox studs relative to the palm: (-x, z, y) * 3.5 (barrel along -Z)."""
    p = bpy.data.objects[name].matrix_world.translation
    return [round(-p.x * STUDS_PER_M, 4), round(p.z * STUDS_PER_M, 4), round(p.y * STUDS_PER_M, 4)]


def colour(name):
    b = bpy.data.materials[name].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value

    def srgb(c):
        return round(255 * (c * 12.92 if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055))
    return [srgb(b[0]), srgb(b[1]), srgb(b[2])]


manifest = {
    "studs_per_m": STUDS_PER_M,
    "pivot": "palm on the grip (Grip part goes here)",
    "barrel_axis": "-Z",
    "triangles": tris,
    "colours_srgb": {o.name: colour(o.name) for o in made},
    "roblox_material_hint": {"Blaster_Dark": "SmoothPlastic", "Blaster_Grey": "SmoothPlastic",
                             "Blaster_Glow": "Neon or SmoothPlastic", "Blaster_Shadow": "SmoothPlastic"},
    "attachments_studs": {n: roblox_pos(n) for n in ("Muzzle", "SupportGrip", "SightLine")},
}
with open(os.path.join(OUT, "manifest.json"), "w") as fh:
    json.dump(manifest, fh, indent=2)

exp.hide_render = True
exp.hide_viewport = True
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "blaster.blend"), copy=False)
print("fbx:", fbx, "| tris:", tris, "| total", sum(tris.values()))
print("attachments:", manifest["attachments_studs"])
