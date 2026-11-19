# Art + geometry for the PARTY / INVITE board. Run from reference/party_invite_screen:  python3 -I scripts/prep.py
# (-I: ui-resources textures are downloads; the user-site path is added by hand for PIL/numpy/scipy)
# Frame 2000x1301, game view y 159..1214 (1055 rows). Centred board mapping: X = x*0.96, Y = (y-159)*0.96 + 33.6.
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
S = 0.96; GT, GB = 159, 1214; OFF = (1080 - (GB - GT) * S) / 2
def bx(x): return round(x * S, 2)
def by(y): return round((y - GT) * S + OFF, 2)
def bp(p): return [bx(p[0]), by(p[1])]
SRC = Image.open('ref_party_invite.webp').convert('RGB')
A = np.asarray(SRC).astype(float); R, G, B = A[..., 0], A[..., 1], A[..., 2]; MN = A.min(2); MX = A.max(2)
H0, W0 = A.shape[:2]
out = {'OFF': OFF}
def fill_holes(img, known):
    filled = img * known[..., None]; k = known.copy()
    for s in (2, 4, 8, 16, 32, 64, 128, 256):
        num = np.stack([ndi.gaussian_filter(filled[..., c] * k, s) for c in range(3)], -1)
        den = ndi.gaussian_filter(k, s)[..., None]
        est = num / np.maximum(den, 1e-9); newk = (den[..., 0] > 0.02) & (k < 0.5)
        filled = np.where(newk[..., None], est, filled); k = np.maximum(k, newk.astype(float))
    return filled
def poly_mask(pts, H, W, x0=0, y0=0):
    from PIL import ImageDraw
    im = Image.new('L', (W, H), 0); ImageDraw.Draw(im).polygon([(x - x0, y - y0) for x, y in pts], fill=255)
    return np.asarray(im) > 127
def bbox(m, x0, y0, x1, y1):
    s = m[y0:y1, x0:x1]; ys, xs = np.nonzero(s)
    return None if len(xs) == 0 else [int(x0 + xs.min()), int(y0 + ys.min()), int(x0 + xs.max() + 1), int(y0 + ys.max() + 1)]

# ---------- overlay lattice (scripts/fit_lattice.py) + alpha plane fit ----------
TH, P, PU, PV, HALF = 11.01, 41.74, -1.84, 15.55, 10.4
yy, xx = np.mgrid[0:H0, 0:W0].astype(float)
t = np.radians(TH); u = xx * np.cos(t) + yy * np.sin(t); v = -xx * np.sin(t) + yy * np.cos(t)
du = np.abs(((u - PU) / P + 0.5) % 1 - 0.5) * P; dv = np.abs(((v - PV) / P + 0.5) % 1 - 0.5) * P
cov = np.clip(HALF + 0.5 - du, 0, 1) * np.clip(HALF + 0.5 - dv, 0, 1)
pts = []
for x0 in range(0, 2000, 60):
    for y0 in range(200, 1214, 60):
        x1, y1 = x0 + 60, min(y0 + 60, 1214)
        if 330 < x0 + 30 < 1670 and 300 < y0 + 30 < 1214: continue        # UI area
        if (y0 + 30 > 1180 and (x0 < 340 or x0 > 1490)) or (y0 < 240 and x0 < 200): continue
        reg = (slice(y0, y1), slice(x0, x1)); mi = cov[reg] > 0.95; mo = cov[reg] < 0.05
        if mi.sum() < 20 or mo.sum() < 20: continue
        Lin = A[reg][mi].mean(0); Lout = A[reg][mo].mean(0)
        pts.append((x0 + 30, (y1 + y0) / 2, float(((Lin - Lout) / np.maximum(255 - Lout, 1)).mean())))
