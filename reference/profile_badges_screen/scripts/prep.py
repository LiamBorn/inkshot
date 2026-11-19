# Art + geometry for the PROFILE · BADGES boards. Run from reference/profile_badges_screen:
#   python3 -I scripts/prep.py
# (-I: the ui-resources textures are downloads; the user-site path is added by hand for PIL/numpy/scipy)
# Frames 2000x1301; game view y 161..1212 (1051 rows). Board: x' = x*0.96, y' = (y-161)*0.96 + 35.52.
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from tracer import trace

S = 0.96; GT, GB = 161, 1212; OFF = (1080 - (GB - GT) * S) / 2
TEX = '../ui_textures/dl/'
def bx(x): return x * S
def by(y): return (y - GT) * S + OFF
A1 = np.asarray(Image.open('ref_1_profile_top.webp').convert('RGB')).astype(float)
A2 = np.asarray(Image.open('ref_2_badges_scrolled.webp').convert('RGB')).astype(float)
out = {'OFF': OFF}

def fill_holes(img, known):
    filled = img * known[..., None]; k = known.copy()
    for s in (2, 4, 8, 16, 32, 64, 128, 256):
        num = np.stack([ndi.gaussian_filter(filled[..., c] * k, s) for c in range(3)], -1)
        den = ndi.gaussian_filter(k, s)[..., None]
        est = num / np.maximum(den, 1e-9); newk = (den[..., 0] > 0.02) & (k < 0.5)
        filled = np.where(newk[..., None], est, filled); k = np.maximum(k, newk.astype(float))
    return filled

def save(arr, name, mode='RGB'):
    Image.fromarray(np.uint8(np.clip(arr, 0, 255)), mode).save('art/' + name)

# ---------- references (game view only) ----------
for i, f in ((1, 'ref_1_profile_top.webp'), (2, 'ref_2_badges_scrolled.webp')):
    Image.open(f).convert('RGB').crop((0, GT, 2000, GB)).resize((1920, round((GB - GT) * S)), Image.LANCZOS).save(f'art/reference_{i}.png')

# ---------- game view: UI, world name plate and square overlay painted out ----------
a = A1[GT:GB].copy(); H, W = a.shape[:2]
yy, xx = np.mgrid[0:H, 0:W]; fy = yy + GT
# undo the panel's darkening in the column (panel = #000013 at 34 %, faded in from y 300 to 650 in frame 1)
pa = np.clip((fy - 300) / 350, 0, 1) * 0.345
col = (xx >= 592) & (xx < 1413)
pc = np.array([0, 0, 19.0])
und = (a - pc * pa[..., None]) / (1 - pa[..., None])
a = np.where(col[..., None], und, a)
# overlay squares (screen space, scripts/fit_lattice.py: 10.99 deg, pitch 41.69, phase -1.76 / 17.71, half 10.5)
th, p, pu, pv, half = np.radians(10.99), 41.69, -1.76, 17.71, 10.5
u = xx * np.cos(th) + fy * np.sin(th); v = -xx * np.sin(th) + fy * np.cos(th)
du = np.abs(((u - pu) / p + 0.5) % 1 - 0.5) * p; dv = np.abs(((v - pv) / p + 0.5) % 1 - 0.5) * p
hole = (du < half + 3.5) & (dv < half + 3.5) & (fy > np.maximum(330, 150 + 0.33 * xx))
gap = (~hole).astype(float); fl = a * gap[..., None]
num = np.stack([ndi.gaussian_filter(fl[..., c], 7) for c in range(3)], -1); den = ndi.gaussian_filter(gap, 7)[..., None]
a = np.where(hole[..., None], num / np.maximum(den, 1e-6), a)
boxes = [(8, 166, 182, 230),            # Roblox top bar
         (592, 282, 1428, 1212),        # the whole column (header, stats, cards, tabs, rows) + scroll track
         (760, 296, 1200, 452),         # world name plate (NIGHT 1 + check + @nightyc), not UI
         (1418, 256, 1532, 360),        # close button
         (0, 1186, 310, 1212), (1500, 1162, 2000, 1212),   # build info
         (1752, 938, 1792, 982)]        # mouse arrow
