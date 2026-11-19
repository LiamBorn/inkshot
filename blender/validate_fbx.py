"""Re-import the exported FBX files in a clean Blender and check them against Roblox's import rules.

  Blender -b --factory-startup -P blender/validate_fbx.py -- <export dir>

Checks per mesh: one material, ≤ 20,000 triangles, one UV set, UVs inside 0..1, every texture present and ≤ 1024 px,
no side over 2048 studs; per file: every manifest part came back, at the manifest position (proves units + axes).
Writes <export dir>/IMPORT_CHECK.md and exits non-zero on failure.
"""
import json
import os
import sys

import bpy
import numpy as np

out_dir = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
with open(os.path.join(out_dir, "manifest.json")) as fh:
    manifest = json.load(fh)
expected = {p["name"]: p for p in manifest["parts"]}
C_R = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], np.float64)

lines, failures = ["# Tidewater FBX import check", ""], 0
for stem in ("Tidewater_Level", "Tidewater_Props", "Tidewater_Backdrop"):
    path = os.path.join(out_dir, stem + ".fbx")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    problems, tris_total, max_tris, pos_err = [], 0, 0, 0.0
    images = {}
    for o in meshes:
        me = o.data
        me.calc_loop_triangles()
        nt = len(me.loop_triangles)
        tris_total += nt
        max_tris = max(max_tris, nt)
        used = {p.material_index for p in me.polygons}
        if len(me.materials) != 1 or len(used) != 1:
            problems.append(f"{o.name}: {len(me.materials)} materials")
        if nt > 20000:
            problems.append(f"{o.name}: {nt} triangles")
        if len(me.uv_layers) != 1:
            problems.append(f"{o.name}: {len(me.uv_layers)} UV sets")
        elif len(me.loops):
            uv = np.zeros(len(me.loops) * 2)
            me.uv_layers[0].data.foreach_get("uv", uv)
            if uv.min() < -1e-4 or uv.max() > 1 + 1e-4:
                problems.append(f"{o.name}: UVs {uv.min():.4f}..{uv.max():.4f}")
        co = np.zeros(len(me.vertices) * 3)
        me.vertices.foreach_get("co", co)
        world = (np.array(o.matrix_world.to_3x3()) @ co.reshape(-1, 3).T).T + np.array(o.matrix_world.to_translation())
        ext = world.max(axis=0) - world.min(axis=0)
        if ext.max() > 2048:
            problems.append(f"{o.name}: {ext.max():.0f} studs long")
        centre = C_R @ ((world.max(axis=0) + world.min(axis=0)) / 2)
        e = expected.get(o.name)
        if e is None:
            problems.append(f"{o.name}: not in manifest")
        else:
            # an importer may keep the object's rotation (centre = oriented box) or bake it (centre = world box)
            err = min(float(np.linalg.norm(centre - np.array(e[k]))) for k in ("centre", "aabb_centre"))
            pos_err = max(pos_err, err)
        for m in me.materials:
            if m and m.use_nodes:
                for n in m.node_tree.nodes:
                    if n.type == 'TEX_IMAGE':
                        img = n.image
                        if img is None or not img.has_data and img.size[0] == 0:
                            problems.append(f"{o.name}: missing texture in {m.name}")
                        elif max(img.size) > 1024:
                            problems.append(f"{o.name}: texture {img.name} {img.size[0]}x{img.size[1]}")
                        else:
                            images[img.name] = tuple(img.size)
    missing = [n for n, p in expected.items() if p["set"] == stem and n not in {o.name for o in meshes}]
    if missing:
        problems.append(f"{len(missing)} manifest parts missing, e.g. {missing[:3]}")
    if pos_err > 0.05:
        problems.append(f"positions differ from the manifest by up to {pos_err:.3f} studs")
    failures += len(problems)
    lines += [f"## {stem}.fbx ({os.path.getsize(path) / 1e6:.1f} MB)", "",
              f"- meshes: {len(meshes)}, triangles: {tris_total:,} (largest mesh {max_tris:,}; Roblox limit 20,000)",
              f"- textures: {len(images)} images, largest {max((max(s) for s in images.values()), default=0)} px (limit 1024)",
              f"- worst position error vs. manifest: {pos_err:.4f} studs",
              "- problems: " + ("none" if not problems else ""), *[f"  - {p}" for p in problems[:40]], ""]
lines.append("**PASS**" if failures == 0 else f"**FAIL** ({failures} problems)")
with open(os.path.join(out_dir, "IMPORT_CHECK.md"), "w") as fh:
    fh.write("\n".join(lines) + "\n")
print("\n".join(lines))
sys.exit(0 if failures == 0 else 1)
