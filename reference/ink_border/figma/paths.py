import numpy as np, glob, json
from PIL import Image, ImageDraw
from scipy import ndimage
N = 1440; W, H = 1920, 1080; cx, cy = W / 2, H / 2
thick_t = np.load('thick.npy'); edge = np.load('edge.npy')
ang = 2 * np.pi * np.arange(N) / N
# the white gloss in the bottom-right corner fools the edge test there: use the (mirrored) bottom-left corner's shape instead
for k_ in range(int(8 / 360 * N), int(52 / 360 * N)): thick_t[k_] = thick_t[(N // 2 - k_) % N]
# the last few px of each corner are too thin to measure: continue them along the screen edge as a smooth tail, then slip off-screen
ex, ey = cx + edge * np.cos(ang), cy + edge * np.sin(ang); ds = np.hypot(np.diff(ex, append=ex[0]), np.diff(ey, append=ey[0]))
T0, TAU = 20.0, 26.0; inside = thick_t >= T0; off = np.where(inside, thick_t, -6.0)
for k in range(N):
    if not inside[k]: continue
    for step in (1, -1):
        if inside[(k + step) % N]: continue
        s_, j = 0.0, k
        while s_ < 280:
            j2 = (j + step) % N; s_ += ds[j if step == 1 else j2]; j = j2
            if inside[j]: break
            off[j] = max(off[j], T0 * np.exp(-s_ / TAU) - 6 * np.clip((s_ - 70) / 70, 0, 1))
off = ndimage.gaussian_filter1d(off, 5, mode="wrap")
thin = np.c_[cx + (edge - off) * np.cos(ang), cy + (edge - off) * np.sin(ang)]
# hand-measured corner curves from the 3x zooms (distance from the screen corner); replaces the auto trace, which pinched at the shoulders
from scipy.interpolate import CubicSpline
TOPC = [(-6, 195), (-2, 168), (3, 140), (10, 107), (20, 80), (37, 55), (63, 30), (100, 15), (150, 6), (200, 2), (250, -1), (300, -6)]
BOTC = [(-6, 195), (-2, 172), (2, 147), (7, 120), (13, 93), (23, 67), (40, 43), (67, 25), (100, 15), (140, 8), (180, 4), (230, 2), (290, -2), (340, -6)]
def spl(P):
    P = np.array(P, float); t = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; cs = CubicSpline(t, P); return cs(np.arange(0, t[-1], 2.0))
br = spl(BOTC) * [-1, -1] + [W, H]; bl = spl(BOTC)[::-1] * [1, -1] + [0, H]; tl = spl(TOPC); tr = (spl(TOPC)[::-1] * [-1, 1]) + [W, 0]
loop = np.vstack([br, bl, tl, tr]); la = np.arctan2(loop[:, 1] - cy, loop[:, 0] - cx) % (2 * np.pi); lr = np.hypot(loop[:, 0] - cx, loop[:, 1] - cy); o_ = np.argsort(la)
rad = np.interp(ang, np.r_[la[o_] - 2 * np.pi, la[o_], la[o_] + 2 * np.pi], np.r_[lr[o_], lr[o_], lr[o_]])
thin = np.c_[cx + rad * np.cos(ang), cy + rad * np.sin(ang)]
def resample(P, step, closed=False):
    Q = np.vstack([P, P[0]]) if closed else P
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(Q, axis=0).T))]; n = int(s[-1] / step); t = np.linspace(0, s[-1], n, endpoint=not closed)
    return np.c_[np.interp(t, s, Q[:, 0]), np.interp(t, s, Q[:, 1])]
def smooth(P, sig, closed=False):
    m = 'wrap' if closed else 'nearest'; return np.c_[ndimage.gaussian_filter1d(P[:, 0], sig, mode=m), ndimage.gaussian_filter1d(P[:, 1], sig, mode=m)]
def dp(P, tol):
    keep = np.zeros(len(P), bool); keep[[0, -1]] = True; st = [(0, len(P) - 1)]
    while st:
        a, b = st.pop()
        if b <= a + 1: continue
        A, B = P[a], P[b]; d = B - A; L = np.hypot(*d) + 1e-9; dist = np.abs(d[0] * (P[a + 1:b, 1] - A[1]) - d[1] * (P[a + 1:b, 0] - A[0])) / L
        i = int(np.argmax(dist)) + a + 1
        if dist[i - a - 1] > tol: keep[i] = True; st += [(a, i), (i, b)]
    return P[keep]
def dp_closed(P, tol):
    n = len(P); a = dp(P[:n // 2 + 1], tol); b = dp(np.vstack([P[n // 2:], P[:1]]), tol); return np.vstack([a[:-1], b[:-1]])
f1 = lambda v: ('%.1f' % v).rstrip('0').rstrip('.')
def segs(P):
    out = []; n = len(P)
    for i in range(n - 1):
        p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, n - 1)]; c1 = p1 + (p2 - p0) / 6; c2 = p2 - (p3 - p1) / 6
        out.append('C %s %s %s %s %s %s' % tuple(f1(v) for v in (*c1, *c2, *p2)))
    return ' '.join(out)
