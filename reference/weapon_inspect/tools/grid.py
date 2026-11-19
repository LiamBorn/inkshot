#!/usr/bin/env python3
# grid.py <out.jpg> <cols> <cellW> <img1> <img2> ...   : a labelled contact sheet of stills (label = file name tail)
import sys, os
from PIL import Image, ImageDraw
out, cols, cw = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); files = sys.argv[4:]
ims = [Image.open(f).convert("RGB") for f in files]
ch = int(cw * ims[0].height / ims[0].width); rows = (len(ims) + cols - 1) // cols
sheet = Image.new("RGB", (cols * cw, rows * (ch + 22)), (14, 16, 30)); d = ImageDraw.Draw(sheet)
for i, (f, im) in enumerate(zip(files, ims)):
    x, y = (i % cols) * cw, (i // cols) * (ch + 22)
    sheet.paste(im.resize((cw, ch), Image.LANCZOS), (x, y + 22))
    d.text((x + 6, y + 5), os.path.basename(f).rsplit(".", 1)[0], fill=(255, 220, 90))
sheet.save(out, quality=88); print(out, sheet.size)