m = np.ones((H, W))
for x0, y0, x1, y1 in boxes: m[max(y0 - GT, 0):y1 - GT, x0:x1] = 0
filled = fill_holes(a, m)
soft = np.stack([ndi.gaussian_filter(filled[..., c], 22) for c in range(3)], -1)
mf = np.where(m > 0, ndi.gaussian_filter(m, 12), 0)   # feathered: no hard seam at the painted-out boxes
o = a * mf[..., None] + (1 - mf[..., None]) * soft
o = np.stack([ndi.gaussian_filter(o[..., c], 2.5) for c in range(3)], -1)
img = Image.fromarray(np.uint8(np.clip(o, 0, 255))).resize((1920, round(H * S)), Image.LANCZOS)
can = np.zeros((1080, 1920, 3)); t0 = round(OFF); can[t0:t0 + img.height] = np.asarray(img)
for r in range(t0): can[r] = can[t0]
for r in range(t0 + img.height, 1080): can[r] = can[t0 + img.height - 1]
save(can, 'game_view.png')

# ---------- cut-out placeholders (reference crops with the background keyed out) ----------
def cutout(A, box, alpha, name, up=2):
    x0, y0, x1, y1 = box
    al = ndi.binary_fill_holes(alpha)
    lab, n = ndi.label(al)
    if n:
        sz = ndi.sum(al, lab, range(1, n + 1)); keep = np.isin(lab, 1 + np.where(sz >= 30)[0]); al = keep
    al = ndi.gaussian_filter(al.astype(float), 0.7)
    rgba = np.dstack([A[y0:y1, x0:x1], al * 255])
    im = Image.fromarray(np.uint8(np.clip(rgba, 0, 255)), 'RGBA').resize(((x1 - x0) * up, (y1 - y0) * up), Image.LANCZOS)
    im.save('art/' + name)
    return [bx(x0), by(y0), (x1 - x0) * S, (y1 - y0) * S]
def sub(A, b): return A[b[1]:b[3], b[0]:b[2]]
# avatar (headshot icon)
AV = (604, 286, 686, 368); s_ = sub(A1, AV); mn, mx = s_.min(2), s_.max(2)
purple = (s_[..., 2] > s_[..., 0] + 15) & (s_[..., 2] > s_[..., 1] + 35)
out['avatar'] = cutout(A1, AV, (mn > 150) | purple | ((mx < 70) & ndi.binary_dilation(mn > 150, iterations=2)), 'avatar.png', 3)
# perk icons (above each caption box)
cards = [603, 765, 926, 1086, 1247]
icon_boxes = [(603 + 10, 556, 603 + 145, 668), (765 + 8, 556, 765 + 144, 674), (926 + 8, 556, 926 + 144, 676),
              (1086 + 8, 556, 1086 + 144, 676), (1247 + 8, 556, 1247 + 144, 656)]
out['perk_icons'] = []
for i, b in enumerate(icon_boxes):
    s_ = sub(A1, b); R_, G_, B_ = s_[..., 0], s_[..., 1], s_[..., 2]; mn, mx = s_.min(2), s_.max(2); sat = (mx - mn) / np.maximum(mx, 1)
    if i == 1:   # green card: key out the green body + its lighter stripes
        bg = (G_ > R_ + 45) & (G_ > B_ + 45)
        al = ~bg
    else:
        al = (sat > 0.30) | (mn > 196) | (mx < 50)
    al = ndi.binary_opening(al, iterations=1)
    out['perk_icons'].append(cutout(A1, b, al, f'perk_icon_{i}.png'))
