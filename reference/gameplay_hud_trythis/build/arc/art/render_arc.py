"""Renders the ink arc's pictures (Figma "Ink Arc" 1059:1993, Trythis HUD) at 4x, plus a check composite.

  python3 render_arc.py            writes arc_track.png, arc_stroke.png, arc_shine.png, arc_highlight.png, arc_dot.png,
                                   check_arc.png (a composite at 0.6 fill + ghost, for eyeballing) and arc_lut.txt

Geometry (design px, the crosshair centre = Figma (960, 540)): a cubic path from (981.2, 497.2) via (988.881, 509.029),
(992.969, 522.831) to (992.969, 536.934), then via (992.969, 551.038), (988.881, 564.840) to (981.2, 576.669).
Every arc picture shares one box: x 12..42, y -52..46 from the crosshair centre (30 x 98 design px -> 120 x 392 px).
Strokes have round caps; coverage is exact (distance to the path), so edges are anti-aliased.
"""
import math
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SCALE = 4
BOX_X, BOX_Y, BOX_W, BOX_H = 12.0, -52.0, 30.0, 98.0
CX, CY = 960.0, 540.0

SEGMENTS = [
    [(981.2, 497.2), (988.881, 509.029), (992.969, 522.831), (992.969, 536.934)],
    [(992.969, 536.934), (992.969, 551.038), (988.881, 564.840), (981.2, 576.669)],
]


def bezier(p, t):
    (x0, y0), (x1, y1), (x2, y2), (x3, y3) = p
    u = 1 - t
    return (u ** 3 * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t ** 3 * x3,
            u ** 3 * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t ** 3 * y3)


def path_points(n=600):
    """Dense polyline from the BOTTOM end up to the top end (the fill's direction), design px from the centre."""
    pts = []
    for seg in reversed(SEGMENTS):
        rev = list(reversed(seg))
        for i in range(n + 1):
            if pts and i == 0:
                continue
            x, y = bezier(rev, i / n)
            pts.append((x - CX, y - CY))
    return np.array(pts)


def cumulative(pts):
    d = np.sqrt(((pts[1:] - pts[:-1]) ** 2).sum(axis=1))
    return np.concatenate([[0.0], np.cumsum(d)])


def sub_path(pts, cum, s0, s1):
    """The polyline between arc lengths s0 and s1 (interpolated ends)."""
    def at(s):
        i = int(np.searchsorted(cum, s) - 1)
        i = max(0, min(i, len(cum) - 2))
        u = (s - cum[i]) / max(cum[i + 1] - cum[i], 1e-9)
        return pts[i] + (pts[i + 1] - pts[i]) * u
    inner = [p for p, c in zip(pts, cum) if s0 < c < s1]
    return np.array([at(s0)] + inner + [at(s1)])


def distance_field(poly, w, h):
    """Distance (design px) from each pixel centre of a w x h image over the box to the polyline."""
    xs = BOX_X + (np.arange(w) + 0.5) / SCALE
    ys = BOX_Y + (np.arange(h) + 0.5) / SCALE
    gx, gy = np.meshgrid(xs, ys)
    P = np.stack([gx.ravel(), gy.ravel()], axis=1)
    best = np.full(P.shape[0], np.inf)
    a, b = poly[:-1], poly[1:]
    for i in range(0, len(a), 64):
        A = a[i:i + 64][None, :, :]
        B = b[i:i + 64][None, :, :]
        AB = B - A
        AP = P[:, None, :] - A
        t = np.clip((AP * AB).sum(axis=2) / np.maximum((AB * AB).sum(axis=2), 1e-12), 0, 1)
        C = A + AB * t[:, :, None]
        d = np.sqrt(((P[:, None, :] - C) ** 2).sum(axis=2)).min(axis=1)
        best = np.minimum(best, d)
    return best.reshape(h, w)


def coverage(dist, half):
    return np.clip((half - dist) * SCALE + 0.5, 0, 1)


