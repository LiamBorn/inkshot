"""Second pass of the study: how the surface is made (UVs, hard edges, normals, triangle shapes, rings, open borders).

    Blender -b --factory-startup --disable-autoexec <file.blend> -P analyze_mesh.py -- <out_dir> [object name]

Read-only. Writes <out_dir>/analysis.json and <out_dir>/uv_tris.json (for the UV layout picture).
"""
import json
import math
import os
import sys
from collections import Counter, defaultdict

import bmesh
import bpy
import numpy as np
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
out_dir = args[0]
ob = bpy.data.objects[args[1]] if len(args) > 1 else next(o for o in bpy.data.objects if o.type == 'MESH')
me = ob.data
M = ob.matrix_world
os.makedirs(out_dir, exist_ok=True)
res = {"object": ob.name}


def pct(vals, ps=(5, 25, 50, 75, 95)):
    a = np.asarray(sorted(vals), dtype=float)
    return {f"p{p}": round(float(np.percentile(a, p)), 6) for p in ps} if len(a) else {}


bm = bmesh.new()
bm.from_mesh(me)
bm.verts.ensure_lookup_table()
bm.faces.ensure_lookup_table()
bm.edges.ensure_lookup_table()
uv = bm.loops.layers.uv.active
world = [M @ v.co for v in bm.verts]

# ------------------------------------------------------------------------------------------------- 3D loose parts
part_of_vert = {}
parts = []
for v in bm.verts:
    if v.index in part_of_vert:
        continue
    idx = len(parts)
    stack = [v]
    part_of_vert[v.index] = idx
    vs = []
    while stack:
        cur = stack.pop()
        vs.append(cur.index)
        for e in cur.link_edges:
            o = e.other_vert(cur)
            if o.index not in part_of_vert:
                part_of_vert[o.index] = idx
                stack.append(o)
    parts.append(vs)
part_faces = defaultdict(list)
for f in bm.faces:
    part_faces[part_of_vert[f.verts[0].index]].append(f.index)
plist = []
for idx, vs in enumerate(parts):
    ws = [world[i] for i in vs]
    mn = Vector([min(w[k] for w in ws) for k in range(3)])
    mx = Vector([max(w[k] for w in ws) for k in range(3)])
    fs = part_faces[idx]
    bedges = sum(1 for fi in fs for e in bm.faces[fi].edges if e.is_boundary)
    plist.append({"id": idx, "verts": len(vs), "tris": len(fs), "world_min": [round(c, 3) for c in mn],
                  "world_max": [round(c, 3) for c in mx], "world_size": [round(c, 3) for c in mx - mn],
                  "world_center": [round(c, 3) for c in (mx + mn) / 2], "boundary_edges": bedges,
                  "closed": bedges == 0})
plist.sort(key=lambda p: -p["tris"])
res["parts"] = plist

# ----------------------------------------------------------------------------------------- UV islands, seams, sharp
def uv_key(loop):
    u = loop[uv].uv
    return (round(u.x, 5), round(u.y, 5))


uv_border_edges = set()
adj = defaultdict(list)
for e in bm.edges:
    if len(e.link_faces) != 2:
        if e.link_faces:
            uv_border_edges.add(e.index)
        continue
    la = [l for l in e.link_loops]
    # each link_loop starts at one of the edge's verts on its face; compare the UVs at both verts across the 2 faces
    f0, f1 = e.link_faces
    def uvs_on(face):
        return {l.vert.index: uv_key(l) for l in face.loops if l.vert in e.verts}
    a, b = uvs_on(f0), uvs_on(f1)
    if a == b:
        adj[f0.index].append(f1.index)
        adj[f1.index].append(f0.index)
    else:
        uv_border_edges.add(e.index)
isl_of_face = {}
uv_islands = []
for f in bm.faces:
    if f.index in isl_of_face:
        continue
    idx = len(uv_islands)
    stack = [f.index]
    isl_of_face[f.index] = idx
    fs = []
    while stack:
        cur = stack.pop()
        fs.append(cur)
        for o in adj[cur]:
            if o not in isl_of_face:
                isl_of_face[o] = idx
                stack.append(o)
    uv_islands.append(fs)


def uv_area(face):
    p = [l[uv].uv for l in face.loops]
    return abs((p[1].x - p[0].x) * (p[2].y - p[0].y) - (p[2].x - p[0].x) * (p[1].y - p[0].y)) / 2


def world_area(face):
    a, b, c = (world[v.index] for v in face.verts)
    return (b - a).cross(c - a).length / 2


