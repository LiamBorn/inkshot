#!/usr/bin/env python3
"""Cut planner.js's sprite sheet into one PNG per picture.

usage: slice.py SHEET.png SCALE "R1 x y w h;R2 ..." OUTDIR

Rects are in design px of the sheet; the sheet was exported at SCALE. Pictures wider or taller than
1024 px (Roblox's image limit) are scaled down. Identical pictures are uploaded once: the manifest maps
every key to the file that holds its pixels.
"""
import hashlib
import json
import os
import sys

from PIL import Image

sheet_path, scale, rects, outdir = sys.argv[1], float(sys.argv[2]), sys.argv[3], sys.argv[4]
os.makedirs(outdir, exist_ok=True)
sheet = Image.open(sheet_path).convert("RGBA")
manifest, seen = {}, {}
for entry in filter(None, rects.split(";")):
    key, x, y, w, h = entry.split()
    x, y, w, h = (float(v) for v in (x, y, w, h))
    box = (round(x * scale), round(y * scale), round((x + w) * scale), round((y + h) * scale))
    piece = sheet.crop(box)
    if piece.width > 1024 or piece.height > 1024:
        k = 1024 / max(piece.width, piece.height)
        piece = piece.resize((max(1, round(piece.width * k)), max(1, round(piece.height * k))), Image.LANCZOS)
    digest = hashlib.md5(piece.tobytes() + bytes(str(piece.size), "ascii")).hexdigest()
    if digest in seen:
        manifest[key] = seen[digest]
        continue
    name = key + ".png"
    piece.save(os.path.join(outdir, name))
    seen[digest] = name
    manifest[key] = name
with open(os.path.join(outdir, "manifest.json"), "w") as f:
    json.dump(manifest, f, indent=1)
print(json.dumps({"keys": len(manifest), "files": len(seen)}))
