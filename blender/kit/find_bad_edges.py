"""Say which source parts cause the junk a fuse left behind.

    Blender -b --factory-startup --disable-autoexec <model.blend> -P find_bad_edges.py -- <ModelName> [manifest.json]

Read-only. Finds the game mesh's open edges and edges that join three or more faces (bolts and other detail pieces
have open backs by design, so only the body is checked), groups them into spots, and for each spot names the
source parts whose bounding boxes it lies in. Two parts named together at a spot usually share a face plane or
were cut by the same cutter; one part alone usually has a chamfer too wide for it. See references/pitfalls.md.
With the manifest it also prints where each cluster is in reference pixels (x along the gun, y down, and the
distance out from the centre plane) and how long its edges are, which is what tells a facet-line sliver (edges
under a tenth of a pixel, at one height on a round part) from a real overlap.
"""
import sys
from collections import Counter, defaultdict

import bmesh
import bpy
from mathutils import Vector

_args = sys.argv[sys.argv.index("--") + 1:]
name = _args[0]
ref = None
if len(_args) > 1:
    import json
    ref = json.load(open(_args[1])).get("reference_px")
ob = bpy.data.objects[name]
bm = bmesh.new()
bm.from_mesh(ob.data)
bm.verts.ensure_lookup_table()

# the body is the largest connected piece
seen, pieces = set(), []
for v in bm.verts:
    if v.index in seen:
        continue
    stack, piece = [v], []
    seen.add(v.index)
    while stack:
        cur = stack.pop()
        piece.append(cur.index)
        for e in cur.link_edges:
            o = e.other_vert(cur)
            if o.index not in seen:
                seen.add(o.index)
                stack.append(o)
    pieces.append(piece)
body = set(max(pieces, key=len))

parts = []
for o in bpy.data.objects:
    if o.type == 'MESH' and any(c.name in (f"{name}_Shell", f"{name}_Detail") for c in o.users_collection):
        ws = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = Vector([min(w[i] for w in ws) for i in range(3)])
        hi = Vector([max(w[i] for w in ws) for i in range(3)])
        parts.append((o.name, lo, hi))
if not parts:
    print("BAD no source parts in this file (look for the collections <Model>_Shell and <Model>_Detail)")

size = max(ob.dimensions)
cell = size / 40.0  # spots about 1/40 of the model's length across
pad = size / 400.0
spots = defaultdict(lambda: {"open": 0, "multi": 0, "parts": Counter(), "mids": [], "lens": []})
for e in bm.edges:
    if e.verts[0].index not in body:
        continue
    n = len(e.link_faces)
    if n == 2:
        continue
    mid = (e.verts[0].co + e.verts[1].co) / 2
    key = (round(abs(mid.x) / cell), round(mid.y / cell), round(mid.z / cell))
    s = spots[key]
    s["open" if n == 1 else "multi"] += 1
    s["mids"].append(mid.copy())
    s["lens"].append(e.calc_length())
    for pname, lo, hi in parts:
        if all(lo[i] - pad <= (abs(mid[i]) if i == 0 and lo[0] > 0 else mid[i]) <= hi[i] + pad for i in range(3)) or \
           all(lo[i] - pad <= mid[i] <= hi[i] + pad for i in range(3)):
            s["parts"][pname.rstrip("LR") if pname[-1:] in "LR" and pname[:-1] + ("R" if pname[-1] == "L" else "L")
                       in {p[0] for p in parts} else pname] += 1

total_open = sum(s["open"] for s in spots.values())
total_multi = sum(s["multi"] for s in spots.values())
print(f"BAD {name}: {total_open} open edges and {total_multi} edges joining 3+ faces in the body, in {len(spots)} spots")
by_parts = defaultdict(lambda: [0, 0, [], []])
for s in spots.values():
    names = tuple(sorted(p for p, c in s["parts"].items() if c >= max(1, (s["open"] + s["multi"]) // 2)))
    by_parts[names][0] += s["open"]
    by_parts[names][1] += s["multi"]
    by_parts[names][2] += s["mids"]
    by_parts[names][3] += s["lens"]
for names, (o_, m_, mids, lens) in sorted(by_parts.items(), key=lambda kv: -(kv[1][0] + kv[1][1])):
    print(f"BAD   {o_ + m_:4d} edges ({o_} open, {m_} 3+)  at: {', '.join(names) or 'no source part found'}")
    if ref:
        K, (gx, gy) = ref["metres_per_px"], ref["grip_xy"]
        where = Counter((round(m.y / K + gx), round(gy - m.z / K), round(abs(m.x) / K)) for m in mids)
        top = ", ".join(f"x {x} y {y} out {a} (x{c})" for (x, y, a), c in where.most_common(4))
        print(f"BAD        where: {top} | edge length {min(lens) / K:.2f} to {max(lens) / K:.2f} px")
bm.free()
