# Art + traced shapes for the INVENTORY · EMOTES board. Run from reference/inventory_emotes_screen:
#   python3 -I scripts/prep.py
# (-I: the ui-resources textures are downloads; the user-site path is added by hand for PIL/numpy/scipy)
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image
from scipy import ndimage
import img
from tracer import moore, dp, trace

SRC = Image.open('ref_inventory_emotes.webp').convert('RGB')
A = np.asarray(SRC).astype(float)
R, G, B = A[..., 0], A[..., 1], A[..., 2]
MX, MN = A.max(2), A.min(2)
GV = (0, 161, 2000, 1212)        # game view inside the 2000x1301 video frame (window chrome above, player below)
S = 0.96; OFF = (1080 - (GV[3] - GV[1]) * S) / 2
TEX = '../ui_textures/dl'
out = {'OFF': OFF}

# ---------- 1. game view (room + avatar = 3-D, not UI) with every UI piece painted out ----------
BOX = [(8, 168, 180, 226),        # Roblox top bar
       (795, 212, 1215, 294), (684, 290, 1322, 324),     # INVENTORY + underline
       (1852, 198, 1960, 296),    # close
       (458, 326, 1545, 390),     # tabs
       (14, 456, 231, 695),       # selected card frame
       (219, 493, 388, 678), (398, 493, 567, 678), (40, 691, 209, 876), (219, 691, 388, 876), (398, 691, 567, 876),   # other cards
       (408, 481, 556, 495), (58, 677, 178, 693), (268, 677, 338, 693),   # bits poking out of the cards (6 7, heads)
       (589, 489, 604, 881),      # scroll bar
       (1428, 858, 1946, 1042),   # item name / description / dividers
       (1578, 1056, 1928, 1170),  # UNEQUIP
       (0, 1186, 312, 1212), (1500, 1164, 2000, 1212),   # build lines
       (606, 592, 632, 626), (1820, 498, 1846, 532)]     # mouse pointers (OS, not game UI)
Gv = A[GV[1]:GV[3], GV[0]:GV[2]].copy(); Hh, Ww = Gv.shape[:2]
M = np.zeros((Hh, Ww), bool)
for x0, y0, x1, y1 in BOX: M[max(0, y0 - GV[1]):y1 - GV[1], x0:x1] = True
F = img.inpaint(Gv, M, it=250, k=4)
soft = np.clip(ndimage.gaussian_filter(M.astype(float), 6) * 1.6, 0, 1)[..., None]
F = Gv * (1 - soft) + np.dstack([ndimage.gaussian_filter(F[..., c], 4) for c in range(3)]) * soft
F = np.dstack([ndimage.gaussian_filter(F[..., c], 1.2) for c in range(3)])          # preview only: soften the room
gv = np.asarray(Image.fromarray(np.clip(F, 0, 255).astype(np.uint8)).resize((1920, round(Hh * S)), Image.LANCZOS)).astype(float)
canvas = np.zeros((1080, 1920, 3), float); gh = gv.shape[0]; o = int(round(OFF))
canvas[o:o + gh] = gv; canvas[:o] = gv[:o][::-1]; canvas[o + gh:] = gv[gh - (1080 - o - gh):][::-1]
band = np.zeros((1080, 1920), float); band[:o + 6] = 1; band[o + gh - 6:] = 1
bl = np.dstack([ndimage.gaussian_filter(canvas[..., c], 10) for c in range(3)])
bm = np.clip(ndimage.gaussian_filter(band, 6), 0, 1)[..., None]
canvas = canvas * (1 - bm) + bl * bm
Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8)).save('art/game_view.png')
Image.fromarray(np.clip(Gv, 0, 255).astype(np.uint8)).resize((1920, round(Hh * S)), Image.LANCZOS).save('art/reference.png')
out['reference_h'] = round(Hh * S)

# ---------- 2. traced shapes (source px) ----------
CARDS = [(41, 494), (220, 494), (399, 494), (41, 692), (220, 692), (399, 692)]   # 167 x 183 slots
CW, CH = 167, 183
g = {}
# 2a. floor (jagged "lightning" top edge): traced on TREL-LA, where the grey floor sits on the room's blue
x0, y0 = CARDS[5]
P = A[y0:y0 + CH, x0:x0 + CW]
sat = P.max(2) - P.min(2)
fl = (sat < 22) & (P.mean(2) > 38)
fl[:85] = False                                   # floor only lives in the lower half
fl = ndimage.binary_closing(fl, iterations=2); fl = ndimage.binary_fill_holes(fl)
lab, n = ndimage.label(fl); s = ndimage.sum(fl, lab, range(1, n + 1)); fl = lab == (1 + np.argmax(s))
fl[CH - 4:, :] = True; fl[:, :2] |= fl[:, 2:3]; fl[:, -2:] |= fl[:, -3:-2]   # square it off to the card's sides / bottom
poly = trace(fl.astype(float), 0, 0, up=4, eps=0.8)
g['floor_rel'] = [(min(max(x, 0), CW), min(max(y, 0), CH)) for x, y in poly]
floor_top = np.full(CW, CH)
for xx in range(CW):
    ys = np.nonzero(fl[:, xx])[0]
    if len(ys): floor_top[xx] = ys.min()
