# Clean, rectified map pictures for the MAP 1 / MAP 2 cards (vote avatar + names patch-filled, quad warped to a rectangle)
import sys, time
sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image
from scipy import ndimage
from patchfill import fill
A = np.asarray(Image.open('ref_pick_a_map.webp').convert('RGB')).astype(float)
def make(name, crop, holes, quad, out_w):
    x0, y0, x1, y1 = crop; P = A[y0:y1, x0:x1].copy(); m = np.zeros(P.shape[:2], bool)
    for a, b, c, d in holes: m[max(0, b - y0):d - y0, max(0, a - x0):c - x0] = True
    t = time.time(); F, n = fill(P, m, P=11, win=150); print(name, 'steps', n, round(time.time() - t, 1), 's')
    im = Image.fromarray(np.clip(F, 0, 255).astype(np.uint8))
    im.save(f'work/{name}_filled.png')
    (ul, ur, lr, ll) = [(px - x0, py - y0) for px, py in quad]
    qw = ((ur[0] - ul[0]) + (lr[0] - ll[0])) / 2; qh = ((ll[1] - ul[1]) + (lr[1] - ur[1])) / 2
    out_h = round(out_w * qh / qw)
    big = im.resize((im.width * 2, im.height * 2), Image.LANCZOS)
    q2 = [v * 2 for p in (ul, ll, lr, ur) for v in p]
    w = big.transform((out_w, out_h), Image.QUAD, q2, Image.BICUBIC)
    w.save(f'art/{name}.png'); print(name, w.size)
# inner quads inset ~3 px from the measured picture edges
make('map1_city', (343, 524, 770, 802), [(495, 572, 624, 698), (350, 744, 466, 800)],
     [(355, 531), (757, 527), (766, 778), (346, 798)], 820)
make('map2_cabins', (802, 532, 1200, 792), [(808, 737, 976, 789)],
     [(814, 540), (1187, 535), (1196, 769), (805, 788)], 820)