def rgba(rgb, alpha):
    h, w = alpha.shape
    out = np.zeros((h, w, 4), dtype=np.uint8)
    out[..., 0], out[..., 1], out[..., 2] = rgb
    out[..., 3] = np.round(alpha * 255).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def main():
    W, H = int(BOX_W * SCALE), int(BOX_H * SCALE)
    pts = path_points()
    cum = cumulative(pts)
    L = cum[-1]
    d = distance_field(pts, W, H)

    # 1. outline #0A0712 11.52 + track #2A2440 6.72, baked (the track over the outline)
    co, ct = coverage(d, 11.52 / 2), coverage(d, 6.72 / 2)
    outline, track = np.array(hex_rgb("#0A0712"), float), np.array(hex_rgb("#2A2440"), float)
    alpha = ct + co * (1 - ct)
    pre = track[None, None, :] * ct[..., None] + outline[None, None, :] * (co * (1 - ct))[..., None]
    rgb = np.where(alpha[..., None] > 1e-6, pre / np.maximum(alpha[..., None], 1e-6), outline[None, None, :])
    img = np.zeros((H, W, 4), dtype=np.uint8)
    img[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
    img[..., 3] = np.round(alpha * 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(HERE, "arc_track.png"), optimize=True)

    # 2. the white 6.72 stroke (fill / ghost / red flash), 3. the white 7.6 stroke (the full shine)
    rgba((255, 255, 255), coverage(d, 6.72 / 2)).save(os.path.join(HERE, "arc_stroke.png"), optimize=True)
    rgba((255, 255, 255), coverage(d, 7.6 / 2)).save(os.path.join(HERE, "arc_shine.png"), optimize=True)

    # 4. the highlight: 2.11 white, the path moved (1.4, 0.6), from 2.5 px above the bottom end to 2.5 px under the top
    inset = 2.5
    hi = sub_path(pts, cum, inset, L - inset) + np.array([1.4, 0.6])
    dh = distance_field(hi, W, H)
    rgba((255, 255, 255), coverage(dh, 2.11 / 2)).save(os.path.join(HERE, "arc_highlight.png"), optimize=True)

    # 5. a white disc (the round ends, the meniscus): 64 x 64, edge to edge
    n = 64
    yy, xx = np.mgrid[0:n, 0:n]
    r = np.sqrt((xx + 0.5 - n / 2) ** 2 + (yy + 0.5 - n / 2) ** 2)
    rgba((255, 255, 255), np.clip(n / 2 - r + 0.5, 0, 1)).save(os.path.join(HERE, "arc_dot.png"), optimize=True)

    # the length table (for the record) and a check composite: 0.6 fill, ghost to 0.72, pink team
    with open(os.path.join(HERE, "arc_lut.txt"), "w") as f:
        f.write("length %.4f\n" % L)
        for k in range(0, 11):
            s = L * k / 10
            i = int(np.searchsorted(cum, s) - 1)
            i = max(0, min(i, len(cum) - 2))
            u = (s - cum[i]) / max(cum[i + 1] - cum[i], 1e-9)
            p = pts[i] + (pts[i + 1] - pts[i]) * u
            f.write("f %.1f  x %.3f  y %.3f\n" % (k / 10, p[0], p[1]))
    ink, ghost, light = np.array(hex_rgb("#fd3ae4"), float), np.array(hex_rgb("#ffc6f7"), float), np.array(hex_rgb("#ff8df2"), float)
    base = np.array(Image.open(os.path.join(HERE, "arc_track.png")).convert("RGBA"), float) / 255
    canvas = np.zeros((H, W, 3)) + np.array([0.45, 0.62, 0.85])
    def over(rgb_color, a):
        nonlocal canvas
        canvas = canvas * (1 - a[..., None]) + (np.array(rgb_color, float) / 255)[None, None, :] * a[..., None]
    canvas = canvas * (1 - base[..., 3:4]) + base[..., :3] * base[..., 3:4]
    ys = BOX_Y + (np.arange(H) + 0.5) / SCALE
    def ycut(f):
        s = L * f
        i = int(np.searchsorted(cum, s) - 1)
        i = max(0, min(i, len(cum) - 2))
        u = (s - cum[i]) / max(cum[i + 1] - cum[i], 1e-9)
        return pts[i] + (pts[i + 1] - pts[i]) * u
    stroke = coverage(d, 6.72 / 2)
    gp, fp = ycut(0.72), ycut(0.6)
    gmask = ((ys[:, None] >= gp[1]) & (ys[:, None] <= fp[1])).astype(float)
    over(ghost, stroke * gmask * 0.9)
    fmask = (ys[:, None] >= fp[1]).astype(float)
    over(ink, stroke * fmask)
    # the round end: the upper half of a 6.72 disc at the fill's top
    gx = BOX_X + (np.arange(W) + 0.5) / SCALE
    rr = np.sqrt((gx[None, :] - fp[0]) ** 2 + (ys[:, None] - fp[1]) ** 2)
    over(ink, np.clip((3.36 - rr) * SCALE + 0.5, 0, 1) * (ys[:, None] < fp[1]))
    hp = ycut((0.6 * L - inset) / L) + np.array([1.4, 0.6])
    hmask = (ys[:, None] >= hp[1]).astype(float)
    over(light, coverage(dh, 2.11 / 2) * hmask)
    Image.fromarray(np.clip(canvas * 255, 0, 255).astype(np.uint8), "RGB").resize((W * 2, H * 2), Image.NEAREST).save(
        os.path.join(HERE, "check_arc.png"))
    print("length %.3f px; images %d x %d" % (L, W, H))


if __name__ == "__main__":
    main()
