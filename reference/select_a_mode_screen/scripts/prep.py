# Art + traced shapes for the SELECT A MODE board. Run from reference/select_a_mode_screen:
#   python3 -I scripts/prep.py
# (-I: the ui-resources textures are downloads; the user-site path is added by hand for PIL/numpy/scipy)
# Frame 2000x1301; game view y 159..1214 (1055 rows). Board: x' = x*0.96, y' = (y-159)*0.96 + 33.6.
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from tracer import trace
S = 0.96; GT, GB = 159, 1214; OFF = (1080 - (GB - GT) * S) / 2
def bx(x): return x * S
def by(y): return (y - GT) * S + OFF
SRC = Image.open('ref_select_a_mode.webp').convert('RGB')
A = np.asarray(SRC).astype(float); R, G, B = A[..., 0], A[..., 1], A[..., 2]; MN = A.min(2); MX = A.max(2)
out = {'OFF': OFF}
def fill_holes(img, known):
    """iterative normalised-gaussian fill of pixels where known==0"""
    filled = img * known[..., None]; k = known.copy()
    for s in (2, 4, 8, 16, 32, 64, 128, 256):
        num = np.stack([ndi.gaussian_filter(filled[..., c] * k, s) for c in range(3)], -1)
        den = ndi.gaussian_filter(k, s)[..., None]
        est = num / np.maximum(den, 1e-9); newk = (den[..., 0] > 0.02) & (k < 0.5)
        filled = np.where(newk[..., None], est, filled); k = np.maximum(k, newk.astype(float))
    return filled
# ---------- reference (game view) ----------
gv = SRC.crop((0, GT, 2000, GB)); gv.resize((1920, round((GB - GT) * S)), Image.LANCZOS).save('art/reference.png')
# ---------- game view: overlay removed, UI painted out ----------
a = A[GT:GB].copy(); H, W = a.shape[:2]
yy, xx = np.mgrid[0:H, 0:W]; fy = yy + GT
th, p, pu, pv, half = np.radians(10.99), 41.63, 0.88, 18.03, 10.5     # scripts/fit_lattice.py
u = xx * np.cos(th) + fy * np.sin(th); v = -xx * np.sin(th) + fy * np.cos(th)
du = np.abs(((u - pu) / p + 0.5) % 1 - 0.5) * p; dv = np.abs(((v - pv) / p + 0.5) % 1 - 0.5) * p
cov = ndi.gaussian_filter(np.clip(half + 0.5 - du, 0, 1) * np.clip(half + 0.5 - dv, 0, 1), 1.0)
alpha = np.clip(0.30 - 0.000106 * xx - 0.00033 * (1214 - fy), 0, 0.32)  # white, strongest bottom-left
# squares (+3 px) become holes, filled from the gaps (the lobby behind is heavily blurred, so this is clean)
hole = (du < half + 3.5) & (dv < half + 3.5) & (fy > np.maximum(300, 123 + 0.321 * xx))   # where the overlay shows
gap = (~hole).astype(float); fl = a * gap[..., None]
num = np.stack([ndi.gaussian_filter(fl[..., c], 7) for c in range(3)], -1); den = ndi.gaussian_filter(gap, 7)[..., None]
a = np.where(hole[..., None], num / np.maximum(den, 1e-6), a)
boxes = [(8, 166, 182, 226), (350, 293, 878, 381), (350, 378, 1514, 399), (780, 335, 1196, 426), (1528, 282, 1660, 402),
         (350, 396, 1658, 978), (48, 1000, 132, 1082), (24, 1070, 154, 1200), (0, 1186, 332, 1214), (1498, 1160, 2000, 1214)]
m = np.ones((H, W))
for x0, y0, x1, y1 in boxes: m[max(y0 - GT, 0):y1 - GT, x0:x1] = 0
filled = fill_holes(a, m)
soft = np.stack([ndi.gaussian_filter(filled[..., c], 18) for c in range(3)], -1)
o = a * m[..., None] + (1 - m[..., None]) * soft
o = np.stack([ndi.gaussian_filter(o[..., c], 2.5) for c in range(3)], -1)
img = Image.fromarray(np.uint8(np.clip(o, 0, 255))).resize((1920, round(H * S)), Image.LANCZOS)
can = np.zeros((1080, 1920, 3)); t0 = round(OFF); can[t0:t0 + img.height] = np.asarray(img)
for r in range(t0): can[r] = can[t0]
for r in range(t0 + img.height, 1080): can[r] = can[t0 + img.height - 1]
Image.fromarray(np.uint8(np.clip(can, 0, 255))).save('art/game_view.png')
# ---------- key art (clean: three cards' art merged where their labels differ) ----------
AX0, AY0, AX1, AY1 = 372, 422, 758, 947
offs = [0, 437, 875]
# check alignment of cards 2/3 against card 1 on a label-free strip (flames, left side)
ref1 = A[450:600, 380:470].mean(2)
for i, dx in enumerate(offs[1:], 1):
    best = min(((np.abs(A[450 + sy:600 + sy, 380 + dx + sx:470 + dx + sx].mean(2) - ref1).mean(), sx, sy)
                for sx in range(-3, 4) for sy in range(-3, 4)))
    print('card', i, 'align err/shift', [round(float(best[0]), 2), best[1], best[2]])
