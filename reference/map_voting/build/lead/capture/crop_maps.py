"""Crop the Studio map captures (build/captures/maps/raw/<view>.jpg, copied from screen_capture's tool-results JPGs)
to the vote card's picture shape (393 x 210, Figma Card Picture) and write:
  build/captures/maps/<view>.jpg                         - the record copy
  map_voting_figma_export/mappics/<view>.png             - 1024 x 547, served on 8901 for upload_image / Figma
Usage: python3 crop_maps.py [view=cx,cy,zoom ...]   (cx / cy: the crop centre as a fraction of the capture, default
0.5,0.5; zoom >= 1 crops tighter, default 1 = the largest card-shaped window)"""
import os
import sys
from PIL import Image

BUILD = "/Users/liamsantos/Roblox Splatoon/reference/map_voting/build/"
EXPORT = "/Users/liamsantos/Roblox Splatoon/reference/map_voting_figma_export/"
RAW = BUILD + "captures/maps/raw/"
ASPECT = 393 / 210
shift = dict(a.split("=") for a in sys.argv[1:])
sheet = []
os.makedirs(EXPORT + "mappics", exist_ok=True)
for name in sorted(os.listdir(RAW)):
    if not name.lower().endswith((".jpg", ".png")):
        continue
    view = os.path.splitext(name)[0]
    im = Image.open(RAW + name).convert("RGB")
    w, h = im.size
    if w / h > ASPECT:  # wider than the card: crop the sides
        cw, ch = round(h * ASPECT), h
    else:
        cw, ch = w, round(w / ASPECT)
    cx, cy, zoom = (list(map(float, shift[view].split(","))) + [1.0])[:3] if view in shift else (0.5, 0.5, 1.0)
    cw, ch = round(cw / zoom), round(ch / zoom)
    x0 = max(0, min(w - cw, round(cx * w - cw / 2)))
    y0 = max(0, min(h - ch, round(cy * h - ch / 2)))
    crop = im.crop((x0, y0, x0 + cw, y0 + ch))
    sheet.append((view, crop.resize((393 * 2, 210 * 2), Image.LANCZOS)))
    crop.save(BUILD + "captures/maps/%s.jpg" % view, quality=90)
    crop.resize((1024, round(1024 / ASPECT)), Image.LANCZOS).save(EXPORT + "mappics/%s.png" % view)
    print(view, im.size, "->", crop.size, "-> 1024 x %d" % round(1024 / ASPECT))
# a contact sheet at 2x card size, for a look before uploading
if sheet:
    cols = 2
    rows = (len(sheet) + cols - 1) // cols
    out = Image.new("RGB", (cols * 786 + (cols + 1) * 10, rows * 440 + (rows + 1) * 10), (30, 30, 40))
    for i, (view, im) in enumerate(sheet):
        out.paste(im, (10 + (i % cols) * 796, 10 + (i // cols) * 450))
    out.save(BUILD + "captures/maps/contact_sheet.jpg", quality=88)
    print("contact sheet:", [v for v, _ in sheet])