uva = [uv_area(f) for f in bm.faces]
wa = [world_area(f) for f in bm.faces]
isl = []
for idx, fs in enumerate(uv_islands):
    us = [l[uv].uv.x for fi in fs for l in bm.faces[fi].loops]
    vs = [l[uv].uv.y for fi in fs for l in bm.faces[fi].loops]
    isl.append({"id": idx, "tris": len(fs), "uv_area": round(sum(uva[fi] for fi in fs), 6),
                "world_area": round(sum(wa[fi] for fi in fs), 5),
                "uv_min": [round(min(us), 4), round(min(vs), 4)], "uv_max": [round(max(us), 4), round(max(vs), 4)],
                "parts": sorted({part_of_vert[bm.faces[fi].verts[0].index] for fi in fs})})
isl.sort(key=lambda i: -i["uv_area"])
res["uv"] = {"islands": len(uv_islands), "sum_uv_area": round(sum(uva), 5),
             "island_tri_counts": pct([i["tris"] for i in isl]), "largest_islands": isl[:25],
             "islands_with_1_or_2_tris": sum(1 for i in isl if i["tris"] <= 2)}
dens = [math.sqrt(uva[i] / wa[i]) for i in range(len(wa)) if wa[i] > 1e-10 and uva[i] > 0]
res["uv"]["texel_density_uv_per_metre"] = pct(dens)
res["uv"]["zero_uv_area_tris"] = sum(1 for a in uva if a <= 1e-9)

# overlap: rasterise UV triangles into a grid and count texels hit by more than one island
N = 1024
grid = np.zeros((N, N), dtype=np.int32)
owner = np.full((N, N), -1, dtype=np.int32)
multi = np.zeros((N, N), dtype=bool)
for f in bm.faces:
    p = np.array([[l[uv].uv.x * N, l[uv].uv.y * N] for l in f.loops])
    x0, y0 = np.floor(p.min(axis=0)).astype(int)
    x1, y1 = np.ceil(p.max(axis=0)).astype(int)
    x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, N - 1), min(y1, N - 1)
    if x1 < x0 or y1 < y0:
        continue
    xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
    if abs(d) < 1e-12:
        continue
    a = ((p[1, 1] - p[2, 1]) * (xs - p[2, 0]) + (p[2, 0] - p[1, 0]) * (ys - p[2, 1])) / d
    b = ((p[2, 1] - p[0, 1]) * (xs - p[2, 0]) + (p[0, 0] - p[2, 0]) * (ys - p[2, 1])) / d
    inside = (a >= 0) & (b >= 0) & (1 - a - b >= 0)
    sub_owner = owner[y0:y1 + 1, x0:x1 + 1]
    sub_multi = multi[y0:y1 + 1, x0:x1 + 1]
    me_isl = isl_of_face[f.index]
    clash = inside & (sub_owner >= 0) & (sub_owner != me_isl)
    sub_multi |= clash
    sub_owner[inside & (sub_owner < 0)] = me_isl
    grid[y0:y1 + 1, x0:x1 + 1] += inside
res["uv"]["coverage_fraction"] = round(float((owner >= 0).mean()), 4)
res["uv"]["texels_shared_by_2_islands_fraction"] = round(float(multi.mean()), 5)
res["uv"]["texels_hit_twice_any_fraction"] = round(float((grid > 1).mean()), 5)

# do the left and right halves share texture space (mirrored UVs) or does each side have its own?
kd = {}
for f in bm.faces:
    c = f.calc_center_median()
    kd[(round(c.x, 4), round(c.y, 4), round(c.z, 4))] = f.index
same = diff = unmatched = 0
for f in bm.faces:
    c = f.calc_center_median()
    if c.x <= 1e-5:
        continue
    j = kd.get((round(-c.x, 4), round(c.y, 4), round(c.z, 4)))
    if j is None:
        unmatched += 1
        continue
    a = sorted(uv_key(l) for l in f.loops)
    b = sorted(uv_key(l) for l in bm.faces[j].loops)
    if all(abs(p[0] - q[0]) < 2e-3 and abs(p[1] - q[1]) < 2e-3 for p, q in zip(a, b)):
        same += 1
    else:
        diff += 1
res["uv"]["mirror_pairs"] = {"share_uvs": same, "own_uvs": diff, "no_mirror_face": unmatched}

sharp = {e.index for e in bm.edges if not e.smooth}
two_face = {e.index for e in bm.edges if len(e.link_faces) == 2}
res["edges"] = {"total": len(bm.edges), "sharp": len(sharp), "uv_border": len(uv_border_edges),
                "sharp_and_uv_border": len(sharp & uv_border_edges),
                "sharp_not_uv_border": len(sharp - uv_border_edges),
                "uv_border_not_sharp": len((uv_border_edges & two_face) - sharp),
                "boundary": sum(1 for e in bm.edges if e.is_boundary)}