out['floor_top_rel_minmax'] = [int(floor_top.min()), int(floor_top.max())]

def below_floor(x0, y0, H, W):
    m = np.zeros((H, W), bool)
    for xx in range(W):
        cx = xx + x0 - 0
        m[:, xx] = np.arange(H) >= floor_top[min(max(xx, 0), CW - 1)] + 2
    return m

# 2b. silhouettes: card 1 (white on the blue picture), cards 2-5 (flat grey #3B3B3B); cut at the floor line
sil = {}
for k, (x0, y0) in enumerate(CARDS[:5]):
    P = A[y0 - 12:y0 + CH, x0:x0 + CW]          # heads poke a little above the picture on some cards
    if k == 0:
        m = P.min(2) > 246
        m[:12 + 3] &= False                       # frame band above the picture
        m[:, :3] = False; m[:, -3:] = False
    else:
        sat = P.max(2) - P.min(2); L = P.mean(2)
        m = (sat < 12) & (L > 50) & (L < 72)
        m[:12] = False
    bf = np.zeros_like(m); bf[12:] = below_floor(x0, y0, CH, CW)
    m &= ~bf
    if k == 2: m[:12 + 46] = False                # 6-7: the big "6 7" backdrop numbers are separate text
    m = ndimage.binary_opening(m, iterations=1); m = ndimage.binary_closing(m, iterations=2)
    m = ndimage.binary_fill_holes(m)
    lab, n = ndimage.label(m); s = ndimage.sum(m, lab, range(1, n + 1))
    sil[k] = [trace(ndimage.gaussian_filter((lab == i + 1).astype(float), 0.7), x0, y0 - 12, up=4, eps=0.9)
              for i in np.argsort(s)[::-1] if s[i] >= 60]          # every blob (arms / heads can be separate)
g['silhouettes'] = sil

# 2c. check mark on the green badge (card 1)
bx0, by0, bx1, by1 = 156, 491, 200, 533
P = A[by0:by1, bx0:bx1]
chk = (P[..., 1] > 90) & (P[..., 1] < 175) & (P[..., 0] < 80)
chk = ndimage.binary_closing(chk, iterations=1)
g['check'] = trace(ndimage.gaussian_filter(chk.astype(float), 0.6), bx0, by0, up=6, eps=0.6)
g['badge'] = [bx0, by0, bx1, by1]
json.dump(g, open('work/geom.json', 'w'))
out['sil_pts'] = {k: [len(p) for p in v] for k, v in sil.items()}; out['floor_pts'] = len(g['floor_rel']); out['check_pts'] = len(g['check'])

# ---------- 3. ui-resources textures, recoloured for Figma (originals stay untouched in ui_textures/dl) ----------
def alpha_of(k, ext='png'):
    a = np.asarray(Image.open(f'{TEX}/{k}/a.{ext}').convert('RGBA')).astype(float)
    al = a[..., 3] if a[..., 3].min() < 250 else a[..., :3].mean(2)
    return al / max(al.max(), 1) * 255
def save(al, rgb, name):
    Image.fromarray(np.dstack([np.full(al.shape + (3,), rgb, float), al]).astype(np.uint8)).save(f'art/{name}.png')
# 3a. "Halftone" by Niki (id 17, Niki_Dots2): staggered polka dots -> tab plates (dark dots / grey dots on the white tab)
al = alpha_of(17); save(al, (4, 5, 16), 'tex_dots_dark'); save(al, (205, 208, 218), 'tex_dots_grey')
# 3b. "Halftone" by Sinister (id 20): dots growing toward the bottom -> the selected card's floor dot band (white)
al = alpha_of(20); bb = Image.fromarray(al.astype(np.uint8)).getbbox(); al = al[bb[1]:bb[3], bb[0]:bb[2]]
save(al, (255, 255, 255), 'tex_halftone_white')
for f in ['tex_dots_dark', 'tex_dots_grey', 'tex_halftone_white']: out[f] = Image.open(f'art/{f}.png').size
json.dump(out, open('art/sizes.json', 'w'), indent=1)
print(json.dumps(out))
