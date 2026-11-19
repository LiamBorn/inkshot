# side-by-side + crops of a Figma render vs the reference band. python3 -I scripts/compare.py render.png ref_N.webp out_prefix
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
render, refp, outp = sys.argv[1:4]
r = Image.open(render).convert('RGB')
ref = Image.open(refp).convert('RGB').crop((0, 161, 2000, 1212)).resize((1920, 1009), Image.LANCZOS)
can = Image.new('RGB', (1920, 1080)); can.paste(ref, (0, 36))
# column crop side by side (x 540..1540)
a = r.crop((540, 0, 1540, 1080)); b = can.crop((540, 0, 1540, 1080))
sbs = Image.new('RGB', (2010, 1080), (255, 0, 255)); sbs.paste(a, (0, 0)); sbs.paste(b, (1010, 0)); sbs.save(outp + '_sbs.png')
# blend
Image.blend(r, can, 0.5).save(outp + '_blend.png')
for name, box in (('top', (540, 120, 1540, 600)), ('bottom', (540, 560, 1540, 1080))):
    a = r.crop(box); b = can.crop(box); w, h = a.size
    s = Image.new('RGB', (w, h * 2 + 6), (255, 0, 255)); s.paste(a, (0, 0)); s.paste(b, (0, h + 6)); s.save(outp + f'_{name}.png')
