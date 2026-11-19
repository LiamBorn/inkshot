# MAP 1 / MAP 2 pictures: structured clone fill where the vote avatar was (sky / tall building / shop facade continued
# from their visible neighbours), smooth fill under the old names (the new MAP n names sit there), quad -> rectangle.
import sys
sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image
from scipy import ndimage
import img
A = np.asarray(Image.open('ref_pick_a_map.webp').convert('RGB')).astype(float)
def soft(m, s=1.6): return np.clip(ndimage.gaussian_filter(m.astype(float), s) * 1.8, 0, 1)[..., None]
def paste(F, dst, src_off):
    """copy into dst box (x0,y0,x1,y1 in source px) from the same box shifted by src_off, feathered"""
    x0, y0, x1, y1 = dst; dx, dy = src_off
    S = F.copy(); S[y0:y1, x0:x1] = F[y0 + dy:y1 + dy, x0 + dx:x1 + dx]
    m = np.zeros(F.shape[:2], bool); m[y0:y1, x0:x1] = True
    k = soft(m); return F * (1 - k) + S * k
F = A.copy()
# 0) pre-fill the whole avatar hole smoothly so feathered edges never blend with the red square
HB = (493, 568, 630, 702); hm = np.zeros(F.shape[:2], bool); hm[HB[1]:HB[3], HB[0]:HB[2]] = True
sub = (slice(HB[1] - 40, HB[3] + 40), slice(HB[0] - 40, HB[2] + 40))
F[sub] = img.inpaint(F[sub], hm[sub], it=200, k=1)
# a) sky above the awning: mirrored about x 495 (keeps the clouds' texture); the awning rows stay smooth
x0, x1, y0, y1 = 492, 540, 566, 617
S = F.copy(); S[y0:y1, x0:x1] = F[y0:y1, 2 * x0 - x1:x0][:, ::-1]
m = np.zeros(F.shape[:2], bool); m[y0:y1, x0:x1] = True; k = soft(m, 1.2); F = F * (1 - k) + S * k
# b) tall building windows: extend downward with its window period (29 px), two overlapping passes, right of its edge
F = paste(F, (538, 566, 630, 601), (0, -29))
F = paste(F, (538, 597, 630, 638), (0, -29))
# c) shop facade: brick from the corner building below its traffic light (x 621..651, y 655..713), tiled with overlap
for x in (493, 521, 549, 577, 605):
    F = paste(F, (x, 634, min(x + 30, 630), 692), (621 - x, 21))
# d) door / window row: stretch the visible bottom rows up
F = paste(F, (493, 686, 630, 703), (0, 12))
def make(name, crop, smooth_holes, quad, out_w):
    x0, y0, x1, y1 = crop; P = F[y0:y1, x0:x1].copy(); m = np.zeros(P.shape[:2], bool)
    for a, b, c, d in smooth_holes: m[max(0, b - y0):d - y0, max(0, a - x0):c - x0] = True
    if m.any(): P = img.inpaint(P, m, it=300, k=1)
    im = Image.fromarray(np.clip(P, 0, 255).astype(np.uint8)); im.save(f'work/{name}_filled.png')
    (ul, ur, lr, ll) = [(px - x0, py - y0) for px, py in quad]
    qw = ((ur[0] - ul[0]) + (lr[0] - ll[0])) / 2; qh = ((ll[1] - ul[1]) + (lr[1] - ur[1])) / 2
    big = im.resize((im.width * 2, im.height * 2), Image.LANCZOS)
    w = big.transform((out_w, round(out_w * qh / qw)), Image.QUAD, [v * 2 for p in (ul, ll, lr, ur) for v in p], Image.BICUBIC)
    w.save(f'art/{name}.png'); print(name, w.size)
make('map1_city', (343, 524, 770, 802), [(350, 744, 466, 800)], [(355, 531), (757, 527), (766, 778), (346, 798)], 820)
make('map2_cabins', (802, 532, 1200, 792), [(808, 737, 976, 789)], [(814, 540), (1187, 535), (1196, 769), (805, 788)], 820)
Image.open('art/map1_city.png').crop((200, 0, 640, 360)).save('work/chk_city_fill.png')
