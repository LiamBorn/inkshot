# Side-by-side: reference (game view as the centred band on a 1920x1080 board) vs Figma render. python3 -I scripts/compare.py <render.png> <out.png> [x0 y0 x1 y1]
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
r = Image.open(sys.argv[1]).convert('RGB').crop((0, 0, 1920, 1080)) if Image.open(sys.argv[1]).size[0] < 1930 else Image.open(sys.argv[1]).convert('RGB').resize((1920, 1080))
ref = Image.new('RGB', (1920, 1080), (0, 0, 0)); ref.paste(Image.open('art/reference.png').convert('RGB'), (0, 34))
s = Image.new('RGB', (1920, 2170), (255, 0, 255)); s.paste(ref, (0, 0)); s.paste(r, (0, 1090))
s.resize((960, 1085), Image.LANCZOS).save(sys.argv[2])
if len(sys.argv) > 3:
    x0, y0, x1, y1 = map(int, sys.argv[3:7]); a = ref.crop((x0, y0, x1, y1)); b = r.crop((x0, y0, x1, y1))
    z = Image.new('RGB', (a.width, a.height * 2 + 6), (255, 0, 255)); z.paste(a, (0, 0)); z.paste(b, (0, a.height + 6)); z.save(sys.argv[2].replace('.png', '_zoom.png'))
