"""Renders the strip feed's pictures (2026-10-19, Trythis kill feed; build/feed/CHANGES.md).

  python3 -I render_art.py            writes strip.png, strip_glow.png, splat.png (+ previews) next to this file

All white (tinted in game): strip.png = the strip shape (9-slice: the right 40 px column holds the cut corner),
strip_glow.png = its soft glow (no left end: the UIGradient fades the strip's left end), splat.png = the 26 x 19
star splat + two dots with its soft glow baked at half alpha (drop-shadow 0 0 3px @ 50 %).
Design px -> picture px: SRC = 135 / 33.6 for the strip and the glow (the row is 33.6 design px tall), 4 for the splat.
"""
import os
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SS = 8  # supersampling

# ---------------------------------------------------------------- the strip (Figma Kill 1 / Kill 2 / Special Ready)
H = 33.6
CUT = 8.64
SRC = 135 / H
STRIP_W = 64  # px: 24 px stretchable centre + a 40 px right column (the corner + 1.3 design px of flat)
STRIP_H = 135


def strip_polygon(x_right_px, y_top_px, left_px):
    """The strip's outline in picture px (supersampled by the caller)."""
    cut = CUT * SRC
    y_cut = (H - CUT) * SRC
    return [
        (left_px, y_top_px),
        (x_right_px, y_top_px),
        (x_right_px, y_top_px + y_cut),
        (x_right_px - cut, y_top_px + H * SRC),
        (left_px, y_top_px + H * SRC),
    ]


def render_strip():
    big = Image.new("L", (STRIP_W * SS, STRIP_H * SS), 0)
    d = ImageDraw.Draw(big)
    poly = [(x * SS, y * SS) for x, y in strip_polygon(STRIP_W, 0, -10)]
    d.polygon(poly, fill=255)
    alpha = big.resize((STRIP_W, STRIP_H), Image.LANCZOS)
    out = Image.new("RGBA", (STRIP_W, STRIP_H), (255, 255, 255, 0))
    out.putalpha(alpha)
    out.save(os.path.join(HERE, "strip.png"))
    return out


GLOW_M = 40  # px margin (= 9.96 design px): the glow's blur (sigma 3 design px) fades out inside it
GLOW_W = STRIP_W + GLOW_M
GLOW_H = STRIP_H + 2 * GLOW_M


def render_glow():
    # the shape runs off the left edge (no left end: the UIGradient fades the strip's left part in game)
    big = Image.new("L", (GLOW_W * SS, GLOW_H * SS), 0)
    d = ImageDraw.Draw(big)
    poly = [(x * SS, y * SS) for x, y in strip_polygon(STRIP_W, GLOW_M, -400)]
    d.polygon(poly, fill=255)
    small = big.resize((GLOW_W, GLOW_H), Image.LANCZOS)
    # CSS drop-shadow(0 0 6px): a Gaussian with sigma = 3 design px
    blurred = small.filter(ImageFilter.GaussianBlur(radius=3 * SRC))
    out = Image.new("RGBA", (GLOW_W, GLOW_H), (255, 255, 255, 0))
    out.putalpha(blurred)
    out.save(os.path.join(HERE, "strip_glow.png"))
    return out


# ---------------------------------------------------------------- the splat icon
SPLAT_D = [
    (13.68, 0), (15.12, 5.04), (20.16, 1.44), (18.72, 6.48), (25.2, 5.76), (20.88, 9.36), (25.92, 12.96),
    (19.44, 12.24), (20.88, 18), (15.84, 14.4), (12.96, 19.44), (10.8, 14.4), (5.04, 17.28), (7.2, 12.24),
    (0, 12.24), (5.04, 8.64), (0.72, 4.32), (7.2, 5.76), (6.48, 0.72), (10.8, 5.04),
]
SPLAT_BOX = (28.8, 21.6)  # the preview's svg box (path translated by 1.5, 1.4 inside it)
SPLAT_IMG = (42, 34)  # design px: the box + room for the glow
SPLAT_K = 4


def render_splat():
    w, h = SPLAT_IMG[0] * SPLAT_K, SPLAT_IMG[1] * SPLAT_K
    ox = (SPLAT_IMG[0] - SPLAT_BOX[0]) / 2
    oy = (SPLAT_IMG[1] - SPLAT_BOX[1]) / 2
    big = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(big)
    k = SPLAT_K * SS
    d.polygon([((ox + 1.5 + x) * k, (oy + 1.4 + y) * k) for x, y in SPLAT_D], fill=255)
    for cx, cy, r in ((25.9, 2.8, 1.44), (2.85, 19.35, 1.15)):
        d.ellipse([((ox + cx - r) * k), ((oy + cy - r) * k), ((ox + cx + r) * k), ((oy + cy + r) * k)], fill=255)
    star = big.resize((w, h), Image.LANCZOS)
    glow = star.filter(ImageFilter.GaussianBlur(radius=1.5 * SPLAT_K))
    sa = star.load()
    ga = glow.load()
    alpha = Image.new("L", (w, h), 0)
    aa = alpha.load()
    for y in range(h):
        for x in range(w):
            s = sa[x, y] / 255
            g = ga[x, y] / 255 * 0.5
            aa[x, y] = int(round((s + (1 - s) * g) * 255))
    out = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    out.putalpha(alpha)
    out.save(os.path.join(HERE, "splat.png"))
    return out


def preview(strip, glow, splat):
    """A quick look on a sky-blue background (not uploaded)."""
    bg = Image.new("RGBA", (420, 120), (90, 160, 220, 255))
    # a 300-px-wide dark strip made of the 9-slice parts, with the Normal gradient
    W = 300
    H2 = 34
    row = Image.new("RGBA", (W, H2), (0, 0, 0, 0))
    centre = strip.crop((0, 0, 24, STRIP_H)).resize((W - 10, H2), Image.LANCZOS)
    corner = strip.crop((24, 0, STRIP_W, STRIP_H)).resize((10, H2), Image.LANCZOS)
    row.paste(centre, (0, 0))
    row.paste(corner, (W - 10, 0))
    px = row.load()
    for x in range(W):
        u = x / (W - 1)
        if u < 0.35:
            a, c = 0.8 * u / 0.35, (42, 44, 52)
        else:
            t = (u - 0.35) / 0.65
            a = 0.8 + 0.12 * t
            c = tuple(int(42 + (30 - 42) * t) if i == 0 else int((44, 52)[i - 1] + ((32, 38)[i - 1] - (44, 52)[i - 1]) * t) for i in range(3))
        for y in range(H2):
            r, g, b, al = px[x, y]
            px[x, y] = (c[0], c[1], c[2], int(al * a))
    bg.alpha_composite(row, (100, 20))
    sp = splat.resize((42, 34), Image.LANCZOS)
    tinted = Image.new("RGBA", sp.size, (253, 58, 228, 0))
    tinted.putalpha(sp.getchannel("A"))
    bg.alpha_composite(tinted, (250, 20))
    bg.save(os.path.join(HERE, "preview_art.png"))


if __name__ == "__main__":
    s = render_strip()
    g = render_glow()
    p = render_splat()
    preview(s, g, p)
    for name in ("strip.png", "strip_glow.png", "splat.png"):
        im = Image.open(os.path.join(HERE, name))
        print(name, im.size)
