# Cuts the new INKSHOT logo (2026-11-06) off its light watercolour background -> transparent PNG.
#   1. background plate: the light, low-saturation pixels, blurred (normalised convolution) and filled under the logo
#   2. hard cut: flood fill from the image border over pixels close to the plate; everything not reached is the logo
#      (so the white highlights and pale letter faces inside the dark outlines stay fully opaque)
#   3. soft edge: in a thin band on the boundary, alpha = projection of (C - B) on (F - B), F = nearest solid logo
#      colour, B = the plate; edge colours are un-mixed from the background (no white fringe on a dark screen)
#   4. specks: tiny islands that are nearly background-coloured (watercolour texture) are dropped
# Usage: python3 cut_background.py <src.png> <out_dir>
# Writes: inkshot_logo_v3_transparent_full.png (the source canvas), inkshot_logo_v3.png (cropped to the logo + 8 px),
#         check_dark.jpg / check_checker.jpg previews, cut.json (crop box, stats).
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)

C = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32)
H, W, _ = C.shape
mx, mn = C.max(-1), C.min(-1)
sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)

# 1) plate
cand = (mx >= 222) & (sat <= 0.21)
cand = ndimage.binary_erosion(cand, iterations=2)
SIG = 18


def nblur(img, w, sig):
    num = np.stack([ndimage.gaussian_filter(img[..., k] * w, sig) for k in range(3)], -1)
    den = ndimage.gaussian_filter(w.astype(np.float32), sig)[..., None]
    return num, den


num, den = nblur(C, cand, SIG)
plate = num / np.maximum(den, 1e-6)
# where the logo is wide the local blur has no support: fill from progressively wider blurs
for sig in (40, 90, 200):
    weak = den[..., 0] < 0.05
    if not weak.any():
        break
    n2, d2 = nblur(C, cand, sig)
    p2 = n2 / np.maximum(d2, 1e-6)
    plate[weak] = p2[weak]
    den = np.where(weak[..., None], d2, den)

dist = np.sqrt(((C - plate) ** 2).sum(-1))

# 2) hard cut: flood fill from the border
# 50 (sweep 20/35/50/65, check/sweep_*.png): 35 kept the lavender haze under the letters and pale splash rims as
# white blobs; 65 opened a hole into a droplet's highlight. The thin white rim outside the dark outline (bits of the
# T and the base) is brighter than the plate: it goes with the background so no broken white slivers are left.
BGT = float(os.environ.get("BGT", "50"))
lum = C.mean(-1)
plum = plate.mean(-1)
bglike = (dist < BGT) | ((lum >= plum - 6) & (sat < 0.10))
lab, n = ndimage.label(bglike)
border_ids = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
border_ids = border_ids[border_ids > 0]
bg = np.isin(lab, border_ids)
fg = ~bg

# 4) specks: islands under 60 px whose mean colour is close to the plate, or under 6 px
flab, fn = ndimage.label(fg)
sizes = ndimage.sum(np.ones((H, W)), flab, range(1, fn + 1))
meand = ndimage.mean(dist, flab, range(1, fn + 1))
drop = np.zeros(fn + 1, bool)
for i in range(fn):
    if sizes[i] < 6 or (sizes[i] < 60 and meand[i] < 45):
        drop[i + 1] = True
fg &= ~drop[flab]

# 3) soft edge
solid = ndimage.binary_erosion(fg, iterations=3)
clear = ~ndimage.binary_dilation(fg, iterations=2)
unknown = ~solid & ~clear
_, (iy, ix) = ndimage.distance_transform_edt(~solid, return_indices=True)
F = C[iy, ix]
# average the nearest solid colour over a small window for stability
Fs = np.stack([ndimage.uniform_filter(F[..., k], 3) for k in range(3)], -1)
B = plate
FB = Fs - B
den2 = (FB ** 2).sum(-1)
alpha_u = np.clip(((C - B) * FB).sum(-1) / np.maximum(den2, 1e-6), 0, 1)
# fg colour too close to the background to tell (a pale edge): keep the hard cut
weakc = den2 < 30 ** 2
alpha_u = np.where(weakc, fg.astype(np.float32), alpha_u)
alpha = np.where(solid, 1.0, np.where(clear, 0.0, alpha_u)).astype(np.float32)
alpha[alpha < 0.04] = 0
alpha[alpha > 0.97] = 1

# un-mix edge colours: C = a*Fc + (1-a)*B
a3 = np.maximum(alpha, 1e-3)[..., None]
Fc = np.clip((C - (1 - alpha[..., None]) * B) / a3, 0, 255)
# very faint pixels: use the nearest solid colour (the un-mix is noisy there)
Fc = np.where((alpha < 0.35)[..., None], Fs, Fc)
out_rgb = np.where(unknown[..., None], Fc, C)
out_rgb = np.where((alpha == 0)[..., None], 0, out_rgb)

rgba = np.dstack([out_rgb, alpha * 255]).round().clip(0, 255).astype(np.uint8)
Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "inkshot_logo_v3_transparent_full.png"))

ys, xs = np.where(rgba[..., 3] > 0)
PAD = 8
x0, x1 = max(0, xs.min() - PAD), min(W, xs.max() + 1 + PAD)
y0, y1 = max(0, ys.min() - PAD), min(H, ys.max() + 1 + PAD)
crop = Image.fromarray(rgba[y0:y1, x0:x1], "RGBA")
crop.save(os.path.join(OUT, "inkshot_logo_v3.png"))

# previews
for name, colour in (("check_dark.jpg", (14, 16, 30)), ("check_light.jpg", (235, 235, 240))):
    bgim = Image.new("RGBA", crop.size, colour + (255,))
    bgim.alpha_composite(crop)
    bgim.convert("RGB").save(os.path.join(OUT, name), quality=92)
cw, ch = crop.size
chk = np.zeros((ch, cw, 3), np.uint8)
yy, xx = np.mgrid[0:ch, 0:cw]
chk[...] = np.where((((yy // 16) + (xx // 16)) % 2 == 0)[..., None], 200, 120)
cb = Image.fromarray(chk).convert("RGBA")
cb.alpha_composite(crop)
cb.convert("RGB").save(os.path.join(OUT, "check_checker.jpg"), quality=92)

info = {
    "source": [W, H],
    "crop": {"x": int(x0), "y": int(y0), "w": int(x1 - x0), "h": int(y1 - y0)},
    "opaque_px": int((alpha == 1).sum()),
    "soft_px": int(((alpha > 0) & (alpha < 1)).sum()),
    "islands_kept": int(ndimage.label(alpha > 0)[1]),
}
json.dump(info, open(os.path.join(OUT, "cut.json"), "w"), indent=1)
print(json.dumps(info))
