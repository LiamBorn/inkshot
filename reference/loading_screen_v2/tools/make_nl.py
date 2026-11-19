# Rebuilds the group logo's "N" and "L" bubble letters as crisp, separate pictures (the studio card's fly-in,
# plan §3.2), from the Studio capture of the group emblem (rbxassetid://132615497883114 drawn at 1000 px:
# source/capture_group_emblem.jpg, emblem at x/y 40..1040).
#   python3 make_nl.py <outdir>
# Each letter's white fill (with its grey shading) is taken from the capture; its black outline and white outer
# outline are re-stroked from the fill at the measured thicknesses, so a letter on its own has a full outline.
# Writes nl_N.png / nl_L.png (art), nl_N_mask.png / nl_L_mask.png (white silhouettes), nl_layout.json
# (each letter's box in emblem units 0..1000, the tile colours) and nl_check.jpg (rebuilt vs original).
import json, os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "art")
os.makedirs(OUT, exist_ok=True)
UP = 2  # work at 2x the emblem's 1000 px

cap = Image.open(os.path.join(HERE, "source", "capture_group_emblem.jpg")).convert("RGB")
emblem = cap.crop((40, 40, 1040, 1040))
big = emblem.resize((1000 * UP, 1000 * UP), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.8))
a = np.asarray(big).astype(np.float32) / 255
r, g, b = a[..., 0], a[..., 1], a[..., 2]

def smoothstep(e0, e1, x):
    u = np.clip((x - e0) / (e1 - e0), 0, 1)
    return u * u * (3 - 2 * u)

blueness = np.clip((b - np.maximum(r, g)) / 0.24, 0, 1)
letter = smoothstep(0.35, 0.65, 1 - blueness)  # letters (incl. outlines) vs the blue tile
dark = 1 - np.maximum(np.maximum(r, g), b)
black = smoothstep(0.42, 0.62, dark)

# white parts (fill or the outer white outline), then their components: the outer ring touches the blue tile
white = (letter > 0.5) & (black < 0.5)
lab, n = ndimage.label(white)
blue_near = ndimage.binary_dilation(letter < 0.5, iterations=3)
sizes = ndimage.sum(np.ones_like(r), lab, range(1, n + 1))
fills = []
for i in range(1, n + 1):
    comp = lab == i
    if sizes[i - 1] < 4000:
        continue
    touches_blue = (comp & blue_near).sum() / max(1, comp.sum())
    if touches_blue < 0.05:
        fills.append(comp)
fills.sort(key=lambda m: np.where(m)[1].mean())
assert len(fills) == 2, "expected the N and L fills, got %d" % len(fills)

# measured outline thicknesses (in 2x px): the black ring and the white ring around the fills
fill_all = fills[0] | fills[1]
d_out = ndimage.distance_transform_edt(~fill_all)
outer = letter > 0.5
blk = (black > 0.5) & outer
ring_white = outer & ~blk & ~fill_all
blk_outer_edge = blk & ndimage.binary_dilation(ring_white, iterations=1)
black_w = float(np.median(d_out[blk_outer_edge]))
edge = outer & ~ndimage.binary_erosion(outer, iterations=1)
total_w = float(np.median(d_out[edge]))
white_w = max(2.0, total_w - black_w)
print("black ring %.1f px, white ring %.1f px (2x)" % (black_w, white_w))

# the fill's colour: the capture's own (grey shading kept), desaturated, spread into the outline band
rgb = a.copy()
lum = (0.3 * r + 0.59 * g + 0.11 * b)
grey = np.clip(np.maximum(lum, np.maximum(r, g) * 0.98), 0, 1)
_, (iy, ix) = ndimage.distance_transform_edt(~fill_all, return_indices=True)
grey_full = grey[iy, ix]

layout = {"emblem": 1000, "up": UP, "black": black_w / UP, "white": white_w / UP, "letters": {}}
H, W = r.shape
n_soft = ndimage.gaussian_filter(fills[0].astype(np.float32), 0.8)
n_d = ndimage.distance_transform_edt(n_soft < 0.5)
n_footprint = np.clip(black_w + 0.5 - n_d, 0, 1)  # the N's fill + black ring
for name, fill in (("N", fills[0]), ("L", fills[1])):
    soft_fill = ndimage.gaussian_filter(fill.astype(np.float32), 0.8)
    d = ndimage.distance_transform_edt(soft_fill < 0.5)
    inside = np.clip(soft_fill * 2 - 0.0, 0, 1)
    a_black = np.clip(black_w + 0.5 - d, 0, 1)
    a_all = np.clip(black_w + white_w + 0.5 - d, 0, 1)
    fill_a = np.clip((soft_fill - 0.5) * 3 + 0.5, 0, 1)
    out = np.zeros((H, W, 4), np.float32)
    # outer white ring, then the black ring, then the fill on top
    col = np.ones((H, W, 3), np.float32)
    col = col * (1 - a_black[..., None]) + np.array([0.06, 0.06, 0.08])[None, None, :] * a_black[..., None]
    fillc = np.repeat(grey_full[..., None], 3, axis=2)
    col = col * (1 - fill_a[..., None]) + fillc * fill_a[..., None]
    out[..., :3] = col
    out[..., 3] = np.maximum(a_all, fill_a)
    full_alpha = out[..., 3].copy()
    if name == "L":
        ring_only = np.clip(a_all - a_black, 0, 1)  # the white outer ring
        out[..., 3] = np.maximum(np.maximum(a_black, fill_a), ring_only * (1 - n_footprint))
    ys, xs = np.where(out[..., 3] > 0.01)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    crop = (out[y0:y1, x0:x1] * 255).astype(np.uint8)
    Image.fromarray(crop).save(os.path.join(OUT, "nl_%s.png" % name))
    mask = crop.copy()
    mask[..., :3] = 255
    mask[..., 3] = (full_alpha[y0:y1, x0:x1] * 255).astype(np.uint8)  # the full silhouette (ring unclipped)
    Image.fromarray(mask).save(os.path.join(OUT, "nl_%s_mask.png" % name))
    layout["letters"][name] = {"x": x0 / UP, "y": y0 / UP, "w": (x1 - x0) / UP, "h": (y1 - y0) / UP, "png": [int(x1 - x0), int(y1 - y0)]}
    print(name, layout["letters"][name])

layout["tile"] = {"glow": [73, 191, 252], "edge": [6, 120, 253], "bottom": [0, 57, 232]}
json.dump(layout, open(os.path.join(OUT, "nl_layout.json"), "w"), indent=1)

# check: the rebuilt letters (L over N) on the original tile, next to the original
check = Image.new("RGB", (2000, 1000), (20, 20, 30))
check.paste(emblem, (0, 0))
tile = emblem.copy().convert("RGBA")
for name in ("N", "L"):
    L = layout["letters"][name]
    img = Image.open(os.path.join(OUT, "nl_%s.png" % name)).resize((round(L["w"]), round(L["h"])), Image.LANCZOS)
    tile.alpha_composite(img, (round(L["x"]), round(L["y"])))
check.paste(tile.convert("RGB"), (1000, 0))
check.resize((1000, 500)).save(os.path.join(OUT, "nl_check.jpg"), quality=90)
print("ok")
