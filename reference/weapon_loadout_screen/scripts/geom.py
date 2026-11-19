# Traced icon shapes for the WEAPON LOADOUT board -> work/geom.json (source-frame px; build.js maps them to the board)
#   python3 -I scripts/geom.py   (run from reference/weapon_loadout_screen)
import sys, json
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
sys.path.insert(0, 'scripts')
import numpy as np
from PIL import Image
from scipy import ndimage
from tracer import moore, dp

A = np.asarray(Image.open('ref_weapon_loadout.webp').convert('RGB')).astype(float)

def blobs(mask, x0, y0, up=4, eps=0.9, min_px=25, blur=0.0):
    """every blob of a boolean mask as a polygon in source px"""
    sc = mask.astype(float)
    if blur: sc = ndimage.gaussian_filter(sc, blur)
    H, W = sc.shape
    big = np.asarray(Image.fromarray((sc * 255).astype(np.uint8)).resize((W * up, H * up), Image.BICUBIC)) / 255.0 > 0.5
    lab, n = ndimage.label(big); out = []
    for i in range(1, n + 1):
        m = lab == i
        if m.sum() < min_px * up * up: continue
        poly = dp(moore(m), eps)
        out.append([(round(x0 + x / up, 2), round(y0 + y / up, 2)) for x, y in poly])
    return out

def region(x0, y0, x1, y1): return A[y0:y1, x0:x1], x0, y0
def white(P, lo=165, sat=60): return (P.min(2) > lo) & (P.max(2) - P.min(2) < sat)

g = {}
# SKINS icon (blaster sticker): white body, outline drawn later as a black OUTSIDE stroke
P, x0, y0 = region(880, 1046, 985, 1123)
g['skins_icon'] = blobs(ndimage.binary_closing(white(P, 150), iterations=1), x0, y0, min_px=20, blur=0.6)
# EXIT icon (X made of two slanted bars; the short bar is cut in two by the long one)
P, x0, y0 = region(1028, 1050, 1108, 1123)
g['exit_icon'] = blobs(white(P, 150), x0, y0, min_px=20, blur=0.6)
# Padlock (Sniper row, the cleanest): outer white silhouette, the shackle window, the keyhole
P, x0, y0 = region(376, 1056, 450, 1132)
w = white(P, 150, 70)
w = ndimage.binary_closing(w, iterations=1)
lab, n = ndimage.label(w); s = ndimage.sum(w, lab, range(1, n + 1)); w = lab == (1 + np.argmax(s))
filled = ndimage.binary_fill_holes(w)
g['lock_outer'] = blobs(filled, x0, y0, min_px=50, blur=0.6)
holes = filled & ~w
hl, hn = ndimage.label(holes); hs = ndimage.sum(holes, hl, range(1, hn + 1))
hole_polys = []
for i in np.argsort(hs)[::-1][:2]:
    hole_polys += blobs(hl == (i + 1), x0, y0, min_px=8, blur=0.5)
# the higher hole is the shackle window, the lower one the keyhole
hole_polys.sort(key=lambda p: min(y for _, y in p))
g['lock_window'], g['lock_keyhole'] = hole_polys[0], hole_polys[1]
g['lock_centre'] = [round(x0 + np.nonzero(filled)[1].mean(), 2), round(y0 + np.nonzero(filled)[0].mean(), 2)]
json.dump(g, open('work/geom.json', 'w'))
print({k: (len(v) if isinstance(v, list) else v) for k, v in g.items()}, [len(p) for p in g['skins_icon']], [len(p) for p in g['exit_icon']])
