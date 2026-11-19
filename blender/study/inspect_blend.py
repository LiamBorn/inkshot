"""Read-only study of a .blend: how it is built, how many triangles, how it is rigged.

    Blender -b --factory-startup --disable-autoexec <file.blend> -P inspect_blend.py -- <out.json>

Nothing in the file is changed or saved, and scripts stored in the file are never run (--disable-autoexec).
Everything found goes into <out.json>; a short summary is printed.
"""
import json
import math
import sys
from collections import Counter

import bmesh
import bpy
from mathutils import Vector

out_path = sys.argv[sys.argv.index("--") + 1]


def r(v, n=5):
    if isinstance(v, (int, str, bool)) or v is None:
        return v
    if isinstance(v, float):
        return round(v, n)
    try:
        return [r(x, n) for x in v]
    except TypeError:
        return str(v)


def idprops(idblock):
    out = {}
    try:
        for k in idblock.keys():
            if k in ("_RNA_UI", "cycles", "cycles_visibility"):
                continue
            val = idblock[k]
            try:
                val = val.to_dict() if hasattr(val, "to_dict") else (list(val) if hasattr(val, "__len__") and not isinstance(val, str) else val)
            except Exception:
                val = str(val)
            out[k] = r(val) if not isinstance(val, dict) else str(val)[:400]
    except Exception as e:  # noqa: BLE001
        out["<error>"] = str(e)
    return out


def anim_info(idblock):
    ad = getattr(idblock, "animation_data", None)
    if not ad:
        return None
    info = {"action": ad.action.name if ad.action else None,
            "action_slot": getattr(getattr(ad, "action_slot", None), "identifier", None),
            "nla_tracks": [{"name": t.name, "mute": t.mute,
                            "strips": [{"name": s.name, "action": s.action.name if s.action else None,
                                        "frames": [r(s.frame_start), r(s.frame_end)]} for s in t.strips]}
                           for t in ad.nla_tracks],
            "drivers": [{"path": d.data_path, "index": d.array_index, "type": d.driver.type,
                         "expression": d.driver.expression} for d in ad.drivers]}
    return info


def modifier_info(m):
    d = {"name": m.name, "type": m.type, "show_viewport": m.show_viewport, "show_render": m.show_render}
    keys = {
        'BEVEL': ["width", "segments", "limit_method", "angle_limit", "profile", "affect", "harden_normals",
                  "miter_outer", "offset_type", "vertex_group"],
        'SUBSURF': ["levels", "render_levels", "subdivision_type", "boundary_smooth", "uv_smooth"],
        'MIRROR': ["use_axis", "use_bisect_axis", "use_clip", "use_mirror_merge", "merge_threshold"],
        'SOLIDIFY': ["thickness", "offset", "use_even_offset", "use_rim"],
        'ARMATURE': ["use_vertex_groups", "use_bone_envelopes", "use_deform_preserve_volume", "vertex_group"],
        'WEIGHTED_NORMAL': ["mode", "weight", "keep_sharp", "thresh", "use_face_influence"],
        'TRIANGULATE': ["quad_method", "ngon_method", "min_vertices", "keep_custom_normals"],
        'EDGE_SPLIT': ["split_angle", "use_edge_angle", "use_edge_sharp"],
        'BOOLEAN': ["operation", "solver", "operand_type"],
        'ARRAY': ["count", "use_relative_offset", "relative_offset_displace", "use_merge_vertices"],
        'DECIMATE': ["decimate_type", "ratio", "angle_limit"],
        'NODES': [],
        'DATA_TRANSFER': ["use_loop_data", "data_types_loops"],
        'SHRINKWRAP': ["wrap_method", "offset"],
        'SIMPLE_DEFORM': ["deform_method", "angle", "factor", "deform_axis"],
        'CURVE': ["deform_axis"],
        'LATTICE': [],
        'WELD': ["merge_threshold", "mode"],
        'REMESH': ["mode", "octree_depth", "voxel_size"],
        'SCREW': ["angle", "steps", "render_steps", "axis", "screw_offset"],
        'SMOOTH': ["factor", "iterations"],
        'DISPLACE': ["strength", "mid_level"],
    }.get(m.type, [])
    for k in keys:
        if hasattr(m, k):
            d[k] = r(getattr(m, k))
    for k in ("object", "mirror_object", "node_group", "target", "offset_object"):
        v = getattr(m, k, None)
        if v is not None:
            d[k] = v.name
    return d


