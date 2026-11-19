# Figma export vs a preview still: mean difference, plus a side-by-side and a stacked zoom of a region
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageChops
import numpy as np
a = Image.open(sys.argv[1]).convert('RGB'); b = Image.open(sys.argv[2]).convert('RGB').resize(a.size)
d = np.asarray(ImageChops.difference(a, b)).astype(float)
print('mean diff', round(d.mean(), 2), '/ 255')
out = sys.argv[3]
if len(sys.argv) > 4:
    x0, y0, x1, y1 = [int(v) for v in sys.argv[4].split(',')]; z = float(sys.argv[5]) if len(sys.argv) > 5 else 1
    A, B = a.crop((x0, y0, x1, y1)), b.crop((x0, y0, x1, y1)); w, h = A.size
    im = Image.new('RGB', (w, h * 2 + 6), (255, 0, 255)); im.paste(A, (0, 0)); im.paste(B, (0, h + 6))
    im.resize((int(im.size[0] * z), int(im.size[1] * z))).save(out)
else:
    im = Image.new('RGB', (1920, 2170), (255, 0, 255)); im.paste(a, (0, 0)); im.paste(b, (0, 1090)); im.resize((960, 1085)).save(out)