pts = np.array(pts); sel = pts[:, 2] > 0.03
M = np.c_[np.ones(sel.sum()), pts[sel, 0], pts[sel, 1]]; coef = np.linalg.lstsq(M, pts[sel, 2], rcond=None)[0]
print('alpha plane: a = %.4f %+.6f x %+.6f y   (n=%d)' % (coef[0], coef[1], coef[2], sel.sum()))
# the fade is curved: one direction (iso-lines y - 0.22 x = const) and a measured profile f(t) (scripts/alpha_probe.py)
FT = np.array([[200, 0.0], [300, 0.02], [456, 0.045], [616, 0.075], [776, 0.115], [856, 0.15], [936, 0.20], [1016, 0.24],
               [1096, 0.29], [1150, 0.31], [1250, 0.33]])
def alpha_at(x, y): return np.interp(np.asarray(y) - 0.22 * np.asarray(x), FT[:, 0], FT[:, 1])
for (x, y) in [(175, 1150), (565, 1152), (1845, 1075), (165, 525), (165, 890), (1845, 775), (1000, 1214), (0, 1214), (1640, 1142)]:
    print('  model alpha at', (x, y), round(float(alpha_at(x, y)), 3))
out['overlay'] = {'theta': TH, 'pitch_src': P, 'pu': PU, 'pv': PV, 'alpha_plane_src': [float(c) for c in coef]}
# board-space Square Grid rect corner (see NOTES: centre of a square = corner + (0.25+k)P ex + (0.25+m)P ey)
ex = np.array([np.cos(t), np.sin(t)]); ey = np.array([-np.sin(t), np.cos(t)]); Pb = P * S
xc = PU * np.cos(t) - PV * np.sin(t); yc = PU * np.sin(t) + PV * np.cos(t)
C = np.array([xc * S, (yc - GT) * S + OFF])
corner = C - 3.25 * Pb * ex - 9.25 * Pb * ey
out['grid'] = {'corner': [float(corner[0]), float(corner[1])], 'ex': ex.tolist(), 'ey': ey.tolist(), 'scale': Pb / 90.0}
print('grid corner', corner.round(2), 'scale', round(Pb / 90, 5))
# gradient for the Colour rect (board 1920x1080, u=X/1920, v=Y/1080): alpha = c0 + cx*x + cy*y with x = X/0.96, y = (Y-OFF)/0.96 + GT
# t_src = y - 0.22 x = 1080 v / 0.96 - 0.22 * 1920 u / 0.96 + (GT - OFF / 0.96); s = (t - T0) / (T1 - T0)
T0, T1 = FT[0, 0], FT[-1, 0]; k0 = GT - OFF / S
row1 = [-0.22 * 1920 / S / (T1 - T0), 1080 / S / (T1 - T0), (k0 - T0) / (T1 - T0)]
stops = [[float((tt - T0) / (T1 - T0)), float(aa)] for tt, aa in FT]
out['colour_grad'] = {'row1': row1, 'row2': [row1[1], -row1[0], 0.0], 'stops': stops}
print('colour gradient row1', [round(r, 4) for r in row1], 'stops', [(round(a, 3), b) for a, b in stops])

# ---------- geometry (source px) ----------
CARD_DX, CARD_DY = 303.0, 173.5
card_quad = [(0, 11.1), (286.9, -1.4), (272.7, 154.0), (0, 157.5)]           # rel. to card origin (741, 438)
btn_outer = [(886.7, 534.7), (1013.3, 534.7), (1009.2, 580.0), (890.3, 580.0)]
btn_inner = [(893.0, 540.8), (1005.2, 540.2), (1003.8, 574.0), (895.6, 574.6)]
names = [['Dar', '@darmayo0'], ['Amr', '@amR_RBxx'], ['M4lakuu', '@M4lakuu'],
         ['Potato', '@OccasionallyPotato'], ['WoaBroHello', '@WoaBroHello'], ['Hazu', '@HazuDev'],
         ['Rodin', '@rodinzx'], ['Toff', '@toff'], ['Maciek_84', '@Maciek_848484'],
         ['Buildermen', '@Falco202239'], ['Petcch', '@georga123zxc'], ['Encryptal', '@Encryptal'],
         ['Duck', '@Duckitale'], ['Kali', '@Dev_Kali'], ['Canard', '@canardev']]