def constraint_info(c):
    d = {"name": c.name, "type": c.type, "mute": c.mute, "influence": r(c.influence)}
    t = getattr(c, "target", None)
    if t is not None:
        d["target"] = t.name
    st = getattr(c, "subtarget", None)
    if st:
        d["subtarget"] = st
    for k in ("chain_count", "pole_target", "pole_subtarget", "owner_space", "target_space", "track_axis", "up_axis",
              "use_x", "use_y", "use_z", "mix_mode"):
        if hasattr(c, k):
            v = getattr(c, k)
            d[k] = v.name if hasattr(v, "name") else r(v)
    return d


def mesh_info(ob, dg):
    me = ob.data
    info = {"name": me.name, "users": me.users}
    info["verts"], info["edges"], info["faces"] = len(me.vertices), len(me.edges), len(me.polygons)
    sides = Counter(len(p.vertices) for p in me.polygons)
    info["face_sides"] = {"tris": sides.get(3, 0), "quads": sides.get(4, 0),
                          "ngons": sum(v for k, v in sides.items() if k > 4),
                          "max_sides": max(sides) if sides else 0}
    me.calc_loop_triangles()
    info["tris_base"] = len(me.loop_triangles)
    ev = ob.evaluated_get(dg)
    em = ev.to_mesh()
    em.calc_loop_triangles()
    info["tris_evaluated"] = len(em.loop_triangles)
    info["verts_evaluated"] = len(em.vertices)
    ev.to_mesh_clear()

    info["smooth_faces"] = sum(1 for p in me.polygons if p.use_smooth)
    info["flat_faces"] = len(me.polygons) - info["smooth_faces"]
    info["sharp_edges"] = sum(1 for e in me.edges if e.use_edge_sharp)
    info["seam_edges"] = sum(1 for e in me.edges if e.use_seam)
    info["has_custom_normals"] = me.has_custom_normals
    info["attributes"] = [{"name": a.name, "domain": a.domain, "type": a.data_type} for a in me.attributes
                          if not a.is_internal]
    info["uv_layers"] = [{"name": u.name, "active_render": u.active_render} for u in me.uv_layers]
    info["color_attributes"] = [{"name": c.name, "domain": c.domain, "type": c.data_type}
                                for c in me.color_attributes]
    info["shape_keys"] = [k.name for k in me.shape_keys.key_blocks] if me.shape_keys else []
    info["materials"] = [m.name if m else None for m in me.materials]
    fm = Counter(p.material_index for p in me.polygons)
    info["faces_per_material_slot"] = {str(k): v for k, v in sorted(fm.items())}
    tm = Counter(t.material_index for t in me.loop_triangles)
    info["tris_per_material_slot"] = {str(k): v for k, v in sorted(tm.items())}

    # UV use: range and whether the UVs are just a default / collapsed.
    for u in me.uv_layers:
        us = [d.uv[0] for d in u.data]
        vs = [d.uv[1] for d in u.data]
        if us:
            info.setdefault("uv_ranges", {})[u.name] = [r(min(us), 3), r(max(us), 3), r(min(vs), 3), r(max(vs), 3)]

    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    # loose parts (islands)
    seen = set()
    islands = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        seen.add(v.index)
        count = 0
        mn = Vector((1e9,) * 3)
        mx = Vector((-1e9,) * 3)
        faces = set()
        while stack:
            cur = stack.pop()
            count += 1
            mn = Vector(map(min, mn, cur.co))
            mx = Vector(map(max, mx, cur.co))
            for f in cur.link_faces:
                faces.add(f.index)
            for e in cur.link_edges:
                o = e.other_vert(cur)
                if o.index not in seen:
                    seen.add(o.index)
                    stack.append(o)
        islands.append({"verts": count, "faces": len(faces), "size": r(mx - mn, 4), "center": r((mx + mn) / 2, 4)})
    islands.sort(key=lambda i: -i["verts"])
    info["islands"] = len(islands)
    info["island_list"] = islands[:60]
    info["non_manifold_edges"] = sum(1 for e in bm.edges if not e.is_manifold)
    info["boundary_edges"] = sum(1 for e in bm.edges if e.is_boundary)
    info["loose_verts"] = sum(1 for v in bm.verts if not v.link_edges)
    info["loose_edges"] = sum(1 for e in bm.edges if not e.link_faces)
    # edge angle histogram: how hard edges are treated (bevelled / sharp / smooth)
    hist = Counter()
    for e in bm.edges:
        if len(e.link_faces) == 2:
            a = math.degrees(e.calc_face_angle(0.0))
            hist[int(a // 15) * 15] += 1
    info["edge_angle_hist_deg"] = {str(k): v for k, v in sorted(hist.items())}
    lens = sorted(e.calc_length() for e in bm.edges)
    if lens:
        info["edge_len"] = {"min": r(lens[0]), "median": r(lens[len(lens) // 2]), "max": r(lens[-1])}
    areas = sorted(f.calc_area() for f in bm.faces)
    if areas:
        info["face_area"] = {"min": r(areas[0], 7), "median": r(areas[len(areas) // 2], 7), "max": r(areas[-1], 7)}
    # mirror symmetry test per axis (local space)
    pts = {tuple(round(c, 4) for c in v.co) for v in bm.verts}
    sym = {}
    for ax, name in enumerate("xyz"):
        hit = 0
        for p in pts:
            q = list(p)
            q[ax] = -q[ax]
            q = tuple(round(c, 4) for c in q)
            if q in pts:
                hit += 1
        sym[name] = r(hit / max(1, len(pts)), 3)
    info["mirror_symmetry_fraction"] = sym
    bm.free()

    # weights
    if ob.vertex_groups:
        names = [g.name for g in ob.vertex_groups]
        per_group = Counter()
        infl = Counter()
        partial = 0
        unweighted = 0
        for v in me.vertices:
            gs = [(names[g.group], g.weight) for g in v.groups if g.weight > 1e-4]
            infl[len(gs)] += 1
            if not gs:
                unweighted += 1
            for n, w in gs:
                per_group[n] += 1
                if w < 0.999:
                    partial += 1
        info["weights"] = {"groups": names, "verts_per_group": dict(per_group),
                           "influences_per_vert": {str(k): v for k, v in sorted(infl.items())},
                           "partial_weight_entries": partial, "unweighted_verts": unweighted}
    return info


def material_info(m):
    d = {"name": m.name, "users": m.users, "use_nodes": m.use_nodes, "diffuse_color": r(m.diffuse_color, 4),
         "metallic": r(m.metallic), "roughness": r(m.roughness),
         "blend_method": getattr(m, "blend_method", None), "use_backface_culling": m.use_backface_culling,
         "props": idprops(m)}
    if m.use_nodes and m.node_tree:
        nodes = []
        for n in m.node_tree.nodes:
            nd = {"type": n.type, "name": n.name, "label": n.label}
            if n.type == 'TEX_IMAGE':
                nd["image"] = n.image.name if n.image else None
                nd["interpolation"] = n.interpolation
                nd["extension"] = n.extension
            if n.type == 'BSDF_PRINCIPLED':
                ins = {}
                for s in n.inputs:
                    if s.name in ("Base Color", "Metallic", "Roughness", "Alpha", "Emission Color",
                                  "Emission Strength", "Specular IOR Level", "Coat Weight", "Sheen Weight",
                                  "Transmission Weight", "IOR", "Subsurface Weight", "Normal"):
                        ins[s.name] = {"linked_from": s.links[0].from_node.name + "." + s.links[0].from_socket.name
                                       if s.is_linked else None,
                                       "value": r(s.default_value, 4) if hasattr(s, "default_value") else None}
                nd["inputs"] = ins
            if n.type in ('RGB', 'VALUE'):
                nd["value"] = r(n.outputs[0].default_value, 4)
            if n.type == 'VALTORGB':
                nd["ramp"] = [{"pos": r(e.position, 3), "color": r(e.color, 4)} for e in n.color_ramp.elements]
            if n.type == 'GROUP':
                nd["group"] = n.node_tree.name if n.node_tree else None
            if n.type in ('VERTEX_COLOR', 'ATTRIBUTE'):
                nd["layer"] = getattr(n, "layer_name", None) or getattr(n, "attribute_name", None)
            nodes.append(nd)
        d["nodes"] = nodes
        d["links"] = [f"{l.from_node.name}.{l.from_socket.name} -> {l.to_node.name}.{l.to_socket.name}"
                      for l in m.node_tree.links]
    return d


def srgb(c):
    return [round(255 * (x * 12.92 if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055)) for x in c[:3]]


report = {"file": bpy.data.filepath, "saved_with": r(bpy.data.version), "opened_with": bpy.app.version_string}

report["scenes"] = []
for sc in bpy.data.scenes:
    us = sc.unit_settings
    report["scenes"].append({
        "name": sc.name, "objects": len(sc.objects), "unit_system": us.system, "scale_length": r(us.scale_length),
        "length_unit": us.length_unit, "frame_range": [sc.frame_start, sc.frame_end], "frame_current": sc.frame_current,
        "fps": sc.render.fps, "engine": sc.render.engine, "camera": sc.camera.name if sc.camera else None,
        "world": sc.world.name if sc.world else None, "props": idprops(sc),
        "markers": [{"name": m.name, "frame": m.frame} for m in sc.timeline_markers]})


def coll_tree(c, depth=0):
    return {"name": c.name, "objects": [o.name for o in c.objects], "hide_viewport": c.hide_viewport,
            "hide_render": c.hide_render, "children": [coll_tree(ch, depth + 1) for ch in c.children]}


report["collections"] = [coll_tree(sc.collection) for sc in bpy.data.scenes]

scene = bpy.context.scene
dg = bpy.context.evaluated_depsgraph_get()
dg.update()

objs = []
tot_base = tot_eval = 0
mins = Vector((1e9,) * 3)
maxs = Vector((-1e9,) * 3)
for ob in bpy.data.objects:
    d = {"name": ob.name, "type": ob.type, "data": ob.data.name if ob.data else None,
         "data_users": ob.data.users if ob.data else None,
         "parent": ob.parent.name if ob.parent else None, "parent_type": ob.parent_type if ob.parent else None,
         "parent_bone": ob.parent_bone or None,
         "location": r(ob.location), "rotation_euler_deg": r([math.degrees(a) for a in ob.rotation_euler], 3),
         "rotation_mode": ob.rotation_mode, "scale": r(ob.scale),
         "world_location": r(ob.matrix_world.translation), "dimensions": r(ob.dimensions),
         "collections": [c.name for c in ob.users_collection], "scenes": [s.name for s in ob.users_scene],
         "hide_viewport": ob.hide_viewport, "hide_render": ob.hide_render,
         "hide_get": ob.hide_get() if ob.name in bpy.context.view_layer.objects else None,
         "display_type": ob.display_type, "show_in_front": ob.show_in_front,
         "modifiers": [modifier_info(m) for m in ob.modifiers],
         "constraints": [constraint_info(c) for c in ob.constraints],
         "vertex_groups": [g.name for g in ob.vertex_groups] if hasattr(ob, "vertex_groups") else [],
         "material_slots": [{"material": s.material.name if s.material else None, "link": s.link}
                            for s in ob.material_slots],
         "props": idprops(ob), "animation": anim_info(ob), "color": r(ob.color, 3),
         "instance_type": ob.instance_type}
    if ob.type == 'EMPTY':
        d["empty"] = {"display": ob.empty_display_type, "size": r(ob.empty_display_size),
                      "instance_collection": ob.instance_collection.name if ob.instance_collection else None}
    if ob.type == 'MESH':
        d["mesh"] = mesh_info(ob, dg)
        tot_base += d["mesh"]["tris_base"]
        tot_eval += d["mesh"]["tris_evaluated"]
        for c in ob.bound_box:
            w = ob.matrix_world @ Vector(c)
            mins = Vector(map(min, mins, w))
            maxs = Vector(map(max, maxs, w))
        d["world_bbox"] = {"min": r([min((ob.matrix_world @ Vector(c))[i] for c in ob.bound_box) for i in range(3)], 4),
                           "max": r([max((ob.matrix_world @ Vector(c))[i] for c in ob.bound_box) for i in range(3)], 4)}
        d["origin_vs_bbox_center_local"] = r(sum((Vector(c) for c in ob.bound_box), Vector()) / 8, 4)
    if ob.type == 'ARMATURE':
        arm = ob.data
        bones = []
        for b in arm.bones:
            pb = ob.pose.bones.get(b.name)
            bones.append({
                "name": b.name, "parent": b.parent.name if b.parent else None, "use_connect": b.use_connect,
                "use_deform": b.use_deform, "head_local": r(b.head_local), "tail_local": r(b.tail_local),
                "length": r(b.length), "roll_matrix_x": r(b.matrix_local.col[0][:3], 3),
                "y_axis": r(b.matrix_local.col[1][:3], 3),
                "inherit_scale": b.inherit_scale, "use_inherit_rotation": b.use_inherit_rotation,
                "collections": [c.name for c in getattr(b, "collections", [])],
                "pose_location": r(pb.location) if pb else None,
                "pose_rotation_mode": pb.rotation_mode if pb else None,
                "pose_rotation_quat": r(pb.rotation_quaternion) if pb else None,
                "pose_rotation_euler_deg": r([math.degrees(a) for a in pb.rotation_euler], 3) if pb else None,
                "pose_scale": r(pb.scale) if pb else None,
                "lock_location": r(pb.lock_location) if pb else None,
                "lock_rotation": r(pb.lock_rotation) if pb else None,
                "constraints": [constraint_info(c) for c in pb.constraints] if pb else [],
                "custom_shape": pb.custom_shape.name if pb and pb.custom_shape else None,
                "props": idprops(pb) if pb else {},
                "children_objects": [o.name for o in bpy.data.objects
                                     if o.parent == ob and o.parent_type == 'BONE' and o.parent_bone == b.name]})
        d["armature"] = {"name": arm.name, "bones": bones, "pose_position": arm.pose_position,
                         "display_type": arm.display_type,
                         "bone_collections": [c.name for c in getattr(arm, "collections", [])],
                         "animation": anim_info(arm)}
    if ob.type == 'CAMERA':
        d["camera"] = {"type": ob.data.type, "lens": r(ob.data.lens), "ortho_scale": r(ob.data.ortho_scale)}
    if ob.type == 'LIGHT':
        d["light"] = {"type": ob.data.type, "energy": r(ob.data.energy), "color": r(ob.data.color, 3)}
    if ob.type in ('CURVE', 'FONT', 'SURFACE'):
        d["curve"] = {"splines": len(ob.data.splines) if hasattr(ob.data, "splines") else None,
                      "bevel_depth": r(getattr(ob.data, "bevel_depth", 0)),
                      "extrude": r(getattr(ob.data, "extrude", 0))}
    objs.append(d)
report["objects"] = objs
report["totals"] = {"tris_base": tot_base, "tris_evaluated": tot_eval,
                    "mesh_objects": sum(1 for o in bpy.data.objects if o.type == 'MESH'),
                    "world_size": r(maxs - mins, 4) if tot_base else None,
                    "world_min": r(mins, 4) if tot_base else None, "world_max": r(maxs, 4) if tot_base else None}

report["materials"] = [material_info(m) for m in bpy.data.materials]
for m in report["materials"]:
    for n in m.get("nodes", []):
        if n["type"] == 'BSDF_PRINCIPLED':
            bc = n["inputs"].get("Base Color", {})
            if bc.get("value") and not bc.get("linked_from"):
                m["base_color_srgb"] = srgb(bc["value"])
                m["base_color_hex"] = "#%02x%02x%02x" % tuple(srgb(bc["value"]))
report["images"] = [{"name": i.name, "size": list(i.size), "source": i.source, "filepath": i.filepath,
                     "packed": bool(i.packed_file), "users": i.users,
                     "colorspace": i.colorspace_settings.name, "alpha_mode": i.alpha_mode} for i in bpy.data.images]
actions = []
for a in bpy.data.actions:
    ad = {"name": a.name, "users": a.users, "frame_range": r(a.frame_range), "use_fake_user": a.use_fake_user,
          "id_root": getattr(a, "id_root", None),
          "slots": [s.identifier for s in getattr(a, "slots", [])], "props": idprops(a)}
    curves = []
    try:
        fcs = list(a.fcurves)
    except Exception:  # noqa: BLE001
        fcs = []
    if not fcs and hasattr(a, "layers"):
        for layer in a.layers:
            for strip in layer.strips:
                for bag in getattr(strip, "channelbags", []):
                    fcs.extend(bag.fcurves)
    paths = Counter()
    for fc in fcs:
        paths[fc.data_path] += 1
        curves.append({"path": fc.data_path, "index": fc.array_index, "keys": len(fc.keyframe_points),
                       "group": fc.group.name if fc.group else None,
                       "interp": Counter(k.interpolation for k in fc.keyframe_points).most_common(2),
                       "frames": sorted({int(round(k.co[0])) for k in fc.keyframe_points})[:40],
                       "value_range": r([min((k.co[1] for k in fc.keyframe_points), default=0),
                                         max((k.co[1] for k in fc.keyframe_points), default=0)], 4)})
    ad["fcurve_count"] = len(curves)
    ad["paths"] = dict(paths)
    ad["fcurves"] = curves
    actions.append(ad)
report["actions"] = actions
report["texts"] = [{"name": t.name, "lines": len(t.lines), "use_module": t.use_module,
                    "head": [l.body for l in t.lines[:8]]} for t in bpy.data.texts]
report["node_groups"] = [{"name": g.name, "type": g.bl_idname, "nodes": len(g.nodes), "users": g.users}
                         for g in bpy.data.node_groups]
report["libraries"] = [l.filepath for l in bpy.data.libraries]
report["worlds"] = [w.name for w in bpy.data.worlds]
report["orphans"] = {"meshes": [m.name for m in bpy.data.meshes if m.users == 0],
                     "materials": [m.name for m in bpy.data.materials if m.users == 0],
                     "actions": [a.name for a in bpy.data.actions if a.users == 0],
                     "images": [i.name for i in bpy.data.images if i.users == 0]}
report["counts"] = {k: len(getattr(bpy.data, k)) for k in
                    ("objects", "meshes", "materials", "images", "textures", "armatures", "actions", "cameras",
                     "lights", "curves", "collections", "node_groups", "texts", "shape_keys", "grease_pencils")}

with open(out_path, "w") as fh:
    json.dump(report, fh, indent=1, default=str)

print("STUDY saved_with", report["saved_with"], "opened_with", report["opened_with"])
print("STUDY counts", report["counts"])
print("STUDY totals", report["totals"])
for o in objs:
    extra = ""
    if o["type"] == 'MESH':
        m = o["mesh"]
        extra = (f" v{m['verts']} f{m['faces']} tris {m['tris_base']}/{m['tris_evaluated']} islands {m['islands']}"
                 f" mats {m['materials']} mods {[x['type'] for x in o['modifiers']]} vg {len(o['vertex_groups'])}")
    print(f"STUDY obj {o['type']:9s} {o['name']!r} parent={o['parent']!r}/{o['parent_type']}/{o['parent_bone']}{extra}")
