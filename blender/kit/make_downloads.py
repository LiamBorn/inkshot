"""Make two clean, shareable .blend files of a finished game mesh: one with no texture, one textured.

    Blender -b --factory-startup -P make_downloads.py -- <model.blend> <ModelName> <out_dir>

Each file holds only the game mesh and its attachment points (no hidden source parts).
  <ModelName>_no_texture.blend   the mesh with its UV map and one plain grey material, no images
  <ModelName>_textured.blend     the mesh with its material and the four texture maps packed inside the file
"""
import os
import sys

import bpy

src, name, out_dir = sys.argv[sys.argv.index("--") + 1:][:3]
os.makedirs(out_dir, exist_ok=True)


def fresh(shading):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(src, link=False) as (found, take):
        take.objects = [n for n in found.objects if n == name]
        take.collections = [n for n in found.collections if n == f"{name}_Attach"]  # the attachment points
    scene = bpy.context.scene
    coll = bpy.data.collections.new(name)
    scene.collection.children.link(coll)
    for ob in bpy.data.objects:
        if not ob.users_collection or all(c.name == f"{name}_Attach" for c in ob.users_collection):
            for c in list(ob.users_collection):
                c.objects.unlink(ob)
        if ob.name not in coll.objects:
            coll.objects.link(ob)
    for c in list(bpy.data.collections):
        if c is not coll and c.name == f"{name}_Attach":
            bpy.data.collections.remove(c)
    for screen in bpy.data.screens:  # open showing the model the right way
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                area.spaces.active.shading.type = shading
    return bpy.data.objects[name]


def save(path):
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=path, compress=True)
    ob = bpy.data.objects[name]
    ob.data.calc_loop_triangles()
    imgs = [(i.name, tuple(i.size), bool(i.packed_file)) for i in bpy.data.images if i.type == 'IMAGE']
    print(f"DOWNLOAD {os.path.basename(path)}: {os.path.getsize(path) // 1024} KB | objects "
          f"{sorted(o.name for o in bpy.data.objects)} | triangles {len(ob.data.loop_triangles)} | uv maps "
          f"{[u.name for u in ob.data.uv_layers]} | materials {[m.name for m in ob.data.materials]} | images {imgs}")


# 1. no texture
ob = fresh('SOLID')
plain = bpy.data.materials.new(f"{name}_Plain")
plain.use_nodes = True
bsdf = next(n for n in plain.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1.0)
bsdf.inputs["Roughness"].default_value = 0.5
plain.diffuse_color = (0.8, 0.8, 0.8, 1.0)
old = list(ob.data.materials)
ob.data.materials.clear()
ob.data.materials.append(plain)
for m in old:
    if m and m.users == 0:
        bpy.data.materials.remove(m)
for img in list(bpy.data.images):
    if img.users == 0:
        bpy.data.images.remove(img)
save(os.path.join(out_dir, f"{name}_no_texture.blend"))

# 2. textured
ob = fresh('MATERIAL')
for img in bpy.data.images:
    if img.type == 'IMAGE' and not img.packed_file:
        img.pack()
save(os.path.join(out_dir, f"{name}_textured.blend"))
