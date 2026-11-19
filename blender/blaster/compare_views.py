#!/usr/bin/env python3
"""Lay the renders next to / over the reference (run after render_views.py; needs Pillow).

    python3 compare_views.py

Writes into reference/blaster_model/renders/:
- sheet.png    the model drawn like the reference sheet (side, top and front on the reference grey, with labels)
- compare.png  reference on top, model sheet underneath
- overlay.png  side + top: the model's outline drawn on the reference, so offsets show up as pixels
"""
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REF_DIR = os.path.join(ROOT, "reference", "blaster_model")
OUT = os.path.join(REF_DIR, "renders")
BG = (99, 99, 99)
REGIONS = {"side": (40, 60, 1320, 500), "top": (40, 580, 1320, 810), "front": (1340, 170, 1640, 700)}

ref = Image.open(os.path.join(REF_DIR, "gun_ref.png")).convert("RGB")
sheet = Image.new("RGB", ref.size, BG)
alphas = {}
for view, box in REGIONS.items():
    img = Image.open(os.path.join(OUT, f"{view}.png")).convert("RGBA")
    layer = Image.new("RGBA", img.size, BG + (255,))
    layer.alpha_composite(img)
    sheet.paste(layer.convert("RGB").crop(box), box[:2])
    a = Image.new("L", ref.size, 0)
    a.paste(img.getchannel("A").crop(box), box[:2])
    alphas[view] = a

# Copy the reference's labels so the two sheets read the same.
for box in [(600, 465, 780, 520), (600, 820, 780, 875), (1400, 820, 1580, 875)]:
    sheet.paste(ref.crop(box), box[:2])
sheet.save(os.path.join(OUT, "sheet.png"))

both = Image.new("RGB", (ref.width, ref.height * 2 + 10), (40, 40, 40))
both.paste(ref, (0, 0))
both.paste(sheet, (0, ref.height + 10))
both.save(os.path.join(OUT, "compare.png"))

over = ref.copy()
draw_mask = Image.new("L", ref.size, 0)
for view in ("side", "top", "front"):
    a = alphas[view].point(lambda p: 255 if p > 128 else 0)
    edge = ImageChops.subtract(a.filter(ImageFilter.MaxFilter(3)), a.filter(ImageFilter.MinFilter(3)))
    draw_mask = ImageChops.lighter(draw_mask, edge)
over.paste((255, 40, 200), (0, 0), draw_mask)
over.save(os.path.join(OUT, "overlay.png"))
print("wrote", [os.path.join(OUT, n) for n in ("sheet.png", "compare.png", "overlay.png")])
