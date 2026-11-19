# Builds the placeholder art for the PICK A MAP board (run from reference/map_voting_pickamap)
import sys, json
sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image
from scipy import ndimage
import img
SRC = Image.open('ref_pick_a_map.webp').convert('RGB')
A = np.asarray(SRC).astype(float)
GV = (0, 137, 2000, 1189)            # game view in the source frame
S = 0.96; OFF = 35                   # 2000 -> 1920; centred band offset (1080 - 1052*0.96)/2
# ---------- 1. game view with every UI piece painted out ----------
BOX = [(10,143,182,200),(62,165,302,282),(52,268,478,366),(636,168,1364,270),(638,262,732,346),(1268,262,1364,346),
       (928,266,1088,334),(752,350,1258,452),(668,456,1338,497),(320,494,1666,832),(1668,141,2000,204),
       (1498,1136,2000,1189),(0,1160,322,1189),(1598,1018,1632,1058)]
G = A[GV[1]:GV[3], GV[0]:GV[2]].copy(); H, W = G.shape[:2]
M = np.zeros((H, W), bool)
for x0, y0, x1, y1 in BOX: M[max(0, y0 - GV[1]):y1 - GV[1], x0:x1] = True
F = img.inpaint(G, M, it=250, k=4)
soft = np.clip(ndimage.gaussian_filter(M.astype(float), 6) * 1.6, 0, 1)[..., None]
F = G * (1 - soft) + np.dstack([ndimage.gaussian_filter(F[..., c], 4) for c in range(3)]) * soft
gv = Image.fromarray(np.clip(F, 0, 255).astype(np.uint8)).resize((1920, round(H * S)), Image.LANCZOS)
canvas = np.zeros((1080, 1920, 3), float); g = np.asarray(gv).astype(float); gh = g.shape[0]
canvas[OFF:OFF + gh] = g
top = g[:OFF][::-1]; canvas[:OFF] = top
bot = g[gh - (1080 - OFF - gh):][::-1]; canvas[OFF + gh:] = bot
band = np.zeros((1080, 1920), float); band[:OFF + 6] = 1; band[OFF + gh - 6:] = 1
bl = np.dstack([ndimage.gaussian_filter(canvas[..., c], 10) for c in range(3)])
bm = np.clip(ndimage.gaussian_filter(band, 6), 0, 1)[..., None]
canvas = canvas * (1 - bm) + bl * bm
Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8)).save('art/game_view.png')
Image.fromarray(np.clip(G, 0, 255).astype(np.uint8)).resize((1920, round(H * S)), Image.LANCZOS).save('art/reference.png')
# ---------- 2. card pictures (quad bounding boxes, text + vote avatar painted out) ----------
def pic(name, bbox, holes):
    x0, y0, x1, y1 = bbox; P = A[y0:y1, x0:x1].copy(); m = np.zeros(P.shape[:2], bool)
    for a, b, c, d in holes: m[max(0, b - y0):d - y0, max(0, a - x0):c - x0] = True
    f = img.inpaint(P, m, it=300, k=2)
    Image.fromarray(np.clip(f, 0, 255).astype(np.uint8)).save(f'art/{name}.png')
pic('city_pic', (343, 524, 770, 802), [(497, 574, 622, 696), (350, 744, 464, 798)])
pic('cabins_pic', (802, 532, 1200, 792), [(810, 739, 974, 787)])
# ---------- 3. avatar cut-outs (keyed off the square colour) ----------
def key(name, box, bgc, lo=38, hi=95, up=3):
    x0, y0, x1, y1 = box; P = A[y0:y1, x0:x1]
    d = np.sqrt(((P - np.array(bgc, float)) ** 2).sum(2))
    a = np.clip((d - lo) / (hi - lo), 0, 1)
    a = ndimage.gaussian_filter(a, 0.6)
    # un-premultiply the key colour from the edge pixels
    rgb = np.clip((P - (1 - a[..., None]) * np.array(bgc, float)) / np.maximum(a[..., None], 0.2), 0, 255)
    im = Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8))
    im = im.resize((im.width * up, im.height * up), Image.LANCZOS); im.save(f'art/{name}.png'); return im.size
sz = {'avatar_red': key('avatar_red', (509, 588, 600, 677), (223, 76, 76)),
      'avatar_blue': key('avatar_blue', (1292, 279, 1343, 322), (40, 138, 175), lo=30, hi=80)}
json.dump(sz, open('art/sizes.json', 'w'))
print(sz)