white = MN > 225
grey = (MN > 105) & (MX < 215) & (MX - MN < 40) & (B > R)
cards = []
for i, (dn, un) in enumerate(names):
    r, c = divmod(i, 3); ox, oy = 741 + c * CARD_DX, 438 + r * CARD_DY
    q = [(ox + x, oy + y) for x, y in card_quad]
    ix, iy = int(round(ox)), int(round(oy))
    nm = bbox(white, ix + 70, iy + 18, ix + 285, iy + 48) if oy + 48 < GB else None
    us = bbox(grey, ix + 75, iy + 49, ix + 270, iy + 78) if oy + 78 < GB else None
    iv = bbox(white, ix + 150, iy + 100, ix + 280, iy + 150) if oy + 150 < GB else None
    dy = r * CARD_DY; dx = c * CARD_DX
    cards.append({'name': dn, 'user': un, 'r': r, 'c': c, 'quad': [bp(p) for p in q],
                  'name_box': nm, 'user_box': us, 'invite_box': iv,
                  'btn_outer': [bp((x + dx, y + dy)) for x, y in btn_outer], 'btn_inner': [bp((x + dx, y + dy)) for x, y in btn_inner]})
# name / username boxes of the bottom row (cut by the screen edge) = row 4 with the row offset
for cd in cards:
    for k in ('name_box', 'user_box', 'invite_box'):
        if cd[k] is None or cd['r'] == 4:
            src = cards[(cd['r'] - 1) * 3 + cd['c']][k]
            if k != 'invite_box' and cd[k] is not None: continue
            cd[k] = [src[0], src[1] + CARD_DY, src[2], src[3] + CARD_DY]
# canonical boxes in board px (name: cap box; user: full ink box; invite: white glyph box)
for cd in cards:
    for k in ('name_box', 'user_box', 'invite_box'):
        b = cd[k]; cd[k + '_b'] = [bx(b[0]), by(b[1]), bx(b[2]), by(b[3])]
print('name boxes', [cd['name_box'] for cd in cards])
print('user boxes', [cd['user_box'] for cd in cards])
out['cards'] = cards
leader_quad = [(359.8, 453.4), (709.4, 438.6), (700.6, 567.6), (364.0, 571.4)]
ln = bbox(white, 455, 455, 560, 495); li = bbox(white, 560, 455, 600, 495); lu = bbox(grey, 455, 495, 600, 522)
print('leader name', ln, 'icon', li, 'user', lu)
out['leader'] = {'quad': [bp(p) for p in leader_quad], 'name_box': [bx(ln[0]), by(ln[1]), bx(ln[2]), by(ln[3])],
                 'icon_box': [bx(li[0]), by(li[1]), bx(li[2]), by(li[3])], 'user_box': [bx(lu[0]), by(lu[1]), bx(lu[2]), by(lu[3])]}

# ---------- empty slots: refine edges on the opened (square-free) luminance ----------
O = ndi.gaussian_filter(ndi.grey_opening(A.mean(2), size=(23, 23)), 1.2)
gy = np.diff(O, axis=0); gx = np.diff(O, axis=1)
slot_est = [[(360, 605), (702.5, 595), (700, 717.5), (362, 721)], [(360, 755), (707, 742.5), (702, 875), (362, 872)],
            [(360, 907.5), (705, 900), (700, 1020), (365, 1025)]]
