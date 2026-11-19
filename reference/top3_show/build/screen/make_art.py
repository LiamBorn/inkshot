"""Effect pictures for the Top3 plates (t3-screen, 2026-10-21; reference/top3_show/build/screen/CHANGES.md).

  glint_mask.png   white silhouette of the goo plate art (sheet R1, 740 x 186 = the Goo picture's framing):
                   the F10 gloss glint's band shape (UiFx.Shine's rule: coloured art needs a white silhouette)
  glow_gold.png    F8: the soft radial gold glow behind the 1st plate (mock-up plates.js halo: 455 x 160 px,
                   rgba(255,214,40,.55) -> rgba(255,170,0,.18) at 60 % -> 0, closest-side ellipse), at 2x
  sparkle.png      R3: the 4-point sparkle (mock-up SPARK path) filled white, 128 x 128
  sparkle_rim.png  its 1.2-unit outline only, white (tinted with the tier colour by ImageColor3)

  python3 make_art.py <top3_figma_export dir>
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "art")
os.makedirs(OUT, exist_ok=True)
export = sys.argv[1]

# 1. glint mask: R1 of the 2x sheet (rects.txt "R1 0 0 370 93")
sheet = Image.open(os.path.join(export, "sheet.png")).convert("RGBA")
r1 = sheet.crop((0, 0, 740, 186))
alpha = r1.getchannel("A")
mask = Image.new("RGBA", r1.size, (255, 255, 255, 0))
mask.putalpha(alpha)
mask.save(os.path.join(OUT, "glint_mask.png"))

# 2. gold glow (2x of 455 x 160)
W, H = 910, 320
yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
t = np.sqrt(((xx + 0.5 - W / 2) / (W / 2)) ** 2 + ((yy + 0.5 - H / 2) / (H / 2)) ** 2)
stops = [(0.0, (255, 214, 40, 0.55)), (0.6, (255, 170, 0, 0.18)), (1.0, (255, 170, 0, 0.0))]
rgba = np.zeros((H, W, 4))
for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
    sel = (t >= t0) & (t <= t1)
    u = ((t - t0) / (t1 - t0))[sel]
    for ch in range(4):
        rgba[..., ch][sel] = c0[ch] + (c1[ch] - c0[ch]) * u
rgba[t > 1.0] = 0
out = rgba.copy()
out[..., 3] *= 255
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "glow_gold.png"))

# 3. sparkle: M0,-9 C1,-2 2,-1 9,0 C2,1 1,2 0,9 C-1,2 -2,1 -9,0 C-2,-1 -1,-2 0,-9Z (viewBox -10..10)
segs = [((0, -9), (1, -2), (2, -1), (9, 0)), ((9, 0), (2, 1), (1, 2), (0, 9)),
        ((0, 9), (-1, 2), (-2, 1), (-9, 0)), ((-9, 0), (-2, -1), (-1, -2), (0, -9))]
S, SS = 128, 4  # px, supersampling
k = S * SS / 22.0  # the mock-up draws the 20-unit box in 22 px (a 1-unit margin each side)
pts = []
for p0, p1, p2, p3 in segs:
    for i in range(48):
        u = i / 48
        a = (1 - u) ** 3
        b = 3 * (1 - u) ** 2 * u
        c = 3 * (1 - u) * u * u
        d = u ** 3
        x = a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0]
        y = a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]
        pts.append((S * SS / 2 + x * k, S * SS / 2 + y * k))
big = Image.new("L", (S * SS, S * SS), 0)
ImageDraw.Draw(big).polygon(pts, fill=255)
stroke = 1.2 * k / 2  # half the stroke width, supersampled px
r = max(1, int(round(stroke)))
size = 2 * r + 1
outer = big.filter(ImageFilter.MaxFilter(size))
inner = big.filter(ImageFilter.MinFilter(size))
fill = big.resize((S, S), Image.LANCZOS)
rim = Image.fromarray(np.clip(np.array(outer, dtype=np.int16) - np.array(inner, dtype=np.int16), 0, 255).astype(np.uint8)).resize((S, S), Image.LANCZOS)
for name, a in (("sparkle.png", fill), ("sparkle_rim.png", rim)):
    img = Image.new("RGBA", (S, S), (255, 255, 255, 0))
    img.putalpha(a)
    img.save(os.path.join(OUT, name))
for f in sorted(os.listdir(OUT)):
    im = Image.open(os.path.join(OUT, f))
    print(f, im.size, os.path.getsize(os.path.join(OUT, f)), "bytes")
