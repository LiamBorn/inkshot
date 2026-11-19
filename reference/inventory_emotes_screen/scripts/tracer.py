import sys; sys.path.append("/Users/liamsantos/Library/Python/3.9/lib/python/site-packages")
import numpy as np
from PIL import Image
from scipy import ndimage
def moore(mask):
    """outer boundary of the largest blob, as a list of (x,y) pixel corners in order"""
    lab, n = ndimage.label(mask)
    if n > 1:
        s = ndimage.sum(mask, lab, range(1, n + 1)); mask = lab == (1 + np.argmax(s))
    H, W = mask.shape
    m = np.zeros((H + 2, W + 2), bool); m[1:-1, 1:-1] = mask
    ys, xs = np.nonzero(m); i = np.lexsort((xs, ys))[0]; start = (ys[i], xs[i])
    dirs = [(-1,0),(-1,1),(0,1),(1,1),(1,0),(1,-1),(0,-1),(-1,-1)]
    pts = [start]; cur = start; back = 6  # came from the west
    for _ in range(200000):
        for k in range(8):
            d = (back + 1 + k) % 8
            ny, nx = cur[0] + dirs[d][0], cur[1] + dirs[d][1]
            if m[ny, nx]:
                back = (d + 4) % 8; cur = (ny, nx); break
        if cur == start: break
        pts.append(cur)
    return [(x - 1 + 0.5, y - 1 + 0.5) for y, x in pts]
def dp(pts, eps):
    pts = np.asarray(pts, float)
    def rec(a, b):
        if b <= a + 1: return [a]
        p, q = pts[a], pts[b]; seg = q - p; L = np.hypot(*seg) or 1e-9
        d = np.abs(np.cross(seg, pts[a + 1:b] - p)) / L
        i = np.argmax(d)
        if d[i] > eps: return rec(a, a + 1 + i) + rec(a + 1 + i, b)
        return [a]
    n = len(pts); far = int(np.argmax(np.hypot(*(pts - pts[0]).T)))
    idx = rec(0, far) + rec(far, n - 1) + [n - 1]
    return [tuple(pts[i]) for i in sorted(set(idx))]
def trace(score, x0, y0, up=4, thr=0.5, eps=1.0):
    """score: float array (0..1) of a region whose top-left is (x0,y0) in source px; returns polygon in source px"""
    H, W = score.shape
    big = np.asarray(Image.fromarray((np.clip(score, 0, 1) * 255).astype(np.uint8)).resize((W * up, H * up), Image.BICUBIC)) / 255.0
    poly = dp(moore(big > thr), eps)
    return [(round(x0 + x / up, 2), round(y0 + y / up, 2)) for x, y in poly]
def svg_path(poly, ox=0, oy=0, s=1.0):
    return 'M ' + ' L '.join(f'{(x - ox) * s:.2f} {(y - oy) * s:.2f}' for x, y in poly) + ' Z'
