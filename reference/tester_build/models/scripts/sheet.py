# sheet.py: contact sheet of check renders. python3 scripts/sheet.py <out.jpg> <name,name,...> [frames=0,8,30] [root=check]
import sys, os
from PIL import Image, ImageDraw
out, names = sys.argv[1], sys.argv[2].split(",")
frames = [int(x) for x in (sys.argv[3] if len(sys.argv) > 3 else "0,8,30").split(",")]
root = sys.argv[4] if len(sys.argv) > 4 else "check"
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tw, th = 600, 338
sh = Image.new("RGB", (tw * len(frames), th * len(names)), (0, 0, 0)); d = ImageDraw.Draw(sh)
for r, n in enumerate(names):
    for c, f in enumerate(frames):
        p = os.path.join(here, root, n, f"f{f:05d}.jpg")
        if os.path.exists(p):
            im = Image.open(p); im.thumbnail((tw, th)); sh.paste(im, (c * tw, r * th))
        d.text((c * tw + 8, r * th + 6), f"{n} f{f}", fill=(255, 255, 0))
sh.save(out, quality=85); print(out)
