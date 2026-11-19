#!/usr/bin/env python3
"""Lay the model's side render, see-through, over the reference's side view (needs Pillow).

    overlay_reference.py <reference.png> <x0,y0,x1,y1> <model_side.png> <manifest.json> <out.png> [zoom]

<x0,y0,x1,y1>     the reference side view's box in the reference picture
<model_side.png>  download/preview/textured_side.png (or no_texture_side.png) from render_preview.py
<manifest.json>   export/manifest.json; its "reference_px" entry maps reference pixels onto the model
zoom              how much to enlarge the reference (default 2)

The review sheet puts the two views one above the other, which shows wrong shapes and colours. This picture puts
them on top of each other, which shows wrong POSITIONS: a part 10 px too far forward, a handle that is too short.
Read it before the part-by-part look. A reference drawn in perspective will not line up everywhere; parts on the
near side sit lower or higher than the model's by (distance out from the middle) x sin(camera height angle), which
is itself the way to measure that angle (see pitfalls.md, "Reading the reference").
"""
import json
import sys

from PIL import Image


def main():
    if len(sys.argv) < 6:
        print(__doc__)
        return 2
    ref_path, box, side_path, manifest_path, out = sys.argv[1:6]
    zoom = float(sys.argv[6]) if len(sys.argv) > 6 else 2.0
    x0, y0, x1, y1 = (int(float(v)) for v in box.split(","))
    bb = json.load(open(manifest_path))["reference_px"]["bbox"]

    ref = Image.open(ref_path).convert("RGB").crop((x0, y0, x1, y1))
    base = ref.resize((int(ref.width * zoom), int(ref.height * zoom)), Image.LANCZOS).convert("RGBA")
    side = Image.open(side_path).convert("RGBA")
    # render_preview.py frames the side view on the bounding box's centre, 1.18 times the longest dimension wide
    longest = max(bb["x"][1] - bb["x"][0], bb["y"][1] - bb["y"][0], bb["width"])
    s = (side.width / 1.18) / longest                      # render pixels per reference pixel
    cx, cy = (bb["x"][0] + bb["x"][1]) / 2, (bb["y"][0] + bb["y"][1]) / 2
    model = side.resize((int(side.width / s * zoom), int(side.height / s * zoom)), Image.LANCZOS)
    model.putalpha(model.split()[3].point(lambda v: int(v * 0.45)))
    base.alpha_composite(model, (int((cx - side.width / 2 / s - x0) * zoom), int((cy - side.height / 2 / s - y0) * zoom)))
    base.convert("RGB").save(out)
    print("wrote", out, base.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