def closed_path(P):
    Q = np.vstack([P[-2:], P, P[:2]]); out = ['M %s %s' % (f1(P[0, 0]), f1(P[0, 1]))]; n = len(P)
    for i in range(n):
        p0, p1, p2, p3 = P[(i - 1) % n], P[i], P[(i + 1) % n], P[(i + 2) % n]; c1 = p1 + (p2 - p0) / 6; c2 = p2 - (p3 - p1) / 6
        out.append('C %s %s %s %s %s %s' % tuple(f1(v) for v in (*c1, *c2, *p2)))
    return ' '.join(out) + ' Z'
def open_path(P): return 'M %s %s ' % (f1(P[0, 0]), f1(P[0, 1])) + segs(P)
def ribbon(A, B):   # closed shape: along A then back along B
    return 'M %s %s ' % (f1(A[0, 0]), f1(A[0, 1])) + segs(A) + ' L %s %s ' % (f1(B[-1, 0]), f1(B[-1, 1])) + segs(B[::-1]) + ' Z'
def normals(P):     # unit normals pointing towards the screen edge (away from the centre side)
    T = np.gradient(P, axis=0); T /= np.maximum(np.hypot(*T.T)[:, None], 1e-6); Nn = np.c_[T[:, 1], -T[:, 0]]
    C = np.array([cx, cy]); sgn = np.sign(((P - C) * Nn).sum(1)); return Nn * sgn[:, None]
OUTER = 'M -24 -24 L 1944 -24 L 1944 1104 L -24 1104 Z'
out = {}
# ---------- idle ----------
Pt = smooth(resample(thin, 3, True), 2.2, True); nodes = dp_closed(Pt, 0.45); out['idle_body'] = OUTER + ' ' + closed_path(nodes); print('idle nodes', len(nodes))
def arc_between(P, a, b):   # part of closed P from the point nearest a to the point nearest b, going clockwise (index up)
    i = int(np.argmin(np.hypot(*(P - a).T))); j = int(np.argmin(np.hypot(*(P - b).T)))
    return P[i:j + 1] if j > i else np.vstack([P[i:], P[:j + 1]])
def taper_band(C, off, hw, power=0.7, blurEnds=True):
    n = normals(C); u = np.linspace(0, 1, len(C)); w = hw * np.sin(np.pi * u) ** power
    return C + n * (off + w[:, None]), C + n * (off - w[:, None])
def band_d(C, A, B):
    return ribbon(dp(A, 0.4), dp(B, 0.4))
brC = arc_between(Pt, np.array([1906, 925]), np.array([1745, 1073]))    # clockwise on screen goes right side downwards to bottom
print('BR arc pts', len(brC), brC[0], brC[-1])
A, B = taper_band(brC, 6.0, 6.0); out['idle_gloss_surface'] = band_d(brC, A, B)
A, B = taper_band(brC, 33, 5.0); out['idle_gloss_second'] = band_d(brC, A, B)
A, B = taper_band(brC, 19, 13.5, 0.45); out['idle_gloss_band'] = band_d(brC, A, B)
for nm, a, b, wd in [('tl', np.array([3, 165]), np.array([165, 3]), 22), ('tr', np.array([1755, 3]), np.array([1917, 165]), 22)]:
    C = arc_between(Pt, a, b); A, Bb = taper_band(C, 17, wd, 0.5); out['shade_' + nm] = band_d(C, A, Bb); print(nm, len(C))
