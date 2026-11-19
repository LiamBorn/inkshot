# Art for the WEAPON LOADOUT board. Run from reference/weapon_loadout_screen:
#   python3 -I scripts/prep.py
# (-I: the texture files are downloads; the user-site path is added by hand for PIL/numpy/scipy)
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
import img

SRC = Image.open('ref_weapon_loadout.webp').convert('RGB')
A = np.asarray(SRC).astype(float)
GV = (0, 137, 2000, 1189)        # game view in the 2000x1301 video frame
S = 0.96; OFF = 35               # 2000 -> 1920; centred band offset (1080 - 1052*0.96)/2
TEX = '../ui_textures/dl'
out = {}

# ---------- 1. centre gun cut-out (placeholder for the 3-D model) ----------
X0, Y0, X1, Y1 = 600, 440, 1350, 850
P = A[Y0:Y1, X0:X1]; H, W = P.shape[:2]
poly = [(612,520),(624,516),(690,530),(790,550),(800,523),(822,520),(824,456),(850,451),(856,520),(864,516),(1000,545),(1150,553),(1205,560),(1225,592),(1222,622),(1220,706),(1252,705),(1252,812),(1198,817),(1173,770),(1150,742),(1120,745),(1117,800),(1072,842),(1028,837),(1022,800),(1048,742),(1010,707),(940,692),(880,652),(840,617),(790,584),(700,576),(640,572),(610,568)]
stock = [(1220,622),(1252,626),(1298,658),(1318,661),(1334,664),(1336,700),(1322,703),(1321,735),(1283,736),(1278,722),(1270,710),(1242,707),(1220,706)]
def polymask(pts):
    m = Image.new('L', (W, H), 0); ImageDraw.Draw(m).polygon([(x - X0, y - Y0) for x, y in pts], fill=255)
    return np.asarray(m) > 0
inside, stockm = polymask(poly), polymask(stock)
R, G, B = P[..., 0], P[..., 1], P[..., 2]; mx = P.max(2); mn = P.min(2)
blue = (B - R > 75) & (B > 110)
white = (mn > 175) & (mx - mn < 38)
brick = (R - B > 25) & (G - B < 26) & (mx > 95) & (mx < 215)
mortar = (mx - mn < 45) & (mx > 120) & (G - B < 26) & (R - B > 8)
m = (inside & ~(blue | white | brick | mortar)) | (stockm & ~blue)
m = ndimage.binary_opening(m, iterations=1)
lab, n = ndimage.label(m); sizes = ndimage.sum(m, lab, range(1, n + 1))
keep = np.isin(lab, [i + 1 for i in range(n) if sizes[i] > 1000])
keep = ndimage.binary_closing(keep, iterations=2)
holes = ndimage.binary_fill_holes(keep) & ~keep
hl, hn = ndimage.label(holes); hs = ndimage.sum(holes, hl, range(1, hn + 1))
for i, v in enumerate(hs):
    if v < 120 or v > 1000: keep |= hl == (i + 1)        # the two big ones are the tan highlight + ejection port
a = ndimage.gaussian_filter(keep.astype(float), 0.8)
gun = Image.fromarray(np.dstack([P, a * 255]).astype(np.uint8)); bb = gun.getbbox()
gun.crop(bb).save('art/gun_model.png')
gbox = (bb[0] + X0, bb[1] + Y0, bb[2] + X0, bb[3] + Y0)
out['gun_src_box'] = gbox
out['gun_board'] = [round(gbox[0] * S, 2), round((gbox[1] - GV[1]) * S + OFF, 2), round((gbox[2] - gbox[0]) * S, 2), round((gbox[3] - gbox[1]) * S, 2)]
gunmask_full = np.zeros(A.shape[:2], bool); gunmask_full[Y0:Y1, X0:X1] = ndimage.binary_dilation(keep, iterations=4)

# ---------- 2. game view with every UI piece (and the gun) painted out ----------
BOX = [(10,143,178,202),(116,310,404,380),(58,362,454,510),(66,508,454,1152),(440,606,514,678),
       (1572,258,2000,1052),(790,1040,1215,1189),(0,1158,335,1189),(1495,1138,2000,1189),(978,642,1002,676)]