ang_sharp, ang_smooth = [], []
for e in bm.edges:
    if len(e.link_faces) == 2:
        (ang_sharp if not e.smooth else ang_smooth).append(math.degrees(e.calc_face_angle(0.0)))
res["edges"]["angle_deg_sharp"] = pct(ang_sharp)
res["edges"]["angle_deg_smooth"] = pct(ang_smooth)
res["edges"]["smooth_edges_over_30deg"] = sum(1 for a in ang_smooth if a > 30)
res["edges"]["sharp_edges_under_20deg"] = sum(1 for a in ang_sharp if a < 20)

# ------------------------------------------------------------------------------------------------ triangle shapes
aspect = []
for f in bm.faces:
    a, b, c = (world[v.index] for v in f.verts)
    ls = sorted([(a - b).length, (b - c).length, (c - a).length])
    area = wa[f.index]
    if area > 1e-12:
        aspect.append(ls[2] * ls[2] / (2 * area * 1.1547))  # 1.0 = equilateral
res["triangles"] = {"count": len(bm.faces), "aspect": pct(aspect, (25, 50, 75, 90, 99)),
                    "slivers_aspect_over_10": sum(1 for a in aspect if a > 10),
                    "world_area": pct(wa), "edge_len_world": pct([(world[e.verts[0].index] - world[e.verts[1].index]).length for e in bm.edges])}
val = Counter(len(v.link_edges) for v in bm.verts)
res["triangles"]["vertex_valence"] = {str(k): v for k, v in sorted(val.items())}

# how much of the triangle budget goes where: split the gun's length into 10 slices
ys = [w.y for w in world]
y0, y1 = min(ys), max(ys)
slices = Counter()
for f in bm.faces:
    cy = sum(world[v.index].y for v in f.verts) / 3
    slices[min(9, int((cy - y0) / (y1 - y0) * 10))] += 1
res["triangles"]["per_length_slice_muzzle_to_back"] = [slices[i] for i in range(10)]

# flat vs curved: share of triangles lying in a big flat region (neighbours within 1 degree)
flat = 0
for f in bm.faces:
    n = f.normal
    if any(len(e.link_faces) == 2 and e.calc_face_angle(9) < math.radians(1.0) for e in f.edges):
        flat += 1
res["triangles"]["tris_with_a_coplanar_neighbour"] = flat

# ----------------------------------------------------------------------------- rings: how round are the round parts
# Cluster vertices by position along the barrel (world Y). A big cluster = a planar loop, i.e. a ring of a cylinder.
rings = defaultdict(list)
for i, w in enumerate(world):
    rings[round(w.y, 3)].append(i)
ring_list = []
for y, idxs in rings.items():
    if len(idxs) < 10:
        continue
    zs = [world[i].z for i in idxs]
    xs = [world[i].x for i in idxs]
    ring_list.append({"y": y, "verts": len(idxs), "x_range": [round(min(xs), 3), round(max(xs), 3)],
                      "z_range": [round(min(zs), 3), round(max(zs), 3)]})
ring_list.sort(key=lambda r_: r_["y"])
res["planar_loops_across_the_barrel"] = ring_list
res["planar_loop_summary"] = {"loops_with_10plus_verts": len(ring_list),
                              "verts_in_those_loops": sum(r_["verts"] for r_ in ring_list),
                              "share_of_all_verts": round(sum(r_["verts"] for r_ in ring_list) / len(world), 3)}

# For each planar loop, split into concentric circles around their own centre and count verts per circle.
circles = []
for r_ in ring_list:
    idxs = rings[r_["y"]]
    pts = np.array([[world[i].x, world[i].z] for i in idxs])
    # group by (z-centre guess): tank is above, barrel below; use connected radius clustering around candidate axes
    for zc_name, sel in (("upper", pts[:, 1] > 0.75), ("lower", pts[:, 1] <= 0.75)):
        p = pts[sel]
        if len(p) < 8:
            continue
        cz = (p[:, 1].max() + p[:, 1].min()) / 2
        rad = np.hypot(p[:, 0], p[:, 1] - cz)
        rr = Counter(np.round(rad, 2))
        best = [(float(k), int(v)) for k, v in rr.most_common(4) if v >= 8]
        if best:
            circles.append({"y": r_["y"], "group": zc_name, "axis_z": round(float(cz), 3), "radius:verts": best})
