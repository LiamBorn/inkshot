"""Track stage features through every frame by NCC against the reference frame,
rectified through the running homography (ref -> frame). Saves tracks.npz."""
import sys, numpy as np
from scipy import ndimage as ndi
from numpy.lib.stride_tricks import sliding_window_view as swv
sys.path.insert(0, sys.argv[1]); from common import *
REF = int(sys.argv[2]) if len(sys.argv) > 2 else 20
fs, ts = frame_list()
F = len(fs)
G = [load_gray(f) for f in fs]
H0, W0 = G[0].shape
ref = G[REF]

# --- stage mask in the ref frame (sharp region, not UI) ---
gm = ndi.gaussian_gradient_magnitude(ref, 1.0)
loc = ndi.uniform_filter(gm, 11)
sharp = loc > 3.0
sharp &= ~ui_mask(ref.shape, pad=14)
st = ndi.binary_closing(sharp, iterations=6)
st = ndi.binary_fill_holes(st)
lab, n = ndi.label(st)
sizes = ndi.sum(st, lab, range(1, n + 1))
stage = lab == (1 + int(np.argmax(sizes)))
stage = ndi.binary_erosion(stage, iterations=4)

# --- Shi-Tomasi corners ---
Ix = ndi.sobel(ref, 1); Iy = ndi.sobel(ref, 0)
Sxx = ndi.gaussian_filter(Ix*Ix, 2); Syy = ndi.gaussian_filter(Iy*Iy, 2); Sxy = ndi.gaussian_filter(Ix*Iy, 2)
tr = Sxx + Syy; det = Sxx*Syy - Sxy*Sxy
lmin = tr/2 - np.sqrt(np.maximum(tr*tr/4 - det, 0))
lmin[~stage] = 0
r, R = 8, 12
border = r + R + 4
lmin[:border] = 0; lmin[-border:] = 0; lmin[:, :border] = 0; lmin[:, -border:] = 0
mx = ndi.maximum_filter(lmin, 13)
cand = np.argwhere((lmin == mx) & (lmin > 0))
vals = lmin[cand[:, 0], cand[:, 1]]
order = np.argsort(-vals)
cand = cand[order][:420]
P = cand[:, ::-1].astype(np.float64)  # x, y
N = len(P)
print('features', N)

def hom_apply(H, p):
    q = np.c_[p, np.ones(len(p))] @ H.T
    return q[:, :2] / q[:, 2:3]

def hom_fit(a, b):
    # DLT with normalisation
    def norm(p):
        c = p.mean(0); s = np.sqrt(2) / np.mean(np.linalg.norm(p - c, axis=1))
        T = np.array([[s, 0, -s*c[0]], [0, s, -s*c[1]], [0, 0, 1]]); return T
    Ta, Tb = norm(a), norm(b)
    an = hom_apply(Ta, a); bn = hom_apply(Tb, b)
    x, y = an[:, 0], an[:, 1]; u, v = bn[:, 0], bn[:, 1]
    o = np.ones_like(x); z = np.zeros_like(x)
    A = np.empty((2*len(x), 9))
    A[0::2] = np.stack([-x, -y, -o, z, z, z, u*x, u*y, u], 1)
    A[1::2] = np.stack([z, z, z, -x, -y, -o, v*x, v*y, v], 1)
    _, _, Vt = np.linalg.svd(A)
    Hn = Vt[-1].reshape(3, 3)
    H = np.linalg.inv(Tb) @ Hn @ Ta
    return H / H[2, 2]

def hom_ransac(a, b, thr=2.0, iters=150, rng=np.random.default_rng(1)):
    best = None
    n = len(a)
    for _ in range(iters):
        idx = rng.choice(n, 4, replace=False)
        try:
            H = hom_fit(a[idx], b[idx])
        except Exception:
            continue
        e = np.linalg.norm(hom_apply(H, a) - b, axis=1)
        inl = e < thr
        if best is None or inl.sum() > best.sum():
            best = inl
    for _ in range(3):
        H = hom_fit(a[best], b[best])
        e = np.linalg.norm(hom_apply(H, a) - b, axis=1)
        best = e < thr
    return H, best, e

