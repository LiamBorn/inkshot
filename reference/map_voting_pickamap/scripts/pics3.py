import sys, time
sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image
from patchfill import fill
A = np.asarray(Image.open('ref_pick_a_map.webp').convert('RGB')).astype(float)
def run(crop, passes):
    x0, y0, x1, y1 = crop; P = A[y0:y1, x0:x1].copy()
    for holes, kw in passes:
        m = np.zeros(P.shape[:2], bool)
        for a, b, c, d in holes: m[max(0, b - y0):d - y0, max(0, a - x0):c - x0] = True
        t = time.time(); P, n = fill(P, m, **kw); print(kw, 'steps', n, round(time.time() - t, 1), 's')
    return Image.fromarray(np.clip(P, 0, 255).astype(np.uint8))
def warp(im, crop, quad, out_w, name):
    x0, y0 = crop[:2]
    (ul, ur, lr, ll) = [(px - x0, py - y0) for px, py in quad]
    qw = ((ur[0] - ul[0]) + (lr[0] - ll[0])) / 2; qh = ((ll[1] - ul[1]) + (lr[1] - ur[1])) / 2
    big = im.resize((im.width * 2, im.height * 2), Image.LANCZOS)
    w = big.transform((out_w, round(out_w * qh / qw)), Image.QUAD, [v * 2 for p in (ul, ll, lr, ur) for v in p], Image.BICUBIC)
    w.save(f'art/{name}.png'); im.save(f'work/{name}_filled.png'); print(name, w.size)
c1 = (343, 524, 770, 802)
im = run(c1, [([(350, 744, 466, 800)], dict(P=13, win=220, vwin=22)),       # name over the road: same rows only
              ([(495, 572, 624, 698)], dict(P=21, win=200, vwin=90))])     # vote avatar over the buildings
warp(im, c1, [(355, 531), (757, 527), (766, 778), (346, 798)], 820, 'map1_city')
c2 = (802, 532, 1200, 792)
im = run(c2, [([(808, 737, 976, 789)], dict(P=13, win=200, vwin=30))])
warp(im, c2, [(814, 540), (1187, 535), (1196, 769), (805, 788)], 820, 'map2_cabins')