res["circles"] = circles
res["circle_vert_counts"] = Counter(v for c in circles for _, v in c["radius:verts"]).most_common(12)

# ------------------------------------------------------------------------------------------------- open borders
bedges = [e for e in bm.edges if e.is_boundary]
seen = set()
loops = []
vert_bedges = defaultdict(list)
for e in bedges:
    for v in e.verts:
        vert_bedges[v.index].append(e)
for e in bedges:
    if e.index in seen:
        continue
    stack = [e]
    seen.add(e.index)
    vs = set()
    n = 0
    while stack:
        cur = stack.pop()
        n += 1
        for v in cur.verts:
            vs.add(v.index)
            for o in vert_bedges[v.index]:
                if o.index not in seen:
                    seen.add(o.index)
                    stack.append(o)
    ws = [world[i] for i in vs]
    mn = [min(w[k] for w in ws) for k in range(3)]
    mx = [max(w[k] for w in ws) for k in range(3)]
    loops.append({"edges": n, "part": part_of_vert[next(iter(vs))], "world_center": [round((a + b) / 2, 3) for a, b in zip(mn, mx)],
                  "world_size": [round(b - a, 3) for a, b in zip(mn, mx)]})
loops.sort(key=lambda l: -l["edges"])
res["open_border_loops"] = loops

# ---------------------------------------------------------------------------------------------- stored normals
# Compare the stored corner normals with what Blender would compute from the sharp edges alone.
stored = np.array([c.vector[:] for c in me.corner_normals]) if hasattr(me, "corner_normals") else None
if stored is not None:
    cp = me.copy()
    if "custom_normal" in cp.attributes:
        cp.attributes.remove(cp.attributes["custom_normal"])
    cp.update()
    plain = np.array([c.vector[:] for c in cp.corner_normals])
    dots = np.clip((stored * plain).sum(axis=1), -1, 1)
    dev = np.degrees(np.arccos(dots))
    face_n = np.array([me.polygons[l.polygon_index if hasattr(l, "polygon_index") else 0].normal[:] for l in me.loops]) \
        if False else None
    res["normals"] = {"has_custom": me.has_custom_normals, "corners": int(len(dev)),
                      "deviation_from_plain_deg": pct(dev, (50, 90, 99, 100)),
                      "corners_changed_over_1deg": int((dev > 1).sum()), "corners_changed_over_5deg": int((dev > 5).sum())}
    # is a corner normal equal to its face normal (flat look) or blended (smooth look)?
    fn = np.repeat(np.array([p.normal[:] for p in me.polygons]), 3, axis=0)
    fd = np.degrees(np.arccos(np.clip((stored * fn).sum(axis=1), -1, 1)))
    res["normals"]["corner_vs_face_normal_deg"] = pct(fd, (25, 50, 75, 90, 99))
    res["normals"]["corners_equal_to_face_normal"] = int((fd < 0.5).sum())
    bpy.data.meshes.remove(cp)

# ------------------------------------------------------------------------------------------ placement and scale
ws = np.array([w[:] for w in world])
res["placement"] = {"world_min": [round(float(v), 4) for v in ws.min(axis=0)],
                    "world_max": [round(float(v), 4) for v in ws.max(axis=0)],
                    "world_size": [round(float(v), 4) for v in ws.max(axis=0) - ws.min(axis=0)],
                    "origin_world": [round(c, 4) for c in M.translation],
                    "object_rotation_deg": [round(math.degrees(a), 2) for a in ob.rotation_euler],
                    "object_scale": [round(s, 5) for s in ob.scale],
                    "local_size": [round(float(v), 4) for v in (np.array([v.co[:] for v in bm.verts]).max(axis=0) -
                                                                np.array([v.co[:] for v in bm.verts]).min(axis=0))]}

with open(os.path.join(out_dir, "analysis.json"), "w") as fh:
    json.dump(res, fh, indent=1, default=str)
with open(os.path.join(out_dir, "uv_tris.json"), "w") as fh:
    json.dump({"tris": [[[round(l[uv].uv.x, 5), round(l[uv].uv.y, 5)] for l in f.loops] for f in bm.faces],
               "island": [isl_of_face[f.index] for f in bm.faces],
               "part": [part_of_vert[f.verts[0].index] for f in bm.faces],
               "sharp_uv_edges": [[[round(l[uv].uv.x, 5), round(l[uv].uv.y, 5)],
                                   [round(l.link_loop_next[uv].uv.x, 5), round(l.link_loop_next[uv].uv.y, 5)]]
                                  for f in bm.faces for l in f.loops if not l.edge.smooth]}, fh)
bm.free()
print("ANALYSIS written", out_dir)