stack, masks = [], []
for i, dx in enumerate(offs):
    sub = A[AY0:AY1, AX0 + dx:AX1 + dx]; mn = sub.min(2)
    glyph = np.zeros(mn.shape, bool); glyph[600 - AY0:720 - AY0, 100:310] = mn[600 - AY0:720 - AY0, 100:310] > 200
    gl = ndi.binary_dilation(glyph, iterations=6)
    sh = np.zeros_like(gl); sh[7:, 7:] = ndi.binary_dilation(glyph, iterations=12)[:-7, :-7]   # soft drop shadow
    mk = gl | sh
    if i == 2: mk[758 - AY0:798 - AY0, 1508 - 875 - AX0:1542 - 875 - AX0] = True      # cursor on card 3
    stack.append(sub); masks.append(~mk)
stack = np.stack(stack); good = np.stack(masks).astype(float)
cnt = good.sum(0)
# label shadows only darken: among the clean samples take the brightest (median where all three are clean)
lum = stack.mean(-1); lum = np.where(good > 0, lum, -1); pick = lum.argmax(0)
art = np.take_along_axis(stack, pick[None, ..., None].repeat(3, -1), 0)[0]
art = np.where((cnt == 3)[..., None], np.median(stack, 0), art)
known = (cnt > 0).astype(float)
art = np.where(known[..., None] > 0, art, fill_holes(art, known))
print('art px with no clean sample', int((cnt == 0).sum()))
Image.fromarray(np.uint8(np.clip(art, 0, 255))).save('art/key_art_raw.png')
# remove the art's own dot bands (re-added as ui-resources halftone layers): median in the top / bottom bands
med = np.stack([ndi.median_filter(art[..., c], size=9) for c in range(3)], -1)
rows = np.arange(art.shape[0])[:, None, None] + AY0
wt = np.clip((486 - rows) / 20, 0, 1) + np.clip((rows - 868) / 20, 0, 1)
clean = art * (1 - wt) + med * wt
Image.fromarray(np.uint8(np.clip(clean, 0, 255))).save('art/key_art.png')
out['art'] = {'frame_box': [AX0, AY0, AX1, AY1], 'board_box': [bx(AX0), by(AY0), bx(AX1) - bx(AX0), by(AY1) - by(AY0)]}
# inner quad (card 1, frame px) and outer frame polygon
quad = [(381.3, 434.0), (746.5, 423.0), (755.3, 925.2), (373.5, 944.4)]
frame = [(360.5, 407.5), (565.5, 412.0), (770.5, 407.5), (767.6, 470.0), (767.6, 966.0), (363.6, 966.0), (363.6, 470.0)]
out['quad'] = [(bx(x), by(y)) for x, y in quad]; out['frame'] = [(bx(x), by(y)) for x, y in frame]
out['card_dx'] = [o * S for o in offs]
# ---------- party: avatar picture, crown, plus glyph ----------
IX0, IY0, IX1, IY1 = 42, 1090, 135, 1183
av = A[IY0:IY1, IX0:IX1].copy(); r_, g_, b_ = av[..., 0], av[..., 1], av[..., 2]
yel = ndi.binary_dilation((r_ > 170) & (g_ > 120) & (b_ < 120), iterations=3)
cur = np.zeros(yel.shape, bool); cur[1128 - IY0:1166 - IY0, 62 - IX0:90 - IX0] = True     # cursor hand
kn = (~(yel | cur)).astype(float)
av = np.where(kn[..., None] > 0, av, fill_holes(av, kn))
Image.fromarray(np.uint8(np.clip(av, 0, 255))).resize(((IX1 - IX0) * 2, (IY1 - IY0) * 2), Image.LANCZOS).save('art/avatar.png')
out['avatar_box'] = [bx(IX0), by(IY0), (IX1 - IX0) * S, (IY1 - IY0) * S]
cx0, cy0 = 34, 1074
crown_s = ((R > 170) & (G > 120) & (B < 120)).astype(float)[cy0:1132, cx0:104]
out['crown'] = [(bx(x), by(y)) for x, y in trace(ndi.gaussian_filter(crown_s, 0.6), cx0, cy0, up=4, thr=0.5, eps=3.0)]
px0, py0 = 70, 1020
plus_s = ((MX < 90) & (B > R))[py0:1058, px0:108].astype(float)
out['plus'] = [(bx(x), by(y)) for x, y in trace(ndi.gaussian_filter(plus_s, 0.6), px0, py0, up=4, thr=0.5, eps=2.5)]
print('crown pts', len(out['crown']), 'plus pts', len(out['plus']))
# ---------- ui-resources textures (recoloured copies) ----------
ht = Image.open('../ui_textures/dl/20/a.png').convert('RGBA'); al = np.asarray(ht)[..., 3]
def tint(rgb, flip=False, name=''):
    t = np.zeros(al.shape + (4,), np.uint8); t[..., :3] = rgb; t[..., 3] = al
    im = Image.fromarray(t); im = im.transpose(Image.FLIP_TOP_BOTTOM) if flip else im; im.save('art/' + name)
tint((214, 214, 220), False, 'tex_halftone_grey.png')     # "+" button dots
tint((0, 5, 27), False, 'tex_halftone_navy.png')          # card art bottom band
tint((22, 74, 150), True, 'tex_halftone_blue.png')        # card art top band (flipped: dots grow upward)
print('halftone 20 size', ht.size)
json.dump(out, open('work/geom.json', 'w'), indent=1)
print('ok', round(OFF, 2))
