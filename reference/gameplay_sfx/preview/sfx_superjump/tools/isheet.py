# Contact sheet of frames by index: python3 tools/isheet.py <dir> <first> <last> <step> <out.jpg> [cols=6] [cellW=320]
import os, sys
from PIL import Image, ImageDraw
d, a, b, s, out = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
cols = int(sys.argv[6]) if len(sys.argv) > 6 else 6; cw = int(sys.argv[7]) if len(sys.argv) > 7 else 320
idx = list(range(a, b + 1, s)); ch = cw * 9 // 16
sh = Image.new("RGB", (cols * cw, ((len(idx) + cols - 1) // cols) * (ch + 16)), (30, 30, 30))
dr = ImageDraw.Draw(sh)
for k, i in enumerate(idx):
    p = os.path.join(d, f"f{i:05d}.jpg")
    if not os.path.exists(p): continue
    im = Image.open(p).resize((cw, ch)); x, y = (k % cols) * cw, (k // cols) * (ch + 16)
    sh.paste(im, (x, y + 16)); dr.text((x + 4, y + 2), str(i), fill=(255, 255, 0))
sh.save(out, quality=85)
