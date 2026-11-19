"""Find one floor level: points that fit a single affine map (<thr px) in the extreme frames;
fit rank-3 model (plane + parallax) and per-frame affine of that plane."""
import sys, os, json, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
d = np.load(os.path.join(ROOT, 'tools', 'tracks.npz'))
P, POS, SC, ts = d['P'], d['POS'], d['SC'], d['ts']
F, N = SC.shape
ok = (SC > 0.8).all(0)
idx = np.where(ok)[0]
Pr = P[ok]; X = POS[:, ok]
n = len(idx)
rng = np.random.default_rng(0)
ext = [int(np.argmin(abs(ts - t))) for t in (0.5, 1.7, 2.75, 3.75)]
def aff_fit(a, b):
    A = np.c_[a, np.ones(len(a))]
    sol, *_ = np.linalg.lstsq(A, b, rcond=None); return sol
def aff_res(sol, a, b):
    return np.linalg.norm(np.c_[a, np.ones(len(a))] @ sol - b, axis=1)
best = None
for it in range(4000):
    s = rng.choice(n, 3, replace=False)
    inl = np.ones(n, bool)
    for t in ext:
        sol = aff_fit(Pr[s], X[t, s]); inl &= aff_res(sol, Pr, X[t]) < 1.5
    if best is None or inl.sum() > best.sum(): best = inl
for _ in range(5):
    inl = np.ones(n, bool)
    for t in ext:
        sol = aff_fit(Pr[best], X[t, best]); inl &= aff_res(sol, Pr, X[t]) < 1.5
    best = inl
print('single-level consensus:', best.sum(), 'of', n)
# also second level among the rest
rest = ~best
best2 = None
for it in range(4000):
    s = rng.choice(np.where(rest)[0], 3, replace=False)
    inl = rest.copy()
    for t in ext:
        sol = aff_fit(Pr[s], X[t, s]); inl &= aff_res(sol, Pr, X[t]) < 1.5
    if best2 is None or inl.sum() > best2.sum(): best2 = inl
print('second level:', best2.sum())
np.save(os.path.join(ROOT, 'tools', 'level1.npy'), idx[best]); np.save(os.path.join(ROOT, 'tools', 'level2.npy'), idx[best2])
# draw
from PIL import Image, ImageDraw
im = Image.open(frame_list()[0][int(d['REF'])]).convert('RGB'); dr = ImageDraw.Draw(im)
for k in range(n):
    x, y = Pr[k]; c = (0, 255, 0) if best[k] else ((255, 160, 0) if best2[k] else (255, 0, 0))
    dr.ellipse((x-4, y-4, x+4, y+4), outline=c, width=2)
im.save(os.path.join(ROOT, 'clip_check', 'levels_ref.jpg'), quality=85)
