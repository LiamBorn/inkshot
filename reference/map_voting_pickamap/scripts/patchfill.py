# Exemplar (patch) inpainting, Criminisi-style fill order, SSD search via FFT. Used to clear the vote avatar and the
# names out of the CITY / CABINS pictures so they can sit in cards with nothing covering them.
import numpy as np
from scipy import ndimage
from scipy.signal import fftconvolve
def fill(img, hole, P=11, win=None, vwin=None):
    I = img.astype(float).copy(); H, W = hole.shape; h = P // 2
    known = ~hole; C = known.astype(float)
    valid_src = ndimage.binary_erosion(known, np.ones((P, P)), border_value=0)
    gy = np.zeros((H, W)); gx = np.zeros((H, W))
    L = I.mean(2)
    gy, gx = np.gradient(L)
    steps = 0
    while (~known).any():
        front = known.copy(); front = ndimage.binary_dilation(~known) & known
        front = ndimage.binary_dilation(front) & ~known   # unknown pixels touching known
        ys, xs = np.nonzero(front)
        conf = ndimage.uniform_filter(C, P)[ys, xs]
        # data term: gradient strength of the nearby known region
        gm = ndimage.maximum_filter(np.hypot(gx, gy) * known, 5)[ys, xs]
        pr = conf * (0.2 + gm / (gm.max() + 1e-6))
        k = int(np.argmax(pr)); py, px = ys[k], xs[k]
        y0, y1, x0, x1 = max(0, py - h), min(H, py + h + 1), max(0, px - h), min(W, px + h + 1)
        T = I[y0:y1, x0:x1]; M = known[y0:y1, x0:x1].astype(float)
        ph, pw = M.shape
        ssd = np.zeros((H - ph + 1, W - pw + 1))
        Mf = M[::-1, ::-1]
        for c in range(3):
            Ic = I[..., c]; Tc = T[..., c] * M
            ssd += fftconvolve(Ic * Ic, Mf, mode='valid') - 2 * fftconvolve(Ic, Tc[::-1, ::-1], mode='valid') + (Tc * T[..., c]).sum()
        # source patch must be fully known; restrict to a search window if given
        vs = ndimage.binary_erosion(known, np.ones((ph, pw)), border_value=0)
        okmap = vs[ph // 2: ph // 2 + ssd.shape[0], pw // 2: pw // 2 + ssd.shape[1]] if ph % 2 else vs[:ssd.shape[0], :ssd.shape[1]]
        # okmap index (i,j) = patch top-left (i,j); check centre known-ness via erosion map shifted
        okmap = ndimage.binary_erosion(known, np.ones((ph, pw)), origin=(-(ph // 2) if ph % 2 else 0, -(pw // 2) if pw % 2 else 0), border_value=0)[:ssd.shape[0], :ssd.shape[1]]
        if win is not None:
            vw = vwin if vwin is not None else win
            wy0, wy1, wx0, wx1 = max(0, py - vw - ph // 2), py + vw - ph // 2, max(0, px - win - pw // 2), px + win - pw // 2
            w = np.zeros_like(okmap); w[wy0:max(wy0 + 1, wy1), wx0:max(wx0 + 1, wx1)] = True; okmap &= w
        ssd[~okmap] = np.inf
        if not np.isfinite(ssd).any(): ssd[:] = 0
        i, j = np.unravel_index(np.argmin(ssd), ssd.shape)
        S = I[i:i + ph, j:j + pw]
        u = ~known[y0:y1, x0:x1]
        I[y0:y1, x0:x1][u] = S[u]
        C[y0:y1, x0:x1][u] = conf[k]
        known[y0:y1, x0:x1] = True
        L = I.mean(2); gy, gx = np.gradient(L)
        steps += 1
    return I, steps