Gv = A[GV[1]:GV[3], GV[0]:GV[2]].copy(); Hh, Ww = Gv.shape[:2]
M = gunmask_full[GV[1]:GV[3], GV[0]:GV[2]].copy()
for x0, y0, x1, y1 in BOX: M[max(0, y0 - GV[1]):y1 - GV[1], x0:x1] = True
F = img.inpaint(Gv, M, it=250, k=4)
soft = np.clip(ndimage.gaussian_filter(M.astype(float), 6) * 1.6, 0, 1)[..., None]
F = Gv * (1 - soft) + np.dstack([ndimage.gaussian_filter(F[..., c], 4) for c in range(3)]) * soft
F = np.dstack([ndimage.gaussian_filter(F[..., c], 1.2) for c in range(3)])          # preview only: soften the room
gv = np.asarray(Image.fromarray(np.clip(F, 0, 255).astype(np.uint8)).resize((1920, round(Hh * S)), Image.LANCZOS)).astype(float)
canvas = np.zeros((1080, 1920, 3), float); gh = gv.shape[0]
canvas[OFF:OFF + gh] = gv; canvas[:OFF] = gv[:OFF][::-1]; canvas[OFF + gh:] = gv[gh - (1080 - OFF - gh):][::-1]
band = np.zeros((1080, 1920), float); band[:OFF + 6] = 1; band[OFF + gh - 6:] = 1
bl = np.dstack([ndimage.gaussian_filter(canvas[..., c], 10) for c in range(3)])
bm = np.clip(ndimage.gaussian_filter(band, 6), 0, 1)[..., None]
canvas = canvas * (1 - bm) + bl * bm
Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8)).save('art/game_view.png')
Image.fromarray(np.clip(Gv, 0, 255).astype(np.uint8)).resize((1920, round(Hh * S)), Image.LANCZOS).save('art/reference.png')

# ---------- 3. ui-resources textures, prepared for Figma (originals stay untouched in ui_textures/dl) ----------
def load(k, ext='png'): return Image.open(f'{TEX}/{k}/a.{ext}').convert('RGBA')
def recolour(im, rgb, gain=1.0):
    a = np.asarray(im).astype(float)
    alpha = a[..., 3] * (a[..., :3].mean(2) / 255.0) if a[..., 3].min() == 255 else a[..., 3]
    alpha = np.clip(alpha * gain, 0, 255)
    return Image.fromarray(np.dstack([np.full(alpha.shape + (3,), rgb, float), alpha]).astype(np.uint8))
# 3a. "Halftone" by Sinister (id 20): dots growing toward the bottom -> bottom band, dark navy dots
ht = load(20); ht = ht.crop(ht.getbbox()); recolour(ht, (6, 8, 34)).save('art/tex_halftone_fade_navy.png')
# 3b. "Lines texture" (id 1129): diagonal stripes -> weapon cards, white stripes (opacity set in Figma)
ln = load(1129); ln = ln.crop(ln.getbbox()); recolour(ln, (255, 255, 255)).save('art/tex_lines_white.png')
# 3c. "Corner Halftone effect" by Akie (id 1201) -> stats panel corner, white dots
ch = load(1201); ch = ch.crop(ch.getbbox()); recolour(ch, (255, 255, 255)).save('art/tex_corner_halftone_white.png')
# 3d. "Scratch texture" (id 146164592): white scratches on black -> grey scratches with alpha for the white title card / button
sc = load(146164592); recolour(sc, (70, 72, 90), gain=1.6).save('art/tex_scratch_grey.png')
for f in ['tex_halftone_fade_navy', 'tex_lines_white', 'tex_corner_halftone_white', 'tex_scratch_grey']:
    out[f] = Image.open(f'art/{f}.png').size
out['gun_model'] = Image.open('art/gun_model.png').size
json.dump(out, open('art/sizes.json', 'w'), indent=1)
print(json.dumps(out))