# ---------- trophy silhouette (traced) ----------
TB = (600, 386, 716, 506); s_ = sub(A1, TB); R_, G_, B_ = s_[..., 0], s_[..., 1], s_[..., 2]
tm = ndi.binary_fill_holes((R_ > 190) & (G_ < 185) & (B_ < 110))
tm = ndi.binary_closing(tm, iterations=2)
out['trophy'] = [(bx(x), by(y)) for x, y in trace(ndi.gaussian_filter(tm.astype(float), 0.8), TB[0], TB[1], up=4, thr=0.5, eps=1.6)]
ys, xs = np.where(tm); out['trophy_box'] = [bx(TB[0] + xs.min()), by(TB[1] + ys.min()), bx(TB[0] + xs.max() + 1) - bx(TB[0] + xs.min()), (ys.max() + 1 - ys.min()) * S]
# star on the cup (darker orange)
star = (R_ > 170) & (G_ > 70) & (G_ < 110) & (B_ < 40)
ys, xs = np.where(star[:50]); print('star px', len(ys), (TB[0] + xs.min(), TB[1] + ys.min(), TB[0] + xs.max(), TB[1] + ys.max()) if len(ys) else None)

# ---------- ui-resources textures (prepared copies) ----------
def rgba(rgb, al): t = np.zeros(al.shape + (4,), np.uint8); t[..., :3] = rgb; t[..., 3] = np.clip(al, 0, 255); return Image.fromarray(t, 'RGBA')
# card stripes: "Lines" (102955468) rotated 13 deg (45 -> 58 deg like the cards), period scaled to ~96 board px; dark bands only
ln = Image.open(TEX + '102955468/a.png').convert('L')
L0 = np.asarray(ln).astype(float)
prof = L0[np.arange(1280), np.arange(1280)]   # along the diagonal (perpendicular to 45 deg stripes)
f = np.abs(np.fft.rfft(prof - prof.mean())); k = np.argmax(f[1:60]) + 1; per = 1280 * np.sqrt(2) / k / np.sqrt(2) * np.sqrt(2) / 2
per_perp = 1280 / k * np.sqrt(2) / 2 * 1.0
print('lines texture: k', k, 'period along diag px', 1280 * np.sqrt(2) / k)
big = Image.new('L', (3840, 3840))           # the tile is seamless: 3x3 so the turned crop has no corners
for i in range(3):
    for j in range(3): big.paste(ln, (i * 1280, j * 1280))
