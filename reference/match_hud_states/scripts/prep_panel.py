# Preview background + Reference for the standalone weapon-panel piece (frame 4, out of ammo).
# Piece = board region x 1320..1900, y 815..1065 (bottom-anchored mapping) -> 580 x 250.
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageFilter
import numpy as np
from img import inpaint
refdir, outdir = sys.argv[1], sys.argv[2]
im = Image.open(os.path.join(refdir, 'ref_4_weapon_panel_empty.webp')).convert('RGB')
def src_y(yb): return 1188 - (1080 - yb) / 0.96
box = (1320 / 0.96, src_y(815), 1900 / 0.96, src_y(1065))
crop = im.crop(tuple(int(round(v)) for v in box))
crop.resize((580, 250), Image.LANCZOS).save(os.path.join(outdir, 'panel4_reference.png'))
a = np.asarray(im).astype(float)
m = np.zeros(a.shape[:2], bool)
for (x0, y0, x1, y1) in [(1792, 936, 1945, 990), (1402, 1005, 1585, 1115), (1572, 978, 1948, 1152), (1495, 1138, 2000, 1189)]:
    m[y0:y1, x0:x1] = True
sub = (slice(850, 1189), slice(1300, 2000))
f = a.copy(); f[sub] = inpaint(a[sub], m[sub], it=200, k=2)
out = Image.fromarray(np.clip(f, 0, 255).astype(np.uint8)).crop(tuple(int(round(v)) for v in box)).resize((580, 250), Image.LANCZOS)
out.filter(ImageFilter.GaussianBlur(5)).save(os.path.join(outdir, 'panel4_game_view.png'))
print('box', [round(v, 1) for v in box])
