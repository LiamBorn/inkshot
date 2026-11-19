"""
Splits the glossy ink-blob button (source.webp) into tintable layers for Roblox.

Pieces: the main panel ("Body", with its bottom drip) and each droplet. Every piece gets the same
white layers, so ImageColor3 recolours it in Studio:
  Outline  full silhouette (shows as the dark ring)          tint = the piece's navy
  Base     interior coverage                                  tint = deep blue
  Glow     cyan light (gradient, rim)                         tint = cyan
  Tint     lavender light (bottom-left glow)                  tint = violet
  Shine    white highlights                                   tint = white
Where a droplet touches the panel, each piece's ring is rebuilt from its own outline thickness, so
pieces can be moved apart cleanly.

Interior colour model (B is saturated everywhere inside, so only R and G carry information):
  I = lerp(lerp(lerp(BASE, GLOW, g), TINT, v), WHITE, s)
Output: layers/<Piece>_<Layer>.png (white RGB, alpha = layer), layout.json, preview.png.
"""

import json
import os

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "layers")
SCALE = 0.75  # export scale (the source is 1328x1184; Roblox keeps textures up to 1024 px)

src = np.asarray(Image.open(os.path.join(HERE, "source.webp")).convert("RGBA")).astype(np.float64)
rgb = src[..., :3]
A = np.clip(src[..., 3] / 252.0, 0, 1)
R, G, B = rgb[..., 0], rgb[..., 1], rgb[..., 2]
H, W = A.shape

# ---- pieces: connected interiors ---------------------------------------------------------------
# The droplet outlines carry thin gloss streaks as light as the fill; an opening drops them so each
# interior is the fill alone (the streaks are drawn back by the colour layers below).
raw_interior = (B > 200) & (A > 0.5)
disk = np.hypot(*np.mgrid[-3:4, -3:4]) <= 3.2
interior = ndimage.binary_opening(raw_interior, structure=disk)
labels, count = ndimage.label(interior)
sizes = ndimage.sum(interior, labels, range(1, count + 1))
pieces = [i + 1 for i, s in enumerate(sizes) if s > 150]
pieces.sort(key=lambda k: -sizes[k - 1])
body = pieces[0]
droplets = pieces[1:]
# droplets ordered top-left to bottom-left along the cluster (by angle around the panel corner)
centroids = {k: ndimage.center_of_mass(labels == k) for k in pieces}
droplets.sort(key=lambda k: centroids[k][0] - centroids[k][1])  # top-right of the cluster first

dist = {}
for k in pieces:
    dist[k] = ndimage.distance_transform_edt(labels != k)
stack = np.stack([dist[k] for k in pieces])
owner = np.array(pieces)[np.argmin(stack, axis=0)]

# ---- palette ----------------------------------------------------------------------------------
inside_all = interior & (A > 0.95)
BASE = np.array([np.percentile(R[inside_all & (R < 40)], 50), np.percentile(G[inside_all & (R < 40)], 0.5), 253.0])
GLOW = np.array([np.percentile(R[inside_all & (G > 240) & (R < 60)], 50), np.percentile(G[inside_all & (R < 60)], 99.5), 253.0])
TINT = np.array([255.0, 80.0, 253.0])
WHITE = np.array([255.0, 255.0, 255.0])
print("palette BASE", BASE.round(1), "GLOW", GLOW.round(1))