rot = big.rotate(13, resample=Image.BICUBIC, expand=False)
period_perp = 1280 * np.sqrt(2) / k          # px, measured perpendicular to the stripes
scale = (150 * 2) / period_perp              # 2x board px per texture px (one dark + one light band ~150 board px)
CW, CH = round(146 * 2), round(207.4 * 2)
cw, chh = round(CW / scale), round(CH / scale)
c0 = (3840 - cw) // 2 + 300, (3840 - chh) // 2
crop = rot.crop((c0[0], c0[1], c0[0] + cw, c0[1] + chh)).resize((CW, CH), Image.BICUBIC)
rgba((0, 0, 0), 255 - np.asarray(crop).astype(float), 'x').save('art/tex_card_stripes.png') if False else rgba((0, 0, 0), 255 - np.asarray(crop).astype(float)).save('art/tex_card_stripes.png')
# card diamonds: VNS halftone squares (27) turned 45 deg
sq = Image.open(TEX + '27/a.png').convert('RGBA')
al = sq.split()[3].rotate(45, resample=Image.BICUBIC, expand=True)
sc = 1.5; w2, h2 = round(CW / sc), round(CH / sc)
cx, cy = al.width // 2, al.height // 2
dm = al.crop((cx - w2 // 2, cy - h2 // 2, cx - w2 // 2 + w2, cy - h2 // 2 + h2)).resize((CW, CH), Image.BICUBIC)
rgba((255, 255, 255), np.asarray(dm).astype(float) * 1.0).save('art/tex_card_diamonds.png')
# tab dots: Niki dots 2 (17), dots grown (radius 3 px) to the tab's bigger dots, 1.71x
nk = np.asarray(Image.open(TEX + '17/a.png').convert('RGBA'))[..., 3].astype(float)
grown = ndi.grey_dilation(nk, footprint=(np.hypot(*np.mgrid[-3:4, -3:4]) <= 3.2))
gi = Image.fromarray(np.uint8(grown))
for name, (tw, th_), rgb in (('tex_tab_dots_grey.png', (198, 50), (212, 212, 218)), ('tex_tab_dots_dark.png', (218, 50), (0, 0, 0))):
    W2, H2 = tw * 2, th_ * 2; w1, h1 = round(W2 / 1.71), round(H2 / 1.71)
    c = gi.crop((40, 40, 40 + w1, 40 + h1)).resize((W2, H2), Image.BICUBIC)
    rgba(rgb, np.asarray(c).astype(float) / max(1, grown.max()) * 255).save('art/' + name)
# row dots: Sinister halftone (20), bottom half, tiled across the row, 1.6x (dots grow toward the row's bottom)
sn = np.asarray(Image.open(TEX + '20/a.png').convert('RGBA'))[..., 3]
half_ = sn[74:, :]
reps = int(np.ceil(763 * 2 / (half_.shape[1] * 1.6))) + 1
band = np.tile(half_, (1, reps))
bi = Image.fromarray(band).resize((round(band.shape[1] * 1.6), round(band.shape[0] * 1.6)), Image.BICUBIC).crop((0, 0, 763 * 2, round(73 * 1.6)))
rgba((255, 255, 255), np.asarray(bi).astype(float)).save('art/tex_row_dots.png')
out['row_dots_h'] = 73 * 1.6 / 2

# ---------- geometry ----------
G = {}
def B(x0, y0, x1, y1): return [bx(x0), by(y0), (x1 - x0) * S, (y1 - y0) * S]
G['panel_x'] = bx(592); G['panel_w'] = (1412 - 592) * S
G['track'] = [bx(1413), (1424 - 1413) * S]
G['thumb_len'] = 366 / 1051 * 1080
G['scroll2_src'] = 9 * 150.5
G['content_h_src'] = 1051 / (366 / 1051)
G['close'] = B(1428, 266, 1521, 350); G['close_x'] = B(1457, 289, 1489, 327)
G['level_bar'] = B(1102, 335, 1403, 356)
G['tiles'] = [B(1061, 393, 1169, 501), B(1177, 393, 1284, 501), B(1293, 393, 1399, 501)]
G['cards'] = [B(x, 523, x + 152, 739) for x in cards]
G['tabs'] = {'badges': [(bx(611), by(772)), (bx(812), by(772)), (bx(807), by(821)), (bx(606), by(821))],
             'replays': [(bx(810), by(772)), (bx(1024), by(772)), (bx(1019), by(821)), (bx(806), by(821))]}
G['total_track'] = B(603, 892, 1392, 910)
G['row0'] = {'quad': [(bx(602), by(927)), (bx(1397), by(919)), (bx(1386), by(1056.5)), (bx(602), by(1056.5))],
             'oct': B(613, 937, 724, 1048), 'face': B(623, 947, 714, 1038), 'pic': B(642, 966, 695, 1011),
             'bar': [(bx(737.5), by(1021.8)), (bx(1376), by(1016)), (bx(1376), by(1037.5)), (bx(739.5), by(1037.5))]}
G['row_pitch'] = 150.5 * S
# text targets: glyph boxes (frame px -> board)
T = {}
T['name'] = B(695, 293, 823, 326); T['handle'] = B(693, 339, 868, 366); T['level'] = B(1312, 302, 1403, 323)
T['trophy1'] = B(648, 428, 666, 465); T['seven'] = B(763, 429, 787, 466); T['five'] = B(874, 428, 901, 467)
T['badges'] = B(656, 784, 764, 807); T['replays'] = B(851, 783, 982, 808)
T['total'] = B(604, 847, 901, 875); T['pct'] = B(1328, 851, 1392, 876)
T['title0'] = B(737, 945, 864, 969); T['desc0'] = B(740, 980, 856, 994); T['count0'] = B(1334, 980, 1375, 1004)
T['card_names'] = [B(622, 538, 683, 547), B(783, 538, 850, 547), B(944, 538, 1036, 547), B(1105, 538, 1159, 547), B(1266, 538, 1328, 547)]
T['server'] = B(7, 1195, 295, 1206); T['commit'] = B(1511, 1171, 1998, 1184); T['branch'] = B(1628, 1193, 1997, 1209)
G['text'] = T
out['G'] = G
json.dump(out, open('work/geom.json', 'w'), indent=1)
print('ok OFF', round(OFF, 2), 'content h src', round(G['content_h_src'], 1))