slots = []
for q in slot_est:
    (x0, y0t), (x1, y1t), (x2, y2b), (x3, y3b) = q
    tops, bots, lefts, rights = [], [], [], []
    for x in np.linspace(385, 680, 9):
        et = y0t + (y1t - y0t) * (x - x0) / (x1 - x0); eb = y3b + (y2b - y3b) * (x - x3) / (x2 - x3)
        xi = int(x); a0, a1 = int(et - 10), int(et + 10); tops.append((x, a0 + int(np.argmin(gy[a0:a1, xi])) + 0.5))
        a0, a1 = int(eb - 10), int(eb + 10); bots.append((x, a0 + int(np.argmax(gy[a0:a1, xi])) + 0.5))
    for y in np.linspace(max(y0t, y1t) + 12, min(y2b, y3b) - 12, 7):
        yi = int(y); el = x0 + (x3 - x0) * (y - y0t) / (y3b - y0t); er = x1 + (x2 - x1) * (y - y1t) / (y2b - y1t)
        a0, a1 = int(el - 10), int(el + 10); lefts.append((a0 + int(np.argmin(gx[yi, a0:a1])) + 0.5, y))
        a0, a1 = int(er - 10), int(er + 10); rights.append((a0 + int(np.argmax(gx[yi, a0:a1])) + 0.5, y))
    def fit(ptsl, horiz):
        p = np.array(ptsl)
        return np.polyfit(p[:, 0], p[:, 1], 1) if horiz else np.polyfit(p[:, 1], p[:, 0], 1)
    ft, fb, fl, fr = fit(tops, 1), fit(bots, 1), fit(lefts, 0), fit(rights, 0)
    def inter(fh, fv):   # y = fh0*x + fh1 ; x = fv0*y + fv1
        y = (fh[0] * fv[1] + fh[1]) / (1 - fh[0] * fv[0]); return (fv[0] * y + fv[1], y)
    qq = [inter(ft, fl), inter(ft, fr), inter(fb, fr), inter(fb, fl)]
    print('slot', [(round(a, 1), round(b, 1)) for a, b in qq])
    slots.append(qq)
out['slots'] = [[bp(p) for p in q] for q in slots]

# header / top row / misc (source boxes, measured in scripts/measure5-8.py)
out['title_box'] = [bx(408), by(368), bx(663), by(400)]
out['divider'] = {'x0': bx(377), 'x1': bx(691), 'y': by(417.5), 'w': 7.5 * S, 'dash': 33.5 * S, 'gap': 6.4 * S}
out['search'] = {'quad': [bp(p) for p in [(745.5, 358), (1140, 358), (1135, 405), (741.5, 405)]], 'label_box': [bx(759), by(371), bx(865), by(393)]}
out['tab_all'] = {'quad': [bp(p) for p in [(1220, 359), (1316, 357.5), (1311, 404), (1214, 404)]], 'label_box': [bx(1242), by(370), bx(1289), by(390)]}
out['tab_friends'] = {'quad': [bp(p) for p in [(1325, 359), (1514, 357.5), (1507.5, 402.5), (1319, 404)]], 'label_box': [bx(1361), by(369), bx(1473), by(391)]}
out['close'] = {'box': [bx(1529), by(316), bx(1628), by(405)], 'x_box': [bx(1561), by(340), bx(1595), by(379)]}
out['scroll'] = {'box': [bx(1652), by(440), bx(1661), by(555)]}

# ---------- reference ----------
gv = SRC.crop((0, GT, 2000, GB)); gv.resize((1920, round((GB - GT) * S)), Image.LANCZOS).save('art/reference.png')

# ---------- avatars (placeholder crops with a navy matte) ----------
NAVY = np.array([1, 4, 26.]); DOT = np.array([15, 22, 49.])
def avatar(x0, y0, x1, y1, name):
    sub = A[y0:y1, x0:x1]
    d = np.minimum(np.linalg.norm(sub - NAVY, axis=-1), np.linalg.norm(sub - DOT, axis=-1))
    a = np.clip((d - 12) / 14, 0, 1)
    core = ndi.binary_opening(a > 0.5, iterations=1)
    lab, n = ndi.label(core)
    if n > 1:
        sz = ndi.sum(core, lab, range(1, n + 1)); keep = np.isin(lab, 1 + np.nonzero(sz >= 25)[0]); core = keep
    core = ndi.binary_fill_holes(core)
    a = np.where(core, 1.0, a * ndi.binary_dilation(core, iterations=2))
    a = ndi.gaussian_filter(a, 0.6)
    rgba = np.dstack([sub, a * 255]).astype(np.uint8)
    im = Image.fromarray(rgba).resize(((x1 - x0) * 2, (y1 - y0) * 2), Image.LANCZOS); im.save('art/' + name)
    return [bx(x0), by(y0), round((x1 - x0) * S, 2), round((y1 - y0) * S, 2)]