def solve(IR, IG):
    """(g, v, s) for interior colours (arrays of R and G)."""
    b = BASE[:2]
    c = GLOW[:2]
    t = TINT[:2]
    w = WHITE[:2]
    P = np.stack([IR, IG], axis=-1)
    # white: move the point away from WHITE until it is inside triangle (b, c, t) - minimal s
    # the far edge of the triangle from WHITE is c->t; find s where P' crosses that line
    def side(Q):  # >0 on the triangle side of edge c->t
        e = t - c
        n = np.array([-e[1], e[0]])
        if np.dot(n, b - c) < 0:
            n = -n
        return (Q - c) @ n

    s = np.zeros(P.shape[:-1])
    outside = side(P) < 0
    if outside.any():
        Po = P[outside]
        # P' = P + k (P - w), k = s/(1-s); solve side(P') = 0 for k (linear)
        e = t - c
        n = np.array([-e[1], e[0]])
        if np.dot(n, b - c) < 0:
            n = -n
        num = -((Po - c) @ n)
        den = (Po - w) @ n
        with np.errstate(divide="ignore", invalid="ignore"):
            k = np.where(np.abs(den) > 1e-9, num / den, 1e6)  # den ~ 0: the point IS white
        k = np.clip(k, 0, 1e6)
        s_out = k / (1 + k)
        s[outside] = s_out
    Pp = (P - s[..., None] * w) / np.maximum(1 - s[..., None], 1e-6)
    # barycentric in (b, c, t)
    T = np.array([[c[0] - b[0], t[0] - b[0]], [c[1] - b[1], t[1] - b[1]]])
    Ti = np.linalg.inv(T)
    lam = (Pp - b) @ Ti.T  # lam[...,0] = lambda_c, lam[...,1] = lambda_t
    lc = np.clip(lam[..., 0], 0, 1)
    lt = np.clip(lam[..., 1], 0, 1)
    total = np.maximum(lc + lt, 1e-9)
    over = total > 1
    lc = np.where(over, lc / total, lc)
    lt = np.where(over, lt / total, lt)
    v = lt
    g = np.where(v < 0.999, lc / np.maximum(1 - v, 1e-6), 0)
    return np.clip(g, 0, 1), np.clip(v, 0, 1), np.clip(s, 0, 1)


os.makedirs(OUT, exist_ok=True)
layout = {"source": [W, H], "scale": SCALE, "palette": {}, "pieces": []}
layout["palette"] = {
    "Base": BASE.round().astype(int).tolist(),
    "Glow": GLOW.round().astype(int).tolist(),
    "Tint": TINT.round().astype(int).tolist(),
    "Shine": WHITE.round().astype(int).tolist(),
}
composite = np.zeros((H, W, 4))


def over(dst, color, alpha):
    a = alpha[..., None]
    out_a = a + dst[..., 3:4] * (1 - a)
    out_rgb = np.where(out_a > 0, (color * a + dst[..., :3] * dst[..., 3:4] * (1 - a)) / np.maximum(out_a, 1e-9), 0)
    return np.concatenate([out_rgb, out_a], axis=-1)


names = {body: "Body"}
for i, k in enumerate(droplets):
    names[k] = "Droplet%d" % (i + 1)

