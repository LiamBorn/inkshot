# Preview background + Reference for the standalone health-bar piece (frame 4: 180 HP with the red just-lost chunk).
# Piece = board region x 30..450, y 890..1050 (bottom-anchored mapping) -> 420 x 160.
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageFilter
import numpy as np
from img import inpaint
refdir, outdir = sys.argv[1], sys.argv[2]
im = Image.open(os.path.join(refdir, 'ref_4_weapon_panel_empty.webp')).convert('RGB')
def src_y(yb): return 1188 - (1080 - yb) / 0.96
box = tuple(int(round(v)) for v in (30 / 0.96, src_y(890), 450 / 0.96, src_y(1050)))
im.crop(box).resize((420, 160), Image.LANCZOS).save(os.path.join(outdir, 'health4_reference.png'))
a = np.asarray(im).astype(float)
m = np.zeros(a.shape[:2], bool); m[995:1138, 48:438] = True
sub = (slice(940, 1189), slice(0, 520))
f = a.copy(); f[sub] = inpaint(a[sub], m[sub], it=200, k=2)
out = Image.fromarray(np.clip(f, 0, 255).astype(np.uint8)).crop(box).resize((420, 160), Image.LANCZOS)
out.filter(ImageFilter.GaussianBlur(5)).save(os.path.join(outdir, 'health4_game_view.png'))
print('box', box)