for cd in cards:
    ox, oy = 741 + cd['c'] * CARD_DX, 438 + cd['r'] * CARD_DY
    x0, y0 = int(round(ox + 2)), int(round(oy + 14)); x1, y1 = x0 + 76, min(y0 + 86, GB)
    cd['avatar'] = avatar(x0, y0, x1, y1, 'avatar_%d%d.png' % (cd['r'], cd['c'])); cd['avatar_file'] = 'avatar_%d%d.png' % (cd['r'], cd['c'])
out['leader']['avatar'] = avatar(370, 462, 452, 552, 'avatar_leader.png')

# ---------- card dots texture (ui-resources id 17, Halftone by Niki): white dots -> light navy ----------
nk = Image.open('../ui_textures/dl/17/a.png').convert('RGBA'); al = np.asarray(nk)[..., 3]
tex = np.zeros(al.shape + (4,), np.uint8); tex[..., :3] = (70, 92, 160); tex[..., 3] = al
Image.fromarray(tex).save('art/tex_dots_card.png')
print('niki size', nk.size)

# ---------- game view: overlay removed, UI painted out (game-view rows only, so no window chrome / video bar bleeds in) ----------
g = A[GT:GB].copy(); Hg = GB - GT
hole = ((du < HALF + 3.5) & (dv < HALF + 3.5) & (alpha_at(xx, yy) > 0.012))[GT:GB]
gap = (~hole).astype(float); fl = g * gap[..., None]
num = np.stack([ndi.gaussian_filter(fl[..., c], 7, mode='nearest') for c in range(3)], -1)
den = ndi.gaussian_filter(gap, 7, mode='nearest')[..., None]
g = np.where(hole[..., None], num / np.maximum(den, 1e-6), g)
known = np.ones((Hg, W0))
boxes = [(8, 166, 182, 226), (365, 352, 705, 430), (735, 325, 1205, 470), (1200, 350, 1525, 412), (1518, 306, 1640, 414),
         (1645, 432, 1668, 562), (0, 1184, 334, 1214), (1494, 1158, 2000, 1214), (688, 612, 716, 648), (1956, 578, 1988, 614),
         (348, 430, 736, 1036),           # leader card + the three translucent slots (filled, not un-composited)
         (733, 428, 1652, 1214)]          # the whole card grid (the 20 px gaps only hold card shadows)
for x0, y0, x1, y1 in boxes: known[max(y0 - GT, 0):y1 - GT, x0:x1] = 0
filled = fill_holes(g, known)
soft = np.stack([ndi.gaussian_filter(filled[..., c], 14, mode='nearest') for c in range(3)], -1)
o = g * known[..., None] + (1 - known[..., None]) * soft
o = np.stack([ndi.gaussian_filter(o[..., c], 2.0, mode='nearest') for c in range(3)], -1)
img = Image.fromarray(np.uint8(np.clip(o, 0, 255))).resize((1920, round(Hg * S)), Image.LANCZOS)
can = np.zeros((1080, 1920, 3)); t0 = round(OFF); can[t0:t0 + img.height] = np.asarray(img)
for r_ in range(t0): can[r_] = can[t0]
for r_ in range(t0 + img.height, 1080): can[r_] = can[t0 + img.height - 1]
Image.fromarray(np.uint8(np.clip(can, 0, 255))).save('art/game_view.png')
json.dump(out, open('work/geom.json', 'w'), indent=1)
print('done')
