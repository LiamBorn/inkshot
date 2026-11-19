"""Check a finished game model against the build rules and print one line per check.

    Blender -b --factory-startup --disable-autoexec <model.blend> -P verify_model.py -- <ModelName> [budget] [model.fbx]

Read-only: nothing is saved. Lines start with CHECK PASS, CHECK WARN or CHECK FAIL. A FAIL means the model does not
meet a rule the user cares about; fix the cause in build_<model>.py and rebuild rather than patching the mesh.
The same results are written next to the .blend as verify.json.
"""
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector, kdtree

args = sys.argv[sys.argv.index("--") + 1:]
name = args[0]
budget = int(args[1]) if len(args) > 1 and args[1].isdigit() else None
fbx = next((a for a in args[1:] if a.lower().endswith(".fbx")), None)
STUDS_PER_M = 3.5
results = []


def check(level, text, **data):
    results.append({"level": level, "text": text, **data})
    print(f"CHECK {level} {text}")


ob = bpy.data.objects.get(name)
if ob is None or ob.type != 'MESH':
    check("FAIL", f"no mesh object called {name}")
    sys.exit(1)
me = ob.data
me.calc_loop_triangles()
tris = len(me.loop_triangles)

# --- triangles
if budget:
    check("PASS" if tris <= budget else "FAIL", f"{tris} triangles (budget {budget})", triangles=tris)
else:
    check("PASS", f"{tris} triangles, {len(me.vertices)} vertices", triangles=tris)
sides = {len(p.vertices) for p in me.polygons}
check("PASS" if sides == {3} else "WARN", "every face is a triangle" if sides == {3} else f"faces have {sorted(sides)} sides")

# --- one object, one material, one UV map, no modifiers, transforms applied
check("PASS" if not ob.modifiers else "FAIL", "no modifiers left on the game mesh" if not ob.modifiers
      else f"modifiers still on the mesh: {[m.type for m in ob.modifiers]}")
mats = [m.name for m in me.materials if m]
check("PASS" if len(mats) == 1 else "FAIL", f"one material ({mats[0]})" if len(mats) == 1 else f"{len(mats)} materials: {mats}")
check("PASS" if len(me.uv_layers) == 1 else "FAIL", f"{len(me.uv_layers)} UV map(s): {[u.name for u in me.uv_layers]}")
clean = (ob.location.length < 1e-6 and max(abs(a) for a in ob.rotation_euler) < 1e-6
         and all(abs(s - 1) < 1e-6 for s in ob.scale))
check("PASS" if clean else "FAIL", "transforms applied (location 0, rotation 0, scale 1)" if clean
      else f"transforms not applied: loc {tuple(ob.location)}, scale {tuple(ob.scale)}")

# --- exact left/right symmetry
kd = kdtree.KDTree(len(me.vertices))
for v in me.vertices:
    kd.insert(v.co, v.index)
kd.balance()
gaps = [kd.find(Vector((-v.co.x, v.co.y, v.co.z)))[2] for v in me.vertices]
lonely = sum(1 for g in gaps if g > 1e-6)
check("PASS" if lonely == 0 else "FAIL", "exactly mirrored left to right" if lonely == 0
      else f"{lonely} vertices have no mirror partner (worst gap {max(gaps) * STUDS_PER_M:.4f} studs)")

# --- edges: crisp chamfers show up as a healthy share of hard edges; rounded bevels show up as almost none
bm = bmesh.new()
bm.from_mesh(me)
hard = sum(1 for e in bm.edges if not e.smooth)
share = hard / max(1, len(bm.edges))
check("PASS" if share > 0.15 else "WARN", f"{hard} of {len(bm.edges)} edges are hard ({share:.0%})"
      + ("" if share > 0.15 else ": too few for a chamfered model, edges may be rounded or not marked"))
soft_but_steep = sum(1 for e in bm.edges if e.smooth and len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(31))
check("PASS" if soft_but_steep == 0 else "FAIL", "every edge over 30 degrees is hard" if soft_but_steep == 0
      else f"{soft_but_steep} edges over 30 degrees are still smooth")
flat = sum(1 for f in bm.faces if not f.smooth)
check("PASS" if flat == 0 else "WARN", "all faces smooth-shaded (hard edges do the splitting)" if flat == 0
      else f"{flat} faces are flat-shaded")
multi = sum(1 for e in bm.edges if len(e.link_faces) > 2)
check("PASS" if multi <= 12 else "FAIL", f"{multi} edges join 3 or more faces"
      + ("" if multi <= 12 else ": the fuse left junk, usually from chamfers too wide for a part or coincident faces"))

# --- UVs: inside 0-1, no overlaps
uv = bm.loops.layers.uv.active
if uv is None:
    check("FAIL", "no UV data")