for k in [body] + droplets:
    d = dist[k]
    mine = owner == k
    others = np.min(np.stack([dist[j] for j in pieces if j != k]), axis=0) if len(pieces) > 1 else np.full(d.shape, 1e9)
    edge = mine & (A > 0.35) & (A < 0.65) & (others > d + 12)
    T = float(np.median(d[edge]))
    recon = np.clip(T + 0.5 - d, 0, 1)
    if k == body:
        # the panel keeps its exact outer edge; under the droplets its ring is rebuilt
        sil = np.where(mine & (d <= T + 1.0), A, recon)
    else:
        # a droplet's ring width varies around it: measure it by angle on the free edge and
        # interpolate across the places where it touches the panel or a neighbour, then rebuild
        # the whole ring so the droplet stays clean when it is moved
        cy, cx = centroids[k]
        yy, xx = np.mgrid[0:H, 0:W]
        theta = np.arctan2(yy - cy, xx - cx)
        free = mine & (A > 0.35) & (A < 0.65) & (others > d + 8)
        bins = 72
        idxs = ((theta[free] + np.pi) / (2 * np.pi) * bins).astype(int) % bins
        width = np.full(bins, np.nan)
        for b_ in range(bins):
            vals = d[free][idxs == b_]
            if len(vals) >= 2:
                width[b_] = np.median(vals)
        known = ~np.isnan(width)
        xs_ = np.arange(bins)
        width = np.interp(xs_, xs_[known], width[known], period=bins)
        width = np.convolve(np.concatenate([width[-2:], width, width[:2]]), np.ones(5) / 5, "valid")
        pos = (theta + np.pi) / (2 * np.pi) * bins - 0.5
        lo = np.floor(pos).astype(int) % bins
        hi = (lo + 1) % bins
        f = pos - np.floor(pos)
        Tmap = width[lo] * (1 - f) + width[hi] * f
        sil = np.clip(Tmap + 0.5 - d, 0, 1)
        T = float(np.median(width))
    sil = np.maximum(sil, (labels == k).astype(float))
    ring = mine & (A > 0.95) & (B < 170) & (d > 2) & (d < T - 1)
    navy = np.median(rgb[ring], axis=0)
    # light colours over the ring: the fill, its soft edge and the gloss streaks on the outline
    lighter = mine & (sil > 0.5) & (B > navy[2] + 20)
    cov = np.where(lighter, np.clip((B - navy[2]) / (252 - navy[2]), 0, 1), 0)
    cov = np.where(labels == k, np.maximum(cov, 0.68), cov)
    # interior colour where it is reliable, then extend to the soft edge
    reliable = cov >= 0.6
    I = np.clip(navy + (rgb - navy) / np.maximum(cov[..., None], 1e-6), 0, 255)
    g = np.zeros(d.shape)
    v = np.zeros(d.shape)
    s = np.zeros(d.shape)
    gg, vv, ss = solve(I[..., 0][reliable], I[..., 1][reliable])
    g[reliable], v[reliable], s[reliable] = gg, vv, ss
    idx = ndimage.distance_transform_edt(~reliable, return_distances=False, return_indices=True)
    g = g[idx[0], idx[1]]
    v = v[idx[0], idx[1]]
    s = s[idx[0], idx[1]]
    layers = {
        "Outline": sil,
        "Base": cov,
        "Glow": cov * g,
        "Tint": cov * v,
        "Shine": cov * s,
    }
    ys, xs = np.nonzero(sil > 0.004)
    x0, x1 = max(xs.min() - 2, 0), min(xs.max() + 3, W)
    y0, y1 = max(ys.min() - 2, 0), min(ys.max() + 3, H)
    piece = {
        "Name": names[k],
        "Rect": [int(x0), int(y0), int(x1 - x0), int(y1 - y0)],
        "Ring": round(T, 2),
        "Navy": navy.round().astype(int).tolist(),
        "Layers": [],
    }
    tints = {"Outline": navy, "Base": BASE, "Glow": GLOW, "Tint": TINT, "Shine": WHITE}
    for lname in ["Outline", "Base", "Glow", "Tint", "Shine"]:
        alpha = layers[lname]
        if alpha.max() < 0.08:
            continue  # nothing worth a layer
        composite = over(composite, tints[lname], alpha)
        crop = alpha[y0:y1, x0:x1]
        img = np.zeros(crop.shape + (4,), np.uint8)
        img[..., :3] = 255
        img[..., 3] = np.round(np.clip(crop, 0, 1) * 255).astype(np.uint8)
        pil = Image.fromarray(img)
        size = (max(1, round(crop.shape[1] * SCALE)), max(1, round(crop.shape[0] * SCALE)))
        pil = pil.resize(size, Image.LANCZOS)
        file = "%s_%s.png" % (names[k], lname)
        pil.save(os.path.join(OUT, file))
        piece["Layers"].append({"Name": lname, "File": file, "Pixels": list(size)})
    layout["pieces"].append(piece)
    print(piece["Name"], "rect", piece["Rect"], "ring %.1f" % T, "navy", piece["Navy"], "layers", [l["Name"] for l in piece["Layers"]])

with open(os.path.join(OUT, "layout.json"), "w") as f:
    json.dump(layout, f, indent=1)

# preview: original | rebuilt, on a checker
orig = src.copy()
orig[..., 3] = A
err = np.abs(composite[..., :3] * composite[..., 3:4] - orig[..., :3] * orig[..., 3:4]).mean(axis=-1)
print("mean abs error (premultiplied, 0-255): %.2f, 99th pct %.1f" % (err.mean(), np.percentile(err, 99)))


def on_checker(img):
    yy, xx = np.mgrid[0:H, 0:W]
    checker = np.where(((yy // 32) + (xx // 32)) % 2 == 0, 225.0, 255.0)[..., None].repeat(3, -1)
    return img[..., :3] * img[..., 3:4] + checker * (1 - img[..., 3:4])


both = np.concatenate([on_checker(orig), on_checker(composite)], axis=1)
Image.fromarray(np.clip(both, 0, 255).astype(np.uint8)).resize((W, H // 2)).save(os.path.join(HERE, "preview.png"))
