"""Find the texture pieces behind a spot on the model, and save that corner of the colour map enlarged. Read-only.

    Blender -b --factory-startup --disable-autoexec <model.blend> -P probe_texture.py -- \
        <ModelName> <manifest.json> <out.png> <x0> <x1> <y0> <y1> <out0> <out1>

<x0> <x1> <y0> <y1>   a box in reference-picture pixels (the numbers the build script uses)
<out0> <out1>         how far out from the centre plane to look, in px (0 200 for the whole left half)

Use it when a close-up shows a flaw in the texture (a dark band, a ragged edge) and you need to know whether the
bake is wrong or the texture is just coarse there. It prints every face in the box with the way it faces, its
size and where its three corners sit in the texture (in texture pixels, y down), then saves the part of
<ModelName>_ColorMap that those faces use, enlarged eight times with no smoothing (less if the box is so wide
that its faces are spread over the texture: narrow the box to one side of one part).

What to read from it:
- A face 20 reference px across that covers 12 texture pixels has 0.6 texture pixels per px: anything on it
  narrower than about 3 px cannot come out sharp.
- Two faces of different colours whose texture corners are under one texture pixel apart will bleed into each
  other. That happens where a raised plate's end face is seen edge-on by the piece's projection (see pitfalls.md,
  "A dark band across a small light plate").
"""
import json
import sys

import bmesh
import bpy
import numpy as np

a = sys.argv[sys.argv.index("--") + 1:]
name, manifest_path, out = a[0], a[1], a[2]
x0, x1, y0, y1, o0, o1 = (float(v) for v in a[3:9])
ref = json.load(open(manifest_path))["reference_px"]
K = ref["metres_per_px"]
gx, gy = ref["grip_xy"]

img = bpy.data.images[name + "_ColorMap"]
W, H = img.size
bm = bmesh.new()
bm.from_mesh(bpy.data.objects[name].data)
uv = bm.loops.layers.uv.active
us, vs, n = [], [], 0
for f in bm.faces:
    c = f.calc_center_median()
    px, py, po = c.y / K + gx, gy - c.z / K, c.x / K
    if not (x0 <= px <= x1 and y0 <= py <= y1 and o0 <= po <= o1):
        continue
    corners = [(l[uv].uv.x * W, (1.0 - l[uv].uv.y) * H) for l in f.loops]
    us += [p[0] for p in corners]
    vs += [p[1] for p in corners]
    n += 1
    print("PROBE face at x %.0f y %.0f out %.0f | faces out %+.2f up %+.2f forward %+.2f | %.1f px2 | texture %s"
          % (px, py, po, f.normal.x, f.normal.z, -f.normal.y, f.calc_area() / K / K,
             " ".join("(%.1f, %.1f)" % p for p in corners)))
bm.free()
if not n:
    print("PROBE no faces in that box")
else:
    pad = 6
    u0, u1 = max(0, int(min(us)) - pad), min(W, int(max(us)) + pad + 1)
    v0, v1 = max(0, int(min(vs)) - pad), min(H, int(max(vs)) + pad + 1)
    px = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)[::-1]      # row 0 at the top
    z = 8 if max(u1 - u0, v1 - v0) <= 128 else 4 if max(u1 - u0, v1 - v0) <= 256 else 1  # a wide box: narrow it
    crop = np.repeat(np.repeat(px[v0:v1, u0:u1], z, axis=0), z, axis=1)[::-1]  # back to bottom-up for Blender
    o = bpy.data.images.new("probe", crop.shape[1], crop.shape[0], alpha=True)
    o.pixels.foreach_set(crop.ravel())
    o.filepath_raw, o.file_format = out, 'PNG'
    o.save()
    print("PROBE %d faces; texture box x %d-%d y %d-%d of %dx%d; wrote %s (%dx)" % (n, u0, u1, v0, v1, W, H, out, z))
