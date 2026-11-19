#!/usr/bin/env python3
"""Put the reference's side view above the model's side render, with numbered marks on both (needs Pillow).

    review_sheet.py <reference.png> <x0,y0,x1,y1> <model_side.png> <manifest.json> <out.png> [marks.json]

<x0,y0,x1,y1>     the reference side view's box in the reference picture
<model_side.png>  download/preview/textured_side.png (or no_texture_side.png) from render_preview.py
<manifest.json>   export/manifest.json; its "reference_px" entry maps reference pixels onto the model
marks.json        optional list of findings, each placed by a reference-pixel position:
    [{"n": 2, "at": [319, 136], "ref": "second lens is dark", "model": "both lenses cyan"},
     {"n": 1, "at": [150, 175], "model": "black sliver in texture"},          # only on the model
     {"n": 5, "at": [361, 196], "ref": "double ring", "model": "single ring", "offset": [14, 34]}]
  "ref" labels the mark on the reference, "model" on the model; leave one out to mark only the other.
  "offset" moves a label (in sheet pixels) when two would overlap.

Without marks it is still the picture to review from: go part by part down both views. With marks it is the picture
to send with the findings, and again after the fixes to show each one done.
"""
import json
import sys

from PIL import Image, ImageDraw, ImageFont

PINK, CARD, PLATE, TEXT = (255, 70, 160), (30, 30, 34), (64, 66, 72), (240, 240, 244)
WIDTH = 1400


def font(size):
    for path in ("/System/Library/Fonts/Helvetica.ttc", "/Library/Fonts/Arial.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "C:/Windows/Fonts/arial.ttf"):
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            continue
    return ImageFont.load_default()


def main():
    if len(sys.argv) < 6:
        print(__doc__)
        return 2
    ref_path, box, side_path, manifest_path, out = sys.argv[1:6]
    marks = json.load(open(sys.argv[6])) if len(sys.argv) > 6 else []
    x0, y0, x1, y1 = (int(float(v)) for v in box.split(","))
    rp = json.load(open(manifest_path))["reference_px"]
    bb = rp["bbox"]

    ref = Image.open(ref_path).convert("RGB").crop((x0, y0, x1, y1))
    k = WIDTH / ref.width
    ref = ref.resize((WIDTH, int(ref.height * k)), Image.LANCZOS)

    side = Image.open(side_path).convert("RGBA")
    plate = Image.new("RGBA", side.size, PLATE + (255,))
    plate.alpha_composite(side)
    model = plate.convert("RGB")
    if model.width != WIDTH:
        model = model.resize((WIDTH, int(model.height * WIDTH / model.width)), Image.LANCZOS)
    # render_preview.py frames the side view on the bounding box's centre, 1.18 times the longest dimension wide
    longest = max(bb["x"][1] - bb["x"][0], bb["y"][1] - bb["y"][0], bb["width"])
    s = (WIDTH / 1.18) / longest
    cx, cy = (bb["x"][0] + bb["x"][1]) / 2, (bb["y"][0] + bb["y"][1]) / 2

    title_h, gap = 44, 10
    sheet = Image.new("RGB", (WIDTH, ref.height + model.height + gap + 2 * title_h), CARD)
    d = ImageDraw.Draw(sheet)
    big, small = font(26), font(22)
    d.text((14, 8), "Your reference (side view)", font=big, fill=TEXT)
    sheet.paste(ref, (0, title_h))
    top2 = title_h + ref.height + gap
    d.text((14, top2 + 8), "The model", font=big, fill=TEXT)
    sheet.paste(model, (0, top2 + title_h))

    def mark(px, py, n, label, offset):
        d.ellipse([px - 17, py - 17, px + 17, py + 17], outline=PINK, width=4)
        text = f"{n}  {label}".rstrip()
        tx, ty = px + offset[0], py + offset[1]
        w = d.textlength(text, font=small)
        tx = min(max(6, tx), WIDTH - w - 12)
        d.rectangle([tx - 6, ty - 3, tx + w + 6, ty + 27], fill=(20, 20, 24))
        d.text((tx, ty), text, font=small, fill=(255, 255, 255))

    for m in marks:
        ax, ay = m["at"]
        off = m.get("offset", [30, -34])
        if "ref" in m:
            mark((ax - x0) * k, (ay - y0) * k + title_h, m["n"], m["ref"], off)
        if "model" in m:
            mark(WIDTH / 2 + (ax - cx) * s, model.height / 2 + (ay - cy) * s + top2 + title_h, m["n"], m["model"], off)
    sheet.save(out)
    print("wrote", out, sheet.size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