# ---------- swell ----------
xl = ndimage.median_filter(np.load('xl.npy'), 9); xr = ndimage.median_filter(np.load('xr.npy'), 5); Ys = np.arange(620, 1060)
y = np.load('thick_y.npy').copy(); y2 = np.load('thick_y2.npy').copy(); v = np.load('thick_v.npy').copy()
xs = np.arange(1920); yc = y.astype(float)
bad = ((xs >= 790) & (xs <= 1095))
AX = [790, 800, 840, 860, 880, 900, 920, 940, 960, 980, 1000, 1020, 1040, 1060, 1080, 1095]; AY = [1050, 1050, 1054, 1057, 1061, 1062, 1058, 1052, 1047, 1047, 1050, 1057, 1064, 1068, 1068, 1066]
yc[bad] = np.interp(xs[bad], AX, AY) - 28; y2[bad] = np.interp(xs[bad], AX, AY)
yc = ndimage.gaussian_filter1d(ndimage.median_filter(yc, 7), 2.5)
right = [(1920 - xr[np.where(Ys == q)[0][0]] - 0.0, q) for q in range(690, 976, 6)]
top_r = [(1926, 650), (1921, 672), (1917, 686)]
bottom = [(float(x), float(yc[x])) for x in range(1812, 205, -6)]
left_anchor = [(150, 1015), (100, 1011), (60, 1002), (38, 984), (30, 958)]
LT = {930: 25, 900: 25, 880: 26, 860: 26, 840: 25, 820: 23, 800: 21, 780: 19, 760: 16.5, 740: 13, 720: 10, 700: 7.5}
left = [(float(t), float(q)) for q, t in LT.items()] + [(3.5, 680), (-2, 664), (-6, 650)]
top_part = thin[(thin[:, 1] < 640)]        # thin points ordered by angle: starts on the right side going up? keep index order from left side over the top
ang_deg = np.degrees(np.arctan2(thin[:, 1] - cy, thin[:, 0] - cx)) % 360
order = np.argsort(ang_deg); T = thin[order]; A_ = ang_deg[order]
tp = T[(A_ > 180) & (T[:, 1] < 640)]         # left side -> over the top -> right side (clockwise)
Px = np.vstack([np.array(top_r), np.array(right), np.array(bottom), np.array(left_anchor), np.array(left), tp])
Ps = smooth(resample(Px, 3, True), 2.4, True); nodes = dp_closed(Ps, 0.5); out['swell_body'] = OUTER + ' ' + closed_path(nodes); print('swell nodes', len(nodes))
# surface curve for lines: from up the right side, along the bottom, up the left side
a0 = np.array([1906, 800]); b0 = np.array([22, 800])
Cs = arc_between(Ps, a0, b0); print('swell surface pts', len(Cs), Cs[0], Cs[-1])
# band thickness (surface to second line), read off the columns, default 27
dd = np.clip(ndimage.median_filter(y2 - yc, 61), 19, 32); dd = ndimage.gaussian_filter1d(dd, 20)
xq = np.clip(Cs[:, 0].round().astype(int), 0, 1919); D = dd[xq].copy()
D[(Cs[:, 1] < 975) | (Cs[:, 0] < 205)] = 27.0; D = ndimage.gaussian_filter1d(D, 10)
fade = np.clip((Cs[:, 1] - 800) / 90, 0.45, 1); D *= fade
n = normals(Cs); L2 = Cs + n * D[:, None]
out['swell_band'] = ribbon(dp(smooth(Cs + n * 0.2, 0.5), 0.45), dp(smooth(L2, 2), 0.45))
out['swell_surface'] = open_path(dp(smooth(Cs + n * 1.2, 0.5), 0.4))
out['swell_second'] = open_path(dp(smooth(L2, 2), 0.4))
# brightness along x for the two lines (gradient stops)
fs = sorted(glob.glob('f/*.jpg')); top, bot = 83, 1745
I = np.asarray(Image.open(fs[27]).convert('RGB').crop((0, top, 2940, bot)).resize((1920, 1080), Image.LANCZOS)).astype(float); G = ndimage.gaussian_filter(I[..., 1], 0.6)
sv = np.zeros(1920)
for x in range(1920): y0 = int(round(yc[x])); sv[x] = G[y0 - 1:y0 + 7, x].max() if 900 < y0 < 1070 else 60
hid = (xs < 206) | ((xs > 800) & (xs < 1100))
vv = v.copy(); vv[hid] = 120; sv[hid] = 110
vv = ndimage.gaussian_filter1d(ndimage.median_filter(vv, 31), 14); sv = ndimage.gaussian_filter1d(ndimage.median_filter(sv, 31), 14)
xmin, xmax = Cs[:, 0].min(), Cs[:, 0].max(); print('line x range', xmin, xmax)
pos = np.linspace(xmin, xmax, 25); clamp = lambda a: float(np.clip(a, 0.1, 1))
out['stops_second'] = [[round(float((p - xmin) / (xmax - xmin)), 4), round(clamp((vv[int(np.clip(p, 0, 1919))] - 45) / 150), 3)] for p in pos]
out['stops_surface'] = [[round(float((p - xmin) / (xmax - xmin)), 4), round(clamp((sv[int(np.clip(p, 0, 1919))] - 55) / 170), 3)] for p in pos]
json.dump(out, open('paths.json', 'w'))
print({k: len(v) if isinstance(v, str) else 'stops' for k, v in out.items()}, sum(len(v) for v in out.values() if isinstance(v, str)))
print(out['stops_second'][:6], out['stops_surface'][:6])
im = Image.open(fs[27]).convert('RGB').crop((0, top, 2940, bot)).resize((1920, 1080), Image.LANCZOS); d = ImageDraw.Draw(im)
d.line([tuple(p) for p in Ps] + [tuple(Ps[0])], fill=(255, 255, 0), width=1); d.line([tuple(p) for p in L2], fill=(0, 255, 255), width=1); im.crop((0, 620, 1920, 1080)).resize((1440, 345), Image.LANCZOS).save('chk_swell.png')
vis = Image.open('ref_thin.png').convert('RGB'); dd_ = ImageDraw.Draw(vis); dd_.line([tuple(p) for p in Pt] + [tuple(Pt[0])], fill=(255, 255, 0), width=1)
w_ = Image.new('RGB', (1210, 600), (255, 0, 0)); w_.paste(vis.crop((0, 0, 200, 200)).resize((600, 600), Image.LANCZOS), (0, 0)); w_.paste(vis.crop((1720, 0, 1920, 200)).resize((600, 600), Image.LANCZOS), (610, 0)); w_.save('chk_tails.png')
