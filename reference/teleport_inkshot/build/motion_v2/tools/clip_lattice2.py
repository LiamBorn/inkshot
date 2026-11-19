"""Dot lattice on the big block top for every full-res frame; solve orthographic camera with a square ground lattice:
(a) roll model, (b) bank model (rotation about the world forward-horizontal axis). Saves lattice_series.json"""
import sys, os, json, glob, numpy as np
from scipy import ndimage as ndi
from scipy.signal import fftconvolve
from scipy.optimize import least_squares
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from common import *
S = {round(r['t'], 3): r for r in json.load(open(os.path.join(ROOT, 'tools', 'series.json')))['rows']}
def centre(t, p):
    r = S[round(t, 3)]; L = np.array([[r['L00'], r['L01']], [r['L10'], r['L11']]]); return L @ p + np.array([r['bx'], r['by']])
def lattice(g, c, half):
    x0, y0 = int(round(c[0])) - half, int(round(c[1])) - half
    p = g[y0:y0+2*half, x0:x0+2*half].astype(float)
    p = -(p - ndi.gaussian_filter(p, 12)); p = ndi.gaussian_filter(p, 1.5)
    win = np.outer(np.hanning(2*half), np.hanning(2*half)); p = p*win
    ac = fftconvolve(p, p[::-1, ::-1], mode='full'); cy, cx = np.array(ac.shape)//2
    out = {}
    for name, guess in (('a1', (6.6, 20.4)), ('a2', (-21.6, 5.9))):
        gx, gy = cx + guess[0], cy - guess[1]
        # search max near guess (+-5 px)
        sub = ac[int(gy)-5:int(gy)+6, int(gx)-5:int(gx)+6]; k = np.unravel_index(np.argmax(sub), sub.shape)
        yy, xx = int(gy)-5+k[0], int(gx)-5+k[1]
        # 2D quadratic fit on 3x3
        Z = ac[yy-1:yy+2, xx-1:xx+2]
        dx = 0.5*(Z[1, 2]-Z[1, 0])/(2*Z[1, 1]-Z[1, 0]-Z[1, 2]); dy = 0.5*(Z[2, 1]-Z[0, 1])/(2*Z[1, 1]-Z[0, 1]-Z[2, 1])
        out[name] = np.array([xx - cx + dx, -(yy - cy + dy)])
    return out['a1'], out['a2']
def M_roll(p):
    s, th, ps, ro = p
    B = np.array([[np.cos(ps), -np.sin(ps)], [np.sin(th)*np.sin(ps), np.sin(th)*np.cos(ps)]])
    R = np.array([[np.cos(ro), -np.sin(ro)], [np.sin(ro), np.cos(ro)]]); return s*R@B
def M_bank(p):
    s, th, ps, ga = p
    c1 = np.array([np.cos(ga)*np.cos(ps), -np.cos(th)*np.sin(ga)*np.cos(ps) + np.sin(th)*np.sin(ps)])
    c2 = np.array([-np.cos(ga)*np.sin(ps), np.cos(th)*np.sin(ga)*np.sin(ps) + np.sin(th)*np.cos(ps)])
    return s*np.c_[c1, c2]
fs = sorted(glob.glob(os.path.join(ROOT, 'clip_full', '*.jpg')))
p_ref = np.array([882.5, 364.0])
rows = []; pr = [22.6, 1.2, 1.17, 0.1]; pb = [22.6, 1.2, 1.17, 0.0]
for f in fs:
    t = round(float(f.split('_')[-1][:-4]), 3)
    if t not in S: continue
    g = load_gray(f)
    c = centre(t, p_ref)*2
    v1, v2 = lattice(g, c, 64)
    M = np.c_[v1, v2]
    fr = least_squares(lambda p: (M_roll(p) - M).ravel(), pr); pr = fr.x
    fb = least_squares(lambda p: (M_bank(p) - M).ravel(), pb); pb = fb.x
    row = dict(t=t, v1=v1.tolist(), v2=v2.tolist(), roll=dict(s=fr.x[0], theta=np.degrees(fr.x[1]), psi=np.degrees(fr.x[2]), roll=np.degrees(fr.x[3]), err=float(np.abs(fr.fun).max())),
               bank=dict(s=fb.x[0], theta=np.degrees(fb.x[1]), psi=np.degrees(fb.x[2]), bank=np.degrees(fb.x[3]), err=float(np.abs(fb.fun).max())),
               k=S[t]['L10'], cur_x=S[t]['cur_x'])
    rows.append(row)
    print(f"t={t:.2f} x={'' if row['cur_x'] is None else round(row['cur_x'],3)!s:>6} |v1|={np.hypot(*v1):.2f} |v2|={np.hypot(*v2):.2f}  ROLL: th={row['roll']['theta']:.2f} psi={row['roll']['psi']:.2f} roll={row['roll']['roll']:+.2f}   BANK: th={row['bank']['theta']:.2f} psi={row['bank']['psi']:.2f} bank={row['bank']['bank']:+.2f} s={row['bank']['s']:.2f}", flush=True)
json.dump(rows, open(os.path.join(ROOT, 'tools', 'lattice_series.json'), 'w'), indent=0)
