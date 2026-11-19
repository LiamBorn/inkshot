import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
# crop.py src dst x0 y0 x1 y1 scale
src, dst = sys.argv[1], sys.argv[2]; x0, y0, x1, y1, k = map(float, sys.argv[3:8])
im = Image.open(src).convert('RGB').crop((int(x0), int(y0), int(x1), int(y1)))
im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS); im.save(dst); print(dst, im.size)
