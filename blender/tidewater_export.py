"""Roblox export for the Tidewater scene.

Per Roblox's specs (creator-docs: art/modeling/specifications, texture-specifications, export-requirements):
  * one material per mesh object → every object is split by material into `<object>__<material>`
  * ≤ 20,000 triangles per mesh (we cap at 19,000 and split further if needed), triangulated
  * one UV set, UVs inside 0..1 (checked; anything outside is reported and clamped)
  * textures ≤ 1024², Principled BSDF fed straight by image textures (PBR import → SurfaceAppearance)
  * FBX: Path Mode Copy + Embed Textures, Apply Scalings = FBX Unit Scale, Y up; 1 Blender unit = 1 stud
Geometry is scaled to Units.STUDS_PER_M = 3.5 (PLAN.md). Coordinates in Studio equal INKWAVE's × 3.5 (Y up, -Z = Alpha).
"""
import json
import math
import os
import bpy
import numpy as np
from mathutils import Matrix, Vector

from tidewater_common import STUDS_PER_M

TRI_CAP = 19000
C_R = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], np.float64)     # Blender → Roblox axes


def _split_object(src, depsgraph, coll, report):
    """Evaluated copy of `src` → one mesh object per material, scaled to studs, triangulated, UVs checked."""
    ev = src.evaluated_get(depsgraph)
    me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=depsgraph)
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    if nt == 0:
        bpy.data.meshes.remove(me)
        return []
    tri_loops = np.zeros(nt * 3, np.int64)
    me.loop_triangles.foreach_get("loops", tri_loops)
    tri_loops = tri_loops.reshape(nt, 3)
    tri_poly = np.zeros(nt, np.int64)
    me.loop_triangles.foreach_get("polygon_index", tri_poly)
    poly_mat = np.zeros(len(me.polygons), np.int64)
    me.polygons.foreach_get("material_index", poly_mat)
    loop_vert = np.zeros(len(me.loops), np.int64)
    me.loops.foreach_get("vertex_index", loop_vert)
    co = np.zeros(len(me.vertices) * 3, np.float64)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3) * STUDS_PER_M
    cn = np.zeros(len(me.loops) * 3, np.float64)
    me.corner_normals.foreach_get("vector", cn)
    cn = cn.reshape(-1, 3)
    uv = np.zeros(len(me.loops) * 2, np.float64)
    if me.uv_layers.active:
        me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    oob = float(np.abs(np.clip(uv, 0, 1) - uv).max()) if len(uv) else 0.0
    if oob > 1e-4:
        report["uv_clamped"].append((src.name, round(oob, 5)))
    uv = np.clip(uv, 0.0, 1.0)
    mats = list(me.materials)
    tri_mat = poly_mat[tri_poly]
    M = src.matrix_world.copy()
    loc = M.to_translation() * STUDS_PER_M
    rot = M.to_3x3().normalized()
    out = []
    for mi in sorted(set(tri_mat.tolist())):
        mat = mats[mi] if mi < len(mats) else None
        if mat is None:
            report["errors"].append(f"{src.name}: faces without a material")
            continue
        sel = np.nonzero(tri_mat == mi)[0]
        chunks = [sel[i:i + TRI_CAP] for i in range(0, len(sel), TRI_CAP)]
        for ci, ch in enumerate(chunks):
            L = tri_loops[ch].ravel()
            verts_used, inv = np.unique(loop_vert[L], return_inverse=True)
            name = f"{src.name}__{mat.name}" + (f"_part{ci}" if len(chunks) > 1 else "")
            nm = bpy.data.meshes.new(name)
            nm.from_pydata(co[verts_used].tolist(), [], inv.reshape(-1, 3).tolist())
            uvl = nm.uv_layers.new(name="UVMap")
            uvl.data.foreach_set("uv", uv[L].ravel())
            nm.materials.append(mat)
            nm.normals_split_custom_set(cn[L].tolist())
            nm.update()
            o = bpy.data.objects.new(name, nm)
            o.matrix_world = Matrix.Translation(loc) @ rot.to_4x4()
            coll.objects.link(o)
            out.append(o)
    bpy.data.meshes.remove(me)
    return out


def _manifest_entry(o, set_name):
    me = o.data
    co = np.zeros(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    lo, hi = co.min(axis=0), co.max(axis=0)
    R = np.array(o.matrix_world.to_3x3())
    t = np.array(o.matrix_world.to_translation())
    centre_b = t + R @ ((lo + hi) / 2)
    world = (R @ co.T).T + t
    wlo, whi = world.min(axis=0), world.max(axis=0)
    Rr = C_R @ R @ C_R.T
    size_local = hi - lo
    return {
        "name": o.name, "set": set_name, "material": me.materials[0].name if me.materials else None,
        "tris": len(me.polygons),
        "centre": [round(float(v), 4) for v in C_R @ centre_b],                   # oriented-box centre
        "aabb_centre": [round(float(v), 4) for v in C_R @ ((wlo + whi) / 2)],     # world-box centre
        "rot": [round(float(v), 6) for v in Rr.ravel()],
        "size": [round(float(v), 4) for v in (size_local[0], size_local[2], size_local[1])],
        "aabb": [round(float(v), 4) for v in np.abs(C_R @ (whi - wlo))],
    }


def export_sets(sets, out_dir):
    """sets: {file stem: [collections]} → FBX files + manifest.json. Returns the report dict."""
    os.makedirs(out_dir, exist_ok=True)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    report = {"uv_clamped": [], "errors": [], "files": {}}
    manifest = []
    swapped = []
    for m in bpy.data.materials:                                   # team tint masks: neutral image for Roblox
        if "export_albedo" in m.keys() and m.use_nodes:
            node = next(n for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and n.image.name.endswith("_albedo"))
            swapped.append((node, node.image))
            node.image = bpy.data.images[m["export_albedo"]]
    try:
        for stem, cols in sets.items():
            tmp = bpy.data.collections.new(f"EXPORT_{stem}")
            bpy.context.scene.collection.children.link(tmp)
            srcs = [o for c in cols for o in c.all_objects if o.type == 'MESH']     # snapshot: we add objects below
            depsgraph = bpy.context.evaluated_depsgraph_get()
            objs = []
            for src in srcs:
                objs += _split_object(src, depsgraph, tmp, report)
            bpy.ops.object.select_all(action='DESELECT')
            for o in objs:
                o.select_set(True)
            path = os.path.join(out_dir, stem + ".fbx")
            bpy.ops.export_scene.fbx(
                filepath=path, use_selection=True, object_types={'MESH'},
                apply_scale_options='FBX_SCALE_UNITS', global_scale=1.0, apply_unit_scale=True,
                axis_forward='-Z', axis_up='Y', bake_space_transform=True,
                use_mesh_modifiers=True, mesh_smooth_type='OFF', use_triangles=True, use_custom_props=False,
                add_leaf_bones=False, bake_anim=False, path_mode='COPY', embed_textures=True)
            entries = [_manifest_entry(o, stem) for o in objs]
            manifest += entries
            report["files"][stem] = {"objects": len(objs), "tris": sum(e["tris"] for e in entries),
                                     "max_tris": max((e["tris"] for e in entries), default=0),
                                     "bytes": os.path.getsize(path)}
            for o in objs:
                me = o.data
                bpy.data.objects.remove(o)
                bpy.data.meshes.remove(me)
            bpy.data.collections.remove(tmp)
    finally:
        for node, img in swapped:
            node.image = img
    with open(os.path.join(out_dir, "manifest.json"), "w") as fh:
        json.dump({"studs_per_m": STUDS_PER_M, "parts": manifest}, fh)
    return report, manifest
