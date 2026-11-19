import sys; sys.path.append("/Users/liamsantos/Library/Python/3.9/lib/python/site-packages")
from PIL import Image
import numpy as np
from scipy import ndimage
def _blur(a, s): return np.dstack([ndimage.gaussian_filter(a[..., i], s) for i in range(a.shape[2])]) if a.ndim == 3 else ndimage.gaussian_filter(a, s)
def inpaint(img, mask, it=300, k=1):
    """fill mask pixels smoothly from their surroundings; k>1 works at 1/k size and blends back softly"""
    img = img.copy(); mask = mask.copy()
    if k > 1:
        H, W = mask.shape
        sm = np.asarray(Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).resize((W // k, H // k), Image.BILINEAR)).astype(float)
        mm = np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).resize((W // k, H // k), Image.NEAREST)) > 0
        mm = ndimage.binary_dilation(mm, iterations=1)
        f = inpaint(sm, mm, it, 1)
        up = np.asarray(Image.fromarray(np.clip(f, 0, 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)).astype(float)
        soft = np.clip(ndimage.gaussian_filter(ndimage.binary_dilation(mask, iterations=2).astype(float), 2) * 1.5, 0, 1)[..., None]
        return img * (1 - soft) + up * soft
    known = (~mask).astype(float); todo = mask.copy()
    for s in (25, 80, 250, 800):
        if not todo.any(): break
        num = _blur(img * known[..., None], s); den = _blur(known, s)
        ok = todo & (den > 1e-3)
        img[ok] = (num / np.maximum(den, 1e-9)[..., None])[ok]; todo &= ~ok
    if todo.any(): img[todo] = img[~mask].mean(0)
    for s in (12, 6, 3):
        num = _blur(img, s); img[mask] = num[mask]
    for _ in range(it):
        avg = np.dstack([ndimage.uniform_filter(img[..., c], 3) for c in range(3)])
        img[mask] = avg[mask]
    return img