else:
    us = [l[uv].uv.x for f in bm.faces for l in f.loops]
    vs = [l[uv].uv.y for f in bm.faces for l in f.loops]
    inside = min(us) >= -1e-4 and max(us) <= 1 + 1e-4 and min(vs) >= -1e-4 and max(vs) <= 1 + 1e-4
    check("PASS" if inside else "FAIL", "UVs inside the 0-1 square" if inside
          else f"UVs outside 0-1: u {min(us):.3f}..{max(us):.3f}, v {min(vs):.3f}..{max(vs):.3f}")
    key = lambda l: (round(l[uv].uv.x, 5), round(l[uv].uv.y, 5))  # noqa: E731
    island = {}
    adj = {f.index: [] for f in bm.faces}
    for e in bm.edges:
        if len(e.link_faces) == 2:
            f0, f1 = e.link_faces
            a = {l.vert.index: key(l) for l in f0.loops if l.vert in e.verts}
            b = {l.vert.index: key(l) for l in f1.loops if l.vert in e.verts}
            if a == b:
                adj[f0.index].append(f1.index)
                adj[f1.index].append(f0.index)
    n_islands = 0
    for f in bm.faces:
        if f.index in island:
            continue
        stack = [f.index]
        island[f.index] = n_islands
        while stack:
            cur = stack.pop()
            for o in adj[cur]:
                if o not in island:
                    island[o] = n_islands
                    stack.append(o)
        n_islands += 1
    N = 1024
    owner = np.full((N, N), -1, dtype=np.int32)
    clash = np.zeros((N, N), dtype=bool)
    for f in bm.faces:
        p = np.array([[l[uv].uv.x * N, l[uv].uv.y * N] for l in f.loops])
        x0, y0 = np.clip(np.floor(p.min(axis=0)).astype(int), 0, N - 1)
        x1, y1 = np.clip(np.ceil(p.max(axis=0)).astype(int), 0, N - 1)
        d = (p[1, 1] - p[2, 1]) * (p[0, 0] - p[2, 0]) + (p[2, 0] - p[1, 0]) * (p[0, 1] - p[2, 1])
        if abs(d) < 1e-12:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        a = ((p[1, 1] - p[2, 1]) * (xs - p[2, 0]) + (p[2, 0] - p[1, 0]) * (ys - p[2, 1])) / d
        b = ((p[2, 1] - p[0, 1]) * (xs - p[2, 0]) + (p[0, 0] - p[2, 0]) * (ys - p[2, 1])) / d
        hit = (a >= 0) & (b >= 0) & (1 - a - b >= 0)
        sub = owner[y0:y1 + 1, x0:x1 + 1]
        clash[y0:y1 + 1, x0:x1 + 1] |= hit & (sub >= 0) & (sub != island[f.index])
        sub[hit & (sub < 0)] = island[f.index]
    overlap = float(clash.mean())
    cover = float((owner >= 0).mean())
    check("PASS" if overlap < 1e-4 else "FAIL", f"no UV overlaps ({n_islands} texture pieces, {cover:.0%} of the square used)"
          if overlap < 1e-4 else f"UV pieces overlap on {overlap:.2%} of the texture", islands=n_islands, coverage=round(cover, 3))
bm.free()

# --- textures
imgs = {n.label or n.image.name: n.image for m in me.materials if m and m.use_nodes for n in m.node_tree.nodes
        if n.type == 'TEX_IMAGE' and n.image}
if not imgs:
    check("WARN", "no textures on the material (fine for the no-texture file)")
else:
    unpacked = [i.name for i in imgs.values() if not i.packed_file]
    sizes = sorted({tuple(i.size) for i in imgs.values()})
    check("PASS" if len(imgs) == 4 else "WARN", f"{len(imgs)} texture maps: {sorted(i.name for i in imgs.values())}, sizes {sizes}")
    check("PASS" if not unpacked else "FAIL", "all textures packed inside the .blend" if not unpacked
          else f"textures not packed (they will go missing when the file is moved): {unpacked}")

# --- size and attachment points
ws = [ob.matrix_world @ v.co for v in me.vertices]
size = [(max(w[i] for w in ws) - min(w[i] for w in ws)) * STUDS_PER_M for i in range(3)]
check("PASS", f"size in studs: {size[1]:.2f} long, {size[2]:.2f} tall, {size[0]:.2f} wide", size_studs=[round(s, 3) for s in size])
empties = sorted(o.name for o in bpy.data.objects if o.type == 'EMPTY')
check("PASS" if "Muzzle" in empties or "Grip" in empties else "WARN", f"attachment points: {empties or 'none'}")

# --- the exported FBX, re-imported
if fbx:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=fbx)
    new = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    if len(new) != 1:
        check("FAIL", f"the FBX holds {len(new)} meshes, expected 1")
    else:
        o = new[0]
        o.data.calc_loop_triangles()
        wsf = [o.matrix_world @ v.co for v in o.data.vertices]
        long_ = max(max(w[i] for w in wsf) - min(w[i] for w in wsf) for i in range(3))
        tex = sorted(n.image.name for m in o.data.materials if m and m.use_nodes for n in m.node_tree.nodes
                     if n.type == 'TEX_IMAGE' and n.image)
        ok = len(o.data.loop_triangles) == tris and abs(long_ - max(size)) < 0.01 and len(o.data.materials) == 1
        check("PASS" if ok else "FAIL", f"FBX re-imports as {len(o.data.loop_triangles)} triangles, {long_:.2f} studs long, "
              f"{len(o.data.materials)} material, textures {tex}")

worst = "FAIL" if any(r["level"] == "FAIL" for r in results) else ("WARN" if any(r["level"] == "WARN" for r in results) else "PASS")
print(f"CHECK SUMMARY {worst}: {sum(r['level'] == 'PASS' for r in results)} passed, "
      f"{sum(r['level'] == 'WARN' for r in results)} warnings, {sum(r['level'] == 'FAIL' for r in results)} failed")
if bpy.data.filepath:
    with open(os.path.join(os.path.dirname(bpy.data.filepath), "verify.json"), "w") as fh:
        json.dump({"model": name, "summary": worst, "checks": results}, fh, indent=1)
