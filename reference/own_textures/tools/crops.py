# Enlarged crops of chosen flipbook frames on dark grey (for looking only).
#   python3 -I crops.py <png> <grid> <frames comma> <cell px> <out>
import sys, os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
from PIL import Image
src, grid, frames, cell, out = sys.argv[1], int(sys.argv[2]), [int(x) for x in sys.argv[3].split(",")], int(sys.argv[4]), sys.argv[5]
im = Image.open(src).convert("RGBA")
W, H = im.size
fw, fh = W / grid, H / grid
sheet = Image.new("RGB", (cell * len(frames), cell), (28, 28, 32))
for i, f in enumerate(frames):
    r, c = divmod(f - 1, grid)
    crop = im.crop((round(c * fw), round(r * fh), round((c + 1) * fw), round((r + 1) * fh))).resize((cell, cell), Image.LANCZOS)
    bg = Image.new("RGBA", (cell, cell), (28, 28, 32, 255)); bg.alpha_composite(crop)
    sheet.paste(bg.convert("RGB"), (i * cell, 0))
sheet.save(out); print(out, sheet.size)
