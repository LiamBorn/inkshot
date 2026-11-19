# cropsheet.py <out.jpg> <cols> <thumbw> <x0,y0,x1,y1 as fractions> files...
import sys
from PIL import Image, ImageDraw
out, cols, tw = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
fx0, fy0, fx1, fy1 = map(float, sys.argv[4].split(","))
files = sys.argv[5:]
ims = []
for f in files:
    im = Image.open(f).convert("RGB")
    w, h = im.size
    ims.append(im.crop((int(fx0*w), int(fy0*h), int(fx1*w), int(fy1*h))))
w, h = ims[0].size
th = int(h * tw / w)
rows = (len(ims) + cols - 1) // cols
sheet = Image.new("RGB", (cols * tw, rows * (th + 16)), (40, 40, 40))
d = ImageDraw.Draw(sheet)
for i, (f, im) in enumerate(zip(files, ims)):
    x, y = (i % cols) * tw, (i // cols) * (th + 16)
    sheet.paste(im.resize((tw, th)), (x, y + 16))
    d.text((x + 4, y + 2), f.split("/")[-1], fill=(255, 255, 0))
sheet.save(out, quality=85)
print(sheet.size)