ug = np.arange(-(r + R), r + R + 1, dtype=np.float64)
UU, VV = np.meshgrid(ug, ug)
refpatch = np.stack([ndi.map_coordinates(ref, [P[i, 1] + VV[R:R+2*r+1, R:R+2*r+1], P[i, 0] + UU[R:R+2*r+1, R:R+2*r+1]], order=1) for i in range(N)])
rp = refpatch - refpatch.mean((1, 2), keepdims=True)
rpn = np.sqrt((rp**2).sum((1, 2)))

def track(img, Hp, Rs=R):
    # rectified windows: ref coords P+UV -> Hp -> img
    xs = P[:, 0][:, None, None] + UU[None]; ys = P[:, 1][:, None, None] + VV[None]
    q = np.stack([xs, ys, np.ones_like(xs)], -1) @ Hp.T
    qx = q[..., 0] / q[..., 2]; qy = q[..., 1] / q[..., 2]
    Wn = ndi.map_coordinates(img, [qy.ravel(), qx.ravel()], order=1, mode='nearest').reshape(xs.shape)
    S = swv(Wn, (2*r+1, 2*r+1), axis=(1, 2))  # N, 2R+1, 2R+1, p, p
    Sm = S - S.mean((3, 4), keepdims=True)
    num = np.einsum('nijab,nab->nij', Sm, rp)
    den = np.sqrt((Sm**2).sum((3, 4))) * rpn[:, None, None] + 1e-6
    C = num / den
    k = C.reshape(N, -1).argmax(1)
    iy, ix = np.unravel_index(k, C.shape[1:])
    sc = C[np.arange(N), iy, ix]
    # subpixel
    def sub(c, i, axis):
        out = np.zeros(N)
        for n in range(N):
            if 0 < i[n] < c.shape[axis+1] - 1:
                if axis == 0:
                    a, b, d = c[n, i[n]-1, ix[n]], c[n, i[n], ix[n]], c[n, i[n]+1, ix[n]]
                else:
                    a, b, d = c[n, iy[n], i[n]-1], c[n, iy[n], i[n]], c[n, iy[n], i[n]+1]
                den2 = a - 2*b + d
                if den2 < 0: out[n] = 0.5*(a - d)/den2
        return out
    dy = iy - R + sub(C, iy, 0); dx = ix - R + sub(C, ix, 1)
    edge = (iy == 0) | (iy == 2*R) | (ix == 0) | (ix == 2*R)
    pos = hom_apply(Hp, P + np.c_[dx, dy])
    return pos, sc, edge, np.c_[dx, dy]

Hs = [None]*F; POS = np.zeros((F, N, 2)); SC = np.zeros((F, N)); INL = np.zeros((F, N), bool); RES = np.zeros((F, N))
Hs[REF] = np.eye(3); POS[REF] = P; SC[REF] = 1; INL[REF] = True
def run(seq):
    prev = REF
    for t in seq:
        Hp = Hs[prev]
        for it in range(2):
            pos, sc, edge, d = track(G[t], Hp)
            good = (sc > 0.75) & ~edge
            H, inl, e = hom_ransac(P[good], pos[good], thr=6.0)
            Hp = H
        e_all = np.linalg.norm(hom_apply(H, P) - pos, axis=1)
        Hs[t] = H; POS[t] = pos; SC[t] = sc; RES[t] = e_all
        INL[t] = good
        print(f't={ts[t]:.3f} good={good.sum()} inl={INL[t].sum()} med_res={np.median(e_all[good]):.2f}', flush=True)
        prev = t
run(range(REF + 1, F)); run(range(REF - 1, -1, -1))
np.savez(os.path.join(ROOT, 'tools', 'tracks.npz'), P=P, POS=POS, SC=SC, INL=INL, RES=RES, H=np.array(Hs), ts=ts, REF=REF, stage=stage)
