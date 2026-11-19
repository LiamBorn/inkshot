# Contact sheet: each image on dark grey + on a mid checker + its alpha alone, with grid lines for flipbooks.
#   python3 -I sheet.py out.png cell grid1,grid2,... img1 img2 ...
import sys, os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import pyenv  # noqa
from PIL import Image, ImageDraw
out = sys.argv[1]; cell = int(sys.argv[2]); grids = [int(g) for g in sys.argv[3].split(",")]
files = sys.argv[4:]
W = cell * 3 + 40; H = (cell + 30) * len(files) + 10
sheet = Image.new("RGB", (W, H), (30, 30, 34))
d = ImageDraw.Draw(sheet)
for i, f in enumerate(files):
    im = Image.open(f).convert("RGBA")
    im = im.resize((cell, int(cell * im.size[1] / im.size[0])), Image.LANCZOS) if im.size[0] >= im.size[1] else im.resize((int(cell * im.size[0] / im.size[1]), cell), Image.LANCZOS)
    y = 10 + i * (cell + 30)
    d.text((10, y), os.path.basename(f), fill=(220, 220, 220))
    y += 16
    # 1: on dark
    bg = Image.new("RGBA", (cell, cell), (24, 24, 28, 255)); bg.alpha_composite(im); sheet.paste(bg.convert("RGB"), (10, y))
    # 2: on checker
    ck = Image.new("RGBA", (cell, cell), (90, 90, 90, 255)); cd = ImageDraw.Draw(ck)
    s = 16
    for yy in range(0, cell, s):
        for xx in range(0, cell, s):
            if (xx // s + yy // s) % 2: cd.rectangle([xx, yy, xx + s - 1, yy + s - 1], fill=(150, 150, 150, 255))
    ck.alpha_composite(im); sheet.paste(ck.convert("RGB"), (20 + cell, y))
    # 3: alpha alone
    a = im.split()[3].convert("RGB"); sheet.paste(a, (30 + 2 * cell, y))
    g = grids[i] if i < len(grids) else 1
    if g > 1:
        for k in range(1, g):
            for x0 in (10, 20 + cell, 30 + 2 * cell):
                d.line([(x0 + k * cell / g, y), (x0 + k * cell / g, y + cell)], fill=(255, 0, 0))
                d.line([(x0, y + k * cell / g), (x0 + cell, y + k * cell / g)], fill=(255, 0, 0))
sheet.save(out)
print(out, sheet.size)
