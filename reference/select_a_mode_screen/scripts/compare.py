# Side-by-side: reference (top, game view placed on a 1920x1080 board as the centred band) vs Figma render (bottom).
# python3 -I scripts/compare.py <render.png> <out.png>
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
r = Image.open(sys.argv[1]).convert('RGB').resize((1920, 1080))
ref = Image.new('RGB', (1920, 1080), (0, 0, 0)); ref.paste(Image.open('art/reference.png').convert('RGB'), (0, 34))
s = Image.new('RGB', (1920, 2170), (255, 0, 255)); s.paste(ref, (0, 0)); s.paste(r, (0, 1090))
s.resize((960, 1085), Image.LANCZOS).save(sys.argv[2])
if len(sys.argv) > 3:   # zoom crops: x0 y0 x1 y1 (board px)
    x0, y0, x1, y1 = map(int, sys.argv[3:7]); a = ref.crop((x0, y0, x1, y1)); b = r.crop((x0, y0, x1, y1))
    z = Image.new('RGB', (a.width * 2 + 10, a.height), (255, 0, 255)); z.paste(a, (0, 0)); z.paste(b, (a.width + 10, 0)); z.save(sys.argv[2].replace('.png', '_zoom.png'))
