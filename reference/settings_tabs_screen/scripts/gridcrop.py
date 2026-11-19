# usage: python3 scripts/gridcrop.py ref.webp x0 y0 x1 y1 scale out.png [step]
import sys
from PIL import Image, ImageDraw
p, x0, y0, x1, y1, sc, out = sys.argv[1], *map(int, sys.argv[2:7]), sys.argv[7]
step = int(sys.argv[8]) if len(sys.argv) > 8 else 10
im = Image.open(p).convert('RGB').crop((x0, y0, x1, y1))
im = im.resize(((x1-x0)*sc, (y1-y0)*sc), Image.NEAREST)
d = ImageDraw.Draw(im)
for x in range((x0//step+1)*step, x1, step):
    X = (x-x0)*sc
    col = (255, 0, 0) if x % (step*5) == 0 else (255, 255, 0)
    d.line([(X, 0), (X, 6 if x % (step*5) else 14)], fill=col, width=1)
    if x % (step*5) == 0: d.text((X+2, 2), str(x), fill=col)
for y in range((y0//step+1)*step, y1, step):
    Y = (y-y0)*sc
    col = (255, 0, 0) if y % (step*5) == 0 else (255, 255, 0)
    d.line([(0, Y), (6 if y % (step*5) else 14, Y)], fill=col, width=1)
    if y % (step*5) == 0: d.text((2, Y+2), str(y), fill=col)
im.save(out)
