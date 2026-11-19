# side-by-side / stacked comparison: Figma render vs the reference mapped to the board (debug view)
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
shot = Image.open(sys.argv[1]).convert('RGB'); out = sys.argv[2]
ref = Image.open('art/reference.png').convert('RGB')
canvas = Image.new('RGB', (1920, 1080), (0, 0, 0)); canvas.paste(ref, (0, 36))
crop = sys.argv[3] if len(sys.argv) > 3 else None
if crop:
    b = tuple(int(v) for v in crop.split(','))
    a1, a2 = shot.crop(b), canvas.crop(b)
    W, H = a1.size; im = Image.new('RGB', (W, H * 2 + 6), (255, 0, 255)); im.paste(a1, (0, 0)); im.paste(a2, (0, H + 6))
    z = float(sys.argv[4]) if len(sys.argv) > 4 else 1
    if z != 1: im = im.resize((int(im.size[0] * z), int(im.size[1] * z)), Image.LANCZOS)
    im.save(out)
else:
    im = Image.new('RGB', (1920, 1080 * 2 + 10), (255, 0, 255)); im.paste(shot, (0, 0)); im.paste(canvas, (0, 1090))
    im.resize((960, 1085)).save(out)
