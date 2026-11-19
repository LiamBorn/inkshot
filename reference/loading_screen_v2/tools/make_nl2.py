# Cuts the user's transparent group logo (source/group_logo_NL_transparent.webp, 2026-10-11) into separate "N" and
# "L" pictures for the studio card's fly-in (plan §3.2). It replaces make_nl.py (the blue-tile emblem).
#   python3 make_nl2.py <outdir>
# Each letter keeps the logo's own fill (white, grey shading, gloss highlights). Its black outline and white outer
# outline are re-stroked from the fill at the measured thicknesses, so a letter on its own has a full outline. The
# L's white ring is clipped where it lies on the N, as in the logo.
# Writes nl_N.png / nl_L.png (art), nl_N_mask.png / nl_L_mask.png (white silhouettes), nl_layout.json (each
# letter's box in source px) and nl_check.jpg (the original vs the two letters put back together).
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "art")
os.makedirs(OUT, exist_ok=True)

src = Image.open(os.path.join(HERE, "source", "group_logo_NL_transparent.webp")).convert("RGBA")
a = np.asarray(src).astype(np.float32) / 255
r, g, b, alpha = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
H, W = alpha.shape

def smoothstep(e0, e1, x):
    u = np.clip((x - e0) / (e1 - e0), 0, 1)
    return u * u * (3 - 2 * u)

letter = alpha
black = smoothstep(0.42, 0.62, 1 - np.maximum(np.maximum(r, g), b)) * (alpha > 0.5)

# white parts, then their components: the outer white ring touches the transparent outside, the fills don't
white = (letter > 0.5) & (black < 0.5)
lab, n = ndimage.label(white)
outside_near = ndimage.binary_dilation(letter < 0.5, iterations=3)
sizes = ndimage.sum(np.ones_like(r), lab, range(1, n + 1))
fills = []
for i in range(1, n + 1):
    comp = lab == i
    if sizes[i - 1] < 4000:
        continue
    if (comp & outside_near).sum() / max(1, comp.sum()) < 0.05:
        fills.append(comp)
fills.sort(key=lambda m: np.where(m)[1].mean())
assert len(fills) == 2, "expected the N and L fills, got %d" % len(fills)

fill_all = fills[0] | fills[1]
d_out = ndimage.distance_transform_edt(~fill_all)
outer = letter > 0.5
blk = (black > 0.5) & outer
ring_white = outer & ~blk & ~fill_all
black_w = float(np.median(d_out[blk & ndimage.binary_dilation(ring_white, iterations=1)]))
edge = outer & ~ndimage.binary_erosion(outer, iterations=1)
white_w = max(2.0, float(np.median(d_out[edge])) - black_w)
print("black ring %.1f px, white ring %.1f px" % (black_w, white_w))

# the fill's colour: the logo's own, spread from the fill into the outline band (no dark fringe at the fill edge)
inner = ndimage.binary_erosion(fill_all, iterations=2)
_, (iy, ix) = ndimage.distance_transform_edt(~inner, return_indices=True)
fill_rgb = a[..., :3][iy, ix]

layout = {"source": [W, H], "black": black_w, "white": white_w, "letters": {}}
n_d = ndimage.distance_transform_edt(ndimage.gaussian_filter(fills[0].astype(np.float32), 0.8) < 0.5)
n_footprint = np.clip(black_w + 0.5 - n_d, 0, 1)  # the N's fill + black ring
for name, fill in (("N", fills[0]), ("L", fills[1])):
    soft = ndimage.gaussian_filter(fill.astype(np.float32), 0.8)
    d = ndimage.distance_transform_edt(soft < 0.5)
    a_black = np.clip(black_w + 0.5 - d, 0, 1)
    a_all = np.clip(black_w + white_w + 0.5 - d, 0, 1)
    fill_a = np.clip((soft - 0.5) * 3 + 0.5, 0, 1)
    col = np.ones((H, W, 3), np.float32)
    col = col * (1 - a_black[..., None]) + np.array([0.05, 0.05, 0.06])[None, None, :] * a_black[..., None]
    col = col * (1 - fill_a[..., None]) + fill_rgb * fill_a[..., None]
    out = np.zeros((H, W, 4), np.float32)
    out[..., :3] = col
    out[..., 3] = np.maximum(a_all, fill_a)
    full_alpha = out[..., 3].copy()
    if name == "L":
        ring_only = np.clip(a_all - a_black, 0, 1)
        out[..., 3] = np.maximum(np.maximum(a_black, fill_a), ring_only * (1 - n_footprint))
    ys, xs = np.where(full_alpha > 0.01)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    crop = (out[y0:y1, x0:x1] * 255).astype(np.uint8)
    Image.fromarray(crop).save(os.path.join(OUT, "nl_%s.png" % name))
    mask = crop.copy()
    mask[..., :3] = 255
    mask[..., 3] = (full_alpha[y0:y1, x0:x1] * 255).astype(np.uint8)
    Image.fromarray(mask).save(os.path.join(OUT, "nl_%s_mask.png" % name))
    layout["letters"][name] = {"x": int(x0), "y": int(y0), "w": int(x1 - x0), "h": int(y1 - y0)}
    print(name, layout["letters"][name])
json.dump(layout, open(os.path.join(OUT, "nl_layout.json"), "w"), indent=1)

bg = (30, 24, 54, 255)
check = Image.new("RGBA", (W * 2, H), bg)
check.alpha_composite(src, (0, 0))
for name in ("N", "L"):
    L = layout["letters"][name]
    check.alpha_composite(Image.open(os.path.join(OUT, "nl_%s.png" % name)), (W + L["x"], L["y"]))
check.convert("RGB").resize((W, H // 2)).save(os.path.join(OUT, "nl_check.jpg"), quality=90)
print("ok")
