# tools/sheet.py <dir> <prefix> <out.jpg> [cols=3] [cellw=640] — a contact sheet of rendered test frames, ordered by time
import sys, glob
from PIL import Image, ImageDraw
d, prefix, out = sys.argv[1], sys.argv[2], sys.argv[3]
cols = int(sys.argv[4]) if len(sys.argv) > 4 else 3
cw = int(sys.argv[5]) if len(sys.argv) > 5 else 640
fs = sorted(glob.glob(f"{d}/{prefix}_*.jpg"), key=lambda f: float(f.rsplit("_", 1)[1][:-4]))
ch = cw * 9 // 16
sheet = Image.new("RGB", (cw * cols, ch * ((len(fs) + cols - 1) // cols)), (0, 0, 0))
dr = ImageDraw.Draw(sheet)
for i, f in enumerate(fs):
    x, y = (i % cols) * cw, (i // cols) * ch
    sheet.paste(Image.open(f).resize((cw, ch)), (x, y))
    dr.rectangle([x, y, x + 70, y + 22], fill=(0, 0, 0)); dr.text((x + 4, y + 4), f.rsplit("_", 1)[1][:-4], fill=(255, 255, 0))
sheet.save(out, quality=85)
print(out, len(fs))
